extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal rumble_requested(strength: float)

enum State {
	STALK,
	DASH_TELEGRAPH,
	DASH_ACTIVE,
	SWEEP_WINDUP,
	SWEEP_BEAT,
	SWEEP_SLASH,
	OVERDRIVE_FLASH,
	OVERDRIVE_DASH_1,
	OVERDRIVE_RETARGET,
	OVERDRIVE_DASH_2,
	OVERDRIVE_RECOVER,
}

const WHITE_ARMOR: Color = Color("#F2EFE9")
const WHITE_SHADE: Color = Color("#D8D3C9")
const GOLD_TRIM: Color = Color("#E5B84B")
const GOLD_BRIGHT: Color = Color("#FFE394")
const JOINT_DARK: Color = Color("#252B36")
const VISOR_RED: Color = Color("#FF3B5C")
const OUTLINE_DARK: Color = Color("#12161E")
const SAFE_BOUNDS: Rect2 = Rect2(-456.0, -276.0, 912.0, 552.0)

const DASH_LANE_LEN: float = 210.0
const DASH_LANE_W: float = 20.0
const SWEEP_RADIUS: float = 52.0

static var _next_attack_id: int = 12000

@export var max_hp: int = 240
@export var stalk_speed: float = 112.0
@export var dash_telegraph_time: float = 0.45
@export var dash_duration: float = 0.24
@export var dash_speed: float = 540.0
@export var dash_damage: int = 16
@export var sweep_windup_time: float = 0.38
@export var sweep_beat_time: float = 0.14
@export var sweep_slash_time: float = 0.10
@export var sweep_damage: int = 14
@export var overdrive_flash_time: float = 0.50
@export var overdrive_dash_time: float = 0.22
@export var overdrive_retarget_time: float = 0.30
@export var overdrive_dash1_speed: float = 590.0
@export var overdrive_dash2_speed: float = 610.0
@export var overdrive_damage: int = 20
@export var overdrive_recover_time: float = 1.20

## Read by player.gd's Hook zip and Hurtbox hazard contracts.
var hook_stop_distance: float = 34.0
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 16
var target_player: Node2D = null

@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var visual: Node2D = $Visual
@onready var body_canvas: Node2D = $Visual/BodyCanvas
@onready var slash_fx: Node2D = $SlashFX
@onready var hurtbox: Area2D = $Hurtbox
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var dash_shape: CollisionShape2D = $AttackHitbox/DashShape
@onready var sweep_shape: CollisionShape2D = $AttackHitbox/SweepShape
@onready var dash_sfx: AudioStreamPlayer = $DashSfx
@onready var impact_sfx: AudioStreamPlayer = $ImpactSfx

var _hp: int = 240
var _dead: bool = false
var _state: State = State.STALK
var _state_time: float = 0.85
var _state_elapsed: float = 0.0
var _first_stalk: bool = true
var _next_is_sweep: bool = false
var _overdrive_cd: int = 0
var _sweep_index: int = 0
var _attack_dir: Vector2 = Vector2.DOWN
var _face_sign: float = 1.0
var _stride_phase: float = 0.0
var _ghost_accum: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _hit_tween: Tween
var _recoil_tween: Tween


func _ready() -> void:
	_hp = max_hp
	if not is_in_group("heavy_enemy"):
		add_to_group("heavy_enemy")
	telegraph_zone.draw.connect(_draw_telegraph)
	body_canvas.draw.connect(_draw_body)
	slash_fx.draw.connect(_draw_slash_fx)
	_enter_state(State.STALK)
	body_canvas.queue_redraw()
	hp_changed.emit(_hp, max_hp)


func spawn_flash() -> void:
	if _hit_tween:
		_hit_tween.kill()
	visual.modulate = Color(2.6, 2.3, 1.5, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visual, "modulate", Color.WHITE, 0.28)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_state_time -= delta
	_state_elapsed += delta
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 360.0 * delta)

	match _state:
		State.STALK:
			var to_player: Vector2 = _vector_to_player()
			var dist: float = to_player.length()
			var move_dir: Vector2 = to_player / dist if dist > 2.0 else Vector2.ZERO
			if absf(move_dir.x) > 0.12:
				_face_sign = -1.0 if move_dir.x < 0.0 else 1.0
			visual.scale = Vector2(_face_sign, 1.0)
			if move_dir != Vector2.ZERO:
				_stride_phase += delta * 14.0
				visual.position.y = -roundf(absf(sin(_stride_phase)) * 2.0)
			else:
				visual.position.y = 0.0
			velocity = move_dir * stalk_speed + _knockback_vel
			move_and_slide()
			if _state_time <= 0.0 or (dist <= 62.0 and _state_elapsed >= 0.45):
				_choose_next_attack(dist)

		State.DASH_TELEGRAPH:
			velocity = Vector2.ZERO
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.DASH_ACTIVE)

		State.DASH_ACTIVE:
			_tick_dash_ghost(delta)
			velocity = _attack_dir * dash_speed
			move_and_slide()
			var hit_wall: bool = get_slide_collision_count() > 0
			if hit_wall or _state_time <= 0.0:
				velocity = Vector2.ZERO
				if hit_wall:
					impact_sfx.pitch_scale = 0.78
					impact_sfx.play()
					rumble_requested.emit(3.2)
				_enter_state(State.STALK)

		State.SWEEP_WINDUP:
			velocity = Vector2.ZERO
			var to_player: Vector2 = _vector_to_player()
			if to_player.length() > 1.0:
				_attack_dir = to_player.normalized()
				if absf(_attack_dir.x) > 0.1:
					_face_sign = -1.0 if _attack_dir.x < 0.0 else 1.0
				visual.scale = Vector2(_face_sign, 1.0)
				attack_hitbox.rotation = _attack_dir.angle()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_sweep_index = 0
				_enter_state(State.SWEEP_SLASH)

		State.SWEEP_BEAT:
			var to_player: Vector2 = _vector_to_player()
			if to_player.length() > 1.0:
				_attack_dir = to_player.normalized()
				if absf(_attack_dir.x) > 0.1:
					_face_sign = -1.0 if _attack_dir.x < 0.0 else 1.0
				visual.scale = Vector2(_face_sign, 1.0)
				attack_hitbox.rotation = _attack_dir.angle()
			velocity = _attack_dir * 135.0
			move_and_slide()
			telegraph_zone.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.SWEEP_SLASH)

		State.SWEEP_SLASH:
			velocity = _attack_dir * 190.0
			move_and_slide()
			slash_fx.queue_redraw()
			if _state_time <= 0.0:
				_sweep_index += 1
				if _sweep_index >= 3:
					_enter_state(State.STALK)
				else:
					_enter_state(State.SWEEP_BEAT)

		State.OVERDRIVE_FLASH:
			velocity = Vector2.ZERO
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.OVERDRIVE_DASH_1)

		State.OVERDRIVE_DASH_1:
			_tick_dash_ghost(delta)
			velocity = _attack_dir * overdrive_dash1_speed
			move_and_slide()
			if get_slide_collision_count() > 0 or _state_time <= 0.0:
				velocity = Vector2.ZERO
				_enter_state(State.OVERDRIVE_RETARGET)

		State.OVERDRIVE_RETARGET:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.OVERDRIVE_DASH_2)

		State.OVERDRIVE_DASH_2:
			_tick_dash_ghost(delta)
			velocity = _attack_dir * overdrive_dash2_speed
			move_and_slide()
			if get_slide_collision_count() > 0 or _state_time <= 0.0:
				velocity = Vector2.ZERO
				impact_sfx.pitch_scale = 0.68
				impact_sfx.play()
				rumble_requested.emit(4.2)
				_enter_state(State.OVERDRIVE_RECOVER)

		State.OVERDRIVE_RECOVER:
			velocity = _knockback_vel * 0.55
			move_and_slide()
			telegraph_zone.queue_redraw()
			body_canvas.queue_redraw()
			if _state_time <= 0.0:
				_enter_state(State.STALK)

	global_position = Vector2(
		clampf(global_position.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(global_position.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)


func _choose_next_attack(dist: float) -> void:
	var below_half: bool = _hp * 2 <= max_hp
	if below_half and _overdrive_cd <= 0:
		_overdrive_cd = 2
		_enter_state(State.OVERDRIVE_FLASH)
		return
	if _overdrive_cd > 0:
		_overdrive_cd -= 1

	if dist <= 72.0:
		_next_is_sweep = false
		_enter_state(State.SWEEP_WINDUP)
	elif _next_is_sweep and dist <= 135.0:
		_next_is_sweep = false
		_enter_state(State.SWEEP_WINDUP)
	else:
		_next_is_sweep = true
		_enter_state(State.DASH_TELEGRAPH)


func _enter_state(new_state: State) -> void:
	_state = new_state
	_state_elapsed = 0.0
	dash_shape.disabled = true
	sweep_shape.disabled = true
	slam_active = false
	visual.rotation = 0.0
	_ghost_accum = 0.0

	match new_state:
		State.STALK:
			_state_time = 0.85 if _first_stalk else 0.72
			_first_stalk = false
			attack_hitbox.rotation = 0.0
			visual.position.y = 0.0

		State.DASH_TELEGRAPH:
			_state_time = dash_telegraph_time
			_lock_direction_to_player()
			visual.position.y = 0.0

		State.DASH_ACTIVE:
			_state_time = dash_duration
			current_attack_damage = dash_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.rotation = _attack_dir.angle()
			dash_shape.disabled = false
			dash_sfx.pitch_scale = 1.18
			dash_sfx.play()
			rumble_requested.emit(2.4)

		State.SWEEP_WINDUP:
			_state_time = sweep_windup_time
			_lock_direction_to_player()
			visual.position.y = 0.0

		State.SWEEP_BEAT:
			_state_time = sweep_beat_time
			_lock_direction_to_player()
			visual.position.y = 0.0

		State.SWEEP_SLASH:
			_state_time = sweep_slash_time
			current_attack_damage = sweep_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.rotation = _attack_dir.angle()
			sweep_shape.disabled = false
			visual.position.y = -2.0
			dash_sfx.pitch_scale = 0.96 + float(_sweep_index) * 0.12
			dash_sfx.play()
			rumble_requested.emit(1.8)

		State.OVERDRIVE_FLASH:
			_state_time = overdrive_flash_time
			_lock_direction_to_player()
			visual.position.y = 0.0
			impact_sfx.pitch_scale = 0.75
			impact_sfx.play()
			rumble_requested.emit(3.6)

		State.OVERDRIVE_DASH_1:
			_state_time = overdrive_dash_time
			current_attack_damage = overdrive_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.rotation = _attack_dir.angle()
			dash_shape.disabled = false
			dash_sfx.pitch_scale = 1.32
			dash_sfx.play()
			rumble_requested.emit(3.0)

		State.OVERDRIVE_RETARGET:
			_state_time = overdrive_retarget_time
			_lock_direction_to_player()
			visual.position.y = 0.0

		State.OVERDRIVE_DASH_2:
			_state_time = overdrive_dash_time
			current_attack_damage = overdrive_damage
			_next_attack_id += 1
			slam_id = _next_attack_id
			slam_active = true
			attack_hitbox.rotation = _attack_dir.angle()
			dash_shape.disabled = false
			dash_sfx.pitch_scale = 1.44
			dash_sfx.play()
			rumble_requested.emit(3.4)

		State.OVERDRIVE_RECOVER:
			_state_time = overdrive_recover_time
			visual.position.y = 4.0
			visual.rotation = _face_sign * deg_to_rad(8.0)

	telegraph_zone.queue_redraw()
	slash_fx.queue_redraw()
	body_canvas.queue_redraw()


func _lock_direction_to_player() -> void:
	var to_player: Vector2 = _vector_to_player()
	_attack_dir = to_player.normalized() if to_player.length() > 1.0 else Vector2.DOWN
	if absf(_attack_dir.x) > 0.08:
		_face_sign = -1.0 if _attack_dir.x < 0.0 else 1.0
	visual.scale = Vector2(_face_sign, 1.0)
	attack_hitbox.rotation = _attack_dir.angle()


func _vector_to_player() -> Vector2:
	if target_player == null or not is_instance_valid(target_player):
		return Vector2.ZERO
	return target_player.global_position - global_position


func _tick_dash_ghost(delta: float) -> void:
	_ghost_accum -= delta
	if _ghost_accum > 0.0:
		return
	_ghost_accum = 0.035
	var host: Node = get_parent()
	if host == null:
		return
	var ghost: Polygon2D = Polygon2D.new()
	ghost.z_index = 0
	ghost.position = global_position + Vector2(0.0, -2.0)
	ghost.color = Color(GOLD_TRIM.r, GOLD_TRIM.g, GOLD_TRIM.b, 0.58) if (_state == State.OVERDRIVE_DASH_1 or _state == State.OVERDRIVE_DASH_2) else Color(WHITE_ARMOR.r, WHITE_ARMOR.g, WHITE_ARMOR.b, 0.45)
	ghost.polygon = PackedVector2Array([
		Vector2(-9.0, -34.0), Vector2(9.0, -34.0), Vector2(7.0, -4.0), Vector2(-7.0, -4.0)
	])
	host.add_child(ghost)
	var gt: Tween = ghost.create_tween()
	gt.tween_property(ghost, "modulate:a", 0.0, 0.16)
	gt.tween_callback(ghost.queue_free)


func _draw_body() -> void:
	# Sleek white/gold-trimmed 9'α rival mecha (~42px tall, feet at (0, 0), facing +X).
	var is_overdrive: bool = _state == State.OVERDRIVE_FLASH or _state == State.OVERDRIVE_DASH_1 or _state == State.OVERDRIVE_RETARGET or _state == State.OVERDRIVE_DASH_2
	var armor: Color = GOLD_BRIGHT if _state == State.OVERDRIVE_FLASH else WHITE_ARMOR
	var trim: Color = GOLD_BRIGHT if is_overdrive else GOLD_TRIM
	var visor: Color = Color("#FFFFFF") if _state == State.OVERDRIVE_FLASH else VISOR_RED

	# Athletic legs & white/gold armored greaves.
	body_canvas.draw_rect(Rect2(-6.0, -14.0, 5.0, 14.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(1.0, -14.0, 5.0, 14.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-5.0, -13.0, 3.0, 12.0), armor)
	body_canvas.draw_rect(Rect2(2.0, -13.0, 3.0, 12.0), armor)
	body_canvas.draw_rect(Rect2(-5.0, -9.0, 3.0, 2.0), trim)
	body_canvas.draw_rect(Rect2(2.0, -9.0, 3.0, 2.0), trim)
	body_canvas.draw_rect(Rect2(-5.0, -2.0, 4.0, 2.0), JOINT_DARK)
	body_canvas.draw_rect(Rect2(2.0, -2.0, 4.0, 2.0), JOINT_DARK)

	# Narrow dark waist core.
	body_canvas.draw_rect(Rect2(-4.0, -21.0, 8.0, 7.0), JOINT_DARK)
	body_canvas.draw_rect(Rect2(-5.0, -17.0, 10.0, 2.0), trim)

	# Swept shoulder wing pauldrons (distinct silhouette from Strelizia).
	var left_wing: PackedVector2Array = PackedVector2Array([
		Vector2(-5.0, -27.0), Vector2(-15.0, -35.0), Vector2(-13.0, -24.0), Vector2(-4.0, -21.0)
	])
	var right_wing: PackedVector2Array = PackedVector2Array([
		Vector2(5.0, -27.0), Vector2(15.0, -35.0), Vector2(13.0, -24.0), Vector2(4.0, -21.0)
	])
	body_canvas.draw_colored_polygon(left_wing, OUTLINE_DARK)
	body_canvas.draw_colored_polygon(right_wing, OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-13.0, -31.0, 7.0, 5.0), armor)
	body_canvas.draw_rect(Rect2(6.0, -31.0, 7.0, 5.0), armor)
	body_canvas.draw_rect(Rect2(-13.0, -32.0, 6.0, 2.0), trim)
	body_canvas.draw_rect(Rect2(7.0, -32.0, 6.0, 2.0), trim)

	# White chest armor & gold sternum emblem.
	body_canvas.draw_rect(Rect2(-7.0, -30.0, 14.0, 11.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-6.0, -29.0, 12.0, 9.0), armor)
	body_canvas.draw_rect(Rect2(-6.0, -22.0, 12.0, 2.0), WHITE_SHADE)
	body_canvas.draw_rect(Rect2(-2.0, -28.0, 4.0, 6.0), trim)
	body_canvas.draw_rect(Rect2(-1.0, -26.0, 2.0, 2.0), visor)

	# Crowned helmet & narrow #FF3B5C visor slit.
	body_canvas.draw_rect(Rect2(-5.0, -39.0, 10.0, 9.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(-4.0, -38.0, 8.0, 7.0), armor)
	body_canvas.draw_rect(Rect2(-3.0, -34.0, 7.0, 2.0), JOINT_DARK)
	body_canvas.draw_rect(Rect2(-2.0, -34.0, 5.0, 1.0), visor)
	# Tall golden V-crest crown.
	body_canvas.draw_rect(Rect2(-6.0, -43.0, 2.0, 5.0), trim)
	body_canvas.draw_rect(Rect2(4.0, -43.0, 2.0, 5.0), trim)
	body_canvas.draw_rect(Rect2(-4.0, -40.0, 8.0, 2.0), trim)
	body_canvas.draw_rect(Rect2(-1.0, -42.0, 2.0, 3.0), GOLD_BRIGHT)

	# Angled gold-trimmed rival lance pointing +X.
	body_canvas.draw_rect(Rect2(2.0, -22.0, 22.0, 4.0), OUTLINE_DARK)
	body_canvas.draw_rect(Rect2(3.0, -21.0, 12.0, 2.0), WHITE_ARMOR)
	body_canvas.draw_rect(Rect2(15.0, -21.0, 8.0, 2.0), trim)
	body_canvas.draw_rect(Rect2(8.0, -24.0, 3.0, 8.0), trim)


func _draw_telegraph() -> void:
	if _dead:
		return
	match _state:
		State.DASH_TELEGRAPH:
			var p: float = clampf(1.0 - _state_time / dash_telegraph_time, 0.0, 1.0)
			_draw_lane_telegraph(DASH_LANE_LEN, DASH_LANE_W, p, VISOR_RED)

		State.OVERDRIVE_FLASH:
			var of_p: float = clampf(1.0 - _state_time / overdrive_flash_time, 0.0, 1.0)
			_draw_lane_telegraph(DASH_LANE_LEN + 26.0, DASH_LANE_W + 4.0, of_p, GOLD_TRIM)
			telegraph_zone.draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.62))
			telegraph_zone.draw_arc(Vector2.ZERO, 16.0 + of_p * 34.0, 0.0, TAU, 28, Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.90 - of_p * 0.4), 2.5)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		State.OVERDRIVE_RETARGET:
			var rt_p: float = clampf(1.0 - _state_time / overdrive_retarget_time, 0.0, 1.0)
			_draw_lane_telegraph(DASH_LANE_LEN + 34.0, DASH_LANE_W + 4.0, rt_p, GOLD_BRIGHT)

		State.SWEEP_WINDUP:
			var sw_p: float = clampf(1.0 - _state_time / sweep_windup_time, 0.0, 1.0)
			_draw_sweep_telegraph(sw_p)

		State.SWEEP_BEAT:
			var sb_p: float = clampf(1.0 - _state_time / sweep_beat_time, 0.0, 1.0)
			_draw_sweep_telegraph(0.45 + 0.55 * sb_p)

		State.OVERDRIVE_RECOVER:
			var pulse: float = 0.5 + 0.5 * sin(_state_elapsed * 10.0)
			telegraph_zone.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.62))
			telegraph_zone.draw_arc(Vector2.ZERO, 24.0 + pulse * 5.0, 0.0, TAU, 24, Color(0.28, 0.92, 1.0, 0.55 + 0.35 * pulse), 2.0)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_lane_telegraph(lane_len: float, lane_w: float, prog: float, col: Color) -> void:
	var half_w: float = lane_w / 2.0
	telegraph_zone.draw_set_transform(Vector2(0.0, -6.0), _attack_dir.angle(), Vector2.ONE)
	telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_len, lane_w), Color(0.12, 0.03, 0.06, 0.25))
	telegraph_zone.draw_rect(Rect2(0.0, -half_w + 1.0, lane_len * prog, lane_w - 2.0), Color(col.r, col.g, col.b, 0.34))
	var edge: Color = Color(col.r, col.g, col.b, 0.85)
	telegraph_zone.draw_rect(Rect2(0.0, -half_w, lane_len, 1.5), edge)
	telegraph_zone.draw_rect(Rect2(0.0, half_w - 1.5, lane_len, 1.5), edge)
	telegraph_zone.draw_rect(Rect2(lane_len - 2.0, -half_w, 2.0, lane_w), edge)
	telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sweep_telegraph(prog: float) -> void:
	var base_ang: float = _attack_dir.angle()
	var span: float = PI * 0.72
	telegraph_zone.draw_set_transform(Vector2(0.0, -6.0), 0.0, Vector2.ONE)
	telegraph_zone.draw_arc(Vector2.ZERO, SWEEP_RADIUS, base_ang - span / 2.0, base_ang + span / 2.0, 20, Color(VISOR_RED.r, VISOR_RED.g, VISOR_RED.b, 0.45 + 0.45 * prog), 2.0)
	telegraph_zone.draw_arc(Vector2.ZERO, SWEEP_RADIUS * prog, base_ang - span / 2.0, base_ang + span / 2.0, 16, Color(GOLD_TRIM.r, GOLD_TRIM.g, GOLD_TRIM.b, 0.38), 3.0)
	telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_slash_fx() -> void:
	if _dead:
		return
	if _state == State.SWEEP_SLASH:
		var base_ang: float = _attack_dir.angle()
		var span: float = PI * 0.78
		var outer_col: Color = GOLD_BRIGHT if _sweep_index == 2 else WHITE_ARMOR
		var inner_col: Color = VISOR_RED if _sweep_index == 1 else GOLD_TRIM
		slash_fx.draw_set_transform(Vector2(0.0, -14.0), 0.0, Vector2.ONE)
		slash_fx.draw_arc(Vector2.ZERO, 44.0, base_ang - span / 2.0, base_ang + span / 2.0, 18, outer_col, 6.0)
		slash_fx.draw_arc(Vector2.ZERO, 38.0, base_ang - span / 2.0, base_ang + span / 2.0, 18, inner_col, 3.0)
		slash_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _state == State.DASH_ACTIVE or _state == State.OVERDRIVE_DASH_1 or _state == State.OVERDRIVE_DASH_2:
		var streak_col: Color = GOLD_BRIGHT if _state != State.DASH_ACTIVE else WHITE_ARMOR
		slash_fx.draw_set_transform(Vector2(0.0, -16.0), _attack_dir.angle(), Vector2.ONE)
		slash_fx.draw_rect(Rect2(-12.0, -3.0, 48.0, 6.0), Color(GOLD_TRIM.r, GOLD_TRIM.g, GOLD_TRIM.b, 0.55))
		slash_fx.draw_rect(Rect2(0.0, -1.5, 42.0, 3.0), streak_col)
		slash_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead:
		return
	var is_punish: bool = _state == State.OVERDRIVE_RECOVER and damage > 8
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

	if _state == State.STALK or _state == State.OVERDRIVE_RECOVER:
		_knockback_vel = hit_direction * 42.0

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
	label.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.11, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(36, 14)
	label.pivot_offset = Vector2(18, 7)
	var start_pos: Vector2 = global_position + Vector2(-18.0 + randf_range(-6.0, 6.0), -52.0)
	label.position = start_pos
	if is_punish:
		label.self_modulate = GOLD_BRIGHT
		label.scale = Vector2(1.4, 1.4)
	elif is_dash_attack:
		label.self_modulate = Color(0.35, 1.0, 1.0)
		label.scale = Vector2(1.3, 1.3)
	else:
		label.self_modulate = Color(1.0, 0.88, 0.45)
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
	attack_hitbox.set_deferred("monitorable", false)
	dash_shape.set_deferred("disabled", true)
	sweep_shape.set_deferred("disabled", true)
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
	burst.position = global_position + Vector2(0.0, -18.0)
	host.add_child(burst)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = GOLD_BRIGHT
	flash.polygon = PackedVector2Array([
		Vector2(-16.0, 0.0), Vector2(0.0, -16.0), Vector2(16.0, 0.0), Vector2(0.0, 16.0)
	])
	burst.add_child(flash)

	var bt: Tween = burst.create_tween().set_parallel()
	bt.tween_property(flash, "scale", Vector2(2.4, 2.4), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.28)

	for i: int in range(10):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = GOLD_TRIM if i % 3 == 0 else (VISOR_RED if i % 3 == 1 else WHITE_ARMOR)
		shard.polygon = PackedVector2Array([
			Vector2(-4.0, -2.0), Vector2(5.0, 0.0), Vector2(-1.0, 4.0)
		])
		var angle: float = (TAU / 10.0) * float(i) + 0.2
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = 30.0 + float((i * 11) % 24)
		bt.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(shard, "scale", Vector2(0.2, 0.2), 0.42)
		bt.tween_property(shard, "modulate:a", 0.0, 0.42)

	bt.chain().tween_callback(burst.queue_free)
