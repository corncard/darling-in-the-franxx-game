extends CharacterBody2D
## Strelizia. Visual (feet pivot) -> Sprite2D regions (256x64 sheet): 0 front, 1 3/4 down-left, 2 3/4 down-right, 3 back.

signal player_hit(direction: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal sync_changed(current: float, max_val: float)

@export var move_speed := 140.0
@export var acceleration := 1400.0
@export var deceleration := 1800.0
@export var dash_speed := 420.0
@export var dash_duration := 0.15
@export var dash_iframe_duration := 0.20
@export var dash_cooldown := 0.5
@export var dash_attack_grace := 0.10
@export var ghost_interval := 0.03
@export var attack_duration := 0.14
@export var attack_cooldown := 0.28
@export var attack_lunge_speed := 150.0
@export var attack_lunge_duration := 0.08
@export var thrust_length := 46.0
@export var dash_attack_reach_mult := 1.3
@export var normal_damage := 12
@export var dash_attack_damage := 20
@export var walk_bob_height := 2.0
@export var walk_bob_speed := 14.0
@export var walk_tilt_degrees := 4.0
@export var hurt_invuln_time := 0.5
@export var knockback_speed := 220.0
@export var max_hp: int = 100
@export var hit_damage: int = 25
@export var max_sync: float = 100.0
@export var sync_per_hit: float = 15.0
@export var overdrive_duration: float = 5.0
@export var hook_cooldown: float = 1.5
@export var hook_range: float = 150.0
@export var hook_extend_time: float = 0.09
@export var hook_retract_time: float = 0.11
@export var hook_damage: int = 8
@export var hook_sync_gain: float = 10.0
@export var hook_pull_speed: float = 680.0
@export var hook_zip_speed: float = 760.0
@export var sprite_override: Texture2D

enum HookPhase { NONE, EXTEND, PULL, ZIP, RETRACT }

const MASK_NORMAL := 1 | 4 # world + enemy
const MASK_DASH := 1 # world only: pass through enemies while dashing
const LANCE_SCALE: Vector2 = Vector2(0.011, 0.011)
const LANCE_BASE_Y: float = -20.0
const OVERDRIVE_TINT: Color = Color(1.3, 0.75, 0.75, 1.0)
const STAMPEDE_TINT_A: Color = Color(1.42, 0.22, 0.28, 1.0)
const STAMPEDE_TINT_B: Color = Color(1.72, 0.36, 0.40, 1.0)
const AWAKENED_TINT: Color = Color(1.12, 0.98, 0.90, 1.0)
const SMEAR_CRIMSON: Color = Color(0.92, 0.10, 0.22, 0.95)
const SMEAR_WHITE: Color = Color(1.0, 0.96, 0.96, 0.98)
const HOOK_PULL_STOP_DIST: float = 28.0
const HOOK_ZIP_STOP_DIST: float = 30.0
const HOOK_OUTLINE_COLOR: Color = Color("#0B1017")
const HOOK_CORE_COLOR: Color = Color("#38E8FF")

# Per-frame crops and boot-aligned offsets for chibi_mecha_robot_inspir-Idle.png.png.png (256x64).
var STRELIZIA_REGIONS: Array[Rect2] = [
	Rect2(11, 0, 42, 64),
	Rect2(77, 0, 42, 64),
	Rect2(137, 0, 42, 64),
	Rect2(203, 0, 42, 64),
]
var STRELIZIA_OFFSETS: Array[Vector2] = [
	Vector2(-20.5, -61.0),
	Vector2(-18.0, -62.0),
	Vector2(-24.0, -63.0),
	Vector2(-20.5, -61.0),
]

@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var lance: Node2D = $LanceIndicator
@onready var lance_sprite: Sprite2D = $LanceIndicator/LanceSprite
@onready var attack_pivot: Node2D = $AttackPivot
@onready var attack_hitbox: Area2D = $AttackPivot/AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackPivot/AttackHitbox/CollisionShape2D
@onready var attack_flash: Polygon2D = $AttackPivot/AttackFlash
@onready var attack_flash_core: Polygon2D = $AttackPivot/AttackFlash/Core
@onready var hurtbox: Area2D = $Hurtbox
@onready var thrust_sfx: AudioStreamPlayer = $ThrustSfx
@onready var hit_sfx: AudioStreamPlayer = $HitSfx

var hp: int = 100
var sync: float = 0.0
var is_overdrive: bool = false
var _cutscene_locked: bool = false
var _pinned_stampede: bool = false
var _awakened_form: bool = false
var _stampede_pulse_t: float = 0.0
var _rattle_cd: float = 0.0

var invulnerable := false
var _dash_time := 0.0
var _iframe_time := 0.0
var _dash_cd := 0.0
var _dash_grace_time := 0.0
var _dash_dir := Vector2.ZERO
var _ghost_time := 0.0
var _attack_time := 0.0
var _attack_cd := 0.0
var _lunge_time := 0.0
var _attack_damage := 12
var _is_dash_attack := false
var _hit_this_swing: Array[Area2D] = []
var _walk_time := 0.0
var _squash_tween: Tween
var _attack_tween: Tween
var _hurt_time := 0.0
var _last_slam_id := -1
var _flash_tween: Tween
var _facing_dir: int = -1
var _idle_time: float = 0.0
var _lance_lock_time: float = 0.0
var _hook_phase: HookPhase = HookPhase.NONE
var _hook_cd: float = 0.0
var _hook_timer: float = 0.0
var _hook_retract_dur: float = 0.11
var _hook_dir: Vector2 = Vector2.RIGHT
var _hook_dist: float = 0.0
var _hook_retract_start_dist: float = 0.0
var _hook_tip_world: Vector2 = Vector2.ZERO
var _hook_anchor_ground: Vector2 = Vector2.ZERO
var _hook_target: Node2D = null
var _hook_latch_shape: Node2D = null
var _hook_multi_seg: bool = false
var _hook_fx: Node2D = null
var _hook_query_shape: RectangleShape2D = RectangleShape2D.new()


func _ready() -> void:
	collision_mask = MASK_NORMAL
	_cancel_attack_visuals()
	hurtbox.area_entered.connect(_check_hazard_area)
	_hook_fx = Node2D.new()
	_hook_fx.name = "HookFX"
	add_child(_hook_fx)
	_hook_fx.draw.connect(_draw_hook)
	if sprite_override != null:
		sprite.texture = sprite_override
	_apply_facing_dir(0)
	if sprite_override == null and GameState.consume_roast_buff():
		max_hp += 25
		dash_cooldown *= 0.82
	hp = max_hp
	hp_changed.emit(hp, max_hp)
	sync = 0.0
	is_overdrive = false
	sync_changed.emit(sync, max_sync)


func _cancel_attack_visuals(stop_tween: bool = true) -> void:
	if stop_tween and _attack_tween != null and _attack_tween.is_valid():
		_attack_tween.kill()
	_attack_tween = null
	_lance_lock_time = 0.0
	lance.visible = true
	lance.position.y = LANCE_BASE_Y + visual.position.y
	lance_sprite.visible = true
	lance_sprite.position = Vector2.ZERO
	lance_sprite.rotation = 0.0
	lance_sprite.scale = LANCE_SCALE
	visual.position.x = 0.0
	visual.scale = Vector2.ONE
	attack_flash.visible = false
	attack_flash.position = Vector2.ZERO
	attack_flash.rotation = 0.0
	attack_flash.scale = Vector2.ONE
	attack_flash.modulate = Color.WHITE
	attack_flash.color = SMEAR_CRIMSON
	attack_flash_core.visible = true
	attack_flash_core.position = Vector2.ZERO
	attack_flash_core.scale = Vector2.ONE
	attack_flash_core.color = SMEAR_WHITE


func _physics_process(delta: float) -> void:
	if _cutscene_locked:
		invulnerable = true
		velocity = Vector2.ZERO
		_rattle_cd = maxf(_rattle_cd - delta, 0.0)
		if _pinned_stampede:
			_stampede_pulse_t += delta
			lance.visible = false
			attack_flash.visible = false
			if not (_flash_tween != null and _flash_tween.is_running()):
				sprite.modulate = STAMPEDE_TINT_A.lerp(STAMPEDE_TINT_B, 0.5 + 0.5 * sin(_stampede_pulse_t * 11.0))
			var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			var action_in: bool = Input.is_action_pressed("dash") or Input.is_action_pressed("attack") or Input.is_action_just_pressed("overdrive") or Input.is_action_just_pressed("hook")
			if move_in != Vector2.ZERO or action_in:
				visual.position = Vector2(roundf(randf_range(-2.5, 2.5)), roundf(randf_range(-1.5, 1.5)))
				visual.rotation = deg_to_rad(randf_range(-5.5, 5.5))
				if _rattle_cd <= 0.0:
					_rattle_cd = 0.11
					_spawn_pinned_sparks()
					hit_sfx.pitch_scale = randf_range(1.38, 1.56)
					hit_sfx.play()
			else:
				visual.position = visual.position.move_toward(Vector2.ZERO, 24.0 * delta)
				visual.rotation = lerp_angle(visual.rotation, 0.0, minf(delta * 18.0, 1.0))
		return

	var to_mouse: Vector2 = get_global_mouse_position() - attack_pivot.global_position
	var aim: Vector2 = to_mouse.normalized() if to_mouse.length() > 0.5 else Vector2.RIGHT
	_lance_lock_time = maxf(_lance_lock_time - delta, 0.0)
	lance.rotation = attack_pivot.rotation if _lance_lock_time > 0.0 else aim.angle()
	lance_sprite.flip_v = absf(wrapf(lance.rotation, -PI, PI)) > PI * 0.5
	var lance_dir: Vector2 = Vector2.from_angle(lance.rotation)
	_set_lance_behind(lance_dir.y < 0.0 and absf(lance_dir.y) > absf(lance_dir.x))

	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_hook_cd = maxf(_hook_cd - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	_iframe_time = maxf(_iframe_time - delta, 0.0)
	invulnerable = _iframe_time > 0.0
	if _dash_time <= 0.0:
		_dash_grace_time = maxf(_dash_grace_time - delta, 0.0)

	if Input.is_action_just_pressed("overdrive") and not is_overdrive and sync >= max_sync:
		_start_overdrive()

	if is_overdrive:
		sync = maxf(sync - (max_sync / overdrive_duration) * delta, 0.0)
		if sync <= 0.0:
			is_overdrive = false
			if not (_flash_tween != null and _flash_tween.is_running()):
				sprite.modulate = Color.WHITE
		sync_changed.emit(sync, max_sync)

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	var dash_blocked_by_hook: bool = _hook_phase == HookPhase.EXTEND or _hook_phase == HookPhase.PULL or _hook_phase == HookPhase.ZIP
	if Input.is_action_just_pressed("dash") and _dash_cd == 0.0 and _dash_time <= 0.0 and not dash_blocked_by_hook:
		_start_dash(input_dir.normalized() if input_dir != Vector2.ZERO else aim)

	var attack_blocked_by_hook: bool = _hook_phase == HookPhase.EXTEND or _hook_phase == HookPhase.ZIP
	if Input.is_action_just_pressed("attack") and _attack_cd == 0.0 and not attack_blocked_by_hook:
		var is_dash_atk := _dash_time > 0.0 or _dash_grace_time > 0.0
		_dash_grace_time = 0.0
		_start_attack(aim, is_dash_atk)

	if Input.is_action_just_pressed("hook") and _hook_cd <= 0.0 and _dash_time <= 0.0 and _hook_phase == HookPhase.NONE:
		_start_hook(aim)

	_update_hook_pre_move(delta)

	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * dash_speed
		_ghost_time -= delta
		if _ghost_time <= 0.0:
			_spawn_ghost()
			_ghost_time = ghost_interval
		if _dash_time <= 0.0:
			_end_dash()
	elif _hook_phase == HookPhase.ZIP:
		pass
	elif _lunge_time > 0.0:
		_lunge_time = maxf(_lunge_time - delta, 0.0)
		var decay := (attack_lunge_speed * 1.2 / attack_lunge_duration) * delta
		velocity = velocity.move_toward(Vector2.ZERO, decay)
	else:
		var rate := acceleration if input_dir != Vector2.ZERO else deceleration
		var cur_move_speed: float = move_speed * (1.3 if is_overdrive else 1.0)
		velocity = velocity.move_toward(input_dir * cur_move_speed, rate * delta)

	move_and_slide()

	if _hook_phase == HookPhase.ZIP:
		if global_position.distance_to(_hook_anchor_ground) <= _get_hook_zip_stop_dist() + 1.0 or get_real_velocity().length() < 25.0:
			_end_hook_zip()
	if _hook_phase != HookPhase.NONE:
		_hook_fx.queue_redraw()

	if _attack_time > 0.0:
		_check_hits()
		_attack_time = maxf(_attack_time - delta, 0.0)

	for area in hurtbox.get_overlapping_areas():
		_check_hazard_area(area)

	# Face the thrust while attacking, hook direction while hooking, dash direction while dashing, otherwise move or aim direction.
	var face_dir := aim
	if _attack_time > 0.0:
		face_dir = Vector2.from_angle(attack_pivot.rotation)
	elif _hook_phase != HookPhase.NONE:
		face_dir = _hook_dir
	elif _dash_time > 0.0:
		face_dir = _dash_dir
	elif input_dir != Vector2.ZERO:
		face_dir = input_dir
	_apply_facing_dir(_facing_frame(face_dir))
	_animate_walk(delta, input_dir != Vector2.ZERO)


func _apply_facing_dir(dir: int) -> void:
	if dir == _facing_dir:
		return
	_facing_dir = dir
	if sprite_override != null:
		sprite.region_rect = Rect2(float(dir * 64), 0.0, 64.0, 64.0)
		sprite.offset = Vector2(-32.0, -61.0)
	else:
		sprite.region_rect = STRELIZIA_REGIONS[dir]
		sprite.offset = STRELIZIA_OFFSETS[dir]


func _facing_frame(dir: Vector2) -> int:
	if absf(dir.x) >= absf(dir.y):
		return 1 if dir.x < 0.0 else 2
	return 3 if dir.y < 0.0 else 0


func _set_lance_behind(behind: bool) -> void:
	var lance_idx: int = lance.get_index()
	var visual_idx: int = visual.get_index()
	if behind and lance_idx > visual_idx:
		move_child(lance, visual_idx)
	elif not behind and lance_idx < visual_idx:
		move_child(lance, visual_idx)


func _animate_walk(delta: float, moving: bool) -> void:
	# Procedural bob, tilt, and springy step squash until real walk frames exist.
	var scale_busy: bool = (_squash_tween != null and _squash_tween.is_running()) or (_attack_tween != null and _attack_tween.is_running())
	if moving and _dash_time <= 0.0:
		_idle_time = 0.0
		_walk_time += delta * walk_bob_speed
		var step_lift: float = absf(sin(_walk_time))
		visual.position.y = -roundf(step_lift * walk_bob_height)
		visual.rotation = sin(_walk_time) * deg_to_rad(walk_tilt_degrees + 1.5)
		if not scale_busy:
			var target_scale: Vector2 = Vector2(lerpf(1.06, 0.95, step_lift), lerpf(0.94, 1.05, step_lift))
			visual.scale = visual.scale.lerp(target_scale, minf(delta * 24.0, 1.0))
		lance.position.y = LANCE_BASE_Y + visual.position.y
	else:
		_walk_time = 0.0
		_idle_time += delta
		visual.position.y = 0.0
		if _dash_time > 0.0 or _hook_phase == HookPhase.ZIP:
			var lean_x: float = _hook_dir.x if _hook_phase == HookPhase.ZIP else _dash_dir.x
			visual.rotation = lerp_angle(visual.rotation, clampf(lean_x, -1.0, 1.0) * deg_to_rad(10.0), minf(delta * 24.0, 1.0))
		else:
			visual.rotation = lerp_angle(visual.rotation, 0.0, minf(delta * 20.0, 1.0))
			if not scale_busy:
				visual.scale = visual.scale.lerp(Vector2.ONE, minf(delta * 18.0, 1.0))
		var idle_bob: float = 0.0 if _dash_time > 0.0 else roundf(sin(_idle_time * 3.2) * 0.85)
		lance.position.y = LANCE_BASE_Y + idle_bob


func _start_dash(dir: Vector2) -> void:
	_attack_time = 0.0
	_cancel_attack_visuals()
	_dash_dir = dir
	_dash_time = dash_duration
	_iframe_time = dash_iframe_duration
	_dash_cd = dash_cooldown * (0.65 if is_overdrive else 1.0)
	_lunge_time = 0.0
	_ghost_time = 0.0
	invulnerable = true
	collision_mask = MASK_DASH
	if not (_attack_tween != null and _attack_tween.is_running()):
		if _squash_tween:
			_squash_tween.kill()
		visual.scale = Vector2(1.26, 0.78)
		_squash_tween = create_tween()
		_squash_tween.tween_property(visual, "scale", Vector2(0.92, 1.08), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_squash_tween.tween_property(visual, "scale", Vector2.ONE, 0.09)


func _end_dash() -> void:
	_dash_time = 0.0
	_dash_grace_time = dash_attack_grace
	collision_mask = MASK_NORMAL
	var cur_move_speed: float = move_speed * (1.3 if is_overdrive else 1.0)
	velocity = _dash_dir * cur_move_speed
	if not (_attack_tween != null and _attack_tween.is_running()):
		if _squash_tween:
			_squash_tween.kill()
		visual.scale = Vector2(1.16, 0.86)
		_squash_tween = create_tween()
		_squash_tween.tween_property(visual, "scale", Vector2(0.97, 1.03), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_squash_tween.tween_property(visual, "scale", Vector2.ONE, 0.06)


func _spawn_ghost() -> void:
	var ghost: Sprite2D = sprite.duplicate() as Sprite2D
	get_parent().add_child(ghost)
	ghost.global_transform = sprite.global_transform
	ghost.texture = sprite.texture
	ghost.region_enabled = true
	ghost.region_rect = sprite.region_rect
	ghost.offset = sprite.offset
	ghost.modulate = Color(0.3, 1.0, 1.0, 0.7)
	var t: Tween = ghost.create_tween()
	t.tween_property(ghost, "modulate", Color(1.0, 0.2, 0.25, 0.0), 0.2)
	t.tween_callback(ghost.queue_free)


func _start_attack(aim: Vector2, is_dash_attack: bool) -> void:
	_cancel_attack_visuals()
	_attack_time = attack_duration
	_attack_cd = attack_cooldown
	_is_dash_attack = is_dash_attack
	var base_damage: int = dash_attack_damage if is_dash_attack else normal_damage
	_attack_damage = roundi(float(base_damage) * 1.5) if is_overdrive else base_damage
	_hit_this_swing.clear()
	attack_pivot.rotation = aim.angle()
	thrust_sfx.pitch_scale = randf_range(0.92, 1.08)
	thrust_sfx.play()

	var reach := thrust_length * (dash_attack_reach_mult if is_dash_attack else 1.0)
	(attack_shape.shape as RectangleShape2D).size = Vector2(reach, 12.0)
	attack_shape.position.x = 6.0 + reach * 0.5

	if _dash_time <= 0.0:
		velocity = aim * (attack_lunge_speed * (1.2 if is_dash_attack else 1.0))
		_lunge_time = attack_lunge_duration

	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
		_squash_tween = null

	var peak_x: float = dash_attack_reach_mult if is_dash_attack else 1.0
	var peak_y: float = 1.25 if is_dash_attack else 1.0
	var pull_time: float = 0.025
	var snap_time: float = 0.042
	var flash_time: float = 0.018
	var fade_time: float = 0.12
	var pull_x: float = -8.0 if is_dash_attack else -6.0
	var thrust_x: float = 30.0 if is_dash_attack else 21.0
	var lean_dir_x: float = aim.x

	_lance_lock_time = pull_time + snap_time + flash_time
	lance.rotation = attack_pivot.rotation
	lance_sprite.flip_v = absf(wrapf(lance.rotation, -PI, PI)) > PI * 0.5
	_set_lance_behind(aim.y < 0.0 and absf(aim.y) > absf(aim.x))

	_attack_tween = create_tween()
	# 1. Micro-anticipation pullback
	_attack_tween.set_parallel(true)
	_attack_tween.tween_property(lance_sprite, "position:x", pull_x, pull_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(lance_sprite, "scale", LANCE_SCALE * Vector2(0.94, 1.06), pull_time)
	_attack_tween.tween_property(visual, "position:x", -lean_dir_x * 2.0, pull_time)
	_attack_tween.tween_property(visual, "scale", Vector2(0.94, 1.06), pull_time)

	# 2. Fast snap forward with crimson/white tapered thrust smear
	_attack_tween.chain().set_parallel(false)
	_attack_tween.tween_callback(func() -> void:
		attack_flash.visible = true
		attack_flash.position = Vector2(-3.0, 0.0)
		attack_flash.scale = Vector2(0.40 * peak_x, 0.72 * peak_y)
		attack_flash.modulate = Color.WHITE
		attack_flash.color = Color(0.88, 0.08, 0.18, 0.94)
		attack_flash_core.color = Color(1.0, 0.95, 0.96, 0.98)
	)
	_attack_tween.chain().set_parallel(true)
	_attack_tween.tween_property(lance_sprite, "position:x", thrust_x, snap_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(lance_sprite, "scale", LANCE_SCALE * Vector2(1.20 if is_dash_attack else 1.14, 0.82), snap_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(visual, "position:x", lean_dir_x * 3.5, snap_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(visual, "scale", Vector2(1.13, 0.90), snap_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(attack_flash, "position:x", 3.0, snap_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(attack_flash, "scale", Vector2(peak_x, peak_y), snap_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# 3. Bright 1-frame white flash at peak extension
	_attack_tween.chain().set_parallel(false)
	_attack_tween.tween_callback(func() -> void:
		attack_flash.color = Color.WHITE
		attack_flash_core.color = Color.WHITE
		attack_flash.scale = Vector2(peak_x * 1.05, peak_y * 1.08)
	)
	_attack_tween.tween_interval(flash_time)
	_attack_tween.tween_callback(func() -> void:
		attack_flash.color = SMEAR_CRIMSON
		attack_flash_core.color = SMEAR_WHITE
	)

	# 4. Clean 0.12s fade-out and lance settle
	_attack_tween.chain().set_parallel(true)
	_attack_tween.tween_property(lance_sprite, "position:x", 0.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(lance_sprite, "scale", LANCE_SCALE, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(visual, "position:x", 0.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(visual, "scale", Vector2.ONE, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(attack_flash, "scale", Vector2(peak_x * 1.08, 0.14), fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_attack_tween.tween_property(attack_flash, "modulate:a", 0.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_attack_tween.chain().set_parallel(false)
	_attack_tween.tween_callback(func() -> void:
		var to_mouse: Vector2 = get_global_mouse_position() - attack_pivot.global_position
		var end_aim: Vector2 = to_mouse.normalized() if to_mouse.length() > 0.5 else Vector2.RIGHT
		_cancel_attack_visuals(false)
		lance.rotation = end_aim.angle()
	)


func _check_hits() -> void:
	var hits_landed: int = 0
	for area in attack_hitbox.get_overlapping_areas():
		if area in _hit_this_swing:
			continue
		_hit_this_swing.append(area)
		var target := area.get_parent()
		if target.has_method("take_hit"):
			target.take_hit(Vector2.from_angle(attack_pivot.rotation), _attack_damage, _is_dash_attack)
			hits_landed += 1
	if hits_landed > 0:
		hit_sfx.pitch_scale = randf_range(0.92, 1.08)
		hit_sfx.play()
		if not is_overdrive and sync < max_sync:
			sync = minf(sync + sync_per_hit * float(hits_landed), max_sync)
			sync_changed.emit(sync, max_sync)


func _check_hazard_area(area: Area2D) -> void:
	if _cutscene_locked:
		return
	var source := area.get_parent() as Node2D
	if not source or not source.get("slam_active"):
		return
	# shortcut: a single slam_id counter assumes one attacking dummy; key by source once more enemies exist.
	var id: int = source.get("slam_id")
	if id == _last_slam_id:
		return
	_last_slam_id = id
	if invulnerable:
		_perfect_dodge()
	elif _hurt_time <= 0.0:
		var offset: Vector2 = global_position - source.global_position
		var dir: Vector2 = offset.normalized() if offset.length() > 0.5 else Vector2.DOWN
		var raw_dmg: Variant = source.get("current_attack_damage")
		var dmg: int = int(raw_dmg) if raw_dmg != null else hit_damage
		_take_hit(dir, dmg)


func _take_hit(direction: Vector2, amount: int = -1) -> void:
	if _cutscene_locked:
		return
	_hurt_time = hurt_invuln_time
	_lunge_time = 0.0
	velocity = direction * knockback_speed
	_flash_sprite(Color(1.0, 0.25, 0.25), 0.2)
	var dmg: int = hit_damage if amount < 0 else amount
	hp = maxi(hp - dmg, 0)
	hp_changed.emit(hp, max_hp)
	player_hit.emit(direction)


func _perfect_dodge() -> void:
	_flash_sprite(Color(0.4, 1.0, 1.0), 0.25)
	var label := Label.new()
	label.text = "DODGE"
	label.add_theme_font_size_override("font_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(48, 0)
	label.position = Vector2(-24, -60)
	label.modulate = Color(0.4, 1.0, 1.0)
	add_child(label)
	var t := label.create_tween().set_parallel()
	t.tween_property(label, "position:y", -72.0, 0.4)
	t.tween_property(label, "modulate:a", 0.0, 0.4)
	t.chain().tween_callback(label.queue_free)


func _start_overdrive() -> void:
	is_overdrive = true
	sync = max_sync
	if _flash_tween:
		_flash_tween.kill()
	sprite.modulate = OVERDRIVE_TINT
	hit_sfx.pitch_scale = 0.7
	hit_sfx.play()
	sync_changed.emit(sync, max_sync)


func _base_sprite_tint() -> Color:
	if _pinned_stampede:
		return STAMPEDE_TINT_A
	if is_overdrive:
		return OVERDRIVE_TINT
	if _awakened_form:
		return AWAKENED_TINT
	return Color.WHITE


func _flash_sprite(color: Color, duration: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	sprite.modulate = color
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", _base_sprite_tint(), duration)
	_flash_tween.tween_callback(func() -> void: sprite.modulate = _base_sprite_tint())


func _start_hook(aim: Vector2) -> void:
	_cancel_attack_visuals()
	_hook_cd = hook_cooldown
	_hook_phase = HookPhase.EXTEND
	_hook_dir = aim
	_hook_dist = 0.0
	_hook_tip_world = attack_pivot.global_position
	_hook_target = null
	_hook_latch_shape = null
	_hook_multi_seg = false
	thrust_sfx.pitch_scale = 1.35
	thrust_sfx.play()
	_hook_fx.queue_redraw()


func _update_hook_pre_move(delta: float) -> void:
	match _hook_phase:
		HookPhase.EXTEND:
			var origin: Vector2 = attack_pivot.global_position
			var prev_dist: float = _hook_dist
			var step_speed: float = hook_range / maxf(hook_extend_time, 0.001)
			var next_dist: float = minf(prev_dist + step_speed * delta, hook_range)
			_hook_dist = next_dist
			_hook_tip_world = origin + _hook_dir * _hook_dist

			var seg_len: float = maxf(next_dist - prev_dist, 4.0) + 8.0
			_hook_query_shape.size = Vector2(seg_len, 12.0)
			var mid_dist: float = (prev_dist + next_dist) * 0.5
			var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
			query.shape = _hook_query_shape
			query.transform = Transform2D(_hook_dir.angle(), origin + _hook_dir * mid_dist)
			query.collision_mask = 4
			query.collide_with_areas = true
			query.collide_with_bodies = false

			var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 8)
			var best_target: Node2D = null
			var best_area: Area2D = null
			var best_shape_node: Node2D = null
			var best_dist_sq: float = INF
			for hit_dict: Dictionary in hits:
				var collider_obj: Object = hit_dict.get("collider")
				var area: Area2D = collider_obj as Area2D
				if area == null or not area.monitorable:
					continue
				var target: Node2D = area.get_parent() as Node2D
				if target == null or not target.has_method("take_hit"):
					continue
				var shape_idx: int = int(hit_dict.get("shape", 0))
				var owner_id: int = area.shape_find_owner(shape_idx)
				var shape_node: Node2D = area.shape_owner_get_owner(owner_id) as Node2D
				var sample_pos: Vector2 = shape_node.global_position if shape_node != null else area.global_position
				var d_sq: float = origin.distance_squared_to(sample_pos)
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_target = target
					best_area = area
					best_shape_node = shape_node

			if best_target != null and best_area != null:
				_latch_hook(best_target, best_area, best_shape_node)
			elif _hook_dist >= hook_range:
				_hook_phase = HookPhase.RETRACT
				_hook_retract_start_dist = _hook_dist
				_hook_retract_dur = hook_retract_time
				_hook_timer = hook_retract_time

		HookPhase.PULL:
			_hook_timer -= delta
			if _hook_target == null or not is_instance_valid(_hook_target) or _hook_target.is_queued_for_deletion():
				_finish_hook()
				return
			_refresh_hook_latch_positions()
			var to_player: Vector2 = global_position - _hook_target.global_position
			var dist: float = to_player.length()
			if dist <= HOOK_PULL_STOP_DIST or _hook_timer <= 0.0:
				var stop_body: CharacterBody2D = _hook_target as CharacterBody2D
				if stop_body != null:
					stop_body.velocity = Vector2.ZERO
				_finish_hook()
				return
			var step_dir: Vector2 = to_player / dist
			var step_len: float = minf(hook_pull_speed * delta, dist - HOOK_PULL_STOP_DIST)
			_hook_dir = -step_dir
			var pull_body: PhysicsBody2D = _hook_target as PhysicsBody2D
			if pull_body == null:
				_finish_hook()
				return
			var col: KinematicCollision2D = pull_body.move_and_collide(step_dir * step_len)
			_refresh_hook_latch_positions()
			if (col != null and col.get_remainder().length() > step_len * 0.75) or _hook_target.global_position.distance_to(global_position) <= HOOK_PULL_STOP_DIST + 0.5:
				_finish_hook()

		HookPhase.ZIP:
			_hook_timer -= delta
			_iframe_time = maxf(_iframe_time, 0.08)
			invulnerable = true
			if _hook_target != null and is_instance_valid(_hook_target) and not _hook_target.is_queued_for_deletion():
				_refresh_hook_latch_positions()
			var to_anchor: Vector2 = _hook_anchor_ground - global_position
			var dist: float = to_anchor.length()
			var stop_dist: float = _get_hook_zip_stop_dist()
			if dist <= stop_dist or _hook_timer <= 0.0:
				_end_hook_zip()
				return
			_hook_dir = to_anchor / dist
			velocity = _hook_dir * minf(hook_zip_speed, (dist - stop_dist) / maxf(delta, 0.001))

		HookPhase.RETRACT:
			_hook_timer = maxf(_hook_timer - delta, 0.0)
			_hook_dist = _hook_retract_start_dist * clampf(_hook_timer / maxf(_hook_retract_dur, 0.001), 0.0, 1.0)
			_hook_tip_world = attack_pivot.global_position + _hook_dir * _hook_dist
			if _hook_timer <= 0.0 or _hook_dist <= 4.0:
				_finish_hook()


func _is_heavy_hook_target(target: Node2D) -> bool:
	if target.is_in_group("heavy_enemy"):
		return true
	if target is StaticBody2D:
		return true
	if target.get("segment_spacing") != null:
		return true
	var max_hp_val: Variant = target.get("max_hp")
	if max_hp_val != null and int(max_hp_val) >= 100:
		return true
	return false


func _get_hook_zip_stop_dist() -> float:
	if _hook_target != null and is_instance_valid(_hook_target):
		var custom_stop: Variant = _hook_target.get("hook_stop_distance")
		if custom_stop != null:
			return float(custom_stop)
	return HOOK_ZIP_STOP_DIST


func _refresh_hook_latch_positions() -> void:
	if _hook_multi_seg and _hook_latch_shape != null and is_instance_valid(_hook_latch_shape):
		_hook_tip_world = _hook_latch_shape.global_position
		_hook_anchor_ground = _hook_latch_shape.global_position + Vector2(0.0, 10.0)
	elif _hook_target != null and is_instance_valid(_hook_target):
		_hook_anchor_ground = _hook_target.global_position
		if _hook_latch_shape != null and is_instance_valid(_hook_latch_shape):
			_hook_tip_world = _hook_latch_shape.global_position
		else:
			_hook_tip_world = _hook_target.global_position + Vector2(0.0, -14.0)


func _latch_hook(target: Node2D, area: Area2D, shape_node: Node2D) -> void:
	var heavy: bool = _is_heavy_hook_target(target)
	_hook_target = target
	_hook_latch_shape = shape_node if shape_node != null else area
	_hook_multi_seg = target.get("segment_spacing") != null
	_refresh_hook_latch_positions()

	var hit_dir: Vector2 = _hook_dir if heavy else -_hook_dir
	target.take_hit(hit_dir, hook_damage, false)
	hit_sfx.pitch_scale = 1.25
	hit_sfx.play()
	if not is_overdrive and sync < max_sync:
		sync = minf(sync + hook_sync_gain, max_sync)
		sync_changed.emit(sync, max_sync)

	var dead_on_latch: bool = not is_instance_valid(target) or target.is_queued_for_deletion()
	var dist_to_anchor: float = global_position.distance_to(_hook_anchor_ground)
	var zip_stop: float = _get_hook_zip_stop_dist()
	if dead_on_latch or (heavy and dist_to_anchor <= zip_stop) or (not heavy and dist_to_anchor <= HOOK_PULL_STOP_DIST):
		_hook_phase = HookPhase.RETRACT
		_hook_retract_start_dist = attack_pivot.global_position.distance_to(_hook_tip_world)
		_hook_retract_dur = hook_retract_time * 0.6
		_hook_timer = _hook_retract_dur
		_hook_target = null
		_hook_latch_shape = null
		return

	_hook_timer = 0.25
	_lunge_time = 0.0
	if heavy:
		_hook_phase = HookPhase.ZIP
		_iframe_time = maxf(_iframe_time, 0.22)
		invulnerable = true
		collision_mask = MASK_DASH
	else:
		_hook_phase = HookPhase.PULL


func _end_hook_zip() -> void:
	if _dash_time <= 0.0:
		collision_mask = MASK_NORMAL
	velocity = _hook_dir * (move_speed * 0.35)
	_finish_hook()


func _finish_hook() -> void:
	if _hook_phase == HookPhase.ZIP and _dash_time <= 0.0:
		collision_mask = MASK_NORMAL
	_hook_phase = HookPhase.NONE
	_hook_timer = 0.0
	_hook_target = null
	_hook_latch_shape = null
	_hook_multi_seg = false
	_hook_fx.queue_redraw()


func _draw_hook() -> void:
	if _hook_phase == HookPhase.NONE:
		return
	var start_local: Vector2 = (Vector2(0.0, LANCE_BASE_Y) + _hook_dir * 7.0).round()
	var end_local: Vector2 = (_hook_tip_world - global_position).round()
	_hook_fx.draw_line(start_local, end_local, HOOK_OUTLINE_COLOR, 4.0, false)
	_hook_fx.draw_line(start_local, end_local, HOOK_CORE_COLOR, 2.0, false)
	_hook_fx.draw_rect(Rect2(end_local - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), HOOK_OUTLINE_COLOR)
	_hook_fx.draw_rect(Rect2(end_local - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color.WHITE)


func set_cutscene_lock(locked: bool) -> void:
	_dash_time = 0.0
	_dash_grace_time = 0.0
	_attack_time = 0.0
	_lunge_time = 0.0
	if _hook_phase != HookPhase.NONE:
		_finish_hook()
	_cancel_attack_visuals()
	collision_mask = MASK_NORMAL
	velocity = Vector2.ZERO
	_cutscene_locked = locked
	invulnerable = locked
	if not locked:
		_pinned_stampede = false
		lance.visible = true
		visual.position = Vector2.ZERO
		visual.rotation = 0.0
		visual.scale = Vector2.ONE
		sprite.modulate = _base_sprite_tint()


func enter_pinned_stampede() -> void:
	set_cutscene_lock(true)
	_pinned_stampede = true
	_stampede_pulse_t = 0.0
	is_overdrive = false
	lance.visible = false
	_apply_facing_dir(0)
	visual.scale = Vector2(1.14, 0.84)
	sprite.modulate = STAMPEDE_TINT_B


func apply_scripted_pin_slam(target_hp: int) -> void:
	hp = maxi(1, mini(hp, maxi(target_hp, 1)))
	hp_changed.emit(hp, max_hp)
	_flash_sprite(Color(2.4, 0.55, 0.60, 1.0), 0.18)
	hit_sfx.pitch_scale = 0.78
	hit_sfx.play()
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	visual.scale = Vector2(1.30, 0.70)
	_squash_tween = create_tween()
	_squash_tween.tween_property(visual, "scale", Vector2(1.14, 0.84), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spawn_pinned_sparks()


func awaken_true_strelizia() -> void:
	_pinned_stampede = false
	_cutscene_locked = false
	invulnerable = false
	_iframe_time = 0.45
	collision_mask = MASK_NORMAL
	lance.visible = true
	_cancel_attack_visuals()
	if not _awakened_form:
		_awakened_form = true
		move_speed *= 1.24
		normal_damage = roundi(float(normal_damage) * 1.60)
		dash_attack_damage = roundi(float(dash_attack_damage) * 1.60)
		thrust_length *= 1.18
		dash_cooldown *= 0.74
	hp = max_hp
	sync = max_sync
	hp_changed.emit(hp, max_hp)
	sync_changed.emit(sync, max_sync)
	_flash_sprite(Color(2.2, 1.85, 0.95, 1.0), 0.35)


func _spawn_pinned_sparks() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var fx: CPUParticles2D = CPUParticles2D.new()
	fx.z_index = 4
	fx.position = global_position + Vector2(0.0, -18.0)
	fx.one_shot = true
	fx.explosiveness = 0.92
	fx.amount = 10
	fx.lifetime = 0.26
	fx.spread = 180.0
	fx.gravity = Vector2(0.0, 180.0)
	fx.initial_velocity_min = 45.0
	fx.initial_velocity_max = 120.0
	fx.scale_amount_min = 1.5
	fx.scale_amount_max = 3.0
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color("#FFF3B0"))
	grad.add_point(0.45, Color("#FF2442"))
	grad.set_color(1, Color(0.95, 0.14, 0.24, 0.0))
	fx.color_ramp = grad
	fx.emitting = true
	host.add_child(fx)
	var ft: Tween = fx.create_tween()
	ft.tween_interval(0.35)
	ft.tween_callback(fx.queue_free)
