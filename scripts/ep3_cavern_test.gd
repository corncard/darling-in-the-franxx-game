extends Node2D

enum MissionPhase { HOLDOUT, AMBUSH_INTRO, AMBUSH, CLIMAX, COMPLETE }

const ARENA_RECT: Rect2 = Rect2(-480.0, -290.0, 960.0, 580.0)
const FLOOR_BASE: Color = Color("#16121A")
const FLOOR_ALT: Color = Color("#1F1924")
const FLOOR_SHELF: Color = Color("#28202D")
const WALL_DARK: Color = Color("#0D0A10")
const WALL_FACE: Color = Color("#18131E")
const WALL_RIM: Color = Color("#3F2A26")
const STEEL_DARK: Color = Color("#191E26")
const STEEL_MID: Color = Color("#2A3340")
const STEEL_RIM: Color = Color("#465466")
const MAGMA_CRUST: Color = Color("#7D2516")
const MAGMA_GLOW: Color = Color("#D94B26")
const MAGMA_CORE: Color = Color("#FF7A24")
const MAGMA_HOT: Color = Color("#FFD166")
const LIFT_POS: Vector2 = Vector2(0.0, 170.0)
const STRELIZIA_LANDING_POS: Vector2 = Vector2(0.0, 20.0)
const STRELIZIA_COLOR: Color = Color("#FF2442")
const STRAIN_BLUE: Color = Color("#28C8FF")
const STRAIN_CRIT: Color = Color("#FF3B5C")

const ACTIVE_BAR_W: float = 122.0
const MINI_BAR_W: float = 52.0
const BACKUP_BAR_W: float = 180.0
const PHASE1_TIMEOUT: float = 38.0
const AMBUSH_DURATION: float = 20.0
const AMBUSH_INTRO_DURATION: float = 0.85
const RESCUE_SHOCK_RADIUS: float = 185.0
const AMBUSH_MIN_ACTIVE: int = 10
const AMBUSH_MAX_ACTIVE: int = 16
const AMBUSH_PUSH_INTERVAL: float = 3.5
const AMBUSH_SPEED_MULT: float = 0.65
const CLIMAX_FINAL_PUSH_COUNT: int = 10
const CLIMAX_GRACE_DURATION: float = 0.5
const CLIMAX_POLL_INTERVAL: float = 0.5

@export var conrad_scene: PackedScene
@export var strelizia_scene: PackedScene = preload("res://scenes/player.tscn")
@export var hitstop_duration: float = 0.055
@export var heavy_hitstop_duration: float = 0.085
@export var hitstop_time_scale: float = 0.05
@export var shake_decay: float = 28.0

var PHASE1_WAVE1_SPAWNS: Array[Vector2] = [
	Vector2(-260.0, -175.0), Vector2(-120.0, -205.0), Vector2(0.0, -225.0),
	Vector2(120.0, -205.0), Vector2(260.0, -175.0), Vector2(-355.0, -75.0), Vector2(355.0, -75.0),
]
var PHASE1_WAVE2_A_SPAWNS: Array[Vector2] = [
	Vector2(-380.0, -185.0), Vector2(-175.0, -230.0), Vector2(0.0, -240.0),
	Vector2(175.0, -230.0), Vector2(380.0, -185.0), Vector2(0.0, -150.0),
]
var PHASE1_WAVE2_B_SPAWNS: Array[Vector2] = [
	Vector2(-425.0, 20.0), Vector2(425.0, 20.0), Vector2(-355.0, 145.0), Vector2(355.0, 145.0),
]
var AMBUSH_DROP_SPOTS: Array[Vector2] = [
	Vector2(-360.0, -185.0), Vector2(-135.0, -220.0), Vector2(135.0, -220.0), Vector2(360.0, -185.0),
	Vector2(-415.0, -50.0), Vector2(415.0, -50.0), Vector2(-335.0, 95.0), Vector2(335.0, 95.0),
	Vector2(-195.0, 205.0), Vector2(195.0, 205.0), Vector2(-260.0, -135.0), Vector2(260.0, -135.0),
	Vector2(0.0, -235.0), Vector2(0.0, -145.0),
]
var REINFORCE_RING_SPOTS: Array[Vector2] = [
	Vector2(-380.0, -165.0), Vector2(380.0, -165.0), Vector2(-160.0, -225.0), Vector2(160.0, -225.0),
	Vector2(-420.0, 35.0), Vector2(420.0, 35.0), Vector2(-310.0, 165.0), Vector2(310.0, 165.0),
	Vector2(0.0, -235.0), Vector2(-280.0, -75.0), Vector2(280.0, -75.0), Vector2(0.0, 225.0),
]
var CLIMAX_SURGE_SPAWNS: Array[Vector2] = [
	Vector2(-135.0, -45.0), Vector2(135.0, -45.0), Vector2(-145.0, 85.0), Vector2(145.0, 85.0),
	Vector2(0.0, -125.0), Vector2(0.0, 165.0), Vector2(-285.0, -135.0), Vector2(285.0, -135.0),
	Vector2(-325.0, 25.0), Vector2(325.0, 25.0), Vector2(-235.0, 175.0), Vector2(235.0, 175.0),
]

var EMBER_SEEDS: Array[Vector2] = [
	Vector2(-410, -210), Vector2(-240, -120), Vector2(-80, -230), Vector2(130, -170),
	Vector2(300, -200), Vector2(420, -40), Vector2(-360, 40), Vector2(-140, 60),
	Vector2(90, -20), Vector2(250, 90), Vector2(-210, 200), Vector2(60, 200),
]

@onready var floor_fx: Node2D = $FloorFX
@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $Entities
@onready var delphinium: CharacterBody2D = $Entities/Delphinium
@onready var argentea: CharacterBody2D = $Entities/Argentea
@onready var genista: CharacterBody2D = $Entities/Genista
@onready var ember_fx: Node2D = $EmberFX

@onready var active_label: Label = $UI/HudBox/ActiveLabel
@onready var hp_fill: ColorRect = $UI/HudBox/HpFill
@onready var hp_value: Label = $UI/HudBox/HpValue
@onready var spec_fill: ColorRect = $UI/HudBox/SpecFill
@onready var spec_label: Label = $UI/HudBox/SpecLabel
@onready var roster0_border: ColorRect = $UI/HudBox/Roster0/Border
@onready var roster0_hp: ColorRect = $UI/HudBox/Roster0/HpFill
@onready var roster1_border: ColorRect = $UI/HudBox/Roster1/Border
@onready var roster1_hp: ColorRect = $UI/HudBox/Roster1/HpFill
@onready var roster2_border: ColorRect = $UI/HudBox/Roster2/Border
@onready var roster2_hp: ColorRect = $UI/HudBox/Roster2/HpFill
@onready var roster3: Control = $UI/HudBox/Roster3
@onready var roster3_border: ColorRect = $UI/HudBox/Roster3/Border
@onready var roster3_hp: ColorRect = $UI/HudBox/Roster3/HpFill
@onready var backup_box: Control = $UI/BackupBox
@onready var backup_label: Label = $UI/BackupBox/BackupLabel
@onready var backup_fill: ColorRect = $UI/BackupBox/BarFill
@onready var wave_label: Label = $UI/WaveLabel
@onready var zone_title: Label = $UI/ZoneTitle
@onready var banner_label: Label = $UI/BannerLabel
@onready var dialogue_banner: Control = $UI/DialogueBanner
@onready var dialogue_text: Label = $UI/DialogueBanner/Text
@onready var complete_overlay: Control = $UI/CompleteOverlay
@onready var damage_edge: Control = $UI/DamageEdge
@onready var fade_rect: ColorRect = $UI/FadeRect

var _squad: Array[CharacterBody2D] = []
var _roster_borders: Array[ColorRect] = []
var _roster_hp_fills: Array[ColorRect] = []
var _active_index: int = 0
var _active_unit: CharacterBody2D = null
var _strelizia: CharacterBody2D = null
var _strelizia_downed: bool = false
var _strelizia_hp_cached: int = 100
var _strelizia_max_hp_cached: int = 100

var _phase: MissionPhase = MissionPhase.HOLDOUT
var _phase1_timer: float = 0.0
var _phase1_wave: int = 1
var _phase1_wave2_pending: bool = false
var _phase1_wave2_cd: float = 0.0
var _phase1_wave2b_pending: bool = false
var _phase1_wave2b_cd: float = 0.0
var _ambush_intro_timer: float = 0.0
var _ambush_timer: float = AMBUSH_DURATION
var _ambush_drop_pending: bool = false
var _ambush_reinforce_cd: float = 0.0
var _ambush_wave_interval_cd: float = 0.0
var _reinforce_cursor: int = 0
var _pending_reinforce_spots: Array[Vector2] = []
var _spawn_seq: int = 0
var _spawning_climax: bool = false
var _climax_grace_timer: float = 0.0
var _climax_poll_accum: float = 0.0
var _mitsuru_strain: float = 0.0
var _strain_edge_alpha: float = 0.0

var _alive_conrads: int = 0
var _active_conrads: Array[Node2D] = []
var _transitioning: bool = false

var _hitstop_timer: Timer = Timer.new()
var _shake: float = 0.0
var _damage_edge_alpha: float = 0.0
var _anim_time: float = 0.0
var _fx_accum: float = 0.0
var _ember_accum: float = 0.0
var _fx_step: int = 0
var _banner_tween: Tween
var _dialogue_tween: Tween


func _ready() -> void:
	Engine.time_scale = 1.0
	_squad = [delphinium, argentea, genista]
	_roster_borders = [roster0_border, roster1_border, roster2_border]
	_roster_hp_fills = [roster0_hp, roster1_hp, roster2_hp]

	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	add_child(_hitstop_timer)

	for unit: CharacterBody2D in _squad:
		unit.call("set_ai_tier", 0)
		unit.connect("unit_hit", _on_unit_hit)
		unit.connect("unit_downed", _on_unit_downed)
		unit.connect("hp_changed", _on_unit_hp_changed)
		unit.connect("attack_landed", _on_attack_landed)

	floor_fx.draw.connect(_draw_floor_fx)
	ember_fx.draw.connect(_draw_ember_fx)
	damage_edge.draw.connect(_draw_damage_edge)

	_select_squad_unit(0, false)
	camera.global_position = _active_unit.global_position
	floor_fx.queue_redraw()

	fade_rect.modulate.a = 1.0
	var ft: Tween = create_tween()
	ft.tween_property(fade_rect, "modulate:a", 0.0, 0.24)

	var tt: Tween = create_tween()
	tt.tween_interval(1.5)
	tt.tween_property(zone_title, "modulate:a", 0.0, 0.45)
	tt.tween_callback(zone_title.hide)

	_start_phase1_holdout()


func _exit_tree() -> void:
	_clear_dynamic_nodes()
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		var code: int = kev.keycode
		var phys: int = kev.physical_keycode
		if _phase == MissionPhase.COMPLETE:
			return
		if code == KEY_1 or phys == KEY_1:
			_select_squad_unit(0, true)
		elif code == KEY_2 or phys == KEY_2:
			_select_squad_unit(1, true)
		elif code == KEY_3 or phys == KEY_3:
			_select_squad_unit(2, true)
		elif (code == KEY_4 or phys == KEY_4) and _strelizia != null and is_instance_valid(_strelizia):
			_select_strelizia(true)
		elif code == KEY_R or phys == KEY_R:
			_restart_test_loop()


func _select_squad_unit(index: int, with_banner: bool) -> void:
	if index < 0 or index >= _squad.size():
		return
	var target: CharacterBody2D = _squad[index]
	if is_instance_valid(target) and target.get("downed") == true:
		return
	_active_index = index
	_active_unit = target
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.set_physics_process(false)
		_strelizia.velocity = Vector2.ZERO
		_strelizia.collision_layer = 0
		_strelizia.modulate = Color.WHITE
	for i: int in range(_squad.size()):
		var unit: CharacterBody2D = _squad[i]
		unit.set("leader_ref", _active_unit)
		unit.call("set_player_controlled", i == _active_index)
	_retarget_conrads()
	_refresh_hud()
	if with_banner:
		var uname: String = str(_active_unit.get("display_name"))
		var sig_col: Color = _active_unit.get("signature_color") as Color
		_show_banner(uname, sig_col, 0.72)


func _select_strelizia(with_banner: bool) -> void:
	if _strelizia == null or not is_instance_valid(_strelizia) or _strelizia_downed:
		return
	_active_index = 3
	_active_unit = _strelizia
	_strelizia.collision_layer = 2
	_strelizia.set_physics_process(true)
	for unit: CharacterBody2D in _squad:
		unit.set("leader_ref", _strelizia)
		unit.call("set_player_controlled", false)
	_retarget_conrads()
	_refresh_hud()
	if with_banner:
		_show_banner("STRELIZIA", STRELIZIA_COLOR, 0.72)


func _pick_conrad_target(spawn_idx: int) -> CharacterBody2D:
	if _phase == MissionPhase.CLIMAX or _active_index == 3:
		return _active_unit
	if spawn_idx % 3 == 1:
		for i: int in range(_squad.size()):
			if i != _active_index and (not is_instance_valid(_squad[i]) or _squad[i].get("downed") != true):
				return _squad[i]
	return _active_unit


func _retarget_conrads() -> void:
	var alive: Array[Node2D] = []
	var idx: int = 0
	for h: Node2D in _active_conrads:
		if is_instance_valid(h) and not h.is_queued_for_deletion():
			h.set("target_player", _pick_conrad_target(idx))
			alive.append(h)
			idx += 1
	_active_conrads = alive
	_alive_conrads = _active_conrads.size()


func _prune_conrads() -> void:
	var alive: Array[Node2D] = []
	for h: Node2D in _active_conrads:
		if is_instance_valid(h) and not h.is_queued_for_deletion() and h.get("_dead") != true:
			alive.append(h)
	_active_conrads = alive
	_alive_conrads = _active_conrads.size()


func _count_alive_conrads() -> int:
	_prune_conrads()
	return _alive_conrads


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(_shake - shake_decay * delta, 0.0)
	if _active_unit != null and is_instance_valid(_active_unit):
		camera.global_position = camera.global_position.lerp(_active_unit.global_position, minf(delta * 9.0, 1.0))
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	if _damage_edge_alpha > 0.0:
		_damage_edge_alpha = maxf(_damage_edge_alpha - delta * 3.5, 0.0)
		damage_edge.queue_redraw()

	if not _transitioning:
		_process_mission_phase(delta)

	_refresh_hud()

	_fx_accum += delta
	if _fx_accum >= 0.20:
		_fx_accum -= 0.20
		_fx_step = (_fx_step + 1) % 64
		floor_fx.queue_redraw()

	_ember_accum += delta
	if _ember_accum >= 0.065:
		_ember_accum = 0.0
		ember_fx.queue_redraw()


func _process_mission_phase(delta: float) -> void:
	match _phase:
		MissionPhase.HOLDOUT:
			_phase1_timer += delta
			if _phase1_wave2_pending:
				_phase1_wave2_cd -= delta
				floor_fx.queue_redraw()
				if _phase1_wave2_cd <= 0.0:
					_phase1_wave2_pending = false
					_spawn_phase1_wave2a()
			if _phase1_wave2b_pending:
				_phase1_wave2b_cd -= delta
				if _phase1_wave2b_cd <= 0.0:
					_phase1_wave2b_pending = false
					_spawn_phase1_wave2b()
			if _phase1_timer >= PHASE1_TIMEOUT:
				_begin_ceiling_ambush()

		MissionPhase.AMBUSH_INTRO:
			_ambush_intro_timer -= delta
			_shake = maxf(_shake, 3.0)
			floor_fx.queue_redraw()
			if _ambush_intro_timer <= 0.0:
				_drop_ambush_swarm()

		MissionPhase.AMBUSH:
			_ambush_timer = maxf(_ambush_timer - delta, 0.0)
			_ambush_wave_interval_cd = maxf(_ambush_wave_interval_cd - delta, 0.0)
			_update_backup_hud()
			_prune_conrads()
			if _ambush_drop_pending:
				_ambush_reinforce_cd -= delta
				floor_fx.queue_redraw()
				if _ambush_reinforce_cd <= 0.0:
					_ambush_drop_pending = false
					_drop_reinforce_wave()
			elif _alive_conrads == 0 or (_alive_conrads < AMBUSH_MIN_ACTIVE and _ambush_wave_interval_cd <= 0.0):
				_queue_ambush_reinforcement()
			if _ambush_timer <= 0.0 or _get_squad_hp_ratio() < 0.35 or _all_squad_downed():
				_trigger_strelizia_rescue()

		MissionPhase.CLIMAX:
			_update_mitsuru_strain(delta)
			if _climax_grace_timer > 0.0:
				_climax_grace_timer = maxf(_climax_grace_timer - delta, 0.0)
			elif not _spawning_climax:
				_climax_poll_accum += delta
				if _climax_poll_accum >= CLIMAX_POLL_INTERVAL:
					_climax_poll_accum = 0.0
					if _count_alive_conrads() <= 0:
						_trigger_mission_complete()


func _start_phase1_holdout() -> void:
	_phase = MissionPhase.HOLDOUT
	_phase1_timer = 0.0
	_phase1_wave = 1
	_phase1_wave2_pending = false
	_phase1_wave2b_pending = false
	_ambush_timer = AMBUSH_DURATION
	_ambush_drop_pending = false
	_ambush_wave_interval_cd = 0.0
	_pending_reinforce_spots.clear()
	_reinforce_cursor = 0
	_spawn_seq = 0
	_spawning_climax = false
	_climax_grace_timer = 0.0
	_climax_poll_accum = 0.0
	_mitsuru_strain = 0.0
	_strain_edge_alpha = 0.0
	backup_box.visible = false
	dialogue_banner.visible = false
	complete_overlay.visible = false
	roster3.visible = false
	wave_label.text = "PHASE 1 · WAVE 1/2"
	wave_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.74, 0.96))
	for pos: Vector2 in PHASE1_WAVE1_SPAWNS:
		_spawn_conrad(pos, false, false)
	floor_fx.queue_redraw()


func _spawn_phase1_wave2a() -> void:
	if _phase != MissionPhase.HOLDOUT:
		return
	_phase1_wave = 2
	wave_label.text = "PHASE 1 · WAVE 2/2"
	_shake = maxf(_shake, 4.6)
	for pos: Vector2 in PHASE1_WAVE2_A_SPAWNS:
		_spawn_conrad(pos, true, false)
	_phase1_wave2b_pending = true
	_phase1_wave2b_cd = 0.85
	floor_fx.queue_redraw()


func _spawn_phase1_wave2b() -> void:
	if _phase != MissionPhase.HOLDOUT:
		return
	_shake = maxf(_shake, 4.0)
	for pos: Vector2 in PHASE1_WAVE2_B_SPAWNS:
		_spawn_conrad(pos, true, false)
	floor_fx.queue_redraw()


func _begin_ceiling_ambush() -> void:
	if _phase != MissionPhase.HOLDOUT:
		return
	_phase1_wave2_pending = false
	_phase1_wave2b_pending = false
	_phase = MissionPhase.AMBUSH_INTRO
	_ambush_intro_timer = AMBUSH_INTRO_DURATION
	_ambush_timer = AMBUSH_DURATION
	_ambush_drop_pending = false
	_ambush_wave_interval_cd = AMBUSH_PUSH_INTERVAL
	_pending_reinforce_spots.clear()
	_shake = maxf(_shake, 6.2)
	wave_label.text = "PHASE 2 · AMBUSH"
	wave_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.30, 0.98))
	backup_box.visible = true
	_update_backup_hud()
	_show_banner("WARNING: Ceiling Breach! Hold out for backup!", Color(1.0, 0.56, 0.28, 1.0), 2.6)
	floor_fx.queue_redraw()


func _drop_ambush_swarm() -> void:
	_phase = MissionPhase.AMBUSH
	_shake = maxf(_shake, 5.6)
	_prune_conrads()
	for pos: Vector2 in AMBUSH_DROP_SPOTS:
		if _alive_conrads >= AMBUSH_MAX_ACTIVE:
			break
		_spawn_conrad(pos, true, false, AMBUSH_SPEED_MULT)
	_ambush_wave_interval_cd = AMBUSH_PUSH_INTERVAL
	floor_fx.queue_redraw()


func _queue_ambush_reinforcement() -> void:
	_pending_reinforce_spots.clear()
	var room: int = AMBUSH_MAX_ACTIVE - _alive_conrads
	var count: int = mini(4, room)
	if count <= 0:
		return
	for i: int in range(count):
		var idx: int = (_reinforce_cursor + i) % REINFORCE_RING_SPOTS.size()
		_pending_reinforce_spots.append(REINFORCE_RING_SPOTS[idx])
	_reinforce_cursor = (_reinforce_cursor + count) % REINFORCE_RING_SPOTS.size()
	_ambush_drop_pending = true
	_ambush_reinforce_cd = 0.60
	_ambush_wave_interval_cd = AMBUSH_PUSH_INTERVAL
	floor_fx.queue_redraw()


func _drop_reinforce_wave() -> void:
	if _phase != MissionPhase.AMBUSH:
		_pending_reinforce_spots.clear()
		return
	_shake = maxf(_shake, 4.6)
	_prune_conrads()
	for sp: Vector2 in _pending_reinforce_spots:
		if _alive_conrads >= AMBUSH_MAX_ACTIVE:
			break
		_spawn_conrad(sp, true, false, AMBUSH_SPEED_MULT)
	_pending_reinforce_spots.clear()
	floor_fx.queue_redraw()


func _update_backup_hud() -> void:
	var ratio: float = clampf(1.0 - _ambush_timer / AMBUSH_DURATION, 0.0, 1.0)
	backup_label.text = "BACKUP ETA  %.1fs" % maxf(_ambush_timer, 0.0)
	backup_fill.size.x = roundf(BACKUP_BAR_W * ratio)
	var blink: bool = _ambush_timer <= 5.0 and floori(_anim_time * 8.0) % 2 == 0
	backup_fill.color = Color("#FF2442") if blink else Color("#FF6B3D")


func _get_squad_hp_ratio() -> float:
	var total_hp: int = 0
	var total_max: int = 0
	for u: CharacterBody2D in _squad:
		total_hp += int(u.get("hp"))
		total_max += int(u.get("max_hp"))
	if total_max <= 0:
		return 1.0
	return float(total_hp) / float(total_max)


func _all_squad_downed() -> bool:
	for u: CharacterBody2D in _squad:
		if not is_instance_valid(u) or u.get("downed") != true:
			return false
	return true


func _trigger_strelizia_rescue() -> void:
	if _phase == MissionPhase.CLIMAX or _phase == MissionPhase.COMPLETE:
		return
	_phase = MissionPhase.CLIMAX
	_spawning_climax = true
	_ambush_drop_pending = false
	_pending_reinforce_spots.clear()
	backup_box.visible = false
	_shake = maxf(_shake, 8.5)
	_hitstop_and_shake(8.5, 0.09, 0.08)
	_spawn_rescue_shockwave(STRELIZIA_LANDING_POS)

	# Shockwave knockback & armor crack on nearby Conrads before spawning the climax surge.
	_prune_conrads()
	for h: Node2D in _active_conrads:
		if not is_instance_valid(h) or h.is_queued_for_deletion():
			continue
		var diff: Vector2 = h.global_position - STRELIZIA_LANDING_POS
		var dist: float = diff.length()
		if dist <= RESCUE_SHOCK_RADIUS:
			var push_dir: Vector2 = diff / dist if dist > 1.0 else Vector2.UP
			h.call("take_hit", push_dir, 14, true)

	# Spawn Strelizia using existing player.tscn with enhanced Queen Pike piercing dash.
	if strelizia_scene != null:
		var s: CharacterBody2D = strelizia_scene.instantiate() as CharacterBody2D
		s.position = STRELIZIA_LANDING_POS
		s.set("dash_speed", 495.0)
		s.set("dash_cooldown", 0.34)
		s.set("thrust_length", 58.0)
		s.set("dash_attack_reach_mult", 1.45)
		s.set("normal_damage", 16)
		s.set("dash_attack_damage", 32)
		s.set("hurt_invuln_time", 0.75)
		entities.add_child(s)
		_strelizia = s
		_strelizia_downed = false
		_strelizia_hp_cached = int(s.get("hp"))
		_strelizia_max_hp_cached = maxi(int(s.get("max_hp")), 1)
		s.connect("player_hit", _on_strelizia_hit)
		s.connect("hp_changed", _on_strelizia_hp_changed)
		roster3.visible = true
		_select_strelizia(false)

	# Spawn one final push of 10 Conrads for Strelizia to cleave through (no infinite spawns).
	var final_count: int = mini(CLIMAX_FINAL_PUSH_COUNT, CLIMAX_SURGE_SPAWNS.size())
	for i: int in range(final_count):
		_spawn_conrad(CLIMAX_SURGE_SPAWNS[i], true, false)
	_spawning_climax = false
	_climax_grace_timer = CLIMAX_GRACE_DURATION
	_climax_poll_accum = 0.0
	_retarget_conrads()

	wave_label.text = "PHASE 3 · STRELIZIA"
	wave_label.add_theme_color_override("font_color", STRELIZIA_COLOR)
	_show_dialogue_banner("Strelizia (Zero Two & Mitsuru) has entered Level 8!", 2.8)
	floor_fx.queue_redraw()


func _spawn_rescue_shockwave(origin: Vector2) -> void:
	var burst: Node2D = Node2D.new()
	burst.z_index = 4
	burst.position = origin
	entities.add_child(burst)

	var ring_outer: Line2D = Line2D.new()
	ring_outer.width = 6.0
	ring_outer.default_color = STRELIZIA_COLOR
	ring_outer.closed = true
	var ring_inner: Line2D = Line2D.new()
	ring_inner.width = 3.0
	ring_inner.default_color = Color.WHITE
	ring_inner.closed = true
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(24):
		var a: float = (TAU / 24.0) * float(i)
		pts.append(Vector2(cos(a) * 24.0, sin(a) * 16.0))
	ring_outer.points = pts
	ring_inner.points = pts
	burst.add_child(ring_outer)
	burst.add_child(ring_inner)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = Color.WHITE
	flash.polygon = PackedVector2Array([
		Vector2(-24, -180), Vector2(24, -180), Vector2(18, 0), Vector2(-18, 0)
	])
	burst.add_child(flash)

	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.94
	sparks.amount = 34
	sparks.lifetime = 0.65
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.gravity = Vector2(0.0, 220.0)
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 260.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.8
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.30, STRELIZIA_COLOR)
	grad.set_color(1, Color(1.0, 0.14, 0.26, 0.0))
	sparks.color_ramp = grad
	sparks.emitting = true
	burst.add_child(sparks)

	var bt: Tween = burst.create_tween().set_parallel(true)
	bt.tween_property(ring_outer, "scale", Vector2(7.8, 7.8), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring_outer, "modulate:a", 0.0, 0.42)
	bt.tween_property(ring_inner, "scale", Vector2(6.6, 6.6), 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring_inner, "modulate:a", 0.0, 0.34)
	bt.tween_property(flash, "scale:x", 0.15, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.26)
	bt.chain().set_parallel(false)
	bt.tween_interval(0.50)
	bt.tween_callback(burst.queue_free)


func _update_mitsuru_strain(delta: float) -> void:
	if _strelizia == null or not is_instance_valid(_strelizia):
		return
	var controlling_str: bool = _active_index == 3 and not _strelizia_downed
	if controlling_str:
		var moving: bool = _strelizia.velocity.length() > 14.0
		var rate: float = 5.5 if moving else -4.0
		_mitsuru_strain = clampf(_mitsuru_strain + rate * delta, 0.0, 100.0)
	else:
		_mitsuru_strain = maxf(_mitsuru_strain - 6.0 * delta, 0.0)

	var prev_edge: float = _strain_edge_alpha
	if controlling_str and _mitsuru_strain >= 70.0:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 10.0)
		var norm: float = clampf((_mitsuru_strain - 70.0) / 30.0, 0.0, 1.0)
		_strain_edge_alpha = (0.30 + 0.45 * norm) * (0.55 + 0.45 * pulse)
		_strelizia.modulate = Color(0.84, 0.94, 1.15, 1.0) if pulse > 0.65 else Color.WHITE
	else:
		_strain_edge_alpha = 0.0
		_strelizia.modulate = Color.WHITE
	if absf(_strain_edge_alpha - prev_edge) > 0.02:
		damage_edge.queue_redraw()


func _refresh_hud() -> void:
	if _active_unit == null or not is_instance_valid(_active_unit):
		return
	if _active_index == 3 and _strelizia != null and is_instance_valid(_strelizia):
		var s_hp: int = _strelizia_hp_cached
		var s_max: int = maxi(_strelizia_max_hp_cached, 1)
		var s_ratio: float = clampf(float(s_hp) / float(s_max), 0.0, 1.0)
		active_label.text = "[4] STRELIZIA · QUEEN PIKE"
		hp_fill.size.x = roundf(ACTIVE_BAR_W * s_ratio)
		hp_fill.color = Color("#FF4A4A") if s_ratio <= 0.25 else STRELIZIA_COLOR
		hp_value.text = "%d/%d" % [s_hp, s_max]

		var st_ratio: float = clampf(_mitsuru_strain / 100.0, 0.0, 1.0)
		spec_fill.size.x = roundf(ACTIVE_BAR_W * st_ratio)
		spec_fill.color = STRAIN_CRIT if _mitsuru_strain >= 75.0 else STRAIN_BLUE
		spec_label.text = "MITSURU STRAIN"
		spec_label.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0, 0.96) if _mitsuru_strain < 75.0 else Color(1.0, 0.42, 0.52, 0.98))
	else:
		var cur_hp: int = int(_active_unit.get("hp"))
		var m_hp: int = maxi(int(_active_unit.get("max_hp")), 1)
		var hp_ratio: float = clampf(float(cur_hp) / float(m_hp), 0.0, 1.0)
		var sig_col: Color = _active_unit.get("signature_color") as Color
		var uname: String = str(_active_unit.get("display_name"))
		var wlabel: String = str(_active_unit.get("weapon_label"))
		active_label.text = "[%d] %s · %s" % [_active_index + 1, uname, wlabel]
		hp_fill.size.x = roundf(ACTIVE_BAR_W * hp_ratio)
		hp_fill.color = Color("#FF4A4A") if hp_ratio <= 0.25 else sig_col
		hp_value.text = "%d/%d" % [cur_hp, m_hp]

		var has_ranged: bool = is_instance_valid(_active_unit) and _active_unit.get("has_ranged") == true
		if not has_ranged:
			spec_fill.size.x = 0.0
			spec_label.text = "MELEE ONLY"
			spec_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84, 0.72))
		else:
			var sp_max: float = maxf(float(_active_unit.get("special_cooldown_max")), 0.001)
			var sp_cd: float = float(_active_unit.get("special_cd"))
			var ready_ratio: float = clampf(1.0 - sp_cd / sp_max, 0.0, 1.0)
			spec_fill.size.x = roundf(ACTIVE_BAR_W * ready_ratio)
			spec_fill.color = Color("#FFD600") if _active_index == 2 else Color("#FF6D1A")
			spec_label.text = str(_active_unit.get("special_label"))
			var lbl_col: Color = Color(1.0, 0.90, 0.42, 0.96) if ready_ratio >= 1.0 else Color(0.76, 0.78, 0.82, 0.75)
			spec_label.add_theme_color_override("font_color", lbl_col)

	for i: int in range(_squad.size()):
		var u: CharacterBody2D = _squad[i]
		var u_hp: int = int(u.get("hp"))
		var u_max: int = maxi(int(u.get("max_hp")), 1)
		var u_ratio: float = clampf(float(u_hp) / float(u_max), 0.0, 1.0)
		var u_col: Color = u.get("signature_color") as Color
		var u_down: bool = is_instance_valid(u) and u.get("downed") == true
		_roster_hp_fills[i].size.x = roundf(MINI_BAR_W * u_ratio)
		_roster_hp_fills[i].color = Color("#4A505C") if u_down else (Color("#FF4A4A") if u_ratio <= 0.25 else u_col)
		_roster_borders[i].color = u_col if i == _active_index else Color(0.20, 0.24, 0.30, 0.65)

	if roster3.visible:
		var sr: float = clampf(float(_strelizia_hp_cached) / float(maxi(_strelizia_max_hp_cached, 1)), 0.0, 1.0)
		roster3_hp.size.x = roundf(MINI_BAR_W * sr)
		roster3_hp.color = Color("#4A505C") if _strelizia_downed else (Color("#FF4A4A") if sr <= 0.25 else STRELIZIA_COLOR)
		roster3_border.color = STRELIZIA_COLOR if _active_index == 3 else Color(0.20, 0.24, 0.30, 0.65)


func _spawn_conrad(pos: Vector2, with_flash: bool, _is_acid: bool, speed_mult: float = 1.0) -> void:
	if conrad_scene == null:
		return
	var hound: CharacterBody2D = conrad_scene.instantiate() as CharacterBody2D
	hound.position = pos
	hound.set("target_player", _pick_conrad_target(_spawn_seq))
	hound.set("acid_variant", false)
	if speed_mult != 1.0:
		hound.set("move_speed", float(hound.get("move_speed")) * speed_mult)
	_spawn_seq += 1
	entities.add_child(hound)
	_active_conrads.append(hound)
	_alive_conrads = _active_conrads.size()
	hound.connect("hit", _on_conrad_hit)
	hound.connect("died", _on_conrad_died)
	if hound.has_signal("core_shattered"):
		hound.connect("core_shattered", _on_core_shattered)
	if with_flash and hound.has_method("spawn_flash"):
		hound.call("spawn_flash")


func _on_conrad_hit(_direction: Vector2, _damage: int, is_heavy: bool) -> void:
	if _phase == MissionPhase.CLIMAX and _active_index == 3:
		_mitsuru_strain = minf(_mitsuru_strain + 6.0, 100.0)
	var strength: float = 4.6 if is_heavy else 2.8
	var dur: float = heavy_hitstop_duration if is_heavy else hitstop_duration
	_hitstop_and_shake(strength, dur, hitstop_time_scale)


func _on_core_shattered(_world_pos: Vector2) -> void:
	_hitstop_and_shake(7.0, 0.13, 0.035)


func _on_conrad_died(_world_pos: Vector2) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_prune_conrads()
	if _spawning_climax:
		return
	if _phase == MissionPhase.CLIMAX and _climax_grace_timer <= 0.0 and _alive_conrads <= 0:
		_trigger_mission_complete()
		return
	if _alive_conrads > 0:
		_hitstop_and_shake(4.0, 0.07, hitstop_time_scale)
		return

	match _phase:
		MissionPhase.HOLDOUT:
			if _phase1_wave == 1 and not _phase1_wave2_pending:
				_hitstop_and_shake(4.8, 0.085, hitstop_time_scale)
				_phase1_wave2_pending = true
				_phase1_wave2_cd = 0.75
				_show_banner("TUNNEL SURGE — FLANKS BREACHED!", Color(1.0, 0.62, 0.28, 1.0), 1.6)
				floor_fx.queue_redraw()
			elif _phase1_wave == 2 and not _phase1_wave2b_pending:
				_hitstop_and_shake(4.8, 0.085, hitstop_time_scale)
				_begin_ceiling_ambush()
		MissionPhase.AMBUSH:
			_hitstop_and_shake(4.6, 0.08, hitstop_time_scale)
			if not _ambush_drop_pending:
				_queue_ambush_reinforcement()
		MissionPhase.CLIMAX:
			if _climax_grace_timer <= 0.0:
				_trigger_mission_complete()


func _trigger_mission_complete() -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_phase = MissionPhase.COMPLETE
	_transitioning = true
	_ambush_drop_pending = false
	wave_label.text = "SORTIE COMPLETE"
	wave_label.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0, 1.0))
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.set_physics_process(false)
		_strelizia.velocity = Vector2.ZERO
		_strelizia.modulate = Color.WHITE
	for u: CharacterBody2D in _squad:
		u.call("set_player_controlled", false)
		u.set_physics_process(false)
		u.velocity = Vector2.ZERO
	_strain_edge_alpha = 0.0
	damage_edge.queue_redraw()
	backup_box.visible = false
	complete_overlay.visible = false
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _dialogue_tween != null and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	dialogue_banner.visible = false

	GameState.reset_for_sortie_victory()

	Engine.time_scale = 0.22
	_hitstop_timer.start(0.25)
	_shake = maxf(_shake, 5.5)

	banner_label.text = "SORTIE COMPLETE — RETURNING TO MISTILTEINN"
	banner_label.position.y = 169.0
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74, 1.0))
	banner_label.modulate.a = 0.0
	banner_label.visible = true

	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(banner_label, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.75)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.28)
	t.tween_callback(func() -> void:
		_hitstop_timer.stop()
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn")
	)


func _start_emergency_recall() -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_phase = MissionPhase.COMPLETE
	_transitioning = true
	_ambush_drop_pending = false
	_clear_dynamic_nodes()
	backup_box.visible = false
	complete_overlay.visible = false
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _dialogue_tween != null and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	dialogue_banner.visible = false
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.set_physics_process(false)
		_strelizia.velocity = Vector2.ZERO
		_strelizia.modulate = Color.WHITE
	for u: CharacterBody2D in _squad:
		u.call("set_player_controlled", false)
		u.set_physics_process(false)
		u.velocity = Vector2.ZERO
	_strain_edge_alpha = 0.0
	damage_edge.queue_redraw()
	_hitstop_timer.stop()
	Engine.time_scale = 1.0

	banner_label.text = "EMERGENCY RECALL INITIATED"
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34, 1.0))
	banner_label.modulate.a = 1.0
	banner_label.visible = true

	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_interval(1.72)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.28)
	t.tween_callback(func() -> void:
		_hitstop_timer.stop()
		Engine.time_scale = 1.0
		GameState.mark_emergency_recall()
		get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn")
	)


func _on_attack_landed(is_heavy: bool) -> void:
	if is_heavy:
		_shake = maxf(_shake, 4.4)


func _on_unit_hit(_unit: CharacterBody2D, _direction: Vector2) -> void:
	_damage_edge_alpha = 1.0
	damage_edge.queue_redraw()
	_hitstop_and_shake(3.2, hitstop_duration, hitstop_time_scale)


func _on_unit_hp_changed(_unit: CharacterBody2D, _cur: int, _max_val: int) -> void:
	_refresh_hud()


func _on_strelizia_hit(_direction: Vector2) -> void:
	_damage_edge_alpha = 1.0
	damage_edge.queue_redraw()
	_hitstop_and_shake(3.4, hitstop_duration, hitstop_time_scale)


func _on_strelizia_hp_changed(cur: int, max_val: int) -> void:
	_strelizia_hp_cached = cur
	_strelizia_max_hp_cached = maxi(max_val, 1)
	if cur <= 0 and not _strelizia_downed and not _transitioning and _phase != MissionPhase.COMPLETE:
		_strelizia_downed = true
		if _strelizia != null and is_instance_valid(_strelizia):
			_strelizia.set_physics_process(false)
			_strelizia.collision_layer = 0
		_swap_to_standing_unit(null)
	_refresh_hud()


func _on_unit_downed(unit: CharacterBody2D) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	if _phase == MissionPhase.AMBUSH and _all_squad_downed():
		_trigger_strelizia_rescue()
		return
	_swap_to_standing_unit(unit)


func _swap_to_standing_unit(exclude: CharacterBody2D) -> void:
	for i: int in range(_squad.size()):
		if _squad[i] != exclude and (not is_instance_valid(_squad[i]) or _squad[i].get("downed") != true):
			_select_squad_unit(i, true)
			return
	if _strelizia != null and is_instance_valid(_strelizia) and not _strelizia_downed:
		_select_strelizia(true)
		return
	_start_emergency_recall()


func _restart_test_loop() -> void:
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	_transitioning = false
	_clear_dynamic_nodes()
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.queue_free()
	_strelizia = null
	_strelizia_downed = false
	delphinium.position = Vector2(0.0, 150.0)
	argentea.position = Vector2(-52.0, 176.0)
	genista.position = Vector2(52.0, 176.0)
	for unit: CharacterBody2D in _squad:
		unit.set_physics_process(true)
		unit.call("set_ai_tier", 0)
		unit.call("restore_full")
	_select_squad_unit(0, false)
	_start_phase1_holdout()
	_show_banner("PHASE 1 — ENGAGE", Color(0.98, 0.92, 0.74, 1.0), 0.95)


func _clear_dynamic_nodes() -> void:
	for h: Node2D in _active_conrads:
		if is_instance_valid(h):
			h.queue_free()
	_active_conrads.clear()
	_alive_conrads = 0
	if get_tree() != null:
		for puddle: Node in get_tree().get_nodes_in_group("acid_puddle"):
			if is_instance_valid(puddle):
				puddle.queue_free()
		for proj: Node in get_tree().get_nodes_in_group("franxx_projectile"):
			if is_instance_valid(proj):
				proj.queue_free()


func _hitstop_and_shake(strength: float, duration: float, scale_val: float) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	Engine.time_scale = scale_val
	_hitstop_timer.start(maxf(_hitstop_timer.time_left, duration))
	_shake = maxf(_shake, strength)


func _show_banner(text_val: String, color_val: Color, duration: float) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_label.text = text_val
	banner_label.add_theme_color_override("font_color", color_val)
	banner_label.modulate.a = 0.0
	banner_label.visible = true
	var hold_t: float = maxf(duration - 0.36, 0.18)
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.12)
	_banner_tween.tween_interval(hold_t)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.24)
	_banner_tween.tween_callback(banner_label.hide)


func _show_dialogue_banner(line: String, hold_time: float) -> void:
	if _dialogue_tween != null and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	dialogue_text.text = line
	dialogue_banner.modulate.a = 0.0
	dialogue_banner.visible = true
	_dialogue_tween = create_tween()
	_dialogue_tween.set_ignore_time_scale(true)
	_dialogue_tween.tween_property(dialogue_banner, "modulate:a", 1.0, 0.18)
	_dialogue_tween.tween_interval(hold_time)
	_dialogue_tween.tween_property(dialogue_banner, "modulate:a", 0.0, 0.35)
	_dialogue_tween.tween_callback(dialogue_banner.hide)


func _draw_damage_edge() -> void:
	if _damage_edge_alpha > 0.01:
		var outer_col: Color = Color(0.95, 0.16, 0.18, 0.34 * _damage_edge_alpha)
		var inner_col: Color = Color(0.95, 0.16, 0.18, 0.14 * _damage_edge_alpha)
		damage_edge.draw_rect(Rect2(0, 0, 640, 8), outer_col)
		damage_edge.draw_rect(Rect2(0, 352, 640, 8), outer_col)
		damage_edge.draw_rect(Rect2(0, 8, 8, 344), outer_col)
		damage_edge.draw_rect(Rect2(632, 8, 8, 344), outer_col)
		damage_edge.draw_rect(Rect2(8, 8, 624, 6), inner_col)
		damage_edge.draw_rect(Rect2(8, 346, 624, 6), inner_col)
		damage_edge.draw_rect(Rect2(8, 14, 6, 332), inner_col)
		damage_edge.draw_rect(Rect2(626, 14, 6, 332), inner_col)
	if _strain_edge_alpha > 0.01:
		var s_outer: Color = Color(0.16, 0.78, 1.0, 0.24 * _strain_edge_alpha)
		damage_edge.draw_rect(Rect2(0, 0, 640, 6), s_outer)
		damage_edge.draw_rect(Rect2(0, 354, 640, 6), s_outer)
		damage_edge.draw_rect(Rect2(0, 6, 6, 348), s_outer)
		damage_edge.draw_rect(Rect2(634, 6, 6, 348), s_outer)


func _draw() -> void:
	draw_rect(ARENA_RECT.grow(80.0), WALL_DARK)
	draw_rect(ARENA_RECT, FLOOR_BASE)

	for gx: int in range(-480, 480, 64):
		for gy: int in range(-288, 288, 64):
			var h: int = posmod(gx * 5 + gy * 7, 7)
			if h == 0:
				draw_rect(Rect2(gx, gy, 64, 64), FLOOR_ALT)
			elif h == 3:
				draw_rect(Rect2(gx, gy, 64, 64), FLOOR_SHELF)

	var veins: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-450, -170), Vector2(-310, -120), Vector2(-210, -40)]),
		PackedVector2Array([Vector2(450, -165), Vector2(315, -110), Vector2(210, -40)]),
		PackedVector2Array([Vector2(-350, 140), Vector2(-190, 110), Vector2(-120, 165)]),
		PackedVector2Array([Vector2(360, 130), Vector2(210, 100), Vector2(130, 165)]),
	]
	for pts: PackedVector2Array in veins:
		draw_polyline(pts, MAGMA_CRUST, 4.0, false)
		draw_polyline(pts, MAGMA_GLOW, 2.0, false)
		draw_polyline(pts, MAGMA_CORE, 1.0, false)

	draw_set_transform(LIFT_POS, 0.0, Vector2(1.0, 0.62))
	draw_circle(Vector2.ZERO, 92.0, STEEL_DARK)
	draw_circle(Vector2.ZERO, 82.0, STEEL_MID)
	draw_arc(Vector2.ZERO, 82.0, 0.0, TAU, 36, STEEL_RIM, 2.0)
	draw_arc(Vector2.ZERO, 52.0, 0.0, TAU, 28, STEEL_DARK, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-96, 124, 10, 1), Color(0.22, 0.91, 1.0, 0.36))
	draw_rect(Rect2(-96, 170, 10, 1), Color(0.22, 0.91, 1.0, 0.36))
	draw_rect(Rect2(-96, 124, 1, 46), Color(0.22, 0.91, 1.0, 0.28))

	draw_rect(Rect2(-480, -340, 960, 50), WALL_FACE)
	draw_rect(Rect2(-480, -292, 960, 4), WALL_RIM)
	for px: int in [-380, -180, 0, 180, 380]:
		draw_rect(Rect2(px - 22, -338, 44, 48), STEEL_DARK)
		draw_rect(Rect2(px - 18, -336, 36, 44), STEEL_MID)
		draw_rect(Rect2(px - 4, -332, 8, 36), Color("#120B0C"))
		draw_rect(Rect2(px - 2, -330, 4, 32), MAGMA_CORE)
		draw_rect(Rect2(px - 18, -316, 36, 2), STEEL_DARK)

	draw_rect(Rect2(-492, -290, 12, 580), WALL_FACE)
	draw_rect(Rect2(480, -290, 12, 580), WALL_FACE)
	draw_rect(Rect2(-480, 290, 960, 12), WALL_FACE)
	draw_rect(Rect2(-480, -290, 2, 580), WALL_RIM)
	draw_rect(Rect2(478, -290, 2, 580), WALL_RIM)
	draw_rect(Rect2(-480, 288, 960, 2), WALL_RIM)


func _draw_floor_fx() -> void:
	var pulse: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(float(_fx_step) * 0.42))
	var glow_c: Color = Color(1.0, 0.80, 0.38, 0.65 * pulse)
	for px: int in [-380, -180, 0, 180, 380]:
		floor_fx.draw_rect(Rect2(px - 2, -326, 4, 12), glow_c)
	floor_fx.draw_rect(Rect2(-213, -88, 6, 12), glow_c)
	floor_fx.draw_rect(Rect2(207, -88, 6, 12), glow_c)

	if _phase == MissionPhase.AMBUSH_INTRO:
		var prog: float = clampf(1.0 - _ambush_intro_timer / AMBUSH_INTRO_DURATION, 0.0, 1.0)
		for sp: Vector2 in AMBUSH_DROP_SPOTS:
			floor_fx.draw_rect(Rect2(sp.x - 10.0, sp.y - 180.0, 20.0, 180.0), Color(0.76, 0.64, 0.52, 0.14 * (1.0 - prog * 0.4)))
			floor_fx.draw_set_transform(sp, 0.0, Vector2(1.0, 0.62))
			floor_fx.draw_circle(Vector2.ZERO, 24.0 * prog, Color(0.0, 0.0, 0.0, 0.38))
			floor_fx.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 20, Color(1.0, 0.36, 0.24, 0.78), 1.5)
			floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _phase == MissionPhase.HOLDOUT and _phase1_wave2_pending:
		var w2_prog: float = clampf(1.0 - _phase1_wave2_cd / 0.75, 0.0, 1.0)
		for sp_w: Vector2 in PHASE1_WAVE2_A_SPAWNS:
			floor_fx.draw_arc(sp_w, 8.0 + w2_prog * 18.0, 0.0, TAU, 18, Color(1.0, 0.56, 0.24, 0.72), 1.5)

	if _ambush_drop_pending:
		var r_prog: float = clampf(1.0 - _ambush_reinforce_cd / 0.60, 0.0, 1.0)
		for sp_r: Vector2 in _pending_reinforce_spots:
			floor_fx.draw_rect(Rect2(sp_r.x - 8.0, sp_r.y - 140.0, 16.0, 140.0), Color(0.76, 0.64, 0.52, 0.12))
			floor_fx.draw_arc(sp_r, 8.0 + r_prog * 18.0, 0.0, TAU, 20, Color(1.0, 0.42, 0.24, 0.78), 1.5)

	if _phase == MissionPhase.AMBUSH and _ambush_timer <= 2.2:
		var warn_p: float = clampf(1.0 - _ambush_timer / 2.2, 0.0, 1.0)
		floor_fx.draw_set_transform(STRELIZIA_LANDING_POS, 0.0, Vector2(1.0, 0.62))
		floor_fx.draw_arc(Vector2.ZERO, 18.0 + warn_p * 42.0, 0.0, TAU, 28, Color(1.0, 0.18, 0.28, 0.85), 2.0)
		floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ember_fx() -> void:
	for i: int in range(EMBER_SEEDS.size()):
		var seed_p: Vector2 = EMBER_SEEDS[i]
		var fi: float = float(i)
		var speed_y: float = 28.0 if _phase == MissionPhase.AMBUSH_INTRO else -(10.0 + float(i % 4) * 2.5)
		var dx: float = fposmod(seed_p.x + 500.0 + _anim_time * (8.0 + float(i % 3) * 2.5), 1000.0) - 500.0
		var dy: float = fposmod(seed_p.y + 300.0 + _anim_time * speed_y + sin(_anim_time * 1.4 + fi) * 5.0, 600.0) - 300.0
		var col: Color = Color(0.82, 0.72, 0.60, 0.65) if _phase == MissionPhase.AMBUSH_INTRO else (MAGMA_HOT if i % 3 == 0 else MAGMA_GLOW)
		col.a = 0.45 + 0.35 * sin(_anim_time * 2.2 + fi)
		ember_fx.draw_rect(Rect2(int(roundf(dx)), int(roundf(dy)), 2 if i % 2 == 0 else 1, 1), col)
