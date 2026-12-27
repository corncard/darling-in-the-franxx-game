extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal rumble_requested(strength: float)

enum State {
	STALK,
	HAND_TELEGRAPH,
	HAND_SLAM,
	HAND_LINGER,
	LUNGE_TELEGRAPH,
	LUNGE_ACTIVE,
	RIFT_FLASH,
	RIFT_1_WARN,
	RIFT_1_ACTIVE,
	RIFT_2_WARN,
	RIFT_2_ACTIVE,
	RIFT_RECOVER,
}

const SKIN_CYAN: Color = Color("#B8F2FF")
const SKIN_SHADE: Color = Color("#8BD4EC")
const ROBE_DARK: Color = Color("#121826")
const ROBE_TRIM: Color = Color("#202C44")
const OUTLINE_DARK: Color = Color("#090D16")
const CORE_CYAN: Color = Color("#00E5FF")
const CORE_BLUE: Color = Color("#38B6FF")
const SERPENT_DARK: Color = Color("#0B111E")
const SERPENT_MID: Color = Color("#162338")
const SAFE_BOUNDS: Rect2 = Rect2(-456.0, -276.0, 912.0, 552.0)

const HAND_RADIUS: float = 48.0
const LUNGE_LANE_LEN: float = 230.0
const LUNGE_LANE_W: float = 22.0
const RIFT_LEN: float = 960.0
const RIFT_W: float = 26.0

static var _next_attack_id: int = 16000

@export var max_hp: int = 280
@export var stalk_speed: float = 96.0
@export var hand_telegraph_time: float = 0.65
@export var hand_slam_time: float = 0.14
@export var hand_linger_time: float = 0.45
@export var hand_damage: int = 20
@export var lunge_telegraph_time: float = 0.45
@export var lunge_duration: float = 0.26
@export var lunge_speed: float = 560.0
@export var lunge_damage: int = 16
@export var rift_flash_time: float = 0.45
@export var rift_warn_time: float = 0.60
@export var rift_active_time: float = 0.22
@export var rift_damage: int = 18
@export var rift_recover_time: float = 1.30

## Read by player.gd's Hook zip and Hurtbox hazard contracts.
var hook_stop_distance: float = 36.0
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 16
var target_player: Node2D = null

@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var visual: Node2D = $Visual
@onready var serpent_left: Node2D = $Visual/SerpentLeft
@onready var serpent_right: Node2D = $Visual/SerpentRight
@onready var body_canvas: Node2D = $Visual/BodyCanvas
@onready var slash_fx: Node2D = $SlashFX
@onready var hurtbox: Area2D = $Hurtbox
@onready var hand_hurt_shape: CollisionShape2D = $Hurtbox/HandHurtShape
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var hand_shape: CollisionShape2D = $AttackHitbox/HandShape
@onready var lunge_shape: CollisionShape2D = $AttackHitbox/LungeShape
@onready var rift_shape: CollisionShape2D = $AttackHitbox/RiftShape
@onready var dash_sfx: AudioStreamPlayer = $DashSfx
@onready var impact_sfx: AudioStreamPlayer = $ImpactSfx

var _hp: int = 280
var _dead: bool = false
var _state: State = State.STALK
var _state_time: float = 0.85
var _state_elapsed: float = 0.0
var _first_stalk: bool = true
var _next_is_hand: bool = true
var _rift_cd: int = 0
var _attack_dir: Vector2 = Vector2.DOWN
var _hand_target_world: Vector2 = Vector2.ZERO
var _rift_center_world: Vector2 = Vector2.ZERO
var _rift_angle: float = 0.0
var _face_sign: float = 1.0
var _float_time: float = 0.0
var _ghost_accum: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_tween: Tween
var _recoil_tween: Tween


func _ready() -> void:
	_hp = max_hp
	if not is_in_group("heavy_enemy"):
		add_to_group("heavy_enemy")
	telegraph_zone.draw.connect(_draw_telegraph)
	serpent_left.draw.connect(_draw_serpent_left)
	serpent_right.draw.connect(_draw_serpent_right)
	body_canvas.draw.connect(_draw_body)
	slash_fx.draw.connect(_draw_slash_fx)
	_enter_state(State.STALK)
	body_canvas.queue_redraw()
	serpent_left.queue_redraw()
	serpent_right.queue_redraw()
	hp_changed.emit(_hp, max_hp)


func spawn_flash() -> void:
	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(1.2, 2.4, 2.8, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.34)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_float_time += delta
	_state_time -= delta
	_state_elapsed += delta
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 340.0 * delta)

	# Gentle spectral sway on the flanking serpent tails.
	serpent_left.position = Vector2(-22.0, -16.0 + roundf(sin(_float_time * 3.1) * 3.0))
	serpent_right.position = Vector2(22.0, -16.0 + roundf(sin(_float_time * 3.1 + 1.8) * 3.0))
	serpent_left.rotation = sin(_float_time * 2.2) * 0.14
	serpent_right.rotation = -sin(_float_time * 2.2 + 0.6) * 0.14

	match _state:
		State.STALK:
			var to_player: Vector2 = _vector_to_player()
			var dist: float = to_player.length()
			var move_dir: Vector2 = to_player / dist if dist > 2.0 else Vector2.ZERO
			if absf(move_dir.x) > 0.12:
				_face_sign = -1.0 if move_dir.x < 0.0 else 1.0
			visual.scale = Vector2(_face_sign, 1.0)
			visual.position.y = -3.0 - roundf(sin(_float_time * 3.8) * 2.0)
			velocity = move_dir * stalk_speed + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0:
				_choose_next_attack()

		State.HAND_TELEGRAPH:
			velocity = Vector2.ZERO
			visual.position.y = -5.0 - roundf(sin(_float_time * 8.0) * 1.5)
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.HAND_SLAM)

		State.HAND_SLAM:
			velocity = Vector2.ZERO
			hand_shape.position = _hand_target_world - global_position
			slash_fx.queue_redraw()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.HAND_LINGER)

		State.HAND_LINGER:
			velocity = _knockback_vel * 0.45
			move_and_slide()
			hand_hurt_shape.position = _hand_target_world - global_position
			slash_fx.queue_redraw()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.STALK)

		State.LUNGE_TELEGRAPH:
			velocity = Vector2.ZERO
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.LUNGE_ACTIVE)

		State.LUNGE_ACTIVE:
			_tick_lunge_trail(delta)
			velocity = _attack_dir * lunge_speed
			move_and_slide()
			slash_fx.queue_redraw()
			var hit_wall: bool = get_slide_collision_count() > 0
			if hit_wall or _state_time <= 0.0:
				velocity = Vector2.ZERO
				if hit_wall:
					impact_sfx.pitch_scale = 0.76
					impact_sfx.play()
					rumble_requested.emit(3.2)
				_enter_state(State.STALK)

		State.RIFT_FLASH:
			velocity = Vector2.ZERO
			visual.position.y = -6.0 - roundf(sin(_float_time * 12.0) * 2.0)
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.RIFT_1_WARN)

		State.RIFT_1_WARN:
			velocity = Vector2.ZERO
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.RIFT_1_ACTIVE)

		State.RIFT_1_ACTIVE:
			velocity = Vector2.ZERO
			rift_shape.position = _rift_center_world - global_position
			rift_shape.rotation = _rift_angle
			slash_fx.queue_redraw()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.RIFT_2_WARN)

		State.RIFT_2_WARN:
			velocity = Vector2.ZERO
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.RIFT_2_ACTIVE)

		State.RIFT_2_ACTIVE:
			velocity = Vector2.ZERO
			rift_shape.position = _rift_center_world - global_position
			rift_shape.rotation = _rift_angle
			slash_fx.queue_redraw()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.RIFT_RECOVER)

		State.RIFT_RECOVER:
			velocity = _knockback_vel * 0.55
			move_and_slide()
			visual.position.y = 2.0
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.STALK)

	global_position = Vector2(
		clampf(global_position.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(global_position.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)


func _choose_next_attack() -> void:
	var below_half: bool = _hp * 2 <= max_hp
	if below_half and _rift_cd <= 0:
		_rift_cd = 2
		_enter_state(State.RIFT_FLASH)
		return
	if _rift_cd > 0:
		_rift_cd -= 1

	if _next_is_hand:
		_next_is_hand = false
		_enter_state(State.HAND_TELEGRAPH)
	else:
		_next_is_hand = true
		_enter_state(State.LUNGE_TELEGRAPH)


func _enter_state(new_state: State) -> void:
	_state = new_state
	_state_elapsed = 0.0
	slam_active = false
	hand_shape.disabled = true
	lunge_shape.disabled = true
	rift_shape.disabled = true
	hand_hurt_shape.disabled = true
	attack_hitbox.position = Vector2.ZERO
	attack_hitbox.rotation = 0.0
	visual.rotation = 0.0
	_ghost_accum = 0.0

	match new_state:
		State.STALK:
			_state_time = 0.90 if _first_stalk else 0.78
			_first_stalk = false

		State.HAND_TELEGRAPH:
			_state_time = hand_telegraph_time
			_hand_target_world = _clamped_player_pos()
			_lock_facing_to_point(_hand_target_world)

		State.HAND_SLAM:
			_state_time = hand_slam_time
			current_attack_damage = hand_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			hand_shape.position = _hand_target_world - global_position
			hand_shape.disabled = false
			impact_sfx.pitch_scale = 0.62
			impact_sfx.play()
			rumble_requested.emit(4.6)

		State.HAND_LINGER:
			_state_time = hand_linger_time
			hand_hurt_shape.position = _hand_target_world - global_position
			hand_hurt_shape.disabled = false

		State.LUNGE_TELEGRAPH:
			_state_time = lunge_telegraph_time
			_lock_direction_to_player()

		State.LUNGE_ACTIVE:
			_state_time = lunge_duration
			current_attack_damage = lunge_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.position = Vector2(0.0, -12.0)
			attack_hitbox.rotation = _attack_dir.angle()
			lunge_shape.disabled = false
			dash_sfx.pitch_scale = 0.88
			dash_sfx.play()
			rumble_requested.emit(2.6)

		State.RIFT_FLASH:
			_state_time = rift_flash_time
			_lock_direction_to_player()
			impact_sfx.pitch_scale = 0.72
			impact_sfx.play()
			rumble_requested.emit(3.6)

		State.RIFT_1_WARN:
			_state_time = rift_warn_time
			_rift_center_world = _clamped_player_pos()
			var tilt: float = 0.24 if int(roundf(_float_time * 10.0)) % 2 == 0 else -0.24
			_rift_angle = tilt if absf(_rift_center_world.x) > 90.0 else 0.0

		State.RIFT_1_ACTIVE:
			_state_time = rift_active_time
			current_attack_damage = rift_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			rift_shape.position = _rift_center_world - global_position
			rift_shape.rotation = _rift_angle
			rift_shape.disabled = false
			impact_sfx.pitch_scale = 0.58
			impact_sfx.play()
			rumble_requested.emit(4.2)

		State.RIFT_2_WARN:
			_state_time = rift_warn_time
			_rift_center_world = _clamped_player_pos()
			_rift_angle = _rift_angle + PI * 0.5

		State.RIFT_2_ACTIVE:
			_state_time = rift_active_time
			current_attack_damage = rift_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			rift_shape.position = _rift_center_world - global_position
			rift_shape.rotation = _rift_angle
			rift_shape.disabled = false
			impact_sfx.pitch_scale = 0.64
			impact_sfx.play()
			rumble_requested.emit(4.4)

		State.RIFT_RECOVER:
			_state_time = rift_recover_time
			visual.position.y = 2.0
			visual.rotation = _face_sign * deg_to_rad(7.0)

	telegraph_zone.queue_redraw()
	slash_fx.queue_redraw()
	body_canvas.queue_redraw()


func _clamped_player_pos() -> Vector2:
	var raw: Vector2 = target_player.global_position if (target_player != null and is_instance_valid(target_player)) else global_position + Vector2(0.0, 96.0)
	var inner: Rect2 = SAFE_BOUNDS.grow(-24.0)
	return Vector2(
		clampf(raw.x, inner.position.x, inner.end.x),
		clampf(raw.y, inner.position.y, inner.end.y)
	)


func _lock_facing_to_point(world_point: Vector2) -> void:
	var dx: float = world_point.x - global_position.x
	if absf(dx) > 4.0:
		_face_sign = -1.0 if dx < 0.0 else 1.0
	visual.scale = Vector2(_face_sign, 1.0)


func _lock_direction_to_player() -> void:
	var to_player: Vector2 = _vector_to_player()
	_attack_dir = to_player.normalized() if to_player.length() > 1.0 else Vector2.DOWN
	if absf(_attack_dir.x) > 0.08:
		_face_sign = -1.0 if _attack_dir.x < 0.0 else 1.0
	visual.scale = Vector2(_face_sign, 1.0)


func _vector_to_player() -> Vector2:
	if target_player == null or not is_instance_valid(target_player):
		return Vector2.ZERO
	return target_player.global_position - global_position


func _tick_lunge_trail(delta: float) -> void:
	_ghost_accum -= delta
	if _ghost_accum > 0.0:
		return
	_ghost_accum = 0.032
	var host: Node = get_parent()
	if host == null:
		return
	var trail: Polygon2D = Polygon2D.new()
	trail.z_index = 0
	trail.position = global_position + Vector2(0.0, -14.0)
	trail.rotation = _attack_dir.angle()
	trail.color = Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.42)
	trail.polygon = PackedVector2Array([
		Vector2(-18.0, -14.0), Vector2(6.0, -4.0), Vector2(-18.0, 0.0),
		Vector2(6.0, 4.0), Vector2(-18.0, 14.0), Vector2(-8.0, 0.0),
	])
	host.add_child(trail)
	var gt: Tween = trail.create_tween()
	gt.tween_property(trail, "modulate:a", 0.0, 0.18)
	gt.tween_callback(trail.queue_free)


func _draw_serpent_left() -> void:
	_draw_serpent_unit(serpent_left, -1.0)


func _draw_serpent_right() -> void:
	_draw_serpent_unit(serpent_right, 1.0)


func _draw_serpent_unit(node: Node2D, side: float) -> void:
	var glow_col: Color = SKIN_CYAN if _state == State.RIFT_FLASH else CORE_CYAN
	var body_poly: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -16.0), Vector2(side * 8.0, -8.0), Vector2(side * 5.0, 4.0),
		Vector2(side * 10.0, 14.0), Vector2(side * 2.0, 18.0), Vector2(-side * 4.0, 8.0),
		Vector2(-side * 3.0, -6.0),
	])
	node.draw_colored_polygon(body_poly, OUTLINE_DARK)
	var inner_poly: PackedVector2Array = PackedVector2Array([
		Vector2(side * 1.0, -13.0), Vector2(side * 6.0, -7.0), Vector2(side * 3.0, 4.0),
		Vector2(side * 7.0, 12.0), Vector2(side * 2.0, 14.0), Vector2(-side * 2.0, 6.0),
	])
	node.draw_colored_polygon(inner_poly, SERPENT_MID)
	# Glowing Klaxosaur dorsal spine & serpent eye.
	node.draw_rect(Rect2(side * 1.0 - 1.0, -12.0, 2.0, 3.0), glow_col)
	node.draw_rect(Rect2(side * 3.0 - 1.0, -4.0, 2.0, 3.0), CORE_BLUE)
	node.draw_rect(Rect2(side * 2.0 - 1.0, 4.0, 2.0, 3.0), glow_col)
	node.draw_rect(Rect2(side * 4.0 - 1.0, 11.0, 2.0, 2.0), SERPENT_DARK)


func _draw_body() -> void:
	# Klaxosaur Princess (001) flat-pixel silhouette (~42px tall, feet pivot at (0, 0)).
	var is_flash: bool = _state == State.RIFT_FLASH or _state == State.LUNGE_TELEGRAPH
	var eye_col: Color = Color.WHITE if is_flash else CORE_CYAN
	var robe_trim: Color = CORE_CYAN if _state == State.RIFT_FLASH else ROBE_TRIM

	# Flowing obsidian-navy robe skirt.
	var robe_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-6.0, -24.0), Vector2(6.0, -24.0),
		Vector2(11.0, -2.0), Vector2(6.0, 0.0), Vector2(0.0, -3.0),
		Vector2(-6.0, 0.0), Vector2(-11.0, -2.0),
	])
	body_canvas.draw_colored_polygon(robe_poly, OUTLINE_DARK)
	var robe_inner: PackedVector2Array = PackedVector2Array([
		Vector2(-5.0, -23.0), Vector2(5.0, -23.0),
		Vector2(9.0, -3.0), Vector2(0.0, -5.0), Vector2(-9.0, -3.0),
	])
	body_canvas.draw_colored_polygon(robe_inner, ROBE_DARK)
	# Cyan hem accents & central Klaxosaur rune.
	body_canvas.draw_rect(Rect2(-8.0, -5.0, 16.0, 1.0), robe_trim)
	body_canvas.draw_rect(Rect2(-1.0, -21.0, 2.0, 11.0), CORE_BLUE)
	body_canvas.draw_rect(Rect2(-2.0, -18.0, 4.0, 3.0), eye_col)

	# Upper torso & pale cyan arms.
	body_canvas.draw_rect(Rect2(-6.0, -30.0, 12.0, 7.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-5.0, -29.0, 10.0, 5.0), ROBE_DARK)
	body_canvas.draw_rect(Rect2(-4.0, -29.0, 8.0, 1.0), robe_trim)
	body_canvas.draw_rect(Rect2(-8.0, -28.0, 3.0, 9.0), SKIN_SHADE)
	body_canvas.draw_rect(Rect2(5.0, -28.0, 3.0, 9.0), SKIN_CYAN)
	body_canvas.draw_rect(Rect2(-8.0, -20.0, 2.0, 2.0), CORE_CYAN)
	body_canvas.draw_rect(Rect2(6.0, -20.0, 2.0, 2.0), CORE_CYAN)

	# Head, pale cyan skin & long dark flowing hair framing face.
	body_canvas.draw_rect(Rect2(-6.0, -39.0, 12.0, 10.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-5.0, -38.0, 10.0, 8.0), ROBE_DARK)
	body_canvas.draw_rect(Rect2(-4.0, -36.0, 8.0, 6.0), SKIN_CYAN)
	body_canvas.draw_rect(Rect2(-4.0, -31.0, 8.0, 1.0), SKIN_SHADE)
	# Vivid glowing Klaxosaur core eyes.
	body_canvas.draw_rect(Rect2(-3.0, -34.0, 2.0, 2.0), eye_col)
	body_canvas.draw_rect(Rect2(1.0, -34.0, 2.0, 2.0), eye_col)
	# Side hair locks.
	body_canvas.draw_rect(Rect2(-6.0, -34.0, 2.0, 12.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(4.0, -34.0, 2.0, 12.0), OUTLINE_DARK)

	# Tall obsidian-navy curved horns with glowing cyan tips.
	body_canvas.draw_rect(Rect2(-7.0, -44.0, 3.0, 6.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(4.0, -44.0, 3.0, 6.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-8.0, -47.0, 2.0, 4.0), ROBE_DARK)
	body_canvas.draw_rect(Rect2(6.0, -47.0, 2.0, 4.0), ROBE_DARK)
	body_canvas.draw_rect(Rect2(-8.0, -48.0, 2.0, 1.0), eye_col)
	body_canvas.draw_rect(Rect2(6.0, -48.0, 2.0, 1.0), eye_col)


func _draw_telegraph() -> void:
	if _dead:
		return
	match _state:
		State.HAND_TELEGRAPH:
			var p: float = clampf(1.0 - _state_time / hand_telegraph_time, 0.0, 1.0)
			var local_pos: Vector2 = _hand_target_world - global_position
			telegraph_zone.draw_circle(local_pos, HAND_RADIUS, Color(0.0, 0.35, 0.55, 0.20))
			telegraph_zone.draw_circle(local_pos, HAND_RADIUS * p, Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.28 + 0.16 * p))
			telegraph_zone.draw_arc(local_pos, HAND_RADIUS, 0.0, TAU, 32, Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.90), 2.0)
			var sq: float = roundf(18.0 + p * 14.0)
			telegraph_zone.draw_rect(Rect2(local_pos.x - sq, local_pos.y - sq, sq * 2.0, sq * 2.0), Color(SKIN_CYAN.r, SKIN_CYAN.g, SKIN_CYAN.b, 0.35), false, 1.5)

		State.HAND_LINGER:
			var local_pos: Vector2 = _hand_target_world - global_position
			var pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 14.0)
			telegraph_zone.draw_arc(local_pos, 34.0 + pulse * 4.0, 0.0, TAU, 28, Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.55 + 0.35 * pulse), 2.0)

		State.LUNGE_TELEGRAPH:
			var lp: float = clampf(1.0 - _state_time / lunge_telegraph_time, 0.0, 1.0)
			var half_w: float = LUNGE_LANE_W / 2.0
			telegraph_zone.draw_set_transform(Vector2(0.0, -8.0), _attack_dir.angle(), Vector2.ONE)
			telegraph_zone.draw_rect(Rect2(0.0, -half_w, LUNGE_LANE_LEN, LUNGE_LANE_W), Color(0.0, 0.16, 0.28, 0.28))
			telegraph_zone.draw_rect(Rect2(0.0, -half_w + 1.0, LUNGE_LANE_LEN * lp, LUNGE_LANE_W - 2.0), Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.34))
			var edge: Color = Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.90)
			telegraph_zone.draw_rect(Rect2(0.0, -half_w, LUNGE_LANE_LEN, 1.5), edge)
			telegraph_zone.draw_rect(Rect2(0.0, half_w - 1.5, LUNGE_LANE_LEN, 1.5), edge)
			telegraph_zone.draw_rect(Rect2(LUNGE_LANE_LEN - 2.0, -half_w, 2.0, LUNGE_LANE_W), edge)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.RIFT_FLASH:
			var fp: float = clampf(1.0 - _state_time / rift_flash_time, 0.0, 1.0)
			telegraph_zone.draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.62))
			telegraph_zone.draw_arc(Vector2.ZERO, 18.0 + fp * 40.0, 0.0, TAU, 32, Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.92 - fp * 0.35), 2.5)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.RIFT_1_WARN, State.RIFT_2_WARN:
			var wp: float = clampf(1.0 - _state_time / rift_warn_time, 0.0, 1.0)
			var half_rw: float = RIFT_W / 2.0
			var half_rl: float = RIFT_LEN / 2.0
			telegraph_zone.draw_set_transform(_rift_center_world - global_position, _rift_angle, Vector2.ONE)
			telegraph_zone.draw_rect(Rect2(-half_rl, -half_rw, RIFT_LEN, RIFT_W), Color(0.0, 0.16, 0.28, 0.28))
			var fill_h: float = maxf(2.0, (RIFT_W - 2.0) * wp)
			telegraph_zone.draw_rect(Rect2(-half_rl, -fill_h / 2.0, RIFT_LEN, fill_h), Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.32 + 0.16 * wp))
			var r_edge: Color = Color(SKIN_CYAN.r, SKIN_CYAN.g, SKIN_CYAN.b, 0.85)
			telegraph_zone.draw_rect(Rect2(-half_rl, -half_rw, RIFT_LEN, 1.5), r_edge)
			telegraph_zone.draw_rect(Rect2(-half_rl, half_rw - 1.5, RIFT_LEN, 1.5), r_edge)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.RIFT_RECOVER:
			var pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 10.0)
			telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.62))
			telegraph_zone.draw_arc(Vector2.ZERO, 24.0 + pulse * 5.0, 0.0, TAU, 24, Color(SKIN_CYAN.r, SKIN_CYAN.g, SKIN_CYAN.b, 0.55 + 0.35 * pulse), 2.0)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_slash_fx() -> void:
	if _dead:
		return
	if _state == State.HAND_SLAM or _state == State.HAND_LINGER:
		var local_pos: Vector2 = _hand_target_world - global_position
		var is_slam: bool = _state == State.HAND_SLAM
		var fade: float = 1.0 if is_slam else clampf(_state_time / hand_linger_time + 0.25, 0.25, 1.0)
		var vein_col: Color = Color(SKIN_CYAN.r, SKIN_CYAN.g, SKIN_CYAN.b, fade) if is_slam else Color(CORE_CYAN.r, CORE_CYAN.g, CORE_CYAN.b, 0.65 + 0.35 * sin(_state_elapsed * 16.0))
		# Impact shock ring on initial slam.
		if is_slam:
			slash_fx.draw_arc(local_pos, HAND_RADIUS + 8.0, 0.0, TAU, 32, Color(SKIN_CYAN.r, SKIN_CYAN.g, SKIN_CYAN.b, 0.82), 3.0)
		# Colossal flat-pixel obsidian-and-cyan Klaxosaur palm.
		var px: float = roundf(local_pos.x)
		var py: float = roundf(local_pos.y)
		slash_fx.draw_rect(Rect2(px - 26.0, py - 24.0, 52.0, 46.0), Color(OUTLINE_DARK.r, OUTLINE_DARK.g, OUTLINE_DARK.b, fade))
		slash_fx.draw_rect(Rect2(px - 23.0, py - 21.0, 46.0, 40.0), Color(ROBE_DARK.r, ROBE_DARK.g, ROBE_DARK.b, fade))
		# 4 colossal fingers + thumb.
		for fi: int in range(4):
			var fx: float = px - 22.0 + float(fi) * 12.0
			slash_fx.draw_rect(Rect2(fx, py - 38.0, 9.0, 16.0), Color(OUTLINE_DARK.r, OUTLINE_DARK.g, OUTLINE_DARK.b, fade))
			slash_fx.draw_rect(Rect2(fx + 2.0, py - 36.0, 5.0, 13.0), Color(ROBE_TRIM.r, ROBE_TRIM.g, ROBE_TRIM.b, fade))
			slash_fx.draw_rect(Rect2(fx + 3.0, py - 34.0, 3.0, 3.0), vein_col)
		slash_fx.draw_rect(Rect2(px - 36.0, py - 10.0, 12.0, 18.0), Color(OUTLINE_DARK.r, OUTLINE_DARK.g, OUTLINE_DARK.b, fade))
		slash_fx.draw_rect(Rect2(px - 34.0, py - 8.0, 8.0, 14.0), Color(ROBE_TRIM.r, ROBE_TRIM.g, ROBE_TRIM.b, fade))
		# Central palm core & glowing veins.
		slash_fx.draw_rect(Rect2(px - 10.0, py - 10.0, 20.0, 20.0), Color(CORE_BLUE.r, CORE_BLUE.g, CORE_BLUE.b, 0.35 * fade))
		slash_fx.draw_rect(Rect2(px - 6.0, py - 6.0, 12.0, 12.0), vein_col)
		slash_fx.draw_rect(Rect2(px - 18.0, py + 4.0, 36.0, 2.0), vein_col)

	elif _state == State.LUNGE_ACTIVE:
		slash_fx.draw_set_transform(Vector2(0.0, -14.0), _attack_dir.angle(), Vector2.ONE)
		slash_fx.draw_rect(Rect2(-18.0, -12.0, 52.0, 24.0), Color(CORE_BLUE.r, CORE_BLUE.g, CORE_BLUE.b, 0.30))
		slash_fx.draw_rect(Rect2(-10.0, -10.0, 44.0, 3.0), CORE_CYAN)
		slash_fx.draw_rect(Rect2(-10.0, 7.0, 44.0, 3.0), CORE_CYAN)
		slash_fx.draw_rect(Rect2(0.0, -2.0, 38.0, 4.0), SKIN_CYAN)
		slash_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	elif _state == State.RIFT_1_ACTIVE or _state == State.RIFT_2_ACTIVE:
		var half_rw: float = RIFT_W / 2.0
		var half_rl: float = RIFT_LEN / 2.0
		slash_fx.draw_set_transform(_rift_center_world - global_position, _rift_angle, Vector2.ONE)
		slash_fx.draw_rect(Rect2(-half_rl, -half_rw, RIFT_LEN, RIFT_W), Color(CORE_BLUE.r, CORE_BLUE.g, CORE_BLUE.b, 0.55))
		slash_fx.draw_rect(Rect2(-half_rl, -half_rw + 4.0, RIFT_LEN, RIFT_W - 8.0), CORE_CYAN)
		slash_fx.draw_rect(Rect2(-half_rl, -3.0, RIFT_LEN, 6.0), Color.WHITE)
		slash_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead:
		return
	var is_punish: bool = (_state == State.HAND_LINGER or _state == State.RIFT_RECOVER) and damage > 8
	var final_damage: int = roundi(float(damage) * 1.25) if is_punish else damage
	_hp = maxi(_hp - final_damage, 0)
	hp_changed.emit(_hp, max_hp)

	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(3.6, 3.6, 3.6, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.13)

	if _recoil_tween:
		_recoil_tween.kill()
	visual.position.x = roundf(hit_direction.x * 3.0)
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(visual, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _state == State.STALK or _state == State.RIFT_RECOVER:
		_knockback_vel = hit_direction * 38.0

	_spawn_damage_number(final_damage, is_dash_attack, is_punish)
	hit.emit(hit_direction, final_damage, is_dash_attack or is_punish)

	if _hp <= 0:
		_die()


func _spawn_damage_number(damage: int, is_dash_attack: bool, is_punish: bool) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var label: Label = Label.new()
	label.z_index = 4
	label.text = str(damage) + "!" if is_punish else str(damage)
	label.add_theme_font_size_override("font_size", 10 if is_punish else (9 if is_dash_attack else 8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 0.96))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(36, 14)
	label.pivot_offset = Vector2(18, 7)
	var start_pos: Vector2 = global_position + Vector2(-18.0 + randf_range(-6.0, 6.0), -54.0)
	label.position = start_pos
	if is_punish:
		label.self_modulate = SKIN_CYAN
		label.scale = Vector2(1.4, 1.4)
	elif is_dash_attack:
		label.self_modulate = CORE_CYAN
		label.scale = Vector2(1.3, 1.3)
	else:
		label.self_modulate = Color(0.86, 0.96, 1.0)
	host.add_child(label)

	var t: Tween = label.create_tween().set_parallel()
	t.tween_property(label, "position:y", start_pos.y - 16.0, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_punish or is_dash_attack:
		t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(label.queue_free)


func _die() -> void:
	_dead = true
	slam_active = false
	collision_layer = 0
	collision_mask = 0
	hurtbox.set_deferred("monitorable", false)
	hand_hurt_shape.set_deferred("disabled", true)
	attack_hitbox.set_deferred("monitorable", false)
	hand_shape.set_deferred("disabled", true)
	lunge_shape.set_deferred("disabled", true)
	rift_shape.set_deferred("disabled", true)
	telegraph_zone.queue_redraw()
	slash_fx.queue_redraw()
	_spawn_death_burst()
	died.emit(global_position)
	queue_free()


func _spawn_death_burst() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var burst: Node2D = Node2D.new()
	burst.position = global_position + Vector2(0.0, -20.0)
	host.add_child(burst)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = CORE_CYAN
	flash.polygon = PackedVector2Array([
		Vector2(-18.0, 0.0), Vector2(0.0, -18.0), Vector2(18.0, 0.0), Vector2(0.0, 18.0)
	])
	burst.add_child(flash)

	var bt: Tween = burst.create_tween().set_parallel()
	bt.tween_property(flash, "scale", Vector2(2.6, 2.6), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.30)

	for i: int in range(12):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = CORE_CYAN if i % 3 == 0 else (SKIN_CYAN if i % 3 == 1 else ROBE_DARK)
		shard.polygon = PackedVector2Array([
			Vector2(-4.0, -2.0), Vector2(5.0, 0.0), Vector2(-1.0, 4.0)
		])
		var angle: float = (TAU / 12.0) * float(i) + 0.15
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = 32.0 + float((i * 13) % 26)
		bt.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.45)
		bt.tween_property(shard, "modulate:a", 0.0, 0.45)

	bt.chain().tween_callback(burst.queue_free)
