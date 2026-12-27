extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal rumble_requested(strength: float)
signal core_shattered(world_pos: Vector2)

enum State { MARCH, CHARGE_TELEGRAPH, HORN_CHARGE, SLAM_TELEGRAPH, GROUND_SLAM, SLAM_RECOVER }

const CORE_CYAN: Color = Color("#38E8FF")
const CORE_WHITE: Color = Color("#E8FFFF")
const CORE_GOLD_OUTER: Color = Color("#FFB82E")
const CORE_GOLD_CENTER: Color = Color("#FFF6CC")
const CORE_CRIMSON: Color = Color(1.0, 0.20, 0.28, 1.0)
const CIRCUIT_CYAN: Color = Color("#00E5FF")
const SOLVENT_COBALT: Color = Color("#2E7BFF")
const SOLVENT_CORE_BLUE: Color = Color("#63C5FF")
const ARMOR_COLOR: Color = Color("#1B2434")
const SAFE_BOUNDS: Rect2 = Rect2(-425.0, -245.0, 850.0, 465.0)
const CHARGE_LANE_LEN: float = 215.0
const CHARGE_LANE_WIDTH: float = 50.0
const SLAM_RADIUS: float = 86.0
const PUDDLE_SCRIPT: GDScript = preload("res://scripts/klaxosaur_acid_puddle.gd")
const MAX_SOLVENT_PUDDLES: int = 4

static var _next_attack_id: int = 5000

@export var max_hp: int = 190
@export var move_speed: float = 68.0
@export var contact_damage: int = 18
@export var core_threshold: float = 0.35
@export var charge_telegraph_time: float = 0.64
@export var charge_duration: float = 0.38
@export var charge_speed: float = 435.0
@export var slam_telegraph_time: float = 0.74
@export var slam_duration: float = 0.22
@export var recover_duration: float = 1.25
@export var solvent_boss_variant: bool = false

## Read by player.gd's Hook zip and Hurtbox hazard contract (no segment_spacing).
var hook_stop_distance: float = 52.0
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 18
var target_player: Node2D = null

@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var visual: Node2D = $Visual
@onready var core_halo: Polygon2D = $Visual/CoreHalo
@onready var core_sphere: Polygon2D = $Visual/CoreSphere
@onready var shield_upper: Polygon2D = $Visual/FrontShieldUpper
@onready var shield_lower: Polygon2D = $Visual/FrontShieldLower
@onready var eye_slit: Polygon2D = $Visual/EyeSlit
@onready var dorsal_circuits: Line2D = $Visual/DorsalCircuits
@onready var horn_circuits: Line2D = $Visual/HornCircuits
@onready var shoulder_circuits: Line2D = $Visual/ShoulderCircuits
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var charge_shape: CollisionShape2D = $AttackHitbox/ChargeShape
@onready var slam_shape: CollisionShape2D = $AttackHitbox/SlamShape
@onready var charge_sfx: AudioStreamPlayer = $ChargeSfx
@onready var impact_sfx: AudioStreamPlayer = $ImpactSfx

var _hp: int = 190
var _dead: bool = false
var _state: State = State.MARCH
var _state_time: float = 0.90
var _state_elapsed: float = 0.0
var _first_march: bool = true
var _next_is_slam: bool = false
var _face_sign: float = 1.0
var _facing_dir: Vector2 = Vector2.RIGHT
var _charge_dir: Vector2 = Vector2.DOWN
var _stomp_phase: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _armor_permanently_broken: bool = false
var _pry_open_timer: float = 0.0
var _pry_hits: int = 0
var _flank_damage: int = 0
var _last_shutter_open: bool = false
var _hit_tween: Tween
var _recoil_tween: Tween
var _shutter_tween: Tween
var _active_puddles: Array[Node2D] = []


func _ready() -> void:
	if solvent_boss_variant and max_hp == 190:
		max_hp = 360
	_hp = max_hp
	current_attack_damage = contact_damage
	if not is_in_group("heavy_enemy"):
		add_to_group("heavy_enemy")
	if solvent_boss_variant:
		var main_carapace: Polygon2D = get_node_or_null("Visual/MainCarapace") as Polygon2D
		if main_carapace != null:
			main_carapace.color = Color(0.055, 0.082, 0.145, 1.0)
		var dorsal_hump: Polygon2D = get_node_or_null("Visual/DorsalHump") as Polygon2D
		if dorsal_hump != null:
			dorsal_hump.color = Color(0.085, 0.125, 0.215, 1.0)
	telegraph_zone.draw.connect(_draw_telegraph)
	_enter_state(State.MARCH)
	_update_shield_visual(false)
	hp_changed.emit(_hp, max_hp)


func _seam_color() -> Color:
	return SOLVENT_COBALT if solvent_boss_variant else CIRCUIT_CYAN


func is_core_exposed() -> bool:
	return _is_core_open()


func get_status_text() -> String:
	if _is_core_open():
		return "CORE EXPOSED"
	match _state:
		State.CHARGE_TELEGRAPH, State.HORN_CHARGE:
			return "HORN CHARGE"
		State.SLAM_TELEGRAPH, State.GROUND_SLAM:
			return "SOLVENT SLAM" if solvent_boss_variant else "GROUND SLAM"
		_:
			return "FRONT ARMORED"


func spawn_flash() -> void:
	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(2.2, 3.4, 4.0, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.28)


func _is_core_open() -> bool:
	return _armor_permanently_broken or _pry_open_timer > 0.0 or _state == State.SLAM_RECOVER


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_state_time -= delta
	_state_elapsed += delta
	if _pry_open_timer > 0.0:
		_pry_open_timer = maxf(_pry_open_timer - delta, 0.0)
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 260.0 * delta)

	var core_open: bool = _is_core_open()
	if core_open != _last_shutter_open:
		_update_shield_visual(core_open)
	if core_open:
		var pulse_c: float = 0.5 + 0.5 * sin(_state_elapsed * 14.0)
		core_halo.color = Color(CORE_GOLD_OUTER.r, CORE_GOLD_OUTER.g, CORE_GOLD_OUTER.b, 0.56 + 0.40 * pulse_c)
		core_sphere.color = CORE_GOLD_CENTER.lerp(CORE_GOLD_OUTER, 0.28 * (1.0 - pulse_c))

	match _state:
		State.MARCH:
			var to_player: Vector2 = _vector_to_player()
			var dist: float = to_player.length()
			var move_dir: Vector2 = to_player / dist if dist > 2.0 else Vector2.ZERO
			if absf(move_dir.x) > 0.14:
				_face_sign = -1.0 if move_dir.x < 0.0 else 1.0
				_facing_dir = Vector2(_face_sign, 0.0)
			visual.scale = Vector2(_face_sign, 1.0)
			_stomp_phase += delta * 7.5
			visual.position.y = -roundf(absf(sin(_stomp_phase)) * 2.5)
			velocity = move_dir * move_speed + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0:
				if _next_is_slam or dist <= 102.0:
					_next_is_slam = false
					_enter_state(State.SLAM_TELEGRAPH)
				else:
					_next_is_slam = true
					_charge_dir = move_dir if move_dir != Vector2.ZERO else _facing_dir
					if absf(_charge_dir.x) > 0.1:
						_face_sign = -1.0 if _charge_dir.x < 0.0 else 1.0
					_facing_dir = _charge_dir
					_enter_state(State.CHARGE_TELEGRAPH)

		State.CHARGE_TELEGRAPH:
			velocity = Vector2.ZERO
			var c_prog: float = clampf(1.0 - _state_time / maxf(charge_telegraph_time, 0.001), 0.0, 1.0)
			var c_pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 24.0)
			var c_col: Color = _seam_color().lerp(CORE_CRIMSON, 0.3 + 0.7 * c_pulse)
			horn_circuits.default_color = c_col
			eye_slit.color = c_col
			visual.scale = Vector2(_face_sign * (1.06 + 0.04 * c_prog), 0.90)
			visual.position.y = 2.0
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.HORN_CHARGE)

		State.HORN_CHARGE:
			velocity = _charge_dir * charge_speed
			visual.scale = Vector2(_face_sign * 1.12, 0.90)
			visual.position.y = 0.0
			move_and_slide()
			var hit_wall: bool = get_slide_collision_count() > 0
			var out_x: bool = (_charge_dir.x < 0.0 and global_position.x <= SAFE_BOUNDS.position.x) or (_charge_dir.x > 0.0 and global_position.x >= SAFE_BOUNDS.end.x)
			var out_y: bool = (_charge_dir.y < 0.0 and global_position.y <= SAFE_BOUNDS.position.y) or (_charge_dir.y > 0.0 and global_position.y >= SAFE_BOUNDS.end.y)
			if hit_wall or out_x or out_y or _state_time <= 0.0:
				velocity = Vector2.ZERO
				global_position = Vector2(
					clampf(global_position.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
					clampf(global_position.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
				)
				impact_sfx.pitch_scale = 0.58
				impact_sfx.play()
				rumble_requested.emit(4.2)
				if solvent_boss_variant:
					_lob_solvent_pool(global_position - _charge_dir * 42.0, 0.22)
				_enter_state(State.MARCH)

		State.SLAM_TELEGRAPH:
			velocity = Vector2.ZERO
			var s_prog: float = clampf(1.0 - _state_time / maxf(slam_telegraph_time, 0.001), 0.0, 1.0)
			var s_pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 22.0)
			var s_col: Color = _seam_color().lerp(CORE_CRIMSON, 0.25 + 0.75 * s_pulse)
			dorsal_circuits.default_color = s_col
			shoulder_circuits.default_color = s_col
			eye_slit.color = s_col
			visual.position.y = -roundf(s_prog * 10.0)
			visual.scale = Vector2(_face_sign * 0.96, 1.08)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.GROUND_SLAM)

		State.GROUND_SLAM:
			velocity = Vector2.ZERO
			visual.position.y = 3.0
			visual.scale = Vector2(_face_sign * 1.12, 0.86)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.SLAM_RECOVER)

		State.SLAM_RECOVER:
			velocity = _knockback_vel * 0.3
			visual.position.y = 0.0
			visual.scale = Vector2(_face_sign, 1.0)
			move_and_slide()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.MARCH)


func _enter_state(new_state: State) -> void:
	_state = new_state
	_state_elapsed = 0.0
	charge_shape.disabled = true
	slam_shape.disabled = true
	var base_seam: Color = _seam_color()
	dorsal_circuits.default_color = base_seam
	horn_circuits.default_color = base_seam
	shoulder_circuits.default_color = base_seam
	eye_slit.color = base_seam
	match new_state:
		State.MARCH:
			_state_time = 0.90 if _first_march else 0.78
			_first_march = false
			slam_active = false
			attack_hitbox.rotation = 0.0
			visual.scale = Vector2(_face_sign, 1.0)
		State.CHARGE_TELEGRAPH:
			_state_time = charge_telegraph_time
			slam_active = false
			attack_hitbox.rotation = 0.0
		State.HORN_CHARGE:
			_state_time = charge_duration
			current_attack_damage = contact_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			charge_shape.disabled = false
			charge_sfx.pitch_scale = 0.65
			charge_sfx.play()
			rumble_requested.emit(2.8)
		State.SLAM_TELEGRAPH:
			_state_time = slam_telegraph_time
			slam_active = false
		State.GROUND_SLAM:
			_state_time = slam_duration
			current_attack_damage = contact_damage + 4
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			slam_shape.disabled = false
			impact_sfx.pitch_scale = 0.56
			impact_sfx.play()
			rumble_requested.emit(5.2)
			if solvent_boss_variant:
				_spray_slam_solvent_pools()
		State.SLAM_RECOVER:
			_state_time = recover_duration
			slam_active = false
	telegraph_zone.queue_redraw()


func _update_shield_visual(open: bool) -> void:
	_last_shutter_open = open
	if _shutter_tween:
		_shutter_tween.kill()
	_shutter_tween = create_tween().set_parallel(true)
	var upper_y: float = -8.0 if open else 0.0
	var lower_y: float = 8.0 if open else 0.0
	_shutter_tween.tween_property(shield_upper, "position:y", upper_y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.tween_property(shield_lower, "position:y", lower_y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.chain().set_parallel(false)
	if not open:
		core_halo.color = Color(CORE_GOLD_OUTER.r, CORE_GOLD_OUTER.g, CORE_GOLD_OUTER.b, 0.42)
		core_sphere.color = CORE_GOLD_OUTER


func _vector_to_player() -> Vector2:
	if target_player == null or not is_instance_valid(target_player):
		return Vector2.ZERO
	return target_player.global_position - global_position


func _draw_telegraph() -> void:
	if _dead:
		return
	var half_w: float = CHARGE_LANE_WIDTH / 2.0
	if _state == State.CHARGE_TELEGRAPH:
		var prog: float = clampf(1.0 - _state_time / maxf(charge_telegraph_time, 0.001), 0.0, 1.0)
		telegraph_zone.draw_set_transform(Vector2(0.0, -6.0), _charge_dir.angle(), Vector2.ONE)
		telegraph_zone.draw_rect(Rect2(0.0, -half_w, CHARGE_LANE_LEN, CHARGE_LANE_WIDTH), Color(0.14, 0.03, 0.05, 0.25))
		telegraph_zone.draw_rect(Rect2(0.0, -half_w + 2.0, CHARGE_LANE_LEN * prog, CHARGE_LANE_WIDTH - 4.0), Color(1.0, 0.18, 0.24, 0.30))
		var border_c: Color = Color(1.0, 0.22, 0.28, 0.78 + 0.20 * prog)
		telegraph_zone.draw_rect(Rect2(0.0, -half_w, CHARGE_LANE_LEN, 2.0), border_c)
		telegraph_zone.draw_rect(Rect2(0.0, half_w - 2.0, CHARGE_LANE_LEN, 2.0), border_c)
		telegraph_zone.draw_rect(Rect2(CHARGE_LANE_LEN - 2.0, -half_w, 2.0, CHARGE_LANE_WIDTH), border_c)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.SLAM_TELEGRAPH:
		var s_prog: float = clampf(1.0 - _state_time / maxf(slam_telegraph_time, 0.001), 0.0, 1.0)
		telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.64))
		telegraph_zone.draw_circle(Vector2.ZERO, SLAM_RADIUS * s_prog, Color(1.0, 0.18, 0.22, 0.24))
		telegraph_zone.draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 36, Color(1.0, 0.28, 0.30, 0.80), 2.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.GROUND_SLAM:
		var ring_prog: float = clampf(1.0 - _state_time / maxf(slam_duration, 0.001), 0.0, 1.0)
		var ring_c: Color = Color(0.24, 0.62, 1.0, 1.0 - ring_prog * 0.5) if solvent_boss_variant else Color(0.22, 0.91, 1.0, 1.0 - ring_prog * 0.5)
		telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.64))
		telegraph_zone.draw_arc(Vector2.ZERO, SLAM_RADIUS * (0.45 + 0.58 * ring_prog), 0.0, TAU, 36, ring_c, 4.0)
		telegraph_zone.draw_arc(Vector2.ZERO, SLAM_RADIUS * (0.35 + 0.60 * ring_prog), 0.0, TAU, 36, Color(1.0, 0.85, 0.65, 0.95 - ring_prog * 0.6), 2.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.SLAM_RECOVER:
		var r_pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 12.0)
		var rec_c: Color = Color(0.24, 0.62, 1.0, 0.48 + 0.35 * r_pulse) if solvent_boss_variant else Color(0.22, 0.91, 1.0, 0.48 + 0.35 * r_pulse)
		telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.62))
		telegraph_zone.draw_arc(Vector2.ZERO, 54.0 + r_pulse * 5.0, 0.0, TAU, 36, rec_c, 2.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead:
		return
	var hp_before: int = _hp
	var is_lance: bool = damage >= 12
	var was_open: bool = _is_core_open()
	var from_front: bool = (-hit_direction).dot(_facing_dir) > 0.35
	var final_damage: int = damage
	var tag: String = "normal"

	if was_open:
		if is_lance:
			final_damage = roundi(float(damage) * 1.5)
			tag = "core"
	elif from_front:
		if is_dash_attack:
			final_damage = roundi(float(damage) * 0.75)
			_pry_hits += 2 if damage >= 28 else 1
			tag = "pry"
			if _pry_hits >= 2:
				_pry_hits = 0
				_pry_open_timer = 5.0
				_update_shield_visual(true)
				impact_sfx.pitch_scale = 1.24
				impact_sfx.play()
		else:
			final_damage = maxi(roundi(float(damage) * 0.45), 3)
			tag = "armor"
	else:
		_flank_damage += damage
		if _flank_damage >= 36:
			_flank_damage = 0
			_pry_open_timer = 5.0
			_update_shield_visual(true)
			impact_sfx.pitch_scale = 1.22
			impact_sfx.play()

	_hp = maxi(_hp - final_damage, 0)
	if not _armor_permanently_broken and float(_hp) <= float(max_hp) * core_threshold:
		_armor_permanently_broken = true
		_update_shield_visual(true)
	hp_changed.emit(_hp, max_hp)

	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(2.4, 2.5, 2.8, 1.0) if tag == "armor" else Color(3.4, 3.4, 3.4, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.13)

	if _recoil_tween:
		_recoil_tween.kill()
	visual.position.x = roundf(hit_direction.x * (1.0 if tag == "armor" else 2.5))
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(visual, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _state == State.MARCH or _state == State.SLAM_RECOVER:
		_knockback_vel = hit_direction * (8.0 if tag == "armor" else 18.0)

	_spawn_damage_number(final_damage, is_dash_attack, tag)
	hit.emit(hit_direction, final_damage, is_dash_attack or tag == "core")

	if _hp <= 0:
		var is_core_lance_finish: bool = (_is_core_open() or float(hp_before) <= float(max_hp) * core_threshold) and is_lance
		_die(hit_direction, is_core_lance_finish)


func _spawn_damage_number(damage: int, is_dash_attack: bool, tag: String) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var label: Label = Label.new()
	label.z_index = 4
	label.text = str(damage) + "!" if tag == "core" else str(damage)
	label.add_theme_font_size_override("font_size", 10 if tag == "core" else (9 if is_dash_attack else 8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.11, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(36, 14)
	label.pivot_offset = Vector2(18, 7)
	var start_pos: Vector2 = global_position + Vector2(-18.0 + randf_range(-12.0, 12.0), -68.0)
	label.position = start_pos
	if tag == "core":
		label.self_modulate = Color(0.45, 1.0, 1.0)
		label.scale = Vector2(1.45, 1.45)
	elif tag == "armor":
		label.self_modulate = Color(0.72, 0.75, 0.80)
	elif is_dash_attack:
		label.self_modulate = Color(0.35, 1.0, 1.0)
		label.scale = Vector2(1.3, 1.3)
	else:
		label.self_modulate = Color(1.0, 0.88, 0.45)
	host.add_child(label)

	var t: Tween = label.create_tween().set_parallel(true)
	t.tween_property(label, "position:y", start_pos.y - 18.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if tag == "core":
		t.tween_property(label, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(label, "self_modulate", Color(0.95, 1.0, 1.0), 0.24)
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
	charge_shape.set_deferred("disabled", true)
	slam_shape.set_deferred("disabled", true)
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
	burst.position = global_position + Vector2(0.0, -30.0)
	host.add_child(burst)

	var blood: CPUParticles2D = CPUParticles2D.new()
	blood.one_shot = true
	blood.explosiveness = 0.90
	blood.amount = 36 if is_core_lance_finish else 20
	blood.lifetime = 0.68 if is_core_lance_finish else 0.50
	blood.direction = (kill_dir + Vector2(0.0, -0.5)).normalized() if kill_dir.length() > 0.1 else Vector2.UP
	blood.spread = 110.0 if is_core_lance_finish else 80.0
	blood.gravity = Vector2(0.0, 260.0)
	blood.initial_velocity_min = 70.0 if is_core_lance_finish else 45.0
	blood.initial_velocity_max = 195.0 if is_core_lance_finish else 120.0
	blood.scale_amount_min = 2.0
	blood.scale_amount_max = 3.8 if is_core_lance_finish else 2.8
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.24, SOLVENT_CORE_BLUE if solvent_boss_variant else CORE_CYAN)
	grad.add_point(0.65, Color("#1C5CE8") if solvent_boss_variant else Color("#0077FF"))
	grad.set_color(1, Color(0.0, 0.47, 1.0, 0.0))
	blood.color_ramp = grad
	blood.emitting = true
	burst.add_child(blood)

	var ring: Line2D = Line2D.new()
	ring.width = 3.0 if is_core_lance_finish else 2.0
	ring.default_color = CORE_WHITE if is_core_lance_finish else (SOLVENT_CORE_BLUE if solvent_boss_variant else CORE_CYAN)
	ring.closed = true
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for r_i: int in range(18):
		var a: float = (TAU / 18.0) * float(r_i)
		ring_pts.append(Vector2(cos(a) * 18.0, sin(a) * 18.0))
	ring.points = ring_pts
	burst.add_child(ring)

	var bt: Tween = burst.create_tween().set_parallel(true)
	bt.tween_property(ring, "scale", Vector2(3.6 if is_core_lance_finish else 2.4, 3.6 if is_core_lance_finish else 2.4), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring, "modulate:a", 0.0, 0.30)

	for i: int in range(10):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = (SOLVENT_COBALT if solvent_boss_variant else CORE_CYAN) if i % 3 == 0 else ARMOR_COLOR
		shard.polygon = PackedVector2Array([
			Vector2(-7.0, -5.0), Vector2(8.0, -1.0), Vector2(-2.0, 6.0)
		])
		var angle: float = (TAU / 10.0) * float(i) + 0.18
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = 34.0 + float((i * 11) % 28)
		bt.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.42)
		bt.tween_property(shard, "modulate:a", 0.0, 0.42)

	bt.chain().set_parallel(false)
	bt.tween_interval(0.50)
	bt.tween_callback(burst.queue_free)


func _prune_solvent_puddles() -> int:
	var alive: Array[Node2D] = []
	for p: Node2D in _active_puddles:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			alive.append(p)
	_active_puddles = alive
	return _active_puddles.size()


func _spray_slam_solvent_pools() -> void:
	var to_p: Vector2 = _vector_to_player()
	var base_dir: Vector2 = to_p.normalized() if to_p.length() > 1.0 else Vector2.DOWN
	var left_dest: Vector2 = global_position + base_dir.rotated(deg_to_rad(-48.0)) * 92.0
	var right_dest: Vector2 = global_position + base_dir.rotated(deg_to_rad(48.0)) * 92.0
	_lob_solvent_pool(left_dest, 0.26)
	_lob_solvent_pool(right_dest, 0.30)


func _lob_solvent_pool(world_dest: Vector2, flight_time: float = 0.26) -> void:
	if _dead or not solvent_boss_variant:
		return
	if _prune_solvent_puddles() >= MAX_SOLVENT_PUDDLES:
		return
	var host: Node = get_parent()
	if host == null:
		return
	var target_pos: Vector2 = Vector2(
		clampf(world_dest.x, SAFE_BOUNDS.position.x + 24.0, SAFE_BOUNDS.end.x - 24.0),
		clampf(world_dest.y, SAFE_BOUNDS.position.y + 24.0, SAFE_BOUNDS.end.y - 24.0)
	)
	var start_pos: Vector2 = global_position + Vector2(0.0, -38.0)

	var marker: Line2D = Line2D.new()
	marker.add_to_group("acid_puddle")
	marker.z_index = -1
	marker.position = target_pos
	marker.width = 1.5
	marker.default_color = Color(0.30, 0.65, 1.0, 0.72)
	marker.closed = true
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(14):
		var ang: float = (TAU / 14.0) * float(i)
		ring_pts.append(Vector2(cos(ang) * 28.0, sin(ang) * 18.0))
	marker.points = ring_pts
	host.add_child(marker)

	var glob: Polygon2D = Polygon2D.new()
	glob.add_to_group("acid_puddle")
	glob.z_index = 4
	glob.color = SOLVENT_CORE_BLUE
	glob.polygon = PackedVector2Array([
		Vector2(-5.0, -4.0), Vector2(5.0, -4.0), Vector2(6.0, 2.0), Vector2(0.0, 5.0), Vector2(-6.0, 2.0)
	])
	glob.position = start_pos
	host.add_child(glob)

	var lt: Tween = glob.create_tween()
	lt.tween_method(func(progress: float) -> void:
		if not is_instance_valid(glob):
			return
		var arc_y: float = -sin(progress * PI) * 44.0
		glob.position = start_pos.lerp(target_pos, progress) + Vector2(0.0, arc_y)
	, 0.0, 1.0, flight_time)
	lt.tween_callback(func() -> void:
		if is_instance_valid(marker):
			marker.queue_free()
		if is_instance_valid(glob):
			glob.queue_free()
		if is_instance_valid(host):
			var puddle: Node2D = PUDDLE_SCRIPT.new() as Node2D
			puddle.position = target_pos
			puddle.set("solvent_blue_variant", true)
			puddle.set("current_attack_damage", 6)
			puddle.set("puddle_radius", 33.0)
			puddle.set("duration", 4.4)
			host.add_child(puddle)
			_active_puddles.append(puddle)
	)
