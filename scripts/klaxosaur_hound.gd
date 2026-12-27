extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal core_shattered(world_pos: Vector2)

enum State { RUSH, LEAP_TELEGRAPH, LEAP_TACKLE, ACID_TELEGRAPH, RECOVER }

const CORE_CYAN: Color = Color("#38E8FF")
const CORE_WHITE: Color = Color("#E8FFFF")
const CORE_GOLD_OUTER: Color = Color("#FFB82E")
const CORE_GOLD_CENTER: Color = Color("#FFF6CC")
const CORE_CRIMSON: Color = Color(1.0, 0.20, 0.28, 1.0)
const CORE_RECOVER: Color = Color(0.20, 0.56, 0.68, 1.0)
const CIRCUIT_NORMAL: Color = Color("#00E5FF")
const CIRCUIT_ACID: Color = Color("#38FFD2")
const ACID_PUDDLE_SCRIPT: GDScript = preload("res://scripts/klaxosaur_acid_puddle.gd")

static var _next_attack_id: int = 1000

@export var max_hp: int = 54
@export var move_speed: float = 98.0
@export var contact_damage: int = 12
@export var core_threshold: float = 0.35
@export var armor_hits_to_break: int = 2
@export var acid_variant: bool = false
@export var trigger_range: float = 98.0
@export var telegraph_time: float = 0.44
@export var lunge_time: float = 0.20
@export var lunge_speed: float = 355.0
@export var recover_time: float = 0.48
@export var acid_cooldown: float = 5.0
@export var lane_length: float = 104.0
@export var lane_width: float = 22.0
@export var recoil_distance: float = 5.0

@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var visual: Node2D = $Visual
@onready var acid_sac: Polygon2D = $Visual/AcidSac
@onready var circuit_lines: Line2D = $Visual/CircuitLines
@onready var core_halo: Polygon2D = $Visual/CoreHalo
@onready var core_poly: Polygon2D = $Visual/Core
@onready var shutter_top: Polygon2D = $Visual/ChestShutterTop
@onready var shutter_bot: Polygon2D = $Visual/ChestShutterBot
@onready var eye_poly: Polygon2D = $Visual/EyeSlit
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_hitbox: Area2D = $AttackHitbox

## Read by player.gd's Hurtbox hazard contract.
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 12
var target_player: Node2D = null

var _hp: int = 54
var _dead: bool = false
var _core_exposed: bool = false
var _armor_hits: int = 0
var _state: State = State.RUSH
var _state_time: float = 0.24
var _state_elapsed: float = 0.0
var _acid_cd: float = 1.6
var _acid_target_world: Vector2 = Vector2.ZERO
var _active_puddle: Node2D = null
var _lunge_dir: Vector2 = Vector2.DOWN
var _knockback_vel: Vector2 = Vector2.ZERO
var _prowl_time: float = 0.0
var _face_sign: float = 1.0
var _hit_tween: Tween
var _shutter_tween: Tween


func _ready() -> void:
	_hp = max_hp
	current_attack_damage = contact_damage
	add_to_group("klaxosaur_conrad")
	acid_sac.visible = acid_variant
	circuit_lines.default_color = CIRCUIT_ACID if acid_variant else CIRCUIT_NORMAL
	eye_poly.color = CIRCUIT_ACID if acid_variant else CIRCUIT_NORMAL
	telegraph_zone.draw.connect(_draw_telegraph)
	_enter_state(State.RUSH)


func spawn_flash() -> void:
	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(2.2, 3.4, 4.0, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.22)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_state_elapsed += delta
	_acid_cd = maxf(_acid_cd - delta, 0.0)
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 420.0 * delta)

	if _core_exposed:
		var glow: float = 0.65 + 0.35 * sin(_state_elapsed * 16.0)
		core_halo.color = Color(CORE_GOLD_OUTER.r, CORE_GOLD_OUTER.g, CORE_GOLD_OUTER.b, 0.52 + 0.44 * glow)
		core_poly.color = CORE_GOLD_CENTER.lerp(CORE_GOLD_OUTER, 0.28 * (1.0 - glow))

	match _state:
		State.RUSH:
			_state_time = maxf(_state_time - delta, 0.0)
			var to_target: Vector2 = _vector_to_player()
			var dist: float = to_target.length()
			var move_dir: Vector2 = to_target / dist if dist > 1.0 else Vector2.ZERO
			var sep: Vector2 = _pack_separation()
			var steer: Vector2 = (move_dir + sep * 0.75).normalized() if (move_dir + sep * 0.75).length() > 0.05 else Vector2.ZERO
			if absf(steer.x) > 0.12:
				_face_sign = -1.0 if steer.x < 0.0 else 1.0
			visual.scale = Vector2(_face_sign, 1.0)
			_prowl_time += delta * 14.0
			visual.position.y = -roundf(absf(sin(_prowl_time)) * 1.5)
			velocity = steer * move_speed + _knockback_vel
			move_and_slide()

			if _state_time <= 0.0 and target_player != null and is_instance_valid(target_player):
				var puddle_alive: bool = _active_puddle != null and is_instance_valid(_active_puddle)
				if acid_variant and _acid_cd <= 0.0 and not puddle_alive and dist >= 68.0 and dist <= 136.0:
					var offset: Vector2 = to_target.limit_length(110.0)
					_acid_target_world = global_position + offset
					if absf(offset.x) > 4.0:
						_face_sign = -1.0 if offset.x < 0.0 else 1.0
					_enter_state(State.ACID_TELEGRAPH)
				elif dist <= trigger_range:
					_lunge_dir = move_dir if move_dir != Vector2.ZERO else Vector2.DOWN
					_enter_state(State.LEAP_TELEGRAPH)

		State.LEAP_TELEGRAPH:
			_state_time -= delta
			var pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 28.0)
			var accent: Color = CIRCUIT_ACID if acid_variant else CIRCUIT_NORMAL
			var c: Color = accent.lerp(CORE_CRIMSON, pulse)
			eye_poly.color = c
			if not _core_exposed:
				core_poly.color = c
			visual.scale = Vector2(_face_sign * 1.10, 0.84)
			velocity = _knockback_vel * 0.25
			move_and_slide()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.LEAP_TACKLE)

		State.LEAP_TACKLE:
			_state_time -= delta
			var leap_prog: float = clampf(1.0 - _state_time / maxf(lunge_time, 0.001), 0.0, 1.0)
			visual.position.y = -roundf(sin(leap_prog * PI) * 7.0)
			visual.scale = Vector2(_face_sign * 1.18, 0.88)
			velocity = _lunge_dir * lunge_speed
			move_and_slide()
			if _state_time <= 0.0:
				_enter_state(State.RECOVER)

		State.ACID_TELEGRAPH:
			_state_time -= delta
			var a_pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 22.0)
			eye_poly.color = CIRCUIT_ACID.lerp(CORE_WHITE, a_pulse * 0.5)
			visual.scale = Vector2(_face_sign * 0.94, 1.06 + 0.04 * a_pulse)
			velocity = _knockback_vel * 0.2
			move_and_slide()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_spawn_acid_puddle()
				_acid_cd = acid_cooldown
				_enter_state(State.RECOVER)

		State.RECOVER:
			_state_time -= delta
			visual.position.y = 0.0
			visual.scale = Vector2(_face_sign, 1.0)
			velocity = velocity.move_toward(Vector2.ZERO, 1100.0 * delta) + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0:
				_enter_state(State.RUSH)


func _pack_separation() -> Vector2:
	var push: Vector2 = Vector2.ZERO
	if get_tree() == null:
		return push
	for node: Node in get_tree().get_nodes_in_group("klaxosaur_conrad"):
		if node == self or not is_instance_valid(node):
			continue
		var other: Node2D = node as Node2D
		if other == null:
			continue
		var diff: Vector2 = global_position - other.global_position
		var d: float = diff.length()
		if d > 0.5 and d < 26.0:
			push += (diff / d) * ((26.0 - d) / 26.0)
	return push


func _enter_state(new_state: State) -> void:
	_state = new_state
	_state_elapsed = 0.0
	var base_accent: Color = CIRCUIT_ACID if acid_variant else CIRCUIT_NORMAL
	match new_state:
		State.RUSH:
			_state_time = 0.18
			slam_active = false
			eye_poly.color = base_accent
			if not _core_exposed:
				core_poly.color = CORE_CYAN
		State.LEAP_TELEGRAPH:
			_state_time = telegraph_time
			slam_active = false
			if absf(_lunge_dir.x) > 0.08:
				_face_sign = -1.0 if _lunge_dir.x < 0.0 else 1.0
			attack_hitbox.rotation = _lunge_dir.angle()
			visual.position.y = 0.0
		State.LEAP_TACKLE:
			_state_time = lunge_time
			current_attack_damage = contact_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.rotation = _lunge_dir.angle()
			eye_poly.color = CORE_CRIMSON
			if not _core_exposed:
				core_poly.color = CORE_CRIMSON
		State.ACID_TELEGRAPH:
			_state_time = 0.56
			slam_active = false
			visual.position.y = 0.0
			visual.scale = Vector2(_face_sign, 1.0)
		State.RECOVER:
			_state_time = recover_time
			slam_active = false
			visual.position.y = 0.0
			eye_poly.color = CORE_RECOVER
			if not _core_exposed:
				core_poly.color = CORE_RECOVER
	telegraph_zone.queue_redraw()


func _spawn_acid_puddle() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var puddle: Node2D = ACID_PUDDLE_SCRIPT.new() as Node2D
	puddle.position = _acid_target_world
	puddle.set("current_attack_damage", maxi(roundi(float(contact_damage) * 0.7), 6))
	puddle.set("puddle_radius", 30.0)
	puddle.set("duration", 3.2)
	host.add_child(puddle)
	_active_puddle = puddle


func _vector_to_player() -> Vector2:
	if target_player == null or not is_instance_valid(target_player):
		return Vector2.ZERO
	return target_player.global_position - global_position


func _draw_telegraph() -> void:
	if _dead:
		return
	var half_w: float = lane_width / 2.0
	if _state == State.LEAP_TELEGRAPH:
		var progress: float = clampf(1.0 - _state_time / maxf(telegraph_time, 0.001), 0.0, 1.0)
		telegraph_zone.draw_set_transform(Vector2(0.0, -4.0), _lunge_dir.angle(), Vector2.ONE)
		telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_length, lane_width), Color(0.10, 0.04, 0.06, 0.24))
		telegraph_zone.draw_rect(Rect2(0.0, -half_w + 1.0, lane_length * progress, lane_width - 2.0), Color(1.0, 0.18, 0.24, 0.30))
		var accent: Color = CIRCUIT_ACID if acid_variant else CORE_CYAN
		var border_col: Color = accent.lerp(CORE_CRIMSON, progress)
		border_col.a = 0.75
		telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_length, 1.0), border_col)
		telegraph_zone.draw_rect(Rect2(0.0, half_w - 1.0, lane_length, 1.0), border_col)
		telegraph_zone.draw_rect(Rect2(lane_length - 1.0, -half_w, 1.0, lane_width), border_col)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.LEAP_TACKLE:
		telegraph_zone.draw_set_transform(Vector2(0.0, -4.0), _lunge_dir.angle(), Vector2.ONE)
		telegraph_zone.draw_rect(Rect2(-18.0, -6.0, 34.0, 12.0), Color(0.22, 0.91, 1.0, 0.28))
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.ACID_TELEGRAPH:
		var a_prog: float = clampf(1.0 - _state_time / 0.56, 0.0, 1.0)
		var local_target: Vector2 = _acid_target_world - global_position
		telegraph_zone.draw_set_transform(local_target, 0.0, Vector2(1.0, 0.62))
		telegraph_zone.draw_circle(Vector2.ZERO, 30.0 * a_prog, Color(0.18, 1.0, 0.80, 0.26))
		telegraph_zone.draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 24, Color(0.22, 1.0, 0.84, 0.82), 1.5)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _expose_core() -> void:
	if _core_exposed:
		return
	_core_exposed = true
	core_poly.color = CORE_GOLD_CENTER
	core_halo.color = Color(CORE_GOLD_OUTER.r, CORE_GOLD_OUTER.g, CORE_GOLD_OUTER.b, 0.88)
	if _shutter_tween:
		_shutter_tween.kill()
	_shutter_tween = create_tween().set_parallel(true)
	_shutter_tween.tween_property(shutter_top, "position:y", -3.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.tween_property(shutter_bot, "position:y", 3.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.chain().set_parallel(false)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead:
		return
	var hp_before: int = _hp
	var was_exposed: bool = _core_exposed
	var is_lance: bool = damage >= 12
	var is_core_crit: bool = was_exposed and is_lance
	var final_damage: int = roundi(float(damage) * 1.35) if is_core_crit else damage
	_hp = maxi(_hp - final_damage, 0)

	_armor_hits += 2 if is_dash_attack else 1
	if not _core_exposed and (_armor_hits >= armor_hits_to_break or float(_hp) <= float(max_hp) * core_threshold):
		_expose_core()

	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(4, 4, 4, 1)
	var recoil: float = recoil_distance * (1.45 if is_dash_attack else 1.0)
	visual.position.x = hit_direction.x * recoil
	_knockback_vel = hit_direction * (115.0 if is_dash_attack else 68.0)
	_hit_tween = create_tween().set_parallel(true)
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.13)
	_hit_tween.tween_property(visual, "position:x", 0.0, 0.20).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_hit_tween.chain().set_parallel(false)

	_spawn_damage_number(final_damage, is_dash_attack, is_core_crit)
	hit.emit(hit_direction, final_damage, is_dash_attack or is_core_crit)

	if _hp <= 0:
		var is_core_lance_finish: bool = (_core_exposed or float(hp_before) <= float(max_hp) * core_threshold) and is_lance
		_die(hit_direction, is_core_lance_finish)


func _spawn_damage_number(damage: int, is_dash_attack: bool, is_core_crit: bool) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var label: Label = Label.new()
	label.z_index = 4
	label.text = str(damage) + "!" if is_core_crit else str(damage)
	label.add_theme_font_size_override("font_size", 10 if is_core_crit else (9 if is_dash_attack else 8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.11, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(32, 14)
	label.pivot_offset = Vector2(16, 7)
	var start_pos: Vector2 = global_position + Vector2(-16.0 + randf_range(-5.0, 5.0), -34.0)
	label.position = start_pos
	if is_core_crit:
		label.self_modulate = Color(0.45, 1.0, 1.0)
		label.scale = Vector2(1.42, 1.42)
	elif is_dash_attack:
		label.self_modulate = Color(0.35, 1.0, 1.0)
		label.scale = Vector2(1.30, 1.30)
	else:
		label.self_modulate = Color(1.0, 0.88, 0.45)
	host.add_child(label)

	var t: Tween = label.create_tween().set_parallel(true)
	t.tween_property(label, "position:y", start_pos.y - 16.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_core_crit:
		t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(label, "self_modulate", Color(0.95, 1.0, 1.0), 0.22)
	elif is_dash_attack:
		t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(label, "self_modulate", Color(1.0, 0.3, 0.35), 0.25)
	t.chain().set_parallel(false)
	t.tween_callback(label.queue_free)


func _die(kill_dir: Vector2, is_core_lance_finish: bool) -> void:
	_dead = true
	slam_active = false
	collision_layer = 0
	collision_mask = 0
	hurtbox.set_deferred("monitorable", false)
	attack_hitbox.set_deferred("monitorable", false)
	telegraph_zone.queue_redraw()
	if is_core_lance_finish:
		core_shattered.emit(global_position)
	_spawn_death_burst(kill_dir, is_core_lance_finish)
	died.emit(global_position)
	queue_free()


func _spawn_death_burst(kill_dir: Vector2, is_core_lance_finish: bool) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var burst: Node2D = Node2D.new()
	burst.z_index = 3
	burst.position = global_position + Vector2(0.0, -10.0)
	host.add_child(burst)

	var blood: CPUParticles2D = CPUParticles2D.new()
	blood.one_shot = true
	blood.explosiveness = 0.92
	blood.amount = 26 if is_core_lance_finish else 12
	blood.lifetime = 0.58 if is_core_lance_finish else 0.42
	blood.direction = (kill_dir + Vector2(0.0, -0.55)).normalized() if kill_dir.length() > 0.1 else Vector2.UP
	blood.spread = 88.0 if is_core_lance_finish else 65.0
	blood.gravity = Vector2(0.0, 240.0)
	blood.initial_velocity_min = 58.0 if is_core_lance_finish else 38.0
	blood.initial_velocity_max = 165.0 if is_core_lance_finish else 96.0
	blood.scale_amount_min = 1.8 if is_core_lance_finish else 1.4
	blood.scale_amount_max = 3.2 if is_core_lance_finish else 2.4
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.22, CORE_CYAN)
	grad.add_point(0.62, Color("#0077FF"))
	grad.set_color(1, Color(0.0, 0.47, 1.0, 0.0))
	blood.color_ramp = grad
	blood.emitting = true
	burst.add_child(blood)

	var ring: Line2D = Line2D.new()
	ring.width = 2.5 if is_core_lance_finish else 1.5
	ring.default_color = CORE_WHITE if is_core_lance_finish else CORE_CYAN
	ring.closed = true
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for r_i: int in range(14):
		var a: float = (TAU / 14.0) * float(r_i)
		ring_pts.append(Vector2(cos(a) * 8.0, sin(a) * 8.0))
	ring.points = ring_pts
	burst.add_child(ring)

	var ft: Tween = burst.create_tween().set_parallel(true)
	var ring_scale: float = 3.4 if is_core_lance_finish else 2.2
	ft.tween_property(ring, "scale", Vector2(ring_scale, ring_scale), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ft.tween_property(ring, "modulate:a", 0.0, 0.24)

	for i: int in range(7):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = CORE_CYAN if i % 3 == 0 else Color("#0E131D")
		shard.polygon = PackedVector2Array([
			Vector2(-3, -2), Vector2(4, 0), Vector2(-1, 3)
		])
		var angle: float = (TAU / 7.0) * float(i) + 0.25
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = (26.0 if is_core_lance_finish else 18.0) + float((i * 7) % 14)
		ft.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ft.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.34)
		ft.tween_property(shard, "modulate:a", 0.0, 0.34)

	ft.chain().set_parallel(false)
	ft.tween_interval(0.45)
	ft.tween_callback(burst.queue_free)
