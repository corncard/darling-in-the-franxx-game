extends CharacterBody2D

signal unit_hit(unit: CharacterBody2D, direction: Vector2)
signal unit_downed(unit: CharacterBody2D)
signal hp_changed(unit: CharacterBody2D, current_hp: int, max_hp: int)
signal attack_landed(is_heavy: bool)
signal solvent_distracted(unit: CharacterBody2D)

enum UnitType { DELPHINIUM, ARGENTEA, GENISTA, CHLOROPHYTUM }
enum AiTier { ROOKIE = 0, FRONTLINE = 1, VETERAN = 2 }

const MASK_NORMAL: int = 1 | 4
const MASK_DASH: int = 1
const MASK_AI: int = 1

const DELPHINIUM_SCALE: float = 0.046875
const ARGENTEA_SCALE: float = 0.046875
const GENISTA_SCALE: float = 0.05078125

const COLOR_ORANGE_OUTER: Color = Color("#FF6D1A")
const COLOR_ORANGE_BRIGHT: Color = Color("#FFA726")
const COLOR_ORANGE_CORE: Color = Color("#FFF5CC")
const COLOR_CLAW_OUTER: Color = Color("#FF5E1A")
const COLOR_CLAW_CORE: Color = Color("#FFF8E1")
const COLOR_YELLOW_SHELL: Color = Color("#FFD600")
const COLOR_YELLOW_CORE: Color = Color("#FFFDE7")
const COLOR_VIOLET_BEAM: Color = Color("#B388FF")
const COLOR_MAGMA_BOLT: Color = Color("#FF7A24")
const COLOR_VENT_CYAN: Color = Color("#38E8FF")
const CHLORO_HEAT_PER_SHOT: float = 11.5
const CHLORO_HEAT_PER_BURST: float = 24.0
const CHLORO_COOL_RATE: float = 34.0
const CHLORO_COOL_DELAY: float = 0.24
const CHLORO_VENT_DURATION: float = 1.5

var DELPHINIUM_OFFSETS: Array[Vector2] = [
	Vector2(-512.0, -992.0),
	Vector2(-512.0, -1008.0),
	Vector2(-520.0, -1024.0),
	Vector2(-512.0, -992.0),
]
var ARGENTEA_OFFSETS: Array[Vector2] = [
	Vector2(-512.0, -992.0),
	Vector2(-512.0, -1007.0),
	Vector2(-520.0, -1024.0),
	Vector2(-512.0, -992.0),
]
var GENISTA_OFFSETS: Array[Vector2] = [
	Vector2(-510.0, -991.0),
	Vector2(-526.0, -1007.0),
	Vector2(-510.0, -1007.0),
	Vector2(-510.0, -991.0),
]

@export_enum("Delphinium", "Argentea", "Genista", "Chlorophytum") var unit_type: int = 0
@export_enum("Rookie", "Frontline", "Veteran") var ai_tier: int = 0
@export var wing_offset: Vector2 = Vector2(-46.0, 26.0)
@export var hurt_invuln_time: float = 0.55
@export var ai_detect_range: float = 260.0

@onready var select_ring: Node2D = $SelectRing
@onready var visual: Node2D = $Visual
@onready var sprite: Sprite2D = $Visual/Sprite2D
@onready var attack_pivot: Node2D = $AttackPivot
@onready var attack_hitbox: Area2D = $AttackPivot/AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackPivot/AttackHitbox/CollisionShape2D
@onready var slash_fx: Node2D = $AttackPivot/SlashFX
@onready var hurtbox: Area2D = $Hurtbox
@onready var thrust_sfx: AudioStreamPlayer = $ThrustSfx
@onready var hit_sfx: AudioStreamPlayer = $HitSfx

# Public stats / state read by ep3_cavern_test.gd HUD & AI targeting.
var display_name: String = "DELPHINIUM"
var short_name: String = "DEL"
var weapon_label: String = "ENVY SHOP"
var special_label: String = "BLADE LAUNCH"
var signature_color: Color = Color("#38B6FF")

var max_hp: int = 105
var hp: int = 105
var move_speed: float = 144.0
var dash_speed: float = 425.0
var dash_cooldown: float = 0.48
var armor_mult: float = 1.0
var special_cooldown_max: float = 1.05
var special_cd: float = 0.0
var has_ranged: bool = true
var heat: float = 0.0
var max_heat: float = 100.0
var overheated: bool = false

var is_player_controlled: bool = false
var invulnerable: bool = false
var downed: bool = false
var leader_ref: CharacterBody2D = null
var guard_post_active: bool = false
var guard_anchor: Vector2 = Vector2.ZERO
var guard_patrol_radius: float = 34.0
var guard_leash_radius: float = 140.0
var ai_cap_nonlethal_on_heavy: bool = false
var _combat_paused: bool = false
var _kneeling_shock: bool = false
var _ai_tier_locked: bool = false
var _ai_tracked_target: CharacterBody2D = null
var _ai_react_timer: float = 0.0
var _solvent_pause_timer: float = 0.0
var _solvent_callout_cd: float = 0.0
var _distraction_pause_timer: float = 0.0

var _frame_offsets: Array[Vector2] = []
var _base_scale: Vector2 = Vector2(0.046875, 0.046875)
var _facing_dir: int = -1
var _aim_dir: Vector2 = Vector2.RIGHT

var _dash_time: float = 0.0
var _iframe_time: float = 0.0
var _dash_cd: float = 0.0
var _dash_grace_time: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _ghost_time: float = 0.0

var _attack_time: float = 0.0
var _attack_cd: float = 0.0
var _attack_damage: int = 12
var _attack_is_heavy: bool = false
var _lunge_time: float = 0.0
var _hit_this_swing: Array[Area2D] = []

var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _argentea_slash_idx: int = 0

var _anchoring: bool = false
var _anchor_timer: float = 0.0
var _anchor_aim: Vector2 = Vector2.RIGHT
var _anchor_charge: float = 0.0

var _slash_kind: String = ""
var _slash_prog: float = 0.0
var _slash_alpha: float = 0.0
var _slash_flash: bool = false

var _walk_time: float = 0.0
var _hurt_time: float = 0.0
var _reboot_timer: float = 0.0
var _ai_special_cd: float = 1.1
var _ai_melee_cd: float = 0.25
var _last_slam_ids: Dictionary = {}
var _ring_pulse_t: float = 0.0
var _vent_timer: float = 0.0
var _heat_cool_delay: float = 0.0
var _wing_side: int = 0
var _vent_fx_accum: float = 0.0
var _strafe_sign: float = 1.0
var _strafe_swap_timer: float = 1.8

var _motion_tween: Tween
var _slash_tween: Tween
var _flash_tween: Tween
var _proj_query_shape: CircleShape2D = CircleShape2D.new()


func _ready() -> void:
	add_to_group("squad_franxx")
	if ai_tier != 0:
		_ai_tier_locked = true
	auto_resolve_ai_tier()
	_configure_unit_specs()
	_try_override_franxx_sheet()
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = _base_scale
	_apply_facing_dir(0)

	# Clone shape so per-unit hitbox resizes never mutate shared SubResources.
	if attack_shape.shape != null:
		attack_shape.shape = attack_shape.shape.duplicate()

	select_ring.draw.connect(_draw_select_ring)
	slash_fx.draw.connect(_draw_slash_fx)
	hurtbox.area_entered.connect(_check_hazard_area)
	set_player_controlled(is_player_controlled)
	hp_changed.emit(self, hp, max_hp)


func _configure_unit_specs() -> void:
	match unit_type:
		UnitType.DELPHINIUM:
			display_name = "DELPHINIUM"
			short_name = "DEL"
			weapon_label = "ENVY SHOP"
			special_label = "BLADE LAUNCH"
			signature_color = Color("#38B6FF")
			max_hp = 105
			move_speed = 144.0
			dash_speed = 425.0
			dash_cooldown = 0.48
			armor_mult = 1.0
			special_cooldown_max = 1.05
			has_ranged = true
			_base_scale = Vector2(DELPHINIUM_SCALE, DELPHINIUM_SCALE)
			_frame_offsets = DELPHINIUM_OFFSETS
		UnitType.ARGENTEA:
			display_name = "ARGENTEA"
			short_name = "ARG"
			weapon_label = "NIGHT CLAW"
			special_label = "MELEE ONLY"
			signature_color = Color("#FF75A0")
			max_hp = 75
			move_speed = 178.0
			dash_speed = 490.0
			dash_cooldown = 0.32
			armor_mult = 1.15
			special_cooldown_max = 0.0
			has_ranged = false
			_base_scale = Vector2(ARGENTEA_SCALE, ARGENTEA_SCALE)
			_frame_offsets = ARGENTEA_OFFSETS
		UnitType.GENISTA:
			display_name = "GENISTA"
			short_name = "GEN"
			weapon_label = "ROOK SPARROW"
			special_label = "SIEGE CANNON"
			signature_color = Color("#FFD600")
			max_hp = 148
			move_speed = 104.0
			dash_speed = 330.0
			dash_cooldown = 0.68
			armor_mult = 0.68
			special_cooldown_max = 1.35
			has_ranged = true
			_base_scale = Vector2(GENISTA_SCALE, GENISTA_SCALE)
			_frame_offsets = GENISTA_OFFSETS
		UnitType.CHLOROPHYTUM:
			display_name = "CHLOROPHYTUM"
			short_name = "CHL"
			weapon_label = "WING SPAN"
			special_label = "HEAT GAUGE"
			signature_color = Color("#B388FF")
			max_hp = 82
			move_speed = 160.0
			dash_speed = 460.0
			dash_cooldown = 0.38
			armor_mult = 1.12
			special_cooldown_max = 0.70
			has_ranged = true
			_base_scale = Vector2(0.75, 0.75)
			_frame_offsets = [
				Vector2(-32.0, -63.0),
				Vector2(-32.0, -63.0),
				Vector2(-32.0, -63.0),
				Vector2(-32.0, -63.0),
			]
	hp = max_hp


func _try_override_franxx_sheet() -> void:
	if unit_type == UnitType.CHLOROPHYTUM:
		var candidates: Array[String] = [
			"res://assets/sprites/franxx/chlorophytum_sheet.png",
			"res://assets/sprites/chlorophytum_sheet.png",
		]
		for cand_path: String in candidates:
			var tex: Texture2D = null
			if ResourceLoader.exists(cand_path):
				var loaded_c: Resource = load(cand_path)
				if loaded_c is Texture2D:
					tex = loaded_c as Texture2D
			elif FileAccess.file_exists(cand_path):
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(cand_path))
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
			if tex != null:
				sprite.texture = tex
				_normalize_chlorophytum_sheet(tex)
				return
		return
	var sheet_name: String = "delphinium_sheet.png"
	if unit_type == UnitType.ARGENTEA:
		sheet_name = "argentea_sheet.png"
	elif unit_type == UnitType.GENISTA:
		sheet_name = "genista_sheet.png"
	var alt_path: String = "res://assets/sprites/franxx/" + sheet_name
	if ResourceLoader.exists(alt_path):
		var loaded: Resource = load(alt_path)
		if loaded is Texture2D:
			sprite.texture = loaded as Texture2D


func _normalize_chlorophytum_sheet(tex: Texture2D) -> void:
	var cell_w: float = maxf(float(tex.get_width()) / 4.0, 1.0)
	var cell_h: float = maxf(float(tex.get_height()), 1.0)
	var scale_f: float = 48.0 / cell_h
	_base_scale = Vector2(scale_f, scale_f)
	var bottom_y: float = cell_h - maxf(roundf(cell_h * 0.015), 1.0)
	var off_x: float = -roundf(cell_w * 0.5)
	_frame_offsets = [
		Vector2(off_x, -bottom_y),
		Vector2(off_x, -bottom_y),
		Vector2(off_x, -bottom_y),
		Vector2(off_x, -bottom_y),
	]
	_facing_dir = -1


func set_player_controlled(active: bool) -> void:
	is_player_controlled = active
	if _anchoring and not active:
		_cancel_anchor()
	if active:
		_ai_react_timer = 0.0
		_ai_tracked_target = null
		_solvent_pause_timer = 0.0
		_distraction_pause_timer = 0.0
		collision_layer = 2
		collision_mask = MASK_NORMAL
		if not downed:
			visual.modulate = Color.WHITE
			_flash_swap_pulse()
	else:
		collision_layer = 0
		collision_mask = MASK_AI
		if not downed:
			visual.modulate = Color.WHITE
	select_ring.queue_redraw()


func _flash_swap_pulse() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = signature_color.lerp(Color.WHITE, 0.55) * 1.45
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.20)


func restore_full() -> void:
	downed = false
	_reboot_timer = 0.0
	_cancel_anchor()
	hp = max_hp
	special_cd = 0.0
	_dash_cd = 0.0
	_attack_cd = 0.0
	_hurt_time = 0.0
	_iframe_time = 0.0
	heat = 0.0
	overheated = false
	_vent_timer = 0.0
	_heat_cool_delay = 0.0
	_solvent_pause_timer = 0.0
	_solvent_callout_cd = 0.0
	_distraction_pause_timer = 0.0
	invulnerable = false
	_last_slam_ids.clear()
	visual.modulate = Color.WHITE
	sprite.modulate = Color.WHITE
	visual.position = Vector2.ZERO
	visual.scale = Vector2.ONE
	visual.rotation = 0.0
	if is_player_controlled:
		collision_layer = 2
		collision_mask = MASK_NORMAL
	else:
		collision_layer = 0
		collision_mask = MASK_AI
	hp_changed.emit(self, hp, max_hp)
	select_ring.queue_redraw()


func apply_training_kit(new_unit_type: int, bot_tex: Texture2D, facing_dir: int = 0) -> void:
	if _anchoring:
		_cancel_anchor()
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
		_motion_tween = null
	if _slash_tween != null and _slash_tween.is_valid():
		_slash_tween.kill()
		_slash_tween = null
	unit_type = clampi(new_unit_type, UnitType.DELPHINIUM, UnitType.CHLOROPHYTUM)
	_configure_unit_specs()
	downed = false
	_reboot_timer = 0.0
	hp = max_hp
	_combo_step = 0
	_combo_reset_timer = 0.0
	_argentea_slash_idx = 0
	_attack_time = 0.0
	_attack_cd = 0.0
	special_cd = 0.0
	_dash_time = 0.0
	_dash_cd = 0.0
	_lunge_time = 0.0
	_hurt_time = 0.0
	_iframe_time = 0.0
	invulnerable = false
	heat = 0.0
	overheated = false
	_vent_timer = 0.0
	_heat_cool_delay = 0.0
	_slash_kind = ""
	_slash_alpha = 0.0
	visual.modulate = Color.WHITE
	sprite.modulate = Color.WHITE
	visual.position = Vector2.ZERO
	visual.scale = Vector2.ONE
	visual.rotation = 0.0
	if bot_tex != null:
		sprite.region_enabled = false
		sprite.texture = bot_tex
		sprite.hframes = 4
		sprite.vframes = 1
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_base_scale = Vector2(0.75, 0.75)
		sprite.scale = _base_scale
		_frame_offsets = [
			Vector2(-32.0, -61.0),
			Vector2(-32.0, -61.0),
			Vector2(-32.0, -61.0),
			Vector2(-32.0, -61.0),
		]
	_facing_dir = -1
	_apply_facing_dir(clampi(facing_dir, 0, 3))
	slash_fx.queue_redraw()
	select_ring.queue_redraw()
	hp_changed.emit(self, hp, max_hp)


func _physics_process(delta: float) -> void:
	_ring_pulse_t += delta
	if _combat_paused:
		invulnerable = true
		velocity = Vector2.ZERO
		return
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	special_cd = maxf(special_cd - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	_iframe_time = maxf(_iframe_time - delta, 0.0)
	_solvent_pause_timer = maxf(_solvent_pause_timer - delta, 0.0)
	_solvent_callout_cd = maxf(_solvent_callout_cd - delta, 0.0)
	_distraction_pause_timer = maxf(_distraction_pause_timer - delta, 0.0)
	invulnerable = _iframe_time > 0.0

	if _dash_time <= 0.0:
		_dash_grace_time = maxf(_dash_grace_time - delta, 0.0)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(_combo_reset_timer - delta, 0.0)
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	if unit_type == UnitType.CHLOROPHYTUM:
		_update_chlorophytum_heat(delta)

	if downed:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		_reboot_timer -= delta
		if _reboot_timer <= 0.0:
			downed = false
			hp = maxi(roundi(float(max_hp) * 0.40), 1)
			visual.modulate = Color.WHITE
			_flash_swap_pulse()
			hp_changed.emit(self, hp, max_hp)
		select_ring.queue_redraw()
		return

	if _anchoring:
		_process_anchor(delta)
	elif is_player_controlled:
		_process_player_input(delta)
	elif _distraction_pause_timer > 0.0:
		velocity = Vector2.ZERO
	else:
		_process_companion_ai(delta)

	move_and_slide()

	if _attack_time > 0.0:
		_check_melee_hits()
		_attack_time = maxf(_attack_time - delta, 0.0)

	for area: Area2D in hurtbox.get_overlapping_areas():
		_check_hazard_area(area)

	var moving: bool = velocity.length() > 14.0 and not _anchoring
	var face_vec: Vector2 = _aim_dir
	if _anchoring:
		face_vec = _anchor_aim
	elif _attack_time > 0.0:
		face_vec = Vector2.from_angle(attack_pivot.rotation)
	elif _dash_time > 0.0:
		face_vec = _dash_dir
	elif is_player_controlled:
		var inp: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		face_vec = inp if inp != Vector2.ZERO else _aim_dir
	elif moving:
		face_vec = velocity
	_apply_facing_dir(_facing_frame(face_vec))
	_animate_walk(delta, moving)

	if is_player_controlled or _anchoring:
		select_ring.queue_redraw()


func _process_player_input(delta: float) -> void:
	var to_mouse: Vector2 = get_global_mouse_position() - attack_pivot.global_position
	_aim_dir = to_mouse.normalized() if to_mouse.length() > 0.5 else Vector2.RIGHT

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0 and _dash_time <= 0.0:
		_start_dash(input_dir.normalized() if input_dir != Vector2.ZERO else _aim_dir)

	if unit_type == UnitType.CHLOROPHYTUM:
		if Input.is_action_pressed("attack") and _attack_cd <= 0.0 and not overheated:
			_fire_chlorophytum_blaster(_aim_dir, false)
	elif Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		var is_dash_atk: bool = _dash_time > 0.0 or _dash_grace_time > 0.0
		_dash_grace_time = 0.0
		_start_primary_attack(_aim_dir, is_dash_atk)

	if Input.is_action_just_pressed("hook") and has_ranged and special_cd <= 0.0 and _dash_time <= 0.0:
		if unit_type != UnitType.CHLOROPHYTUM or not overheated:
			_start_special_attack(_aim_dir)

	_apply_locomotion(delta, input_dir)


func _process_companion_ai(delta: float) -> void:
	_ai_special_cd = maxf(_ai_special_cd - delta, 0.0)
	_ai_melee_cd = maxf(_ai_melee_cd - delta, 0.0)

	if not guard_post_active and (leader_ref == null or not is_instance_valid(leader_ref)):
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		return

	var search_origin: Vector2 = guard_anchor if guard_post_active else leader_ref.global_position
	var target: CharacterBody2D = _find_nearest_enemy(search_origin, ai_detect_range)
	var dist_to_anchor: float = global_position.distance_to(search_origin)
	var move_goal_dir: Vector2 = Vector2.ZERO

	if target == null:
		_ai_tracked_target = null
		_ai_react_timer = 0.0
	elif target != _ai_tracked_target:
		_ai_tracked_target = target
		_ai_react_timer = _roll_ai_reaction_pause()
	_ai_react_timer = maxf(_ai_react_timer - delta, 0.0)

	if guard_post_active and (target == null or dist_to_anchor > guard_leash_radius):
		var phase: float = _ring_pulse_t * (1.25 + float(unit_type) * 0.16) + float(unit_type) * 1.65
		var patrol_pt: Vector2 = guard_anchor + Vector2(sin(phase) * guard_patrol_radius, cos(phase * 0.75) * 10.0)
		var to_patrol: Vector2 = patrol_pt - global_position
		if to_patrol.length() > 6.0:
			move_goal_dir = to_patrol.normalized() * 0.58
		if target != null:
			_aim_dir = (target.global_position - global_position).normalized()
		else:
			_aim_dir = Vector2(to_patrol.x * 0.4, 1.0).normalized()
	elif not guard_post_active and (target == null or dist_to_anchor > maxf(ai_detect_range + 40.0, 290.0)):
		var slot_pos: Vector2 = leader_ref.global_position + wing_offset
		var to_slot: Vector2 = slot_pos - global_position
		if to_slot.length() > 14.0:
			move_goal_dir = to_slot.normalized()
		if target != null:
			_aim_dir = (target.global_position - global_position).normalized()
		else:
			var raw_aim: Variant = leader_ref.get("_aim_dir")
			_aim_dir = raw_aim as Vector2 if raw_aim is Vector2 else Vector2.RIGHT
	else:
		var to_enemy: Vector2 = target.global_position - global_position
		var dist: float = to_enemy.length()
		var enemy_dir: Vector2 = to_enemy / dist if dist > 1.0 else Vector2.RIGHT
		_aim_dir = enemy_dir
		var cd_mult: float = _get_ai_interval_mult()

		if _solvent_pause_timer > 0.0:
			var side_f: Vector2 = Vector2(-enemy_dir.y, enemy_dir.x) * _strafe_sign
			move_goal_dir = (-enemy_dir * 0.35 + side_f * 0.45).normalized() * 0.55
		elif _ai_react_timer > 0.0:
			move_goal_dir = enemy_dir * 0.22 if dist > 48.0 else Vector2.ZERO
		else:
			match unit_type:
				UnitType.DELPHINIUM:
					if dist >= 80.0 and dist <= 195.0 and _ai_special_cd <= 0.0 and special_cd <= 0.0:
						_ai_special_cd = 2.3 * cd_mult
						_start_special_attack(enemy_dir)
					elif dist <= 38.0 and _ai_melee_cd <= 0.0 and _attack_cd <= 0.0:
						_ai_melee_cd = 0.42 * cd_mult
						_start_primary_attack(enemy_dir, false)
					elif ai_tier == AiTier.VETERAN and dist < 62.0:
						var side_d: Vector2 = Vector2(-enemy_dir.y, enemy_dir.x) * _strafe_sign
						move_goal_dir = (-enemy_dir * 0.40 + side_d * 0.78).normalized()
					elif dist > 32.0:
						move_goal_dir = enemy_dir

				UnitType.ARGENTEA:
					var raw_state: Variant = target.get("_state")
					var leaping: bool = raw_state != null and int(raw_state) == 1
					if ai_tier >= AiTier.FRONTLINE and leaping and dist < 80.0 and _dash_cd <= 0.0 and _dash_time <= 0.0:
						var side: Vector2 = Vector2(-enemy_dir.y, enemy_dir.x)
						_start_dash(side)
					elif dist <= 28.0 and _ai_melee_cd <= 0.0 and _attack_cd <= 0.0:
						_ai_melee_cd = 0.28 * cd_mult
						_start_primary_attack(enemy_dir, _dash_time > 0.0 or _dash_grace_time > 0.0)
					elif dist > 22.0:
						move_goal_dir = enemy_dir

				UnitType.GENISTA:
					if dist >= 95.0 and dist <= 195.0 and _ai_special_cd <= 0.0 and special_cd <= 0.0 and _dash_time <= 0.0:
						_ai_special_cd = 2.7 * cd_mult
						_start_special_attack(enemy_dir)
					elif dist <= 40.0 and _ai_melee_cd <= 0.0 and _attack_cd <= 0.0:
						_ai_melee_cd = 0.55 * cd_mult
						_start_primary_attack(enemy_dir, false)
					elif dist > 160.0:
						move_goal_dir = enemy_dir
					elif ai_tier >= AiTier.FRONTLINE and dist < 78.0 and dist > 44.0:
						move_goal_dir = -enemy_dir * 0.7

				UnitType.CHLOROPHYTUM:
					_strafe_swap_timer -= delta
					if _strafe_swap_timer <= 0.0:
						_strafe_swap_timer = randf_range(1.4, 2.4)
						_strafe_sign = -_strafe_sign
					var perp: Vector2 = Vector2(-enemy_dir.y, enemy_dir.x) * _strafe_sign
					if ai_tier == AiTier.ROOKIE:
						move_goal_dir = enemy_dir * 0.65 if dist > 195.0 else Vector2.ZERO
					elif ai_tier == AiTier.FRONTLINE:
						if dist < 74.0:
							move_goal_dir = -enemy_dir * 0.60
						elif dist > 205.0:
							move_goal_dir = enemy_dir * 0.75
						else:
							move_goal_dir = perp * 0.45
					else:
						if dist < 108.0:
							move_goal_dir = (-enemy_dir * 0.85 + perp * 0.55).normalized()
						elif dist > 205.0:
							move_goal_dir = (enemy_dir * 0.80 + perp * 0.45).normalized()
						else:
							move_goal_dir = perp * 0.90
					if not overheated and heat < 82.0 and dist <= 245.0:
						if _ai_special_cd <= 0.0 and special_cd <= 0.0 and heat < 64.0 and dist >= 95.0:
							_ai_special_cd = 2.4 * cd_mult
							_start_special_attack(enemy_dir)
						elif _attack_cd <= 0.0 and _ai_melee_cd <= 0.0:
							_ai_melee_cd = 0.18 * cd_mult
							_fire_chlorophytum_blaster(enemy_dir, false)

	if guard_post_active:
		if global_position.y < -194.0 and move_goal_dir.y < 0.0:
			move_goal_dir.y = 0.25
		if dist_to_anchor > guard_leash_radius * 0.82:
			move_goal_dir += (guard_anchor - global_position).normalized() * 0.75

	# Soft separation from sibling Squad 13 units so they never stack.
	var sep: Vector2 = _ally_separation()
	var combined: Vector2 = move_goal_dir + sep * 0.85
	var final_dir: Vector2 = combined.normalized() if combined.length() > 0.08 else Vector2.ZERO
	_apply_locomotion(delta, final_dir)


func _ally_separation() -> Vector2:
	var push: Vector2 = Vector2.ZERO
	if get_tree() == null:
		return push
	for node: Node in get_tree().get_nodes_in_group("squad_franxx"):
		if node == self or not is_instance_valid(node):
			continue
		var other: Node2D = node as Node2D
		if other == null:
			continue
		var diff: Vector2 = global_position - other.global_position
		var d: float = diff.length()
		if d > 0.5 and d < 38.0:
			push += (diff / d) * ((38.0 - d) / 38.0)
	return push


func _find_nearest_enemy(origin: Vector2, max_range: float) -> CharacterBody2D:
	var host: Node = get_parent()
	if host == null:
		return null
	var best: CharacterBody2D = null
	var best_sq: float = max_range * max_range
	for child: Node in host.get_children():
		if child == self or child.is_queued_for_deletion():
			continue
		var body: CharacterBody2D = child as CharacterBody2D
		if body == null or body.collision_layer != 4 or not body.has_method("take_hit"):
			continue
		var d_sq: float = origin.distance_squared_to(body.global_position)
		if d_sq < best_sq:
			best_sq = d_sq
			best = body
	return best


func _apply_locomotion(delta: float, input_dir: Vector2) -> void:
	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * dash_speed
		_ghost_time -= delta
		if _ghost_time <= 0.0:
			_spawn_ghost()
			_ghost_time = 0.032
		if _dash_time <= 0.0:
			_end_dash()
	elif _lunge_time > 0.0:
		_lunge_time = maxf(_lunge_time - delta, 0.0)
		velocity = velocity.move_toward(Vector2.ZERO, 1650.0 * delta)
	else:
		var rate: float = 1400.0 if input_dir != Vector2.ZERO else 1800.0
		var eff_speed: float = move_speed if is_player_controlled else (move_speed * _get_ai_move_mult())
		velocity = velocity.move_toward(input_dir * eff_speed, rate * delta)


func _start_dash(dir: Vector2) -> void:
	_dash_dir = dir
	_dash_time = 0.14 if unit_type == UnitType.ARGENTEA else 0.15
	_iframe_time = 0.21 if unit_type == UnitType.ARGENTEA else 0.20
	_dash_cd = dash_cooldown
	_lunge_time = 0.0
	_ghost_time = 0.0
	invulnerable = true
	collision_mask = MASK_DASH
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	visual.scale = Vector2(1.24, 0.78)
	_motion_tween = create_tween()
	_motion_tween.tween_property(visual, "scale", Vector2(0.93, 1.07), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "scale", Vector2.ONE, 0.09)


func _end_dash() -> void:
	_dash_time = 0.0
	_dash_grace_time = 0.11
	collision_mask = MASK_NORMAL if is_player_controlled else MASK_AI
	velocity = _dash_dir * move_speed


func _spawn_ghost() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.hframes = 4
	ghost.vframes = 1
	ghost.frame = sprite.frame
	ghost.centered = false
	ghost.offset = sprite.offset
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.global_transform = sprite.global_transform
	ghost.modulate = Color(signature_color.r, signature_color.g, signature_color.b, 0.65)
	host.add_child(ghost)
	var gt: Tween = ghost.create_tween()
	gt.tween_property(ghost, "modulate:a", 0.0, 0.20)
	gt.tween_callback(ghost.queue_free)


func _start_primary_attack(aim: Vector2, is_dash_attack: bool) -> void:
	_hit_this_swing.clear()
	attack_pivot.rotation = aim.angle()

	var hit_w: float = 38.0
	var hit_h: float = 20.0
	var lunge_spd: float = 145.0
	var atk_dur: float = 0.13
	var s_kind: String = "delph_1"
	var squash_in: Vector2 = Vector2(0.92, 1.08)
	var squash_out: Vector2 = Vector2(1.16, 0.87)

	match unit_type:
		UnitType.DELPHINIUM:
			_combo_reset_timer = 0.75
			_combo_step = (_combo_step % 3) + 1
			if _combo_step == 1:
				_attack_damage = 12
				_attack_is_heavy = is_dash_attack
				_attack_cd = 0.21
				hit_w = 38.0
				hit_h = 20.0
				lunge_spd = 145.0
				s_kind = "delph_1"
			elif _combo_step == 2:
				_attack_damage = 13
				_attack_is_heavy = is_dash_attack
				_attack_cd = 0.21
				hit_w = 38.0
				hit_h = 20.0
				lunge_spd = 155.0
				s_kind = "delph_2"
				squash_out = Vector2(1.14, 0.88)
			else:
				_attack_damage = 18
				_attack_is_heavy = true
				_attack_cd = 0.32
				hit_w = 46.0
				hit_h = 22.0
				lunge_spd = 185.0
				atk_dur = 0.15
				s_kind = "delph_3"
				squash_out = Vector2(1.22, 0.82)
			thrust_sfx.pitch_scale = randf_range(0.96, 1.12)

		UnitType.ARGENTEA:
			_argentea_slash_idx = (_argentea_slash_idx + 1) % 4
			var is_finisher: bool = _argentea_slash_idx == 0 or is_dash_attack
			_attack_damage = 16 if is_finisher else 10
			_attack_is_heavy = is_finisher
			_attack_cd = 0.15
			atk_dur = 0.11
			hit_w = 28.0
			hit_h = 20.0
			lunge_spd = 155.0 if is_finisher else 135.0
			s_kind = "arg_x" if is_finisher else ("arg_l" if _argentea_slash_idx % 2 == 1 else "arg_r")
			squash_out = Vector2(1.18, 0.84)
			thrust_sfx.pitch_scale = randf_range(1.24, 1.42)

		UnitType.GENISTA:
			_attack_damage = 16
			_attack_is_heavy = is_dash_attack
			_attack_cd = 0.36
			atk_dur = 0.15
			hit_w = 42.0
			hit_h = 16.0
			lunge_spd = 110.0
			s_kind = "gen_bayonet"
			squash_out = Vector2(1.15, 0.87)
			thrust_sfx.pitch_scale = randf_range(0.76, 0.88)

	_attack_time = atk_dur
	var rect: RectangleShape2D = attack_shape.shape as RectangleShape2D
	if rect != null:
		rect.size = Vector2(hit_w, hit_h)
	attack_shape.position = Vector2(6.0 + hit_w * 0.5, 0.0)

	if _dash_time <= 0.0:
		velocity = aim * lunge_spd
		_lunge_time = 0.085

	if is_player_controlled:
		thrust_sfx.play()

	_play_melee_motion(aim, squash_in, squash_out, 5.0 if _attack_is_heavy else 3.5)
	_play_slash_fx(s_kind, atk_dur + 0.04)


func _play_melee_motion(aim: Vector2, squash_in: Vector2, squash_out: Vector2, nudge: float) -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	_motion_tween = create_tween()
	_motion_tween.set_parallel(true)
	_motion_tween.tween_property(visual, "position:x", -aim.x * 2.0, 0.025)
	_motion_tween.tween_property(visual, "scale", squash_in, 0.025)
	_motion_tween.chain().set_parallel(true)
	_motion_tween.tween_property(visual, "position:x", aim.x * nudge, 0.045).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "scale", squash_out, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.chain().set_parallel(true)
	_motion_tween.tween_property(visual, "position:x", 0.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.chain().set_parallel(false)


func _play_slash_fx(kind: String, duration: float) -> void:
	_slash_kind = kind
	_slash_prog = 0.0
	_slash_alpha = 1.0
	_slash_flash = true
	if _slash_tween != null and _slash_tween.is_valid():
		_slash_tween.kill()
	_slash_tween = create_tween()
	_slash_tween.tween_method(func(val: float) -> void:
		_slash_prog = val
		_slash_flash = val < 0.28
		_slash_alpha = clampf(1.0 - maxf(val - 0.35, 0.0) / 0.65, 0.0, 1.0)
		slash_fx.queue_redraw()
	, 0.0, 1.0, duration)
	_slash_tween.tween_callback(func() -> void:
		_slash_kind = ""
		_slash_alpha = 0.0
		slash_fx.queue_redraw()
	)


func _start_special_attack(aim: Vector2) -> void:
	if not has_ranged:
		return
	if unit_type == UnitType.DELPHINIUM:
		special_cd = special_cooldown_max
		attack_pivot.rotation = aim.angle()
		_play_melee_motion(aim, Vector2(0.94, 1.06), Vector2(1.12, 0.90), 3.0)
		if is_player_controlled:
			thrust_sfx.pitch_scale = randf_range(1.25, 1.38)
			thrust_sfx.play()
		_spawn_projectile(aim, 490.0, 215.0, 15, 10.0, false)
	elif unit_type == UnitType.GENISTA:
		special_cd = special_cooldown_max
		_anchoring = true
		_anchor_timer = 0.22
		_anchor_aim = aim
		_anchor_charge = 0.0
		attack_pivot.rotation = aim.angle()
		velocity = Vector2.ZERO
		if is_player_controlled:
			thrust_sfx.pitch_scale = 0.58
			thrust_sfx.play()
		select_ring.queue_redraw()
		slash_fx.queue_redraw()
	elif unit_type == UnitType.CHLOROPHYTUM:
		if overheated:
			return
		special_cd = special_cooldown_max
		_fire_chlorophytum_blaster(aim, true)


func _update_chlorophytum_heat(delta: float) -> void:
	if overheated:
		_vent_timer = maxf(_vent_timer - delta, 0.0)
		heat = clampf((_vent_timer / CHLORO_VENT_DURATION) * max_heat, 0.0, max_heat)
		_vent_fx_accum += delta
		if _vent_fx_accum >= 0.10:
			_vent_fx_accum = 0.0
			_spawn_vent_puff()
		select_ring.queue_redraw()
		if _vent_timer <= 0.0:
			overheated = false
			heat = 0.0
			sprite.modulate = Color.WHITE
	else:
		_heat_cool_delay = maxf(_heat_cool_delay - delta, 0.0)
		if _heat_cool_delay <= 0.0 and heat > 0.0:
			heat = maxf(heat - CHLORO_COOL_RATE * delta, 0.0)


func _fire_chlorophytum_blaster(aim: Vector2, is_dual_burst: bool) -> void:
	attack_pivot.rotation = aim.angle()
	_heat_cool_delay = CHLORO_COOL_DELAY
	var perp: Vector2 = Vector2(-aim.y, aim.x)
	if is_dual_burst:
		_attack_cd = 0.18
		_spawn_chloro_beam(aim, perp * 8.0, 11)
		_spawn_chloro_beam(aim, -perp * 8.0, 11)
		_add_chlorophytum_heat(CHLORO_HEAT_PER_BURST)
		if is_player_controlled:
			thrust_sfx.pitch_scale = randf_range(1.18, 1.32)
			thrust_sfx.play()
		_play_slash_fx("chloro_burst", 0.13)
	else:
		_attack_cd = 0.125
		_wing_side = 1 if _wing_side <= 0 else -1
		_spawn_chloro_beam(aim, perp * (7.0 * float(_wing_side)), 9)
		_add_chlorophytum_heat(CHLORO_HEAT_PER_SHOT)
		if is_player_controlled:
			thrust_sfx.pitch_scale = randf_range(1.38, 1.56)
			thrust_sfx.play()
		_play_slash_fx("chloro_l" if _wing_side < 0 else "chloro_r", 0.09)
	# Keep kiting mobility crisp: brief scale kick only, no forward lunge lock.
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	visual.scale = Vector2(0.94, 1.06)
	_motion_tween = create_tween()
	_motion_tween.tween_property(visual, "scale", Vector2.ONE, 0.07)


func _add_chlorophytum_heat(amount: float) -> void:
	heat = minf(heat + amount, max_heat)
	if heat >= max_heat and not overheated:
		overheated = true
		_vent_timer = CHLORO_VENT_DURATION
		_vent_fx_accum = 0.0
		if is_player_controlled:
			thrust_sfx.pitch_scale = 0.66
			thrust_sfx.play()
		_flash_tint(COLOR_VENT_CYAN, 0.28)
		_spawn_status_popup("OVERHEAT!", Color("#FF6B6B"))
		_spawn_vent_puff()


func _spawn_status_popup(text_val: String, col: Color) -> void:
	var label: Label = Label.new()
	label.z_index = 6
	label.text = text_val
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.10, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(64, 12)
	label.position = Vector2(-32, -58)
	label.modulate = col
	add_child(label)
	var t: Tween = label.create_tween().set_parallel(true)
	t.tween_property(label, "position:y", -72.0, 0.55)
	t.tween_property(label, "modulate:a", 0.0, 0.55)
	t.chain().set_parallel(false)
	t.tween_callback(label.queue_free)


func _spawn_vent_puff() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	for sx: float in [-10.0, 10.0]:
		var puff: Polygon2D = Polygon2D.new()
		puff.add_to_group("franxx_projectile")
		puff.z_index = 4
		puff.position = global_position + Vector2(sx, -26.0)
		puff.color = Color(COLOR_VENT_CYAN.r, COLOR_VENT_CYAN.g, COLOR_VENT_CYAN.b, 0.85)
		puff.polygon = PackedVector2Array([
			Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)
		])
		host.add_child(puff)
		var pt: Tween = puff.create_tween().set_parallel(true)
		pt.tween_property(puff, "position", puff.position + Vector2(sx * 1.1, -18.0), 0.24)
		pt.tween_property(puff, "scale", Vector2(1.8, 1.8), 0.24)
		pt.tween_property(puff, "modulate:a", 0.0, 0.24)
		pt.chain().set_parallel(false)
		pt.tween_callback(puff.queue_free)


func _spawn_chloro_beam(dir: Vector2, lateral_offset: Vector2, base_damage: int) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var start_pos: Vector2 = attack_pivot.global_position + dir * 16.0 + lateral_offset
	var max_range: float = 255.0
	var speed: float = 650.0
	var proj: Node2D = Node2D.new()
	proj.add_to_group("franxx_projectile")
	proj.z_index = 3
	proj.position = start_pos
	proj.rotation = dir.angle()

	var outer: Polygon2D = Polygon2D.new()
	outer.color = COLOR_VIOLET_BEAM
	outer.polygon = PackedVector2Array([
		Vector2(-10, -2), Vector2(5, -3), Vector2(13, 0), Vector2(5, 3), Vector2(-10, 2)
	])
	var rim: Polygon2D = Polygon2D.new()
	rim.color = COLOR_MAGMA_BOLT
	rim.polygon = PackedVector2Array([
		Vector2(-6, -1), Vector2(4, -2), Vector2(10, 0), Vector2(4, 2), Vector2(-6, 1)
	])
	var core: Polygon2D = Polygon2D.new()
	core.color = Color("#FFF8F0")
	core.polygon = PackedVector2Array([
		Vector2(-3, -1), Vector2(5, -1), Vector2(8, 0), Vector2(5, 1), Vector2(-3, 1)
	])
	proj.add_child(outer)
	proj.add_child(rim)
	proj.add_child(core)
	host.add_child(proj)

	var done: Array[bool] = [false]
	var fired_by_ai: bool = not is_player_controlled
	var travel_time: float = max_range / speed
	var tw: Tween = proj.create_tween()
	tw.tween_method(func(progress: float) -> void:
		if done[0] or not is_instance_valid(proj):
			return
		var cur_pos: Vector2 = start_pos + dir * (max_range * progress)
		proj.position = cur_pos
		var target: Node2D = _query_projectile_hit(cur_pos, 10.0)
		if target != null:
			done[0] = true
			_deal_ai_safe_hit(target, dir, base_damage, false, fired_by_ai)
			if is_player_controlled:
				hit_sfx.pitch_scale = randf_range(1.12, 1.30)
				hit_sfx.play()
				attack_landed.emit(false)
			_spawn_impact_burst(host, cur_pos, COLOR_VIOLET_BEAM, false)
			tw.kill()
			proj.queue_free()
	, 0.0, 1.0, travel_time)
	tw.tween_callback(func() -> void:
		if not done[0] and is_instance_valid(proj):
			proj.queue_free()
	)


func _process_anchor(delta: float) -> void:
	velocity = Vector2.ZERO
	_anchor_timer -= delta
	_anchor_charge = clampf(1.0 - _anchor_timer / 0.22, 0.0, 1.0)
	attack_pivot.rotation = _anchor_aim.angle()
	slash_fx.queue_redraw()
	if _anchor_timer <= 0.0:
		_anchoring = false
		_anchor_charge = 0.0
		_fire_genista_cannon()
		select_ring.queue_redraw()
		slash_fx.queue_redraw()


func _cancel_anchor() -> void:
	_anchoring = false
	_anchor_timer = 0.0
	_anchor_charge = 0.0
	select_ring.queue_redraw()
	slash_fx.queue_redraw()


func _fire_genista_cannon() -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	visual.position.x = -_anchor_aim.x * 4.0
	visual.scale = Vector2(0.86, 1.14)
	_motion_tween = create_tween()
	_motion_tween.set_parallel(true)
	_motion_tween.tween_property(visual, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion_tween.chain().set_parallel(false)

	if is_player_controlled:
		hit_sfx.pitch_scale = 0.62
		hit_sfx.play()
		attack_landed.emit(true)

	_spawn_projectile(_anchor_aim, 620.0, 295.0, 26, 20.0, true)


func _spawn_projectile(dir: Vector2, speed: float, max_range: float, base_damage: int, hit_radius: float, is_heavy_shell: bool) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var start_pos: Vector2 = attack_pivot.global_position + dir * 18.0
	var proj: Node2D = Node2D.new()
	proj.add_to_group("franxx_projectile")
	proj.z_index = 3
	proj.position = start_pos
	proj.rotation = dir.angle()

	if is_heavy_shell:
		var outer: Polygon2D = Polygon2D.new()
		outer.color = COLOR_YELLOW_SHELL
		outer.polygon = PackedVector2Array([
			Vector2(-10, -4), Vector2(6, -5), Vector2(14, 0), Vector2(6, 5), Vector2(-10, 4)
		])
		var inner: Polygon2D = Polygon2D.new()
		inner.color = COLOR_YELLOW_CORE
		inner.polygon = PackedVector2Array([
			Vector2(-6, -2), Vector2(6, -2), Vector2(11, 0), Vector2(6, 2), Vector2(-6, 2)
		])
		proj.add_child(outer)
		proj.add_child(inner)
	else:
		var outer_s: Polygon2D = Polygon2D.new()
		outer_s.color = COLOR_ORANGE_OUTER
		outer_s.polygon = PackedVector2Array([
			Vector2(-9, -2), Vector2(4, -3), Vector2(11, 0), Vector2(4, 3), Vector2(-9, 2)
		])
		var inner_s: Polygon2D = Polygon2D.new()
		inner_s.color = COLOR_ORANGE_CORE
		inner_s.polygon = PackedVector2Array([
			Vector2(-5, -1), Vector2(4, -1), Vector2(8, 0), Vector2(4, 1), Vector2(-5, 1)
		])
		proj.add_child(outer_s)
		proj.add_child(inner_s)

	host.add_child(proj)

	# Heavy yellow shell leaves a crisp fading energy wake Line2D.
	var wake: Line2D = null
	if is_heavy_shell:
		wake = Line2D.new()
		wake.add_to_group("franxx_projectile")
		wake.z_index = 2
		wake.width = 4.0
		wake.default_color = Color(1.0, 0.88, 0.20, 0.72)
		wake.points = PackedVector2Array([start_pos, start_pos])
		host.add_child(wake)

	var done: Array[bool] = [false]
	var fired_by_ai: bool = not is_player_controlled
	var travel_time: float = max_range / maxf(speed, 1.0)
	var tw: Tween = proj.create_tween()
	tw.tween_method(func(progress: float) -> void:
		if done[0] or not is_instance_valid(proj):
			return
		var cur_pos: Vector2 = start_pos + dir * (max_range * progress)
		proj.position = cur_pos
		if wake != null and is_instance_valid(wake):
			var tail_pos: Vector2 = start_pos + dir * maxf(max_range * progress - 74.0, 0.0)
			wake.points = PackedVector2Array([tail_pos, cur_pos])

		var target: Node2D = _query_projectile_hit(cur_pos, hit_radius)
		if target != null:
			done[0] = true
			var final_dmg: int = base_damage
			if is_heavy_shell:
				var raw_exp: Variant = target.get("_core_exposed")
				if raw_exp == null or not bool(raw_exp):
					final_dmg += 12
			_deal_ai_safe_hit(target, dir, final_dmg, is_heavy_shell, fired_by_ai)
			if is_player_controlled:
				hit_sfx.pitch_scale = 0.82 if is_heavy_shell else randf_range(0.95, 1.12)
				hit_sfx.play()
				attack_landed.emit(is_heavy_shell)
			_spawn_impact_burst(host, cur_pos, COLOR_YELLOW_SHELL if is_heavy_shell else COLOR_ORANGE_OUTER, is_heavy_shell)
			tw.kill()
			if wake != null and is_instance_valid(wake):
				_fade_wake(wake)
			proj.queue_free()
	, 0.0, 1.0, travel_time)
	tw.tween_callback(func() -> void:
		if wake != null and is_instance_valid(wake):
			_fade_wake(wake)
		if not done[0] and is_instance_valid(proj):
			proj.queue_free()
	)


func _fade_wake(wake: Line2D) -> void:
	var wt: Tween = wake.create_tween()
	wt.tween_property(wake, "modulate:a", 0.0, 0.16)
	wt.tween_callback(wake.queue_free)


func _query_projectile_hit(world_pos: Vector2, radius: float) -> Node2D:
	_proj_query_shape.radius = radius
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = _proj_query_shape
	query.transform = Transform2D(0.0, world_pos)
	query.collision_mask = 4
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(query, 4)
	for hit_dict: Dictionary in hits:
		var area: Area2D = hit_dict.get("collider") as Area2D
		if area == null or not area.monitorable:
			continue
		var target: Node2D = area.get_parent() as Node2D
		if target != null and target.has_method("take_hit"):
			return target
	return null


func _spawn_impact_burst(host: Node, world_pos: Vector2, color_val: Color, big: bool) -> void:
	if not is_instance_valid(host):
		return
	var burst: Node2D = Node2D.new()
	burst.add_to_group("franxx_projectile")
	burst.z_index = 4
	burst.position = world_pos.round()
	host.add_child(burst)

	var ring: Line2D = Line2D.new()
	ring.width = 2.5 if big else 1.5
	ring.default_color = color_val
	ring.closed = true
	var r_base: float = 10.0 if big else 6.0
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(12):
		var a: float = (TAU / 12.0) * float(i)
		pts.append(Vector2(cos(a) * r_base, sin(a) * r_base))
	ring.points = pts
	burst.add_child(ring)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = Color.WHITE
	var fs: float = 7.0 if big else 4.0
	flash.polygon = PackedVector2Array([
		Vector2(0, -fs), Vector2(fs, 0), Vector2(0, fs), Vector2(-fs, 0)
	])
	burst.add_child(flash)

	var bt: Tween = burst.create_tween().set_parallel(true)
	var target_sc: float = 2.8 if big else 2.0
	bt.tween_property(ring, "scale", Vector2(target_sc, target_sc), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring, "modulate:a", 0.0, 0.22)
	bt.tween_property(flash, "scale", Vector2(1.5, 1.5), 0.12)
	bt.tween_property(flash, "modulate:a", 0.0, 0.12)
	bt.chain().set_parallel(false)
	bt.tween_callback(burst.queue_free)


func _check_melee_hits() -> void:
	var landed: int = 0
	var hit_dir: Vector2 = Vector2.from_angle(attack_pivot.rotation)
	for area: Area2D in attack_hitbox.get_overlapping_areas():
		if area in _hit_this_swing:
			continue
		_hit_this_swing.append(area)
		var target: Node = area.get_parent()
		if target != null and target.has_method("take_hit"):
			_deal_ai_safe_hit(target, hit_dir, _attack_damage, _attack_is_heavy, not is_player_controlled)
			landed += 1
	if landed > 0 and is_player_controlled:
		hit_sfx.pitch_scale = randf_range(0.92, 1.10)
		hit_sfx.play()
		attack_landed.emit(_attack_is_heavy)


func _check_hazard_area(area: Area2D) -> void:
	if downed:
		return
	var source: Node2D = area.get_parent() as Node2D
	if not is_instance_valid(source) or source.get("slam_active") != true:
		return
	var src_id: int = source.get_instance_id()
	var id: int = int(source.get("slam_id"))
	if int(_last_slam_ids.get(src_id, -1)) == id:
		return
	_last_slam_ids[src_id] = id

	if is_instance_valid(source) and source.get("is_solvent_puddle") == true and not is_player_controlled:
		if _anchoring:
			_cancel_anchor()
		_solvent_pause_timer = 2.2
		_flash_tint(Color("#5CE1FF"), 0.30)
		_spawn_status_popup("SOLVENT LEAK!", Color("#5CE1FF"))
		if _solvent_callout_cd <= 0.0:
			_solvent_callout_cd = 3.0
			solvent_distracted.emit(self)
		return

	if invulnerable:
		if is_player_controlled:
			_perfect_dodge()
		return
	if _hurt_time > 0.0:
		return

	var raw_dmg: Variant = source.get("current_attack_damage")
	var base_dmg: int = int(raw_dmg) if raw_dmg != null else 12
	var scaled_dmg: int = maxi(roundi(float(base_dmg) * armor_mult), 4)
	if not is_player_controlled:
		scaled_dmg = maxi(roundi(float(scaled_dmg) * 0.35), 2)
		var floor_hp: int = maxi(roundi(float(max_hp) * 0.15), 1)
		hp = maxi(hp - scaled_dmg, floor_hp)
	else:
		hp = maxi(hp - scaled_dmg, 0)

	_hurt_time = hurt_invuln_time
	var offset: Vector2 = global_position - source.global_position
	var dir: Vector2 = offset.normalized() if offset.length() > 0.5 else Vector2.DOWN
	if not _anchoring:
		velocity = dir * (170.0 if unit_type != UnitType.GENISTA else 95.0)
	_flash_tint(Color(1.0, 0.30, 0.30), 0.18)
	hp_changed.emit(self, hp, max_hp)

	if is_player_controlled:
		unit_hit.emit(self, dir)
		if hp <= 0:
			downed = true
			_reboot_timer = 4.5
			_cancel_anchor()
			collision_layer = 0
			collision_mask = MASK_AI
			visual.modulate = Color(0.45, 0.45, 0.55, 0.65)
			unit_downed.emit(self)


func _perfect_dodge() -> void:
	_flash_tint(Color(0.4, 1.0, 1.0), 0.22)
	var label: Label = Label.new()
	label.z_index = 5
	label.text = "DODGE"
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(48, 12)
	label.position = Vector2(-24, -56)
	label.modulate = Color(0.4, 1.0, 1.0)
	add_child(label)
	var t: Tween = label.create_tween().set_parallel(true)
	t.tween_property(label, "position:y", -68.0, 0.38)
	t.tween_property(label, "modulate:a", 0.0, 0.38)
	t.chain().set_parallel(false)
	t.tween_callback(label.queue_free)


func _flash_tint(col: Color, duration: float) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = col
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", Color.WHITE, duration)


func _apply_facing_dir(dir: int) -> void:
	if dir == _facing_dir:
		return
	_facing_dir = dir
	sprite.frame = dir
	if _frame_offsets.size() == 4:
		sprite.offset = _frame_offsets[dir]


func _facing_frame(dir: Vector2) -> int:
	if absf(dir.x) >= absf(dir.y):
		return 1 if dir.x < 0.0 else 2
	return 3 if dir.y < 0.0 else 0


func _animate_walk(delta: float, moving: bool) -> void:
	if moving and _dash_time <= 0.0:
		var bob_speed: float = 17.0 if unit_type == UnitType.ARGENTEA else (10.5 if unit_type == UnitType.GENISTA else 13.5)
		_walk_time += delta * bob_speed
		visual.position.y = -roundf(absf(sin(_walk_time)) * 2.0)
		visual.rotation = sin(_walk_time) * deg_to_rad(4.2 if unit_type == UnitType.ARGENTEA else 3.0)
	else:
		_walk_time = 0.0
		visual.position.y = 0.0
		if _dash_time > 0.0:
			visual.rotation = lerp_angle(visual.rotation, clampf(_dash_dir.x, -1.0, 1.0) * deg_to_rad(10.0), minf(delta * 24.0, 1.0))
		else:
			visual.rotation = lerp_angle(visual.rotation, 0.0, minf(delta * 20.0, 1.0))


func _draw_select_ring() -> void:
	if _kneeling_shock:
		return
	select_ring.draw_set_transform(Vector2(0.0, 1.0), 0.0, Vector2(1.0, 0.56))
	if is_player_controlled:
		var pulse: float = 0.72 + 0.28 * sin(_ring_pulse_t * 6.0)
		var ring_col: Color = Color(signature_color.r, signature_color.g, signature_color.b, 0.85 * pulse)
		select_ring.draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, ring_col, 1.5)
	else:
		var dim_col: Color = Color(signature_color.r, signature_color.g, signature_color.b, 0.28)
		select_ring.draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 18, dim_col, 1.0)
	select_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Genista Anchor Siege Mode foot-claw brackets.
	if _anchoring:
		var col_a: Color = COLOR_YELLOW_SHELL
		select_ring.draw_rect(Rect2(-15.0, -4.0, 5.0, 8.0), col_a)
		select_ring.draw_rect(Rect2(10.0, -4.0, 5.0, 8.0), col_a)
		select_ring.draw_rect(Rect2(-17.0, 2.0, 7.0, 2.0), Color.WHITE)
		select_ring.draw_rect(Rect2(10.0, 2.0, 7.0, 2.0), Color.WHITE)

	if overheated:
		var vent_col: Color = Color(COLOR_VENT_CYAN.r, COLOR_VENT_CYAN.g, COLOR_VENT_CYAN.b, 0.72)
		select_ring.draw_line(Vector2(-12.0, -24.0), Vector2(-20.0, -30.0), vent_col, 2.0)
		select_ring.draw_line(Vector2(12.0, -24.0), Vector2(20.0, -30.0), vent_col, 2.0)


func _draw_slash_fx() -> void:
	# Genista cannon muzzle charge sphere while anchoring.
	if _anchoring:
		var r: float = 3.0 + _anchor_charge * 8.0
		slash_fx.draw_circle(Vector2(20.0, 0.0), r, Color(1.0, 0.84, 0.0, 0.55 + 0.35 * _anchor_charge))
		slash_fx.draw_circle(Vector2(20.0, 0.0), r * 0.5, Color(1.0, 1.0, 0.92, 0.95))
		return

	if _slash_kind == "" or _slash_alpha <= 0.01:
		return

	var outer_c: Color = Color.WHITE if _slash_flash else Color(COLOR_ORANGE_OUTER.r, COLOR_ORANGE_OUTER.g, COLOR_ORANGE_OUTER.b, _slash_alpha)
	var inner_c: Color = Color(COLOR_ORANGE_CORE.r, COLOR_ORANGE_CORE.g, COLOR_ORANGE_CORE.b, _slash_alpha)

	match _slash_kind:
		"delph_1":
			_draw_arc_slash(-52.0, 52.0, 26.0, 34.0, outer_c, inner_c)
		"delph_2":
			_draw_arc_slash(52.0, -52.0, 26.0, 34.0, outer_c, inner_c)
		"delph_3":
			var reach: float = 28.0 + _slash_prog * 22.0
			slash_fx.draw_colored_polygon(PackedVector2Array([Vector2(6, -6), Vector2(reach, -1), Vector2(reach + 10, 0), Vector2(reach, 1), Vector2(6, 6), Vector2(14, 0)]), outer_c)
			slash_fx.draw_colored_polygon(PackedVector2Array([Vector2(10, -2), Vector2(reach + 6, 0), Vector2(10, 2)]), inner_c)
			slash_fx.draw_line(Vector2(10, -13), Vector2(36, 13), outer_c, 3.0, false)
			slash_fx.draw_line(Vector2(10, 13), Vector2(36, -13), outer_c, 3.0, false)
		"arg_l", "arg_r":
			var s: float = -1.0 if _slash_kind == "arg_l" else 1.0
			var c_out: Color = Color.WHITE if _slash_flash else Color(COLOR_CLAW_OUTER.r, COLOR_CLAW_OUTER.g, COLOR_CLAW_OUTER.b, _slash_alpha)
			var c_in: Color = Color(COLOR_CLAW_CORE.r, COLOR_CLAW_CORE.g, COLOR_CLAW_CORE.b, _slash_alpha)
			for i: int in range(-1, 2):
				var oy: float = float(i) * 5.0
				var x0: float = 8.0 + _slash_prog * 4.0
				var x1: float = 28.0 + _slash_prog * 6.0
				slash_fx.draw_line(Vector2(x0, oy - s * 8.0), Vector2(x1, oy + s * 8.0), c_out, 3.0, false)
				slash_fx.draw_line(Vector2(x0 + 2.0, oy - s * 6.0), Vector2(x1 - 2.0, oy + s * 6.0), c_in, 1.0, false)
		"arg_x":
			var x_out: Color = Color.WHITE if _slash_flash else Color(COLOR_CLAW_OUTER.r, COLOR_CLAW_OUTER.g, COLOR_CLAW_OUTER.b, _slash_alpha)
			var x_in: Color = Color(COLOR_CLAW_CORE.r, COLOR_CLAW_CORE.g, COLOR_CLAW_CORE.b, _slash_alpha)
			slash_fx.draw_line(Vector2(8, -14), Vector2(34, 14), x_out, 4.0, false)
			slash_fx.draw_line(Vector2(8, 14), Vector2(34, -14), x_out, 4.0, false)
			slash_fx.draw_line(Vector2(10, -12), Vector2(32, 12), x_in, 1.5, false)
			slash_fx.draw_line(Vector2(10, 12), Vector2(32, -12), x_in, 1.5, false)
		"gen_bayonet":
			var len_b: float = 26.0 + _slash_prog * 22.0
			slash_fx.draw_colored_polygon(PackedVector2Array([Vector2(8, -5), Vector2(len_b, -3), Vector2(len_b + 10, 0), Vector2(len_b, 3), Vector2(8, 5), Vector2(14, 0)]), outer_c)
			slash_fx.draw_colored_polygon(PackedVector2Array([Vector2(12, -2), Vector2(len_b + 6, 0), Vector2(12, 2)]), inner_c)
		"chloro_l", "chloro_r":
			var oy_c: float = -7.0 if _slash_kind == "chloro_l" else 7.0
			var c_vio: Color = Color.WHITE if _slash_flash else Color(COLOR_VIOLET_BEAM.r, COLOR_VIOLET_BEAM.g, COLOR_VIOLET_BEAM.b, _slash_alpha)
			slash_fx.draw_circle(Vector2(15.0, oy_c), 4.5, c_vio)
			slash_fx.draw_line(Vector2(14.0, oy_c), Vector2(26.0, oy_c), Color(COLOR_MAGMA_BOLT.r, COLOR_MAGMA_BOLT.g, COLOR_MAGMA_BOLT.b, _slash_alpha), 2.0)
		"chloro_burst":
			var cb_col: Color = Color.WHITE if _slash_flash else Color(COLOR_VIOLET_BEAM.r, COLOR_VIOLET_BEAM.g, COLOR_VIOLET_BEAM.b, _slash_alpha)
			for oy_b: float in [-8.0, 8.0]:
				slash_fx.draw_circle(Vector2(16.0, oy_b), 5.5, cb_col)
				slash_fx.draw_line(Vector2(14.0, oy_b), Vector2(30.0, oy_b), Color(COLOR_MAGMA_BOLT.r, COLOR_MAGMA_BOLT.g, COLOR_MAGMA_BOLT.b, _slash_alpha), 2.5)


func _draw_arc_slash(deg_start: float, deg_end: float, r_in: float, r_out: float, outer_c: Color, inner_c: Color) -> void:
	var sweep: float = clampf(_slash_prog * 1.4, 0.25, 1.0)
	var a0: float = deg_to_rad(deg_start)
	var a1: float = lerpf(a0, deg_to_rad(deg_end), sweep)
	var mid_r: float = (r_in + r_out) * 0.5
	slash_fx.draw_arc(Vector2(4.0, 0.0), mid_r, minf(a0, a1), maxf(a0, a1), 14, outer_c, r_out - r_in)
	slash_fx.draw_arc(Vector2(4.0, 0.0), mid_r, minf(a0, a1), maxf(a0, a1), 14, inner_c, 2.0)


static func resolve_tier_for_campaign_stage(stage_val: int) -> int:
	if stage_val <= 2:
		return AiTier.ROOKIE
	if stage_val == 3:
		return AiTier.FRONTLINE
	return AiTier.VETERAN


func set_ai_tier(tier_val: int) -> void:
	ai_tier = clampi(tier_val, AiTier.ROOKIE, AiTier.VETERAN)
	_ai_tier_locked = true


func pause_ai_for_solvent_distraction(duration: float) -> void:
	if is_player_controlled or downed:
		return
	_distraction_pause_timer = maxf(_distraction_pause_timer, duration)
	_solvent_pause_timer = 0.0
	_attack_time = 0.0
	_dash_time = 0.0
	_lunge_time = 0.0
	if _anchoring:
		_cancel_anchor()
	_slash_kind = ""
	_slash_alpha = 0.0
	slash_fx.queue_redraw()
	velocity = Vector2.ZERO


func auto_resolve_ai_tier() -> void:
	if not _ai_tier_locked:
		ai_tier = resolve_tier_for_campaign_stage(GameState.campaign_stage)


func _get_ai_interval_mult() -> float:
	if ai_tier == AiTier.ROOKIE:
		return 1.75
	if ai_tier == AiTier.FRONTLINE:
		return 1.25
	return 1.0


func _get_ai_damage_mult() -> float:
	if ai_tier == AiTier.ROOKIE:
		return 0.55
	if ai_tier == AiTier.FRONTLINE:
		return 0.80
	return 1.0


func _get_ai_move_mult() -> float:
	if ai_tier == AiTier.ROOKIE:
		return 0.82
	return 1.0


func _roll_ai_reaction_pause() -> float:
	if ai_tier == AiTier.ROOKIE:
		return randf_range(0.60, 0.80)
	if ai_tier == AiTier.FRONTLINE:
		return 0.25
	return 0.0


func _deal_ai_safe_hit(target: Node, hit_dir: Vector2, dmg: int, is_heavy: bool, from_ai: bool = false) -> void:
	var final_dmg: int = dmg
	if from_ai:
		final_dmg = maxi(roundi(float(final_dmg) * _get_ai_damage_mult()), 1)
	if ai_cap_nonlethal_on_heavy and from_ai and target.is_in_group("heavy_enemy"):
		var boss_dmg: int = maxi(roundi(float(final_dmg) * 0.35), 2)
		var raw_hp: Variant = target.get("_hp")
		if raw_hp != null:
			var cur_hp: int = int(raw_hp)
			if cur_hp <= 1:
				return
			final_dmg = mini(boss_dmg, cur_hp - 1)
		else:
			final_dmg = boss_dmg
	target.call("take_hit", hit_dir, final_dmg, is_heavy)


func set_combat_paused(paused: bool) -> void:
	_combat_paused = paused
	_attack_time = 0.0
	_dash_time = 0.0
	_lunge_time = 0.0
	if _anchoring:
		_cancel_anchor()
	_slash_kind = ""
	_slash_alpha = 0.0
	slash_fx.queue_redraw()
	velocity = Vector2.ZERO
	invulnerable = paused
	if not paused and not _kneeling_shock:
		visual.position = Vector2.ZERO
		visual.rotation = 0.0
		visual.scale = Vector2.ONE
		sprite.modulate = Color.WHITE
	select_ring.queue_redraw()


func enter_shock_kneel(face_toward_world: Vector2) -> void:
	set_combat_paused(true)
	_kneeling_shock = true
	var to_focus: Vector2 = face_toward_world - global_position
	if to_focus.length() > 1.0:
		_apply_facing_dir(_facing_frame(to_focus))
	var tilt_sign: float = 1.0 if to_focus.x >= 0.0 else -1.0
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_motion_tween = create_tween().set_parallel(true)
	_motion_tween.tween_property(visual, "scale", Vector2(1.08, 0.78), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "rotation", deg_to_rad(7.5 * tilt_sign), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "position", Vector2(0.0, 2.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(sprite, "modulate", Color(0.36, 0.38, 0.44, 1.0), 0.22)
	_motion_tween.chain().set_parallel(false)
	select_ring.queue_redraw()


func stand_from_kneel() -> void:
	_kneeling_shock = false
	_combat_paused = false
	invulnerable = false
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(1.5, 1.9, 2.3, 1.0)
	_motion_tween = create_tween().set_parallel(true)
	_motion_tween.tween_property(visual, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "rotation", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(visual, "position", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion_tween.tween_property(sprite, "modulate", Color.WHITE, 0.30)
	_motion_tween.chain().set_parallel(false)
	select_ring.queue_redraw()
