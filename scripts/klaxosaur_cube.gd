extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal rumble_requested(strength: float)
signal core_shattered(world_pos: Vector2)
signal phase_two_started()
signal add_spawned(enemy: CharacterBody2D)

enum State {
	P1_HOVER,
	P1_RAM_TELEGRAPH,
	P1_RAM,
	P1_DEPLOY_TELEGRAPH,
	P1_DEPLOY,
	PHASE_UNFOLD,
	P2_STRIDE,
	P2_SLAM_TELEGRAPH,
	P2_SLAM_IMPACT,
	P2_CORE_RECOVERY,
	P2_RAM_TELEGRAPH,
	P2_RAM,
	CLIMAX_SCRIPTED,
}

const CORE_CYAN: Color = Color("#38E8FF")
const CORE_WHITE: Color = Color("#EAFFFF")
const CORE_CRIMSON: Color = Color("#FF3347")
const CORE_GOLD: Color = Color("#FFB82E")
const CORE_GOLD_BRIGHT: Color = Color("#FFF6CC")
const CIRCUIT_CYAN: Color = Color("#00E5FF")
const BODY_COLOR: Color = Color("#0E131D")
const SAFE_BOUNDS: Rect2 = Rect2(-425.0, -245.0, 850.0, 465.0)
const P1_LANE_LEN: float = 265.0
const P1_LANE_W: float = 64.0
const P2_LANE_LEN: float = 240.0
const P2_LANE_W: float = 74.0
const SLAM_RADIUS: float = 78.0
const MAX_CONRAD_ADDS: int = 2

static var _next_attack_id: int = 9000

@export var max_hp: int = 340
@export var move_speed: float = 54.0
@export var contact_damage: int = 20
@export var core_threshold: float = 0.35
@export var phase2_threshold: float = 0.70
@export var conrad_scene: PackedScene = preload("res://scenes/klaxosaur_hound.tscn")
@export var charge_speed_p1: float = 535.0
@export var charge_speed_p2: float = 500.0

## Read by player.gd's Hook zip and Hurtbox hazard contracts.
var hook_stop_distance: float = 54.0
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 20
var target_player: Node2D = null
var climax_hp_floor: int = 0
var scripted_invulnerable: bool = false

@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var shock_fx: Node2D = $ShockFX
@onready var visual: Node2D = $Visual
@onready var lower_legs: Node2D = $Visual/LowerLegs
@onready var core_halo: Polygon2D = $Visual/TorsoCore/CoreHalo
@onready var core_sphere: Polygon2D = $Visual/TorsoCore/CoreSphere
@onready var shutter_l: Polygon2D = $Visual/TorsoCore/ChestShutterL
@onready var shutter_r: Polygon2D = $Visual/TorsoCore/ChestShutterR
@onready var torso_grid: Line2D = $Visual/TorsoCore/TorsoGridLines
@onready var horn_crest: Node2D = $Visual/HornCrest
@onready var visor_slit: Polygon2D = $Visual/HornCrest/VisorSlit
@onready var horn_circuit_l: Line2D = $Visual/HornCrest/HornCircuitL
@onready var horn_circuit_r: Line2D = $Visual/HornCrest/HornCircuitR
@onready var left_shoulder: Node2D = $Visual/LeftShoulderRig
@onready var left_grid: Line2D = $Visual/LeftShoulderRig/LeftGridLine
@onready var pile_bunker_l: Polygon2D = $Visual/LeftShoulderRig/PileBunkerL
@onready var right_shoulder: Node2D = $Visual/RightShoulderRig
@onready var right_grid: Line2D = $Visual/RightShoulderRig/RightGridLine
@onready var pile_bunker_r: Polygon2D = $Visual/RightShoulderRig/PileBunkerR
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var charge_shape: CollisionShape2D = $AttackHitbox/ChargeShape
@onready var bunker_slam_shape: CollisionShape2D = $AttackHitbox/BunkerSlamShape
@onready var charge_sfx: AudioStreamPlayer = $ChargeSfx
@onready var impact_sfx: AudioStreamPlayer = $ImpactSfx

var _hp: int = 340
var _dead: bool = false
var _phase_two: bool = false
var _permanent_core_open: bool = false
var _state: State = State.P1_HOVER
var _state_time: float = 0.85
var _state_elapsed: float = 0.0
var _hover_t: float = 0.0
var _p1_next_deploy: bool = false
var _p2_next_ram: bool = false
var _charge_dir: Vector2 = Vector2.DOWN
var _slam_offset: Vector2 = Vector2(0.0, 28.0)
var _deploy_pos_l: Vector2 = Vector2.ZERO
var _deploy_pos_r: Vector2 = Vector2.ZERO
var _spawned_adds: Array[Node2D] = []
var _last_shutters_open: bool = false
var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_tween: Tween
var _recoil_tween: Tween
var _shutter_tween: Tween
var _unfold_tween: Tween
var _hammer_tween: Tween
var _golden_core_exposed: bool = false
var _pin_shock_alpha: float = 0.0


func _ready() -> void:
	_hp = max_hp
	current_attack_damage = contact_damage
	if not is_in_group("heavy_enemy"):
		add_to_group("heavy_enemy")
	telegraph_zone.draw.connect(_draw_telegraph)
	shock_fx.draw.connect(_draw_shock_fx)
	_enter_state(State.P1_HOVER)
	_update_core_shutters(false)
	hp_changed.emit(_hp, max_hp)


func spawn_flash() -> void:
	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(2.2, 3.4, 4.0, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.30)


func _is_core_open() -> bool:
	return _permanent_core_open or _state == State.P2_CORE_RECOVERY


func _count_alive_adds() -> int:
	var alive: Array[Node2D] = []
	for add_node: Node2D in _spawned_adds:
		if is_instance_valid(add_node) and not add_node.is_queued_for_deletion():
			alive.append(add_node)
	_spawned_adds = alive
	return _spawned_adds.size()


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_state_time -= delta
	_state_elapsed += delta
	_hover_t += delta
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 240.0 * delta)

	var core_open: bool = _is_core_open()
	if core_open != _last_shutters_open:
		_update_core_shutters(core_open)
	if core_open:
		var pulse_c: float = 0.5 + 0.5 * sin(_hover_t * 13.0)
		core_halo.color = Color(CORE_GOLD.r, CORE_GOLD.g, CORE_GOLD.b, 0.58 + 0.38 * pulse_c)
		core_sphere.color = CORE_GOLD_BRIGHT.lerp(CORE_GOLD, 0.30 * (1.0 - pulse_c))

	if not _phase_two and _state != State.PHASE_UNFOLD:
		visual.position.y = roundf(sin(_hover_t * 2.6) * 3.0) - 4.0

	match _state:
		State.P1_HOVER:
			var to_p: Vector2 = _vector_to_player()
			var dist: float = to_p.length()
			var dir: Vector2 = to_p / dist if dist > 2.0 else Vector2.ZERO
			velocity = dir * move_speed + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0:
				if _p1_next_deploy and _count_alive_adds() < MAX_CONRAD_ADDS:
					_p1_next_deploy = false
					_prepare_deploy_spots()
					_enter_state(State.P1_DEPLOY_TELEGRAPH)
				else:
					_p1_next_deploy = true
					_charge_dir = dir if dir != Vector2.ZERO else Vector2.DOWN
					_enter_state(State.P1_RAM_TELEGRAPH)

		State.P1_RAM_TELEGRAPH:
			velocity = Vector2.ZERO
			_pulse_circuits(CIRCUIT_CYAN, CORE_CRIMSON, 24.0)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P1_RAM)

		State.P1_RAM:
			velocity = _charge_dir * charge_speed_p1
			move_and_slide()
			if _check_charge_stop():
				_enter_state(State.P1_HOVER)

		State.P1_DEPLOY_TELEGRAPH:
			velocity = Vector2.ZERO
			_pulse_circuits(CIRCUIT_CYAN, CORE_WHITE, 20.0)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P1_DEPLOY)

		State.P1_DEPLOY:
			velocity = Vector2.ZERO
			shock_fx.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P1_HOVER)

		State.PHASE_UNFOLD:
			velocity = Vector2.ZERO
			_pulse_circuits(CIRCUIT_CYAN, CORE_WHITE, 30.0)
			shock_fx.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P2_STRIDE)

		State.P2_STRIDE:
			var to_p2: Vector2 = _vector_to_player()
			var dist2: float = to_p2.length()
			var dir2: Vector2 = to_p2 / dist2 if dist2 > 2.0 else Vector2.ZERO
			visual.position.y = -roundf(absf(sin(_hover_t * 6.5)) * 2.5)
			velocity = dir2 * (move_speed * 1.18) + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0:
				if _p2_next_ram or dist2 > 140.0:
					_p2_next_ram = false
					_charge_dir = dir2 if dir2 != Vector2.ZERO else Vector2.DOWN
					_enter_state(State.P2_RAM_TELEGRAPH)
				else:
					_p2_next_ram = true
					_slam_offset = dir2 * 34.0
					_enter_state(State.P2_SLAM_TELEGRAPH)

		State.P2_SLAM_TELEGRAPH:
			velocity = Vector2.ZERO
			var s_prog: float = clampf(1.0 - _state_time / 0.70, 0.0, 1.0)
			var hoist_y: float = -10.0 - roundf(s_prog * 18.0)
			pile_bunker_l.position.y = hoist_y
			pile_bunker_r.position.y = hoist_y
			_pulse_circuits(CIRCUIT_CYAN, CORE_CRIMSON, 26.0)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P2_SLAM_IMPACT)

		State.P2_SLAM_IMPACT:
			velocity = Vector2.ZERO
			pile_bunker_l.position.y = 6.0
			pile_bunker_r.position.y = 6.0
			shock_fx.queue_redraw()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P2_CORE_RECOVERY)

		State.P2_CORE_RECOVERY:
			velocity = _knockback_vel * 0.25
			pile_bunker_l.position.y = move_toward(pile_bunker_l.position.y, 0.0, 26.0 * delta)
			pile_bunker_r.position.y = move_toward(pile_bunker_r.position.y, 0.0, 26.0 * delta)
			move_and_slide()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P2_STRIDE)

		State.P2_RAM_TELEGRAPH:
			velocity = Vector2.ZERO
			_pulse_circuits(CIRCUIT_CYAN, CORE_CRIMSON, 26.0)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.P2_RAM)

		State.P2_RAM:
			velocity = _charge_dir * charge_speed_p2
			move_and_slide()
			if _check_charge_stop():
				_enter_state(State.P2_CORE_RECOVERY)

		State.CLIMAX_SCRIPTED:
			velocity = Vector2.ZERO
			_pulse_circuits(CORE_CRIMSON, CORE_WHITE, 16.0)
			if _pin_shock_alpha > 0.0:
				_pin_shock_alpha = maxf(_pin_shock_alpha - delta * 3.8, 0.0)
				shock_fx.queue_redraw()


func _check_charge_stop() -> bool:
	var hit_wall: bool = get_slide_collision_count() > 0
	var out_x: bool = (_charge_dir.x < 0.0 and global_position.x <= SAFE_BOUNDS.position.x) or (_charge_dir.x > 0.0 and global_position.x >= SAFE_BOUNDS.end.x)
	var out_y: bool = (_charge_dir.y < 0.0 and global_position.y <= SAFE_BOUNDS.position.y) or (_charge_dir.y > 0.0 and global_position.y >= SAFE_BOUNDS.end.y)
	if hit_wall or out_x or out_y or _state_time <= 0.0:
		velocity = Vector2.ZERO
		global_position = Vector2(
			clampf(global_position.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
			clampf(global_position.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
		)
		impact_sfx.pitch_scale = 0.52
		impact_sfx.play()
		rumble_requested.emit(4.8)
		return true
	return false


func _prepare_deploy_spots() -> void:
	_deploy_pos_l = Vector2(
		clampf(global_position.x - 74.0, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(global_position.y + 12.0, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)
	_deploy_pos_r = Vector2(
		clampf(global_position.x + 74.0, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(global_position.y + 12.0, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)


func _spawn_conrad_adds() -> void:
	if conrad_scene == null:
		return
	var host: Node = get_parent()
	if host == null:
		return
	var room_left: int = MAX_CONRAD_ADDS - _count_alive_adds()
	if room_left <= 0:
		return
	var spots: Array[Vector2] = [_deploy_pos_l, _deploy_pos_r]
	var to_spawn: int = mini(room_left, spots.size())
	for i: int in range(to_spawn):
		var hound: CharacterBody2D = conrad_scene.instantiate() as CharacterBody2D
		hound.position = spots[i]
		hound.set("target_player", target_player)
		hound.set("acid_variant", false)
		host.add_child(hound)
		_spawned_adds.append(hound)
		if hound.has_method("spawn_flash"):
			hound.call("spawn_flash")
		add_spawned.emit(hound)


func _start_phase_two_unfold() -> void:
	_phase_two = true
	phase_two_started.emit()
	_enter_state(State.PHASE_UNFOLD)
	rumble_requested.emit(6.0)
	impact_sfx.pitch_scale = 0.48
	impact_sfx.play()
	_spawn_unfold_steam()
	if _unfold_tween:
		_unfold_tween.kill()
	_unfold_tween = create_tween().set_parallel(true)
	_unfold_tween.tween_property(visual, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(left_shoulder, "position", Vector2(-34.0, -6.0), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(right_shoulder, "position", Vector2(34.0, -6.0), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(lower_legs, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(horn_crest, "position:y", -8.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(pile_bunker_l, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_unfold_tween.tween_property(pile_bunker_r, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_unfold_tween.chain().set_parallel(false)


func _spawn_unfold_steam() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var fx: CPUParticles2D = CPUParticles2D.new()
	fx.z_index = 3
	fx.position = global_position + Vector2(0.0, -28.0)
	fx.one_shot = true
	fx.explosiveness = 0.85
	fx.amount = 28
	fx.lifetime = 0.55
	fx.spread = 180.0
	fx.gravity = Vector2(0.0, 40.0)
	fx.initial_velocity_min = 60.0
	fx.initial_velocity_max = 175.0
	fx.scale_amount_min = 2.0
	fx.scale_amount_max = 4.0
	var grad: Gradient = Gradient.new()
	grad.set_color(0, CORE_WHITE)
	grad.add_point(0.35, CORE_CYAN)
	grad.set_color(1, Color(0.0, 0.65, 1.0, 0.0))
	fx.color_ramp = grad
	fx.emitting = true
	host.add_child(fx)
	var ft: Tween = fx.create_tween()
	ft.tween_interval(0.75)
	ft.tween_callback(fx.queue_free)


func _enter_state(new_state: State) -> void:
	_state = new_state
	_state_elapsed = 0.0
	charge_shape.disabled = true
	bunker_slam_shape.disabled = true
	bunker_slam_shape.position = Vector2.ZERO
	_set_circuits_color(CIRCUIT_CYAN)

	match new_state:
		State.P1_HOVER:
			_state_time = 0.85
			slam_active = false
		State.P1_RAM_TELEGRAPH:
			_state_time = 0.65
			slam_active = false
		State.P1_RAM:
			_state_time = 0.42
			current_attack_damage = contact_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			charge_shape.disabled = false
			charge_sfx.pitch_scale = 0.60
			charge_sfx.play()
			rumble_requested.emit(2.8)
		State.P1_DEPLOY_TELEGRAPH:
			_state_time = 0.62
			slam_active = false
		State.P1_DEPLOY:
			_state_time = 0.32
			slam_active = false
			_spawn_conrad_adds()
			charge_sfx.pitch_scale = 1.25
			charge_sfx.play()
			rumble_requested.emit(2.4)
		State.PHASE_UNFOLD:
			_state_time = 0.85
			slam_active = false
		State.P2_STRIDE:
			_state_time = 0.72
			slam_active = false
		State.P2_SLAM_TELEGRAPH:
			_state_time = 0.70
			slam_active = false
		State.P2_SLAM_IMPACT:
			_state_time = 0.24
			current_attack_damage = contact_damage + 5
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			bunker_slam_shape.position = _slam_offset
			bunker_slam_shape.disabled = false
			impact_sfx.pitch_scale = 0.50
			impact_sfx.play()
			rumble_requested.emit(5.8)
		State.P2_CORE_RECOVERY:
			_state_time = 1.60
			slam_active = false
		State.P2_RAM_TELEGRAPH:
			_state_time = 0.62
			slam_active = false
		State.P2_RAM:
			_state_time = 0.38
			current_attack_damage = contact_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			charge_shape.disabled = false
			charge_sfx.pitch_scale = 0.56
			charge_sfx.play()
			rumble_requested.emit(3.2)
		State.CLIMAX_SCRIPTED:
			_state_time = 99.0
			slam_active = false

	telegraph_zone.queue_redraw()
	shock_fx.queue_redraw()


func _pulse_circuits(base_c: Color, flash_c: Color, speed: float) -> void:
	var p: float = 0.5 + 0.5 * sin(_state_elapsed * speed)
	_set_circuits_color(base_c.lerp(flash_c, 0.28 + 0.72 * p))


func _set_circuits_color(col: Color) -> void:
	torso_grid.default_color = col
	left_grid.default_color = col
	right_grid.default_color = col
	horn_circuit_l.default_color = col
	horn_circuit_r.default_color = col
	visor_slit.color = col


func _update_core_shutters(open: bool) -> void:
	_last_shutters_open = open
	if _shutter_tween:
		_shutter_tween.kill()
	_shutter_tween = create_tween().set_parallel(true)
	var offset_x: float = 13.0 if open else 0.0
	_shutter_tween.tween_property(shutter_l, "position:x", -offset_x, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.tween_property(shutter_r, "position:x", offset_x, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shutter_tween.chain().set_parallel(false)
	if not open:
		core_halo.color = Color(0.22, 0.91, 1.0, 0.42)
		core_sphere.color = CORE_WHITE


func _vector_to_player() -> Vector2:
	if target_player == null or not is_instance_valid(target_player):
		return Vector2.ZERO
	return target_player.global_position - global_position


func _draw_telegraph() -> void:
	if _dead:
		return
	match _state:
		State.P1_RAM_TELEGRAPH, State.P2_RAM_TELEGRAPH:
			var lane_len: float = P2_LANE_LEN if _state == State.P2_RAM_TELEGRAPH else P1_LANE_LEN
			var lane_w: float = P2_LANE_W if _state == State.P2_RAM_TELEGRAPH else P1_LANE_W
			var dur: float = 0.62 if _state == State.P2_RAM_TELEGRAPH else 0.65
			var prog: float = clampf(1.0 - _state_time / dur, 0.0, 1.0)
			var half_w: float = lane_w / 2.0
			telegraph_zone.draw_set_transform(Vector2(0.0, -6.0), _charge_dir.angle(), Vector2.ONE)
			telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_len, lane_w), Color(0.14, 0.03, 0.05, 0.25))
			telegraph_zone.draw_rect(Rect2(0.0, -half_w + 2.0, lane_len * prog, lane_w - 4.0), Color(1.0, 0.16, 0.22, 0.30))
			var border_c: Color = Color(1.0, 0.22, 0.28, 0.80 + 0.18 * prog)
			telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_len, 2.0), border_c)
			telegraph_zone.draw_rect(Rect2(0.0, half_w - 2.0, lane_len, 2.0), border_c)
			telegraph_zone.draw_rect(Rect2(lane_len - 2.0, -half_w, 2.0, lane_w), border_c)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.P1_DEPLOY_TELEGRAPH:
			var d_prog: float = clampf(1.0 - _state_time / 0.62, 0.0, 1.0)
			var spots: Array[Vector2] = [_deploy_pos_l, _deploy_pos_r]
			for s_world: Vector2 in spots:
				var loc: Vector2 = s_world - global_position
				telegraph_zone.draw_arc(loc, 10.0 + d_prog * 14.0, 0.0, TAU, 20, Color(0.22, 0.91, 1.0, 0.85), 1.5)
				telegraph_zone.draw_circle(loc, 10.0 * d_prog, Color(0.22, 0.91, 1.0, 0.28))

		State.P2_SLAM_TELEGRAPH:
			var s_prog: float = clampf(1.0 - _state_time / 0.70, 0.0, 1.0)
			telegraph_zone.draw_set_transform(_slam_offset, 0.0, Vector2(1.0, 0.66))
			telegraph_zone.draw_circle(Vector2.ZERO, SLAM_RADIUS * s_prog, Color(1.0, 0.18, 0.22, 0.26))
			telegraph_zone.draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 36, Color(1.0, 0.26, 0.30, 0.85), 2.5)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.P2_CORE_RECOVERY:
			var r_pulse: float = 0.5 + 0.5 * sin(_hover_t * 13.0)
			var ring_col: Color = Color(1.0, 0.82, 0.24, 0.62 + 0.34 * r_pulse) if _golden_core_exposed else Color(0.22, 0.91, 1.0, 0.58 + 0.34 * r_pulse)
			telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.62))
			telegraph_zone.draw_arc(Vector2.ZERO, 52.0 + r_pulse * 6.0, 0.0, TAU, 36, ring_col, 2.0)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_shock_fx() -> void:
	if _dead:
		return
	if _state == State.P2_SLAM_IMPACT:
		var prog: float = clampf(1.0 - _state_time / 0.24, 0.0, 1.0)
		shock_fx.draw_set_transform(_slam_offset, 0.0, Vector2(1.0, 0.66))
		shock_fx.draw_arc(Vector2.ZERO, SLAM_RADIUS * (0.35 + 0.68 * prog), 0.0, TAU, 36, Color(0.22, 0.91, 1.0, 1.0 - prog * 0.55), 5.0)
		shock_fx.draw_arc(Vector2.ZERO, SLAM_RADIUS * (0.25 + 0.64 * prog), 0.0, TAU, 36, Color(1.0, 0.95, 0.82, 0.95 - prog * 0.70), 2.5)
		shock_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.PHASE_UNFOLD:
		var u_prog: float = clampf(1.0 - _state_time / 0.85, 0.0, 1.0)
		shock_fx.draw_arc(Vector2(0.0, -26.0), 28.0 + u_prog * 78.0, 0.0, TAU, 40, Color(0.22, 0.91, 1.0, 0.92 * (1.0 - u_prog)), 3.0)
	elif _state == State.CLIMAX_SCRIPTED and _pin_shock_alpha > 0.01:
		var p_rad: float = 20.0 + (1.0 - _pin_shock_alpha) * 58.0
		shock_fx.draw_set_transform(Vector2(0.0, -48.0), 0.0, Vector2(1.0, 0.58))
		shock_fx.draw_arc(Vector2.ZERO, p_rad, 0.0, TAU, 32, Color(1.0, 0.28, 0.22, _pin_shock_alpha), 5.0)
		shock_fx.draw_arc(Vector2.ZERO, p_rad * 0.76, 0.0, TAU, 28, Color(1.0, 0.90, 0.55, _pin_shock_alpha * 0.9), 2.5)
		shock_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead or scripted_invulnerable:
		return
	var hp_before: int = _hp
	var is_lance: bool = damage >= 12
	var is_core_crit: bool = _is_core_open() and is_lance
	var final_damage: int = roundi(float(damage) * 1.5) if is_core_crit else damage
	_hp = maxi(_hp - final_damage, maxi(climax_hp_floor, 0))
	if not _permanent_core_open and float(_hp) <= float(max_hp) * core_threshold:
		_permanent_core_open = true
		_update_core_shutters(true)
	if not _phase_two and float(_hp) < float(max_hp) * phase2_threshold:
		_start_phase_two_unfold()
	hp_changed.emit(_hp, max_hp)

	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(3.4, 3.4, 3.4, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.13)

	if _recoil_tween:
		_recoil_tween.kill()
	visual.position.x = roundf(hit_direction.x * 2.0)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(visual, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _state == State.P1_HOVER or _state == State.P2_CORE_RECOVERY:
		_knockback_vel = hit_direction * 14.0

	if is_core_crit:
		impact_sfx.pitch_scale = 1.18
		impact_sfx.play()

	_spawn_damage_number(final_damage, is_dash_attack, is_core_crit)
	hit.emit(hit_direction, final_damage, is_dash_attack or is_core_crit)

	if _hp <= 0:
		var is_core_lance_finish: bool = (_is_core_open() or float(hp_before) <= float(max_hp) * core_threshold) and is_lance
		_die(hit_direction, is_core_lance_finish)
		return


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
	label.custom_minimum_size = Vector2(36, 14)
	label.pivot_offset = Vector2(18, 7)
	var start_pos: Vector2 = global_position + Vector2(-18.0 + randf_range(-14.0, 14.0), -76.0)
	label.position = start_pos
	if is_core_crit:
		label.self_modulate = Color(1.0, 0.90, 0.35) if _golden_core_exposed else Color(0.45, 1.0, 1.0)
		label.scale = Vector2(1.45, 1.45)
	elif is_dash_attack:
		label.self_modulate = Color(0.35, 1.0, 1.0)
		label.scale = Vector2(1.3, 1.3)
	else:
		label.self_modulate = Color(1.0, 0.88, 0.45)
	host.add_child(label)

	var t: Tween = label.create_tween().set_parallel(true)
	t.tween_property(label, "position:y", start_pos.y - 18.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_core_crit:
		t.tween_property(label, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(label, "self_modulate", Color(1.0, 0.92, 0.42), 0.26)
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
	bunker_slam_shape.set_deferred("disabled", true)
	telegraph_zone.queue_redraw()
	shock_fx.queue_redraw()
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
	burst.position = global_position + Vector2(0.0, -24.0)
	host.add_child(burst)

	var blood: CPUParticles2D = CPUParticles2D.new()
	blood.one_shot = true
	blood.explosiveness = 0.92
	blood.amount = 42 if is_core_lance_finish else 24
	blood.lifetime = 0.78 if is_core_lance_finish else 0.56
	blood.direction = (kill_dir + Vector2(0.0, -0.5)).normalized() if kill_dir.length() > 0.1 else Vector2.UP
	blood.spread = 120.0 if is_core_lance_finish else 90.0
	blood.gravity = Vector2(0.0, 260.0)
	blood.initial_velocity_min = 80.0 if is_core_lance_finish else 55.0
	blood.initial_velocity_max = 220.0 if is_core_lance_finish else 145.0
	blood.scale_amount_min = 2.2
	blood.scale_amount_max = 4.2 if is_core_lance_finish else 3.2
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.22, CORE_CYAN)
	grad.add_point(0.60, Color("#0077FF"))
	grad.set_color(1, Color(0.0, 0.47, 1.0, 0.0))
	blood.color_ramp = grad
	blood.emitting = true
	burst.add_child(blood)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = CORE_CYAN
	flash.polygon = PackedVector2Array([
		Vector2(-26.0, -26.0), Vector2(26.0, -26.0), Vector2(26.0, 26.0), Vector2(-26.0, 26.0)
	])
	burst.add_child(flash)

	var bt: Tween = burst.create_tween().set_parallel(true)
	bt.tween_property(flash, "scale", Vector2(2.6 if is_core_lance_finish else 2.0, 2.6 if is_core_lance_finish else 2.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.32)

	for i: int in range(14):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = CORE_CYAN if i % 3 == 0 else BODY_COLOR
		shard.polygon = PackedVector2Array([
			Vector2(-7.0, -6.0), Vector2(7.0, -6.0), Vector2(7.0, 6.0), Vector2(-7.0, 6.0)
		])
		var angle: float = (TAU / 14.0) * float(i) + 0.15
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = 42.0 + float((i * 13) % 32)
		bt.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.48)
		bt.tween_property(shard, "modulate:a", 0.0, 0.48)

	bt.chain().set_parallel(false)
	bt.tween_interval(0.55)
	bt.tween_callback(burst.queue_free)


func is_phase_two() -> bool:
	return _phase_two


func enter_climax_hold() -> void:
	_phase_two = true
	if _unfold_tween != null and _unfold_tween.is_valid():
		_unfold_tween.kill()
	lower_legs.position.y = 0.0
	horn_crest.position.y = -8.0
	visual.position.y = 0.0
	scripted_invulnerable = true
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	_enter_state(State.CLIMAX_SCRIPTED)


func morph_arms_to_siege_hammer() -> void:
	enter_climax_hold()
	charge_sfx.pitch_scale = 0.48
	charge_sfx.play()
	rumble_requested.emit(4.2)
	if _hammer_tween != null and _hammer_tween.is_valid():
		_hammer_tween.kill()
	_hammer_tween = create_tween().set_parallel(true)
	_hammer_tween.tween_property(left_shoulder, "position", Vector2(-11.0, -14.0), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(right_shoulder, "position", Vector2(11.0, -14.0), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_l, "scale", Vector2(1.36, 1.48), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_r, "scale", Vector2(1.36, 1.48), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_l, "position:y", -6.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_r, "position:y", -6.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.chain().set_parallel(false)


func execute_pin_hammer_slam() -> void:
	if _hammer_tween != null and _hammer_tween.is_valid():
		_hammer_tween.kill()
	_hammer_tween = create_tween()
	_hammer_tween.set_parallel(true)
	_hammer_tween.tween_property(pile_bunker_l, "position:y", -32.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_r, "position:y", -32.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(visual, "position:y", -5.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.chain().set_parallel(false)
	_hammer_tween.set_parallel(true)
	_hammer_tween.tween_property(pile_bunker_l, "position:y", -18.0, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_hammer_tween.tween_property(pile_bunker_r, "position:y", -18.0, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_hammer_tween.tween_property(visual, "position:y", -14.0, 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_hammer_tween.chain().set_parallel(false)
	_hammer_tween.tween_callback(func() -> void:
		impact_sfx.pitch_scale = 0.42
		impact_sfx.play()
		_pin_shock_alpha = 1.0
		shock_fx.queue_redraw()
		rumble_requested.emit(7.8)
	)
	_hammer_tween.set_parallel(true)
	_hammer_tween.tween_property(visual, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_l, "position:y", -6.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_r, "position:y", -6.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.chain().set_parallel(false)


func shove_back_and_expose_golden_core(dest_pos: Vector2) -> void:
	if _hammer_tween != null and _hammer_tween.is_valid():
		_hammer_tween.kill()
	climax_hp_floor = 0
	scripted_invulnerable = false
	_permanent_core_open = true
	_golden_core_exposed = true
	_pin_shock_alpha = 0.0
	_update_core_shutters(true)
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	_enter_state(State.P2_CORE_RECOVERY)
	_state_time = 4.0
	_set_circuits_color(CORE_GOLD)
	_hammer_tween = create_tween().set_parallel(true)
	_hammer_tween.tween_property(self, "global_position", dest_pos, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(visual, "position", Vector2.ZERO, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(left_shoulder, "position", Vector2(-34.0, -6.0), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(right_shoulder, "position", Vector2(34.0, -6.0), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hammer_tween.tween_property(pile_bunker_l, "scale", Vector2.ONE, 0.30)
	_hammer_tween.tween_property(pile_bunker_r, "scale", Vector2.ONE, 0.30)
	_hammer_tween.tween_property(pile_bunker_l, "position", Vector2.ZERO, 0.30)
	_hammer_tween.tween_property(pile_bunker_r, "position", Vector2.ZERO, 0.30)
	_hammer_tween.chain().set_parallel(false)
