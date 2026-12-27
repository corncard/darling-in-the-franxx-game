extends Node2D

signal wave_changed(wave_num: int)

enum Sortie { EP1_BREACH, EP3_CAVERNS, EP4_OUTSKIRTS, EP6_DEFENSE }

# Ep 1 — Plantation 13 Breach (cool overcast steel & blasted concrete)
const EP1_GROUND_BASE: Color = Color("#2C323B")
const EP1_GROUND_DARK: Color = Color("#22272F")
const EP1_GROUND_SCORCH: Color = Color("#1B1F26")
const EP1_WALL_DARK: Color = Color("#151A22")
const EP1_WALL_MID: Color = Color("#212934")
const EP1_WALL_PANEL: Color = Color("#2E3847")
const EP1_WALL_RIM: Color = Color("#465466")
const EP1_HAZARD_YELLOW: Color = Color(0.84, 0.66, 0.24, 0.56)
const EP1_BREACH_VOID: Color = Color("#0C0F14")

# Ep 3 — Underground Caverns (dark magma-lit basalt cave)
const EP3_GROUND_BASE: Color = Color("#1C151B")
const EP3_GROUND_DARK: Color = Color("#140E13")
const EP3_GROUND_SHELF: Color = Color("#261C22")
const EP3_CRACK_DARK: Color = Color("#0E090C")
const EP3_CLIFF_SHADOW: Color = Color("#0B0709")
const EP3_CLIFF_WALL: Color = Color("#191216")
const EP3_CLIFF_RIM: Color = Color("#4D2A24")

# Ep 4 — Plantation 13 Outskirts (bleak ochre dust & tunnel sinkholes)
const EP4_GROUND_BASE: Color = Color("#6B4636")
const EP4_GROUND_DARK: Color = Color("#563629")
const EP4_GROUND_DUST: Color = Color("#7E5542")
const EP4_CRACK_DARK: Color = Color("#341E16")
const EP4_CLIFF_SHADOW: Color = Color("#241511")
const EP4_CLIFF_WALL: Color = Color("#39221A")
const EP4_CLIFF_SHELF: Color = Color("#4C2E23")
const EP4_CLIFF_RIM: Color = Color("#8E614B")
const EP4_HOLE_VOID: Color = Color("#120A08")

# Ep 6 — Plantation 26 Magma Refueling Defense (scorched iron-red volcanic basin)
const GROUND_BASE: Color = Color("#4A2C26")
const GROUND_DARK: Color = Color("#3B221D")
const GROUND_WARM: Color = Color("#57342C")
const CRACK_DARK: Color = Color("#281613")
const CLIFF_SHADOW: Color = Color("#181010")
const CLIFF_WALL: Color = Color("#261A19")
const CLIFF_SHELF: Color = Color("#352422")
const CLIFF_RIM: Color = Color("#5E3B31")

const MAGMA_CHASM: Color = Color("#1A0F0E")
const MAGMA_CRUST: Color = Color("#7D2516")
const MAGMA_GLOW: Color = Color("#D94B26")
const MAGMA_CORE: Color = Color("#FF9436")
const MAGMA_HOT: Color = Color("#FFC66B")

const PAD_DARK: Color = Color("#1A1F26")
const PAD_SLATE: Color = Color("#272F3A")
const PAD_RIM: Color = Color("#3A4656")
const CORE_CYAN: Color = Color("#38E8FF")

const EP1_MOHO_POS: Vector2 = Vector2(0.0, -110.0)
const EP4_CENTER_HOLE: Vector2 = Vector2(0.0, -130.0)
const EP4_LEFT_HOLE: Vector2 = Vector2(-220.0, -90.0)
const EP4_RIGHT_HOLE: Vector2 = Vector2(220.0, -90.0)
const EP4_SOUTH_AMBUSH: Vector2 = Vector2(0.0, 60.0)
const EP4_SOUTH_FALLBACK_L: Vector2 = Vector2(-180.0, 95.0)
const EP4_SOUTH_FALLBACK_R: Vector2 = Vector2(180.0, 95.0)

const BRIDGE_DEFENSE_Y: float = -168.0
const BRIDGE_PIPE_Y: float = -229.0
const BRIDGE_TARGET_POS: Vector2 = Vector2(0.0, -196.0)
const BRIDGE_CONRAD_DPS: float = 8.0
const BRIDGE_BOSS_DPS: float = 16.0

const DEF_LEFT_POS: Vector2 = Vector2(-215.0, 195.0)
const DEF_RIGHT_POS: Vector2 = Vector2(215.0, 195.0)
const DEF_TOP_POS: Vector2 = Vector2(0.0, 175.0)
const DEF_NW_POS: Vector2 = Vector2(-110.0, 185.0)
const DEF_NE_POS: Vector2 = Vector2(110.0, 185.0)

const DEF_BOSS_POS: Vector2 = Vector2(0.0, 165.0)
const DEF_BOSS_FALLBACK: Vector2 = Vector2(-150.0, 150.0)

# Two-line Ep. 6 defense: Squad 26 vanguard far south, Squad 13 actively guarding Kissing Bridge north.
const VANGUARD_LEFT_POS: Vector2 = Vector2(-152.0, 118.0)
const VANGUARD_CENTER_POS: Vector2 = Vector2(0.0, 132.0)
const VANGUARD_RIGHT_POS: Vector2 = Vector2(152.0, 118.0)

const S13_DELPHINIUM_POS: Vector2 = Vector2(-96.0, -148.0)
const S13_ARGENTEA_POS: Vector2 = Vector2(96.0, -148.0)
const S13_GENISTA_POS: Vector2 = Vector2(-196.0, -140.0)
const S13_CHLOROPHYTUM_POS: Vector2 = Vector2(196.0, -140.0)

const PIN_PLAYER_POS: Vector2 = Vector2(0.0, -192.0)
const PIN_BOSS_POS: Vector2 = Vector2(0.0, -134.0)
const AWAKEN_BOSS_POS: Vector2 = Vector2(0.0, 18.0)
const RIDE3_TRIGGER_RATIO: float = 0.45

@export var hound_scene: PackedScene
@export var moho_scene: PackedScene
@export var cube_scene: PackedScene = preload("res://scenes/klaxosaur_cube.tscn")
@export var ally_scene: PackedScene = preload("res://scenes/ally_franxx.tscn")
@export var delphinium_scene: PackedScene = preload("res://scenes/delphinium.tscn")
@export var argentea_scene: PackedScene = preload("res://scenes/argentea.tscn")
@export var genista_scene: PackedScene = preload("res://scenes/genista.tscn")
@export var chlorophytum_scene: PackedScene = preload("res://scenes/chlorophytum.tscn")
## Ep 4 Worm-type tunneling boss hook. When assigned, spawns at (0, -130) and connects
## hit, died, hp_changed, rumble_requested (and optional core_shattered). Null runs ambush waves.
@export var worm_scene: PackedScene
## 0 = auto from GameState.campaign_stage (posmod 4: 0 -> Ep. 1 Mohorovicic, 3 -> Ep. 6 Magma Transfer). 1..4 force a specific sortie.
@export_range(0, 4) var sortie_override: int = 0
@export var force_defense_route: bool = false
@export var hitstop_duration: float = 0.06
@export var heavy_hitstop_duration: float = 0.085
@export var hitstop_time_scale: float = 0.05
@export var shake_decay: float = 28.0

var ASH_SEEDS: Array[Vector2] = [
	Vector2(-420, -220), Vector2(-260, -140), Vector2(-90, -250), Vector2(130, -190),
	Vector2(320, -230), Vector2(440, -70), Vector2(-390, 20), Vector2(-170, 40),
	Vector2(70, -40), Vector2(260, 60), Vector2(-240, 190), Vector2(40, 160),
	Vector2(290, 195), Vector2(-40, 285),
]

var EP3_WAVE1_SPAWNS: Array[Vector2] = [
	Vector2(-175.0, -50.0), Vector2(175.0, -50.0), Vector2(0.0, -135.0),
]
var EP3_WAVE2_SPAWNS: Array[Vector2] = [
	Vector2(-255.0, -20.0), Vector2(255.0, -20.0), Vector2(-110.0, -145.0), Vector2(110.0, -145.0),
]
var EP3_WAVE3_SPAWNS: Array[Vector2] = [
	Vector2(-270.0, 50.0), Vector2(270.0, 50.0), Vector2(-135.0, -130.0), Vector2(135.0, -130.0), Vector2(0.0, -180.0),
]

@onready var floor_fx: Node2D = $FloorFX
@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var camera: Camera2D = $Entities/Player/Camera2D
@onready var outcrop_nw: StaticBody2D = $Entities/OutcropNW
@onready var outcrop_ne: StaticBody2D = $Entities/OutcropNE
@onready var outcrop_sw: StaticBody2D = $Entities/OutcropSW
@onready var ash_fx: Node2D = $AshFX
@onready var combat_hud: CanvasLayer = $CombatHUD
@onready var wave_label: Label = $CombatHUD/WaveLabel
@onready var zone_title: Label = $UI/ZoneTitle
@onready var banner_label: Label = $UI/BannerLabel
@onready var extract_prompt: Label = $UI/ExtractPrompt
@onready var boss_bar: Control = $UI/BossBar
@onready var boss_label: Label = $UI/BossBar/BossLabel
@onready var rig_bar: Control = $UI/RigBar
@onready var rig_label: Label = $UI/RigBar/RigLabel
@onready var damage_edge: Control = $UI/DamageEdge
@onready var fade_rect: ColorRect = $UI/FadeRect

var _sortie: Sortie = Sortie.EP1_BREACH
var _wave: int = 1
var _alive_hounds: int = 0
var _next_wave_pending: bool = false
var _next_wave_timer: float = 0.0
var _next_wave_id: int = 0
var _boss_spawn_pending: bool = false
var _boss_spawn_timer: float = 0.0
var _pending_boss_kind: String = ""

var _bridge_node: Node2D = null
var _bridge_target: Node2D = null
var _bridge_integrity: float = 100.0
var _breach_flash: float = 0.0
var _rig_progress: float = 0.0
var _rig_contested: bool = false
var _rig_sealed: bool = false
var _def_wave_b_spawned: bool = false
var _def_wave_c_spawned: bool = false
var _def_trickle_cd: float = 0.0

var _banner_tween: Tween
var _active_boss: CharacterBody2D = null
var _boss_hp_ratio: float = 1.0
var _boss_chip_ratio: float = 1.0
var _cleared: bool = false
var _transitioning: bool = false

var _shake: float = 0.0
var _hitstop_timer: Timer = Timer.new()
var _anim_time: float = 0.0
var _floor_fx_accum: float = 0.0
var _ash_accum: float = 0.0
var _fx_step: int = 0
var _blink_timer: float = 0.0
var _damage_edge_alpha: float = 0.0
var _last_dodge_slam_id: int = -1
var _active_hounds: Array[Node2D] = []
var _active_allies: Array[Node2D] = []
var _active_squad13: Array[CharacterBody2D] = []
var _delphinium_unit: CharacterBody2D = null

var _ride3_climax_triggered: bool = false
var _curse_climax_active: bool = false
var _blue_vein_alpha: float = 0.0
var _blue_vein_target: float = 0.0
var _gold_flash_alpha: float = 0.0
var _climax_tween: Tween


func _ready() -> void:
	Engine.time_scale = 1.0
	_sortie = _resolve_active_sortie()

	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	add_child(_hitstop_timer)

	player.connect("player_hit", _on_player_hit)
	player.connect("hp_changed", _on_player_hp_changed)
	player.connect("sync_changed", _on_player_sync_changed)
	wave_changed.connect(_on_wave_changed)
	floor_fx.draw.connect(_draw_floor_fx)
	ash_fx.draw.connect(_draw_ash_fx)
	boss_bar.draw.connect(_draw_boss_bar)
	rig_bar.draw.connect(_draw_rig_bar)
	damage_edge.draw.connect(_draw_damage_edge)

	_on_player_hp_changed(int(player.get("hp")), int(player.get("max_hp")))
	_on_player_sync_changed(float(player.get("sync")), float(player.get("max_sync")))
	_apply_outcrop_theme()
	queue_redraw()
	floor_fx.queue_redraw()

	fade_rect.modulate.a = 1.0
	var ft: Tween = create_tween()
	ft.tween_property(fade_rect, "modulate:a", 0.0, 0.24)

	match _sortie:
		Sortie.EP1_BREACH:
			_setup_ep1_breach()
		Sortie.EP3_CAVERNS:
			_setup_ep3_caverns()
		Sortie.EP4_OUTSKIRTS:
			_setup_ep4_outskirts()
		Sortie.EP6_DEFENSE:
			_setup_ep6_defense()

	var tt: Tween = create_tween()
	tt.tween_interval(1.45)
	tt.tween_property(zone_title, "modulate:a", 0.0, 0.45)
	tt.tween_callback(zone_title.hide)


func _resolve_active_sortie() -> Sortie:
	if force_defense_route:
		return Sortie.EP6_DEFENSE
	if sortie_override >= 1 and sortie_override <= 4:
		match sortie_override - 1:
			0:
				return Sortie.EP1_BREACH
			1:
				return Sortie.EP3_CAVERNS
			2:
				return Sortie.EP4_OUTSKIRTS
			_:
				return Sortie.EP6_DEFENSE
	var stage_idx: int = posmod(maxi(GameState.campaign_stage, 0), 5)
	if stage_idx == 3:
		return Sortie.EP6_DEFENSE
	return Sortie.EP1_BREACH


func _apply_outcrop_theme() -> void:
	var tint: Color = Color.WHITE
	match _sortie:
		Sortie.EP1_BREACH:
			tint = Color(0.68, 0.72, 0.80, 1.0)
		Sortie.EP3_CAVERNS:
			tint = Color(0.46, 0.36, 0.42, 1.0)
		Sortie.EP4_OUTSKIRTS:
			tint = Color(0.95, 0.78, 0.62, 1.0)
		Sortie.EP6_DEFENSE:
			tint = Color.WHITE
	outcrop_nw.modulate = tint
	outcrop_ne.modulate = tint
	outcrop_sw.modulate = tint


func _exit_tree() -> void:
	_cleanup_allies()
	_cleanup_hazards_and_adds()
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if _cleared and not _transitioning and event.is_action_pressed("interact"):
		_extract_to_mistilteinn()


func _physics_process(_delta: float) -> void:
	if _transitioning or _cleared:
		return
	var is_invuln: bool = is_instance_valid(player) and player.get("invulnerable") == true
	if not is_invuln:
		return
	_prune_hounds()
	for h: Node2D in _active_hounds:
		if is_instance_valid(h) and h.get("slam_active") == true:
			var sid: int = int(h.get("slam_id"))
			if sid != _last_dodge_slam_id and h.global_position.distance_to(player.global_position) <= 32.0:
				_last_dodge_slam_id = sid
				_shake = maxf(_shake, 2.0)
	if _active_boss != null and is_instance_valid(_active_boss):
		if is_instance_valid(_active_boss) and _active_boss.get("slam_active") == true:
			var boss_sid: int = int(_active_boss.get("slam_id"))
			if boss_sid != _last_dodge_slam_id and _active_boss.global_position.distance_to(player.global_position) <= 78.0:
				_last_dodge_slam_id = boss_sid
				_shake = maxf(_shake, 2.4)


func _process(delta: float) -> void:
	_shake = maxf(_shake - shake_decay * delta, 0.0)
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	_anim_time += delta

	if _blink_timer > 0.0:
		_blink_timer = maxf(_blink_timer - delta, 0.0)
		if _blink_timer <= 0.0:
			player.modulate.a = 1.0
		else:
			var blink_step: int = floori(_blink_timer / 0.065) % 2
			player.modulate.a = 0.36 if blink_step == 0 else 1.0

	if _damage_edge_alpha > 0.0:
		_damage_edge_alpha = maxf(_damage_edge_alpha - delta * 3.5, 0.0)
		damage_edge.queue_redraw()

	if _blue_vein_alpha != _blue_vein_target or _blue_vein_alpha > 0.005:
		var bv_speed: float = 2.6 if _blue_vein_alpha > _blue_vein_target else 7.5
		_blue_vein_alpha = move_toward(_blue_vein_alpha, _blue_vein_target, delta * bv_speed)
		damage_edge.queue_redraw()

	if _gold_flash_alpha > 0.0:
		_gold_flash_alpha = maxf(_gold_flash_alpha - delta * 2.2, 0.0)
		damage_edge.queue_redraw()

	if _sortie == Sortie.EP6_DEFENSE and not _transitioning and not _cleared:
		_process_ep6_defense(delta)

	if _next_wave_pending and not _transitioning and not _cleared:
		_next_wave_timer -= delta
		if _next_wave_timer <= 0.55:
			_shake = maxf(_shake, 2.0)
			floor_fx.queue_redraw()
		if _next_wave_timer <= 0.0:
			_next_wave_pending = false
			_execute_pending_wave(_next_wave_id)

	if _boss_spawn_pending and not _transitioning and not _cleared:
		_boss_spawn_timer -= delta
		if _boss_spawn_timer <= 0.90:
			_shake = maxf(_shake, 2.8)
			floor_fx.queue_redraw()
		if _boss_spawn_timer <= 0.0:
			_boss_spawn_pending = false
			_execute_pending_boss(_pending_boss_kind)

	if boss_bar.visible and _boss_chip_ratio > _boss_hp_ratio:
		_boss_chip_ratio = move_toward(_boss_chip_ratio, _boss_hp_ratio, delta * 0.85)
		boss_bar.queue_redraw()

	_floor_fx_accum += delta
	if _floor_fx_accum >= 0.20:
		_floor_fx_accum -= 0.20
		_fx_step = (_fx_step + 1) % 64
		floor_fx.queue_redraw()
		if _bridge_node != null and is_instance_valid(_bridge_node):
			_bridge_node.queue_redraw()

	_ash_accum += delta
	if _ash_accum >= 0.065:
		_ash_accum = 0.0
		ash_fx.queue_redraw()


# --- Sortie 1: Ep 1 — Plantation 13 Breach (Solo Mohorovicic, ZERO Conrads, Ride 1/3) ---

func _setup_ep1_breach() -> void:
	zone_title.text = "EP 1 · PLANTATION 13 BREACH — RIDE 1/3"
	rig_bar.visible = false
	_set_wave_text("RIDE 1/3 · BOSS", Color(1.0, 0.42, 0.36, 0.98))
	_queue_boss_spawn("moho", 1.0, "WARNING: MOHOROVICIC-CLASS", Color(1.0, 0.42, 0.36, 1.0))


# --- Sortie 2: Ep 3 — Underground Caverns (Conrad-Class waves only) ---

func _setup_ep3_caverns() -> void:
	zone_title.text = "EP 3 · UNDERGROUND CAVERNS"
	rig_bar.visible = false
	_spawn_ep3_wave(1)


func _spawn_ep3_wave(wave_num: int) -> void:
	_wave = wave_num
	wave_changed.emit(wave_num)
	_set_wave_text("WAVE %d/3" % wave_num, Color(0.96, 0.88, 0.74, 0.96))
	_shake = maxf(_shake, 3.4 + float(wave_num) * 0.4)
	var use_flash: bool = wave_num > 1
	if wave_num == 1:
		for pos: Vector2 in EP3_WAVE1_SPAWNS:
			_spawn_hound(pos, use_flash, false)
	elif wave_num == 2:
		for i: int in range(EP3_WAVE2_SPAWNS.size()):
			_spawn_hound(EP3_WAVE2_SPAWNS[i], use_flash, false)
	elif wave_num == 3:
		for i: int in range(EP3_WAVE3_SPAWNS.size()):
			_spawn_hound(EP3_WAVE3_SPAWNS[i], use_flash, false)
	floor_fx.queue_redraw()


# --- Sortie 3: Ep 4 — Plantation 13 Outskirts (Worm hook / subterranean ambush, Ride 2/3) ---

func _setup_ep4_outskirts() -> void:
	zone_title.text = "EP 4 · PLANTATION 13 OUTSKIRTS — RIDE 2/3"
	rig_bar.visible = false
	if worm_scene != null:
		_set_wave_text("RIDE 2/3 · BOSS", Color(1.0, 0.42, 0.36, 0.98))
		_queue_boss_spawn("worm", 1.15, "SEISMIC ALERT — WORM-CLASS", Color(1.0, 0.56, 0.30, 1.0))
	else:
		_show_banner("SEISMIC ALERT — TUNNEL BREACH", Color(1.0, 0.62, 0.32, 1.0), 1.45)
		_spawn_ep4_ambush_wave(1)


func _spawn_ep4_ambush_wave(wave_num: int) -> void:
	_wave = wave_num
	_set_wave_text("RIDE 2/3 · %d/2" % wave_num, Color(1.0, 0.78, 0.46, 0.98))
	_shake = maxf(_shake, 4.4)
	if wave_num == 1:
		_spawn_hound(EP4_LEFT_HOLE, true, false)
		_spawn_hound(EP4_RIGHT_HOLE, true, false)
		_spawn_hound(EP4_CENTER_HOLE, true, false)
	else:
		_spawn_hound(EP4_LEFT_HOLE, true, false)
		_spawn_hound(EP4_RIGHT_HOLE, true, false)
		_spawn_hound(EP4_CENTER_HOLE, true, false)
		var flank_pos: Vector2 = EP4_SOUTH_AMBUSH
		if is_instance_valid(player) and player.global_position.distance_to(EP4_SOUTH_AMBUSH) < 64.0:
			flank_pos = EP4_SOUTH_FALLBACK_R if player.global_position.x < 0.0 else EP4_SOUTH_FALLBACK_L
		_spawn_hound(flank_pos, true, false)
	floor_fx.queue_redraw()


func _spawn_ep4_worm_boss() -> void:
	if worm_scene == null:
		return
	var boss: CharacterBody2D = worm_scene.instantiate() as CharacterBody2D
	boss.position = EP4_CENTER_HOLE
	boss.set("target_player", player)
	entities.add_child(boss)
	_active_boss = boss
	boss.connect("hit", _on_hound_hit)
	boss.connect("died", _on_worm_died)
	if boss.has_signal("hp_changed"):
		boss.connect("hp_changed", _on_boss_hp_changed)
	if boss.has_signal("rumble_requested"):
		boss.connect("rumble_requested", _on_boss_rumble)
	if boss.has_signal("core_shattered"):
		boss.connect("core_shattered", _on_core_shattered)
	if boss.has_method("spawn_flash"):
		boss.call("spawn_flash")
	_boss_hp_ratio = 1.0
	_boss_chip_ratio = 1.0
	boss_label.text = "WORM-CLASS"
	boss_bar.visible = true
	boss_bar.queue_redraw()
	_shake = maxf(_shake, 5.8)
	floor_fx.queue_redraw()


func _on_worm_died(_world_pos: Vector2) -> void:
	if _transitioning or _cleared:
		return
	_active_boss = null
	boss_bar.visible = false
	_finish_sortie_victory("RIDE 2/3 — OUTSKIRTS CLEARED", false)


# --- Sortie 4: Ep 6 — Plantation 26 Magma Transfer Defense (Conrads ONLY -> Gutenberg, Ride 3/3) ---

func _setup_ep6_defense() -> void:
	zone_title.text = "EP 6 · KISSING BRIDGE DEFENSE — RIDE 3/3"
	_rig_progress = 0.0
	_bridge_integrity = 100.0
	_breach_flash = 0.0
	_rig_contested = false
	_rig_sealed = false
	_def_wave_b_spawned = false
	_def_wave_c_spawned = false
	_def_trickle_cd = 0.0
	_ride3_climax_triggered = false
	_curse_climax_active = false
	_blue_vein_alpha = 0.0
	_blue_vein_target = 0.0
	_gold_flash_alpha = 0.0
	# Shift north outcrops clear of the docked bulkheads & defense line (Ep. 6 only).
	outcrop_nw.position = Vector2(-350.0, -68.0)
	outcrop_ne.position = Vector2(360.0, -64.0)
	_build_kissing_bridge()
	rig_bar.visible = true
	_update_rig_label()
	rig_bar.queue_redraw()
	_set_wave_text("RIDE 3/3 · HOLD", Color(1.0, 0.84, 0.56, 0.96))
	_spawn_allies(null)
	_spawn_ep6_squad13_bridge_guard()
	_spawn_hound(DEF_LEFT_POS, true, false)
	_spawn_hound(DEF_RIGHT_POS, true, false)


func _build_kissing_bridge() -> void:
	if _bridge_target == null or not is_instance_valid(_bridge_target):
		_bridge_target = Node2D.new()
		_bridge_target.name = "KissingBridgeTarget"
		_bridge_target.position = BRIDGE_TARGET_POS
		add_child(_bridge_target)

	if _bridge_node != null and is_instance_valid(_bridge_node):
		_bridge_node.visible = true
		_bridge_node.queue_redraw()
		return

	var bridge: Node2D = Node2D.new()
	bridge.name = "KissingBridge"
	bridge.z_index = 0
	bridge.draw.connect(_draw_kissing_bridge.bind(bridge))
	add_child(bridge)
	_bridge_node = bridge
	_bridge_node.queue_redraw()


func _draw_kissing_bridge(bridge: Node2D) -> void:
	var pulse: float = 0.65 + 0.35 * sin(_anim_time * 6.0)
	var pipe_col: Color = CORE_CYAN if _rig_sealed else (Color("#FF3B4E") if (_rig_contested or _breach_flash > 0.1) else MAGMA_CORE)
	var trim_13: Color = Color("#D93848")
	var trim_26: Color = Color("#E5B84B")

	# Plantation 13 (Left Bulkhead) docked on north-west cliff.
	bridge.draw_rect(Rect2(-460.0, -270.0, 328.0, 68.0), PAD_DARK)
	bridge.draw_rect(Rect2(-456.0, -266.0, 320.0, 60.0), PAD_SLATE)
	bridge.draw_rect(Rect2(-456.0, -206.0, 320.0, 4.0), PAD_RIM)
	bridge.draw_rect(Rect2(-446.0, -260.0, 290.0, 3.0), trim_13)
	for bx: int in range(-430, -150, 48):
		bridge.draw_rect(Rect2(float(bx), -252.0, 34.0, 36.0), Color("#1E2530"))
		bridge.draw_rect(Rect2(float(bx + 2), -250.0, 30.0, 2.0), PAD_RIM)
	# Docking flange collar (left).
	bridge.draw_rect(Rect2(-144.0, -252.0, 16.0, 44.0), PAD_DARK)
	bridge.draw_rect(Rect2(-140.0, -248.0, 8.0, 36.0), PAD_RIM)

	# Plantation 26 (Right Bulkhead) docked on north-east cliff.
	bridge.draw_rect(Rect2(132.0, -270.0, 328.0, 68.0), PAD_DARK)
	bridge.draw_rect(Rect2(136.0, -266.0, 320.0, 60.0), PAD_SLATE)
	bridge.draw_rect(Rect2(136.0, -206.0, 320.0, 4.0), PAD_RIM)
	bridge.draw_rect(Rect2(156.0, -260.0, 290.0, 3.0), trim_26)
	for bx2: int in range(154, 420, 48):
		bridge.draw_rect(Rect2(float(bx2), -252.0, 34.0, 36.0), Color("#1E2530"))
		bridge.draw_rect(Rect2(float(bx2 + 2), -250.0, 30.0, 2.0), PAD_RIM)
	# Docking flange collar (right).
	bridge.draw_rect(Rect2(128.0, -252.0, 16.0, 44.0), PAD_DARK)
	bridge.draw_rect(Rect2(132.0, -248.0, 8.0, 36.0), PAD_RIM)

	# Kissing Conduit Bridge spanning the center gap (-128..128).
	bridge.draw_rect(Rect2(-128.0, -248.0, 256.0, 36.0), Color(0.0, 0.0, 0.0, 0.45))
	bridge.draw_rect(Rect2(-128.0, -246.0, 256.0, 34.0), PAD_DARK)
	bridge.draw_rect(Rect2(-128.0, -243.0, 256.0, 28.0), PAD_SLATE)
	bridge.draw_rect(Rect2(-128.0, -246.0, 256.0, 2.0), PAD_RIM)
	bridge.draw_rect(Rect2(-128.0, -214.0, 256.0, 2.0), PAD_RIM)
	for tx: int in range(-112, 113, 32):
		bridge.draw_rect(Rect2(float(tx), -243.0, 4.0, 28.0), PAD_DARK)

	# Glowing orange magma transfer pipe across the center gap.
	bridge.draw_rect(Rect2(-128.0, BRIDGE_PIPE_Y - 7.0, 256.0, 14.0), Color("#140B0C"))
	var fill_w: float = roundf(252.0 * clampf(_rig_progress / 100.0, 0.05, 1.0))
	var pipe_fill_col: Color = pipe_col.lerp(MAGMA_HOT, 0.35 * pulse)
	bridge.draw_rect(Rect2(-126.0, BRIDGE_PIPE_Y - 5.0, 252.0, 10.0), Color("#3A1A14"))
	bridge.draw_rect(Rect2(-126.0, BRIDGE_PIPE_Y - 5.0, fill_w, 10.0), pipe_fill_col)
	bridge.draw_rect(Rect2(-126.0, BRIDGE_PIPE_Y - 2.0, fill_w, 4.0), Color(1.0, 0.96, 0.85, 0.82))
	# Pipe clamp brackets.
	for cx: int in [-64, 0, 64]:
		bridge.draw_rect(Rect2(float(cx - 4), BRIDGE_PIPE_Y - 8.0, 8.0, 16.0), PAD_RIM)
		bridge.draw_rect(Rect2(float(cx - 2), BRIDGE_PIPE_Y - 7.0, 4.0, 14.0), PAD_DARK)
	# Bridge status beacons flanking center gap.
	bridge.draw_rect(Rect2(-136.0, -210.0, 6.0, 4.0), pipe_col)
	bridge.draw_rect(Rect2(130.0, -210.0, 6.0, 4.0), pipe_col)


func _process_ep6_defense(delta: float) -> void:
	_breach_flash = maxf(_breach_flash - delta * 2.5, 0.0)
	_prune_hounds()
	if _curse_climax_active:
		_rig_contested = false
		return
	_update_frontline_enemy_targets()

	var breach_dps: float = _compute_bridge_breach_dps()
	_rig_contested = breach_dps > 0.0
	if _rig_contested:
		_bridge_integrity = maxf(_bridge_integrity - breach_dps * delta, 0.0)
		_breach_flash = 1.0
		_shake = maxf(_shake, 1.4)
		if _bridge_integrity <= 0.0:
			_start_emergency_recall("BRIDGE BREACHED — RECALL")
			return

	if _rig_sealed:
		_update_rig_label()
		rig_bar.queue_redraw()
		return

	var rate: float = 0.35 if _rig_contested else 2.8
	_rig_progress = minf(_rig_progress + rate * delta, 100.0)
	_update_rig_label()
	rig_bar.queue_redraw()

	if not _def_wave_b_spawned and (_rig_progress >= 28.0 or _active_hounds.is_empty()):
		_def_wave_b_spawned = true
		_show_banner("CONRAD SWARM — SOUTH FLANK", Color(1.0, 0.62, 0.32, 1.0), 1.35)
		_spawn_hound(DEF_LEFT_POS, true, false)
		_spawn_hound(DEF_RIGHT_POS, true, false)
		_spawn_hound(DEF_TOP_POS, true, false)

	if not _def_wave_c_spawned and (_rig_progress >= 58.0 or (_def_wave_b_spawned and _active_hounds.is_empty())):
		_def_wave_c_spawned = true
		_show_banner("HEAVY SWARM PUSHING BRIDGE", Color(1.0, 0.48, 0.30, 1.0), 1.45)
		_spawn_hound(DEF_LEFT_POS, true, false)
		_spawn_hound(DEF_RIGHT_POS, true, false)
		_spawn_hound(DEF_NW_POS, true, false)
		_spawn_hound(DEF_NE_POS, true, false)

	if _def_wave_c_spawned and _rig_progress < 94.0:
		_def_trickle_cd = maxf(_def_trickle_cd - delta, 0.0)
		if _active_hounds.is_empty() and _def_trickle_cd <= 0.0:
			_def_trickle_cd = 2.6
			_spawn_hound(DEF_LEFT_POS, true, false)
			_spawn_hound(DEF_RIGHT_POS, true, false)

	if _rig_progress >= 100.0:
		_rig_sealed = true
		_rig_contested = false
		_update_rig_label()
		rig_bar.queue_redraw()
		_queue_boss_spawn("gutenberg", 1.9, "WARNING: GUTENBERG-CLASS", Color(1.0, 0.42, 0.36, 1.0))


func _update_frontline_enemy_targets() -> void:
	if _bridge_target == null or not is_instance_valid(_bridge_target):
		return
	for h: Node2D in _active_hounds:
		if not is_instance_valid(h):
			continue
		var near_player: bool = is_instance_valid(player) and h.global_position.distance_to(player.global_position) <= 130.0
		h.set("target_player", player if near_player else _bridge_target)
	if _active_boss != null and is_instance_valid(_active_boss):
		var near_p_b: bool = is_instance_valid(player) and _active_boss.global_position.distance_to(player.global_position) <= 145.0
		_active_boss.set("target_player", player if near_p_b else _bridge_target)


func _compute_bridge_breach_dps() -> float:
	var dps: float = 0.0
	for h: Node2D in _active_hounds:
		if is_instance_valid(h) and h.global_position.y <= BRIDGE_DEFENSE_Y:
			dps += BRIDGE_CONRAD_DPS
	if _active_boss != null and is_instance_valid(_active_boss):
		if _active_boss.global_position.y <= BRIDGE_DEFENSE_Y + 24.0:
			dps += BRIDGE_BOSS_DPS
	return dps


func _update_rig_label() -> void:
	var pct: int = clampi(int(roundf(_rig_progress)), 0, 100)
	var integ: int = clampi(int(roundf(_bridge_integrity)), 0, 100)
	if _rig_contested:
		rig_label.text = "BRIDGE BREACHED! %d%% · INT %d%%" % [pct, integ]
		rig_label.add_theme_color_override("font_color", Color(1.0, 0.40, 0.36, 1.0))
	elif _rig_sealed:
		rig_label.text = "MAGMA TRANSFER (KISSING) 100% · INT %d%%" % integ
		rig_label.add_theme_color_override("font_color", Color(0.72, 0.96, 1.0, 1.0))
	else:
		rig_label.text = "MAGMA TRANSFER (KISSING) %d%% · INT %d%%" % [pct, integ]
		rig_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.56, 1.0))


# --- Shared Wave / Boss Helpers ---

func _queue_next_wave(wave_id: int, delay: float) -> void:
	_next_wave_pending = true
	_next_wave_id = wave_id
	_next_wave_timer = delay
	floor_fx.queue_redraw()


func _execute_pending_wave(wave_id: int) -> void:
	match _sortie:
		Sortie.EP3_CAVERNS:
			_spawn_ep3_wave(wave_id)
		Sortie.EP4_OUTSKIRTS:
			_spawn_ep4_ambush_wave(wave_id)


func _queue_boss_spawn(kind: String, delay: float, banner_text: String, banner_col: Color) -> void:
	_boss_spawn_pending = true
	_boss_spawn_timer = delay
	_pending_boss_kind = kind
	floor_fx.queue_redraw()
	_show_banner(banner_text, banner_col, delay)


func _execute_pending_boss(kind: String) -> void:
	if kind == "moho":
		_spawn_moho_elite(EP1_MOHO_POS)
	elif kind == "worm":
		_spawn_ep4_worm_boss()
	elif kind == "gutenberg":
		_spawn_gutenberg_boss()


func _set_wave_text(text_val: String, color_val: Color) -> void:
	wave_label.text = text_val
	wave_label.add_theme_color_override("font_color", color_val)


func _prune_hounds() -> void:
	var alive: Array[Node2D] = []
	for h: Node2D in _active_hounds:
		if is_instance_valid(h) and not h.is_queued_for_deletion():
			alive.append(h)
	_active_hounds = alive
	_alive_hounds = _active_hounds.size()


func _spawn_hound(pos: Vector2, with_flash: bool, _is_acid: bool = false) -> void:
	if hound_scene == null:
		return
	var hound: CharacterBody2D = hound_scene.instantiate() as CharacterBody2D
	hound.position = pos
	hound.set("target_player", player)
	hound.set("acid_variant", false)
	entities.add_child(hound)
	_register_hound(hound, with_flash)


func _register_hound(hound: CharacterBody2D, with_flash: bool) -> void:
	_active_hounds.append(hound)
	_alive_hounds = _active_hounds.size()
	hound.connect("hit", _on_hound_hit)
	hound.connect("died", _on_hound_died)
	if hound.has_signal("core_shattered"):
		hound.connect("core_shattered", _on_core_shattered)
	if with_flash and hound.has_method("spawn_flash"):
		hound.call("spawn_flash")


func _on_hound_hit(_direction: Vector2, damage: int, is_dash_attack: bool) -> void:
	if damage <= 4 and not is_dash_attack:
		return
	var strength: float = 4.8 if is_dash_attack else 3.0
	var duration: float = heavy_hitstop_duration if is_dash_attack else hitstop_duration
	_hitstop_and_shake(strength, duration, hitstop_time_scale)


func _on_core_shattered(_world_pos: Vector2) -> void:
	_hitstop_and_shake(7.2, 0.135, 0.035)


func _on_hound_died(_world_pos: Vector2) -> void:
	if _transitioning or _cleared:
		return
	_alive_hounds = maxi(_alive_hounds - 1, 0)

	if _sortie == Sortie.EP6_DEFENSE:
		if not _rig_sealed:
			_rig_progress = minf(_rig_progress + 5.0, 100.0)
			_update_rig_label()
			rig_bar.queue_redraw()
		_hitstop_and_shake(4.4, 0.075, hitstop_time_scale)
		return

	if _alive_hounds > 0:
		_hitstop_and_shake(4.4, 0.075, hitstop_time_scale)
		return

	if _sortie == Sortie.EP3_CAVERNS:
		if _wave < 3:
			_hitstop_and_shake(4.8, 0.085, hitstop_time_scale)
			_queue_next_wave(_wave + 1, 1.05)
		else:
			_finish_sortie_victory("CAVERNS CLEARED", false)
	elif _sortie == Sortie.EP4_OUTSKIRTS and worm_scene == null:
		if _wave == 1:
			_hitstop_and_shake(4.8, 0.085, hitstop_time_scale)
			_show_banner("SECOND TREMOR INBOUND", Color(1.0, 0.54, 0.28, 1.0), 1.1)
			_queue_next_wave(2, 1.15)
		else:
			_finish_sortie_victory("RIDE 2/3 — OUTSKIRTS CLEARED", false)


func _spawn_moho_elite(spawn_pos: Vector2) -> void:
	if moho_scene == null:
		return
	_shake = maxf(_shake, 5.2)
	var boss: CharacterBody2D = moho_scene.instantiate() as CharacterBody2D
	boss.position = spawn_pos
	boss.set("target_player", player)
	entities.add_child(boss)
	_active_boss = boss
	boss.connect("hit", _on_hound_hit)
	boss.connect("died", _on_moho_died)
	boss.connect("hp_changed", _on_boss_hp_changed)
	boss.connect("rumble_requested", _on_boss_rumble)
	if boss.has_signal("core_shattered"):
		boss.connect("core_shattered", _on_core_shattered)
	if boss.has_method("spawn_flash"):
		boss.call("spawn_flash")
	_boss_hp_ratio = 1.0
	_boss_chip_ratio = 1.0
	boss_label.text = "MOHOROVICIC-CLASS"
	boss_bar.visible = true
	boss_bar.queue_redraw()
	floor_fx.queue_redraw()


func _on_boss_hp_changed(current_hp: int, max_hp_val: int) -> void:
	_boss_hp_ratio = clampf(float(current_hp) / maxf(float(max_hp_val), 1.0), 0.0, 1.0)
	if _boss_chip_ratio < _boss_hp_ratio:
		_boss_chip_ratio = _boss_hp_ratio
	boss_bar.queue_redraw()
	if _sortie == Sortie.EP6_DEFENSE and not _ride3_climax_triggered and not _cleared and not _transitioning and _active_boss != null and is_instance_valid(_active_boss):
		if _boss_hp_ratio <= RIDE3_TRIGGER_RATIO:
			_start_ride3_curse_climax()


func _on_boss_rumble(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _on_moho_died(_world_pos: Vector2) -> void:
	if _transitioning or _cleared:
		return
	_active_boss = null
	boss_bar.visible = false
	_finish_sortie_victory("RIDE 1/3 — BREACH CLEARED", true)


func _get_gutenberg_spawn_pos() -> Vector2:
	if is_instance_valid(player) and player.global_position.distance_to(DEF_BOSS_POS) < 76.0:
		return DEF_BOSS_FALLBACK
	return DEF_BOSS_POS


func _spawn_gutenberg_boss() -> void:
	if cube_scene == null:
		return
	_wave = 4
	wave_changed.emit(4)
	_set_wave_text("RIDE 3/3 · BOSS", Color(1.0, 0.42, 0.36, 0.98))
	_shake = maxf(_shake, 5.8)
	var boss: CharacterBody2D = cube_scene.instantiate() as CharacterBody2D
	boss.position = _get_gutenberg_spawn_pos()
	boss.set("target_player", player)
	if _sortie == Sortie.EP6_DEFENSE and not _ride3_climax_triggered:
		var b_max: int = int(boss.get("max_hp"))
		boss.set("climax_hp_floor", maxi(roundi(float(b_max) * 0.44), 1))
	entities.add_child(boss)
	_active_boss = boss
	boss.connect("hit", _on_hound_hit)
	boss.connect("died", _on_gutenberg_died)
	boss.connect("hp_changed", _on_boss_hp_changed)
	boss.connect("rumble_requested", _on_boss_rumble)
	if boss.has_signal("core_shattered"):
		boss.connect("core_shattered", _on_core_shattered)
	if boss.has_signal("phase_two_started"):
		boss.connect("phase_two_started", _on_gutenberg_phase_two)
	if boss.has_signal("add_spawned"):
		boss.connect("add_spawned", _on_gutenberg_add_spawned)
	if boss.has_method("spawn_flash"):
		boss.call("spawn_flash")
	_boss_hp_ratio = 1.0
	_boss_chip_ratio = 1.0
	boss_label.text = "GUTENBERG-CLASS"
	boss_bar.visible = true
	boss_bar.queue_redraw()
	for ally: Node2D in _active_allies:
		if is_instance_valid(ally):
			ally.set("target_boss", boss)
	floor_fx.queue_redraw()


func _on_gutenberg_phase_two() -> void:
	boss_label.text = "GUTENBERG — SIEGE RAM"
	_show_banner("GUTENBERG — SIEGE FORM", Color(0.45, 0.96, 1.0, 1.0), 1.45)


func _on_gutenberg_add_spawned(enemy: CharacterBody2D) -> void:
	_register_hound(enemy, false)


func _spawn_allies(boss: CharacterBody2D) -> void:
	_cleanup_allies()
	if ally_scene == null:
		return
	var positions: Array[Vector2] = [VANGUARD_LEFT_POS, VANGUARD_CENTER_POS, VANGUARD_RIGHT_POS]
	var signs: Array[float] = [1.0, -1.0, 1.0]
	for i: int in range(positions.size()):
		var ally: CharacterBody2D = ally_scene.instantiate() as CharacterBody2D
		ally.position = positions[i]
		ally.set("orbit_sign", signs[i])
		ally.set("hold_frontline", true)
		ally.set("anchor_pos", positions[i])
		ally.set("target_boss", boss)
		entities.add_child(ally)
		ally.connect("ko_rumble", _on_boss_rumble)
		if ally.has_method("spawn_flash"):
			ally.call("spawn_flash")
		_active_allies.append(ally)


func _cleanup_allies() -> void:
	for ally: Node2D in _active_allies:
		if is_instance_valid(ally):
			ally.queue_free()
	_active_allies.clear()
	for unit: CharacterBody2D in _active_squad13:
		if is_instance_valid(unit):
			unit.queue_free()
	_active_squad13.clear()
	_delphinium_unit = null
	if get_tree() != null:
		for proj: Node in get_tree().get_nodes_in_group("ally_projectile"):
			if is_instance_valid(proj):
				proj.queue_free()
		for f_proj: Node in get_tree().get_nodes_in_group("franxx_projectile"):
			if is_instance_valid(f_proj):
				f_proj.queue_free()


func _cleanup_hazards_and_adds() -> void:
	if get_tree() != null:
		for puddle: Node in get_tree().get_nodes_in_group("acid_puddle"):
			if is_instance_valid(puddle):
				puddle.queue_free()
	for h: Node2D in _active_hounds:
		if is_instance_valid(h):
			h.queue_free()
	_active_hounds.clear()


func _on_gutenberg_died(_world_pos: Vector2) -> void:
	if _transitioning:
		return
	_active_boss = null
	boss_bar.visible = false
	_cleanup_hazards_and_adds()
	_finish_sortie_victory("RIDE 3/3 — TRANSFER COMPLETE", false)


func _finish_sortie_victory(_banner_text: String, set_moho_debrief: bool) -> void:
	if _transitioning or _cleared:
		return
	_cleared = true
	_transitioning = true
	_next_wave_pending = false
	_boss_spawn_pending = false
	if _banner_tween:
		_banner_tween.kill()
	floor_fx.queue_redraw()

	if set_moho_debrief:
		GameState.moho_debrief_pending = true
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
	extract_prompt.visible = false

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


func _show_banner(text_val: String, color_val: Color, duration: float) -> void:
	if _banner_tween:
		_banner_tween.kill()
	banner_label.text = text_val
	banner_label.add_theme_color_override("font_color", color_val)
	banner_label.modulate.a = 0.0
	banner_label.visible = true
	extract_prompt.visible = false
	var hold_time: float = maxf(duration - 0.50, 0.25)
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(hold_time)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.30)
	_banner_tween.tween_callback(banner_label.hide)


func _on_player_hp_changed(current_hp: int, max_hp_val: int) -> void:
	combat_hud.call("set_hp", current_hp, max_hp_val)


func _on_player_sync_changed(current_sync: float, max_sync_val: float) -> void:
	combat_hud.call("set_sync", current_sync, max_sync_val, is_instance_valid(player) and player.get("is_overdrive") == true)


func _on_wave_changed(wave_num: int) -> void:
	combat_hud.call("set_wave", wave_num)


func _on_player_hit(_direction: Vector2) -> void:
	if _cleared or _transitioning:
		return
	_blink_timer = 0.75
	_damage_edge_alpha = 1.0
	damage_edge.queue_redraw()
	_hitstop_and_shake(3.4, hitstop_duration, hitstop_time_scale)
	if int(player.get("hp")) <= 0:
		_start_emergency_recall()


func _start_emergency_recall(banner_text: String = "EMERGENCY RECALL") -> void:
	if _transitioning or _cleared:
		return
	_transitioning = true
	_next_wave_pending = false
	_boss_spawn_pending = false
	_curse_climax_active = false
	if _climax_tween != null and _climax_tween.is_valid():
		_climax_tween.kill()
	_cleanup_allies()
	_cleanup_hazards_and_adds()
	boss_bar.visible = false
	rig_bar.visible = false
	player.set_physics_process(false)
	player.modulate.a = 1.0
	_hitstop_timer.stop()
	Engine.time_scale = 1.0

	banner_label.text = banner_text
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34, 1.0))
	banner_label.modulate.a = 1.0
	banner_label.visible = true
	extract_prompt.visible = false

	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_interval(0.55)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.30)
	t.tween_callback(func() -> void:
		_hitstop_timer.stop()
		Engine.time_scale = 1.0
		GameState.mark_emergency_recall()
		get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn")
	)


func _extract_to_mistilteinn() -> void:
	_transitioning = true
	extract_prompt.visible = false
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	GameState.reset_for_sortie_victory()
	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.25)
	t.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn"))


func _hitstop_and_shake(strength: float, duration: float, scale_val: float) -> void:
	if _transitioning:
		return
	Engine.time_scale = scale_val
	_hitstop_timer.start(maxf(_hitstop_timer.time_left, duration))
	_shake = maxf(_shake, strength)


# --- HUD Drawing ---

func _draw_boss_bar() -> void:
	boss_bar.draw_rect(Rect2(24.0, 14.0, 192.0, 6.0), Color("#10141B"))
	boss_bar.draw_rect(Rect2(26.0, 15.0, 188.0, 4.0), Color("#24161A"))
	var chip_w: float = roundf(188.0 * _boss_chip_ratio)
	if chip_w > 0.0:
		boss_bar.draw_rect(Rect2(26.0, 15.0, chip_w, 4.0), Color(1.0, 0.88, 0.65, 0.85))
	var fill_w: float = roundf(188.0 * _boss_hp_ratio)
	if fill_w > 0.0:
		var critical: bool = _boss_hp_ratio < 0.25
		var fill_col: Color = Color("#FF4A4A") if critical else CORE_CYAN
		var hi_col: Color = Color(1.0, 0.85, 0.85, 0.85) if critical else Color(0.85, 0.98, 1.0, 0.85)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 4.0), fill_col)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 1.0), hi_col)


func _draw_rig_bar() -> void:
	rig_bar.draw_rect(Rect2(24.0, 10.0, 192.0, 5.0), Color("#10141B"))
	rig_bar.draw_rect(Rect2(26.0, 11.0, 188.0, 3.0), Color("#24161A"))
	var ratio: float = clampf(_rig_progress / 100.0, 0.0, 1.0)
	var fill_w: float = roundf(188.0 * ratio)
	if fill_w > 0.0:
		var fill_col: Color = CORE_CYAN if _rig_sealed else (Color("#FF4A4A") if _rig_contested else MAGMA_CORE)
		rig_bar.draw_rect(Rect2(26.0, 11.0, fill_w, 3.0), fill_col)
		rig_bar.draw_rect(Rect2(26.0, 11.0, fill_w, 1.0), Color(1.0, 0.95, 0.85, 0.72))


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

	if _blue_vein_alpha > 0.01:
		var b_outer: Color = Color(0.05, 0.62, 1.0, 0.34 * _blue_vein_alpha)
		var b_inner: Color = Color(0.18, 0.85, 1.0, 0.16 * _blue_vein_alpha)
		var vein_col: Color = Color(0.22, 0.91, 1.0, 0.88 * _blue_vein_alpha)
		var core_col: Color = Color(0.92, 1.0, 1.0, 0.72 * _blue_vein_alpha)
		damage_edge.draw_rect(Rect2(0, 0, 640, 10), b_outer)
		damage_edge.draw_rect(Rect2(0, 350, 640, 10), b_outer)
		damage_edge.draw_rect(Rect2(0, 10, 10, 340), b_outer)
		damage_edge.draw_rect(Rect2(630, 10, 10, 340), b_outer)
		damage_edge.draw_rect(Rect2(10, 10, 620, 8), b_inner)
		damage_edge.draw_rect(Rect2(10, 342, 620, 8), b_inner)
		var veins: Array[PackedVector2Array] = [
			PackedVector2Array([Vector2(0, 18), Vector2(44, 34), Vector2(82, 26), Vector2(126, 52)]),
			PackedVector2Array([Vector2(44, 34), Vector2(68, 66), Vector2(96, 84)]),
			PackedVector2Array([Vector2(640, 22), Vector2(592, 42), Vector2(548, 30), Vector2(506, 62)]),
			PackedVector2Array([Vector2(592, 42), Vector2(562, 74), Vector2(534, 90)]),
			PackedVector2Array([Vector2(0, 336), Vector2(48, 314), Vector2(96, 326), Vector2(138, 294)]),
			PackedVector2Array([Vector2(640, 340), Vector2(586, 312), Vector2(542, 324), Vector2(496, 288)]),
		]
		for v_pts: PackedVector2Array in veins:
			damage_edge.draw_polyline(v_pts, vein_col, 3.0, false)
			damage_edge.draw_polyline(v_pts, core_col, 1.0, false)

	if _gold_flash_alpha > 0.01:
		var g_outer: Color = Color(1.0, 0.80, 0.28, 0.42 * _gold_flash_alpha)
		var g_inner: Color = Color(0.95, 0.22, 0.30, 0.22 * _gold_flash_alpha)
		damage_edge.draw_rect(Rect2(0, 0, 640, 14), g_outer)
		damage_edge.draw_rect(Rect2(0, 346, 640, 14), g_outer)
		damage_edge.draw_rect(Rect2(0, 14, 14, 332), g_outer)
		damage_edge.draw_rect(Rect2(626, 14, 14, 332), g_outer)
		damage_edge.draw_rect(Rect2(14, 14, 612, 10), g_inner)
		damage_edge.draw_rect(Rect2(14, 336, 612, 10), g_inner)


# --- Ep 6 Two-Line Squad 13 Bridge Guard & Ride-3 Curse Climax ---

func _spawn_ep6_squad13_bridge_guard() -> void:
	for old_u: CharacterBody2D in _active_squad13:
		if is_instance_valid(old_u):
			old_u.queue_free()
	_active_squad13.clear()
	_delphinium_unit = null

	var scenes: Array[PackedScene] = [delphinium_scene, argentea_scene, genista_scene, chlorophytum_scene]
	var anchors: Array[Vector2] = [S13_DELPHINIUM_POS, S13_ARGENTEA_POS, S13_GENISTA_POS, S13_CHLOROPHYTUM_POS]
	for i: int in range(scenes.size()):
		var sc: PackedScene = scenes[i]
		if sc == null:
			continue
		var unit: CharacterBody2D = sc.instantiate() as CharacterBody2D
		unit.position = anchors[i]
		unit.set("is_player_controlled", false)
		unit.set("guard_post_active", true)
		unit.set("guard_anchor", anchors[i])
		unit.set("guard_patrol_radius", 30.0)
		unit.set("guard_leash_radius", 135.0)
		unit.set("ai_detect_range", 275.0)
		unit.set("ai_cap_nonlethal_on_heavy", true)
		entities.add_child(unit)
		unit.call("set_ai_tier", 1)
		_active_squad13.append(unit)
		if i == 0:
			_delphinium_unit = unit


func _set_battlefield_paused(paused: bool) -> void:
	if paused and get_tree() != null:
		for proj: Node in get_tree().get_nodes_in_group("ally_projectile"):
			if is_instance_valid(proj):
				proj.queue_free()
		for f_proj: Node in get_tree().get_nodes_in_group("franxx_projectile"):
			if is_instance_valid(f_proj):
				f_proj.queue_free()
	for ally: Node2D in _active_allies:
		if is_instance_valid(ally):
			ally.set_physics_process(not paused)
	for unit: CharacterBody2D in _active_squad13:
		if is_instance_valid(unit):
			if paused:
				unit.call("set_combat_paused", true)
				if absf(unit.global_position.x) < 68.0 and unit.global_position.y < -96.0:
					var side_x: float = -96.0 if unit.global_position.x <= 0.0 else 96.0
					unit.global_position = Vector2(side_x, -148.0)
			else:
				unit.call("set_combat_paused", false)
	for h: Node2D in _active_hounds:
		if not is_instance_valid(h):
			continue
		h.set_physics_process(not paused)
		if paused:
			h.set("slam_active", false)
			if h.global_position.distance_to(PIN_PLAYER_POS) < 88.0:
				var away: Vector2 = (h.global_position - PIN_PLAYER_POS).normalized()
				if away.length() < 0.2:
					away = Vector2.DOWN
				h.global_position = PIN_PLAYER_POS + Vector2(away.x, absf(away.y) + 0.5).normalized() * 108.0


func _start_ride3_curse_climax() -> void:
	_ride3_climax_triggered = true
	_curse_climax_active = true
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	_blink_timer = 0.0
	player.modulate.a = 1.0

	_blue_vein_alpha = 1.0
	_blue_vein_target = 0.42
	damage_edge.queue_redraw()
	_show_banner("RIDE 3 STRAIN — STAMEN FLATLINE", Color("#38E8FF"), 1.65)
	_set_wave_text("RIDE 3/3 · CRITICAL", Color("#38E8FF"))

	_set_battlefield_paused(true)
	if _active_boss != null and is_instance_valid(_active_boss):
		_active_boss.call("enter_climax_hold")

	# Delphinium kneels ONLY here at the start of the 4.5s hammer-pin timer.
	if _delphinium_unit != null and is_instance_valid(_delphinium_unit):
		_delphinium_unit.global_position = Vector2(
			clampf(_delphinium_unit.global_position.x, -180.0, -72.0),
			clampf(_delphinium_unit.global_position.y, -176.0, -120.0)
		)
		_delphinium_unit.call("enter_shock_kneel", PIN_PLAYER_POS)
		_spawn_floating_world_label("DELPHINIUM OFFLINE — ICHIGO IN SHOCK", _delphinium_unit.global_position + Vector2(0.0, -56.0), Color("#9AA4B2"), 3.2)

	# Lock Strelizia in crimson Stampede visuals, clamp at 1 HP, knock against bridge bulkhead.
	player.call("enter_pinned_stampede")
	player.call("apply_scripted_pin_slam", 1)

	if _climax_tween != null and _climax_tween.is_valid():
		_climax_tween.kill()
	_climax_tween = create_tween()

	# Automatic ~4.50s hammer-pin timeline (0.00s -> 4.50s).
	_climax_tween.set_parallel(true)
	_climax_tween.tween_property(player, "global_position", PIN_PLAYER_POS, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if _active_boss != null and is_instance_valid(_active_boss):
		_climax_tween.tween_property(_active_boss, "global_position", PIN_BOSS_POS, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_climax_tween.chain().set_parallel(false)
	_climax_tween.tween_callback(func() -> void:
		_shake = maxf(_shake, 6.4)
		_spawn_bridge_pin_sparks(PIN_PLAYER_POS, Color("#FF2442"), Color("#38E8FF"), 20)
		if _active_boss != null and is_instance_valid(_active_boss):
			_active_boss.call("morph_arms_to_siege_hammer")
	)
	_climax_tween.tween_interval(0.47)
	_climax_tween.tween_callback(_execute_climax_slam.bind(1))
	_climax_tween.tween_interval(1.00)
	_climax_tween.tween_callback(_execute_climax_slam.bind(2))
	_climax_tween.tween_interval(1.00)
	_climax_tween.tween_callback(_execute_climax_slam.bind(3))
	_climax_tween.tween_interval(1.00)
	_climax_tween.tween_callback(_execute_climax_slam.bind(4))
	_climax_tween.tween_interval(0.65)
	_climax_tween.tween_callback(_trigger_curse_broken_awakening)


func _execute_climax_slam(slam_num: int) -> void:
	if _transitioning or _cleared:
		return
	if _active_boss != null and is_instance_valid(_active_boss):
		_active_boss.call("execute_pin_hammer_slam")
	player.call("apply_scripted_pin_slam", 1)
	_shake = maxf(_shake, 7.6 + float(slam_num) * 0.45)
	_blue_vein_alpha = maxf(_blue_vein_alpha, 0.72)
	damage_edge.queue_redraw()
	_spawn_bridge_pin_sparks(PIN_PLAYER_POS + Vector2(0.0, -10.0), Color("#FF3B4E"), Color("#FFD54F"), 18)


func _trigger_curse_broken_awakening() -> void:
	if _transitioning or _cleared:
		return
	_blue_vein_target = 0.0
	_blue_vein_alpha = 0.0
	_gold_flash_alpha = 1.0
	damage_edge.queue_redraw()
	_shake = maxf(_shake, 9.4)
	_spawn_awakening_blast(PIN_PLAYER_POS)

	if _active_boss != null and is_instance_valid(_active_boss):
		_active_boss.call("shove_back_and_expose_golden_core", AWAKEN_BOSS_POS)
		boss_label.text = "GUTENBERG — CORE EXPOSED"

	player.call("awaken_true_strelizia")
	_show_banner("CURSE BROKEN — STRELIZIA AWAKENED!", Color("#FFD54F"), 2.20)
	_set_wave_text("RIDE 3/3 · AWAKENED", Color("#FFD54F"))

	for h: Node2D in _active_hounds:
		if is_instance_valid(h) and h.global_position.distance_to(PIN_PLAYER_POS) < 130.0:
			h.global_position = Vector2(h.global_position.x, maxf(h.global_position.y, -48.0))
	_set_battlefield_paused(false)
	if _delphinium_unit != null and is_instance_valid(_delphinium_unit):
		_delphinium_unit.call("stand_from_kneel")
		_spawn_floating_world_label("DELPHINIUM: BACK ONLINE", _delphinium_unit.global_position + Vector2(0.0, -56.0), Color("#38E8FF"), 1.8)
	_curse_climax_active = false


func _spawn_bridge_pin_sparks(world_pos: Vector2, c_a: Color, c_b: Color, count: int) -> void:
	var fx: CPUParticles2D = CPUParticles2D.new()
	fx.z_index = 4
	fx.position = world_pos
	fx.one_shot = true
	fx.explosiveness = 0.94
	fx.amount = count
	fx.lifetime = 0.36
	fx.spread = 180.0
	fx.gravity = Vector2(0.0, 220.0)
	fx.initial_velocity_min = 60.0
	fx.initial_velocity_max = 175.0
	fx.scale_amount_min = 1.8
	fx.scale_amount_max = 3.4
	var grad: Gradient = Gradient.new()
	grad.set_color(0, c_b)
	grad.add_point(0.45, c_a)
	grad.set_color(1, Color(c_a.r, c_a.g, c_a.b, 0.0))
	fx.color_ramp = grad
	fx.emitting = true
	entities.add_child(fx)
	var ft: Tween = fx.create_tween()
	ft.tween_interval(0.45)
	ft.tween_callback(fx.queue_free)


func _spawn_awakening_blast(world_pos: Vector2) -> void:
	_spawn_bridge_pin_sparks(world_pos + Vector2(0.0, -14.0), Color("#FF2442"), Color("#FFD54F"), 38)
	var blast: Node2D = Node2D.new()
	blast.z_index = 3
	blast.position = world_pos + Vector2(0.0, -12.0)
	entities.add_child(blast)

	var ring_a: Polygon2D = Polygon2D.new()
	ring_a.color = Color(1.0, 0.84, 0.31, 0.86)
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(20):
		var a: float = (TAU / 20.0) * float(i)
		pts.append(Vector2(cos(a) * 18.0, sin(a) * 12.0))
	ring_a.polygon = pts
	blast.add_child(ring_a)

	var ring_b: Polygon2D = Polygon2D.new()
	ring_b.color = Color(1.0, 0.14, 0.26, 0.90)
	ring_b.polygon = pts
	ring_b.scale = Vector2(0.65, 0.65)
	blast.add_child(ring_b)

	var t: Tween = blast.create_tween().set_parallel(true)
	t.tween_property(ring_a, "scale", Vector2(10.5, 10.5), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(ring_a, "modulate:a", 0.0, 0.42)
	t.tween_property(ring_b, "scale", Vector2(7.8, 7.8), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(ring_b, "modulate:a", 0.0, 0.36)
	t.chain().set_parallel(false)
	t.tween_callback(blast.queue_free)


func _spawn_floating_world_label(text_val: String, world_pos: Vector2, color_val: Color, duration: float) -> void:
	var lbl: Label = Label.new()
	lbl.z_index = 5
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.96))
	lbl.add_theme_color_override("font_color", color_val)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(140.0, 14.0)
	lbl.position = world_pos - Vector2(70.0, 0.0)
	entities.add_child(lbl)
	var t: Tween = lbl.create_tween()
	t.tween_property(lbl, "position:y", lbl.position.y - 12.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(maxf(duration - 0.72, 0.35))
	t.tween_property(lbl, "modulate:a", 0.0, 0.34)
	t.tween_callback(lbl.queue_free)


# --- Environment Rendering (4 Distinct Act 1 Arenas) ---

func _draw() -> void:
	match _sortie:
		Sortie.EP1_BREACH:
			_draw_ep1_breach()
		Sortie.EP3_CAVERNS:
			_draw_ep3_caverns()
		Sortie.EP4_OUTSKIRTS:
			_draw_ep4_outskirts()
		Sortie.EP6_DEFENSE:
			_draw_ep6_defense()


func _draw_ep1_breach() -> void:
	# Exterior Plantation 13 perimeter apron (concrete & steel blast yard).
	draw_rect(Rect2(-620, -440, 1240, 880), EP1_GROUND_BASE)
	for gx: int in range(-512, 513, 64):
		for gy: int in range(-320, 321, 64):
			var h: int = posmod(gx * 3 + gy * 7, 5)
			if h == 0:
				draw_rect(Rect2(gx, gy, 64, 64), EP1_GROUND_DARK)
			draw_rect(Rect2(gx, gy, 1, 64), Color(0.10, 0.12, 0.16, 0.45))
			draw_rect(Rect2(gx, gy, 64, 1), Color(0.10, 0.12, 0.16, 0.45))

	# Perimeter yellow-black hazard line across the north breach apron.
	for hx: int in range(-480, 480, 24):
		draw_rect(Rect2(hx, -206, 12, 4), EP1_HAZARD_YELLOW)
		draw_rect(Rect2(hx + 12, -206, 12, 4), EP1_WALL_DARK)

	# Heavy scorch crater beneath the breached wall & Mohorovicic impact zone.
	var crater_outer: PackedVector2Array = PackedVector2Array([
		Vector2(-118, -250), Vector2(118, -250), Vector2(96, -86), Vector2(36, -54),
		Vector2(-48, -58), Vector2(-104, -108)
	])
	var crater_inner: PackedVector2Array = PackedVector2Array([
		Vector2(-74, -220), Vector2(74, -220), Vector2(58, -108), Vector2(0, -82),
		Vector2(-60, -112)
	])
	draw_colored_polygon(crater_outer, EP1_GROUND_DARK)
	draw_colored_polygon(crater_inner, EP1_GROUND_SCORCH)
	draw_line(Vector2(-70, -120), Vector2(-165, -72), EP1_WALL_DARK, 2.0, false)
	draw_line(Vector2(62, -114), Vector2(154, -56), EP1_WALL_DARK, 2.0, false)
	draw_line(Vector2(-18, -82), Vector2(-36, -12), EP1_WALL_DARK, 1.5, false)

	# South steel sortie staging pad & recessed drainage drop-off.
	var trench: PackedVector2Array = PackedVector2Array([
		Vector2(-610, 265), Vector2(-475, 205), Vector2(-360, 275), Vector2(-220, 295),
		Vector2(-96, 320), Vector2(-80, 342), Vector2(80, 342), Vector2(96, 320),
		Vector2(235, 295), Vector2(380, 270), Vector2(485, 195), Vector2(610, 275),
		Vector2(610, 430), Vector2(-610, 430)
	])
	draw_colored_polygon(trench, EP1_BREACH_VOID)
	_draw_deployment_pad()

	# Plantation 13 towering North Containment Metal Wall — torn open in the center.
	draw_rect(Rect2(-610, -430, 1220, 180), EP1_WALL_DARK)
	# Left & Right intact armored bulkhead sections.
	draw_rect(Rect2(-610, -430, 482, 165), EP1_WALL_MID)
	draw_rect(Rect2(128, -430, 482, 165), EP1_WALL_MID)
	for px: int in range(-560, -150, 64):
		draw_rect(Rect2(px, -365, 56, 86), EP1_WALL_PANEL)
		draw_rect(Rect2(px, -365, 56, 2), EP1_WALL_RIM)
		draw_rect(Rect2(px + 26, -365, 2, 86), EP1_WALL_DARK)
	for px: int in range(152, 560, 64):
		draw_rect(Rect2(px, -365, 56, 86), EP1_WALL_PANEL)
		draw_rect(Rect2(px, -365, 56, 2), EP1_WALL_RIM)
		draw_rect(Rect2(px + 26, -365, 2, 86), EP1_WALL_DARK)

	# Heavy wall skirt / rim meeting collision line.
	draw_rect(Rect2(-610, -274, 482, 14), EP1_WALL_RIM)
	draw_rect(Rect2(128, -274, 482, 14), EP1_WALL_RIM)
	draw_rect(Rect2(-610, -260, 482, 6), EP1_WALL_DARK)
	draw_rect(Rect2(128, -260, 482, 6), EP1_WALL_DARK)

	# Central jagged wall breach opening into dark interior corridor.
	var breach_void: PackedVector2Array = PackedVector2Array([
		Vector2(-128, -260), Vector2(-114, -338), Vector2(-72, -372), Vector2(0, -396),
		Vector2(86, -368), Vector2(118, -326), Vector2(128, -260)
	])
	draw_colored_polygon(breach_void, EP1_BREACH_VOID)
	# Torn steel plates, bent rebar, and interior floor stripes visible through breach.
	draw_rect(Rect2(-96, -310, 192, 4), Color(0.16, 0.21, 0.28, 0.72))
	draw_rect(Rect2(-68, -286, 136, 3), Color(0.84, 0.48, 0.22, 0.40))
	draw_line(Vector2(-128, -296), Vector2(-94, -304), EP1_WALL_RIM, 2.0, false)
	draw_line(Vector2(-118, -328), Vector2(-84, -318), Color(0.56, 0.44, 0.34, 0.9), 1.5, false)
	draw_line(Vector2(126, -292), Vector2(92, -308), EP1_WALL_RIM, 2.0, false)
	draw_line(Vector2(112, -336), Vector2(82, -324), Color(0.56, 0.44, 0.34, 0.9), 1.5, false)
	# Fallen twisted steel slab debris flanking the breach apron.
	draw_colored_polygon(PackedVector2Array([Vector2(-180, -244), Vector2(-132, -252), Vector2(-122, -226), Vector2(-168, -218)]), EP1_WALL_PANEL)
	draw_colored_polygon(PackedVector2Array([Vector2(134, -248), Vector2(188, -238), Vector2(174, -214), Vector2(128, -224)]), EP1_WALL_PANEL)

	# West & East riveted containment retaining walls.
	var west_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -260), Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30),
		Vector2(-505, 95), Vector2(-475, 205), Vector2(-520, 280), Vector2(-610, 280)
	])
	var east_wall: PackedVector2Array = PackedVector2Array([
		Vector2(610, -260), Vector2(610, 290), Vector2(515, 290), Vector2(485, 195),
		Vector2(525, 80), Vector2(500, -45), Vector2(530, -165), Vector2(505, -260)
	])
	draw_colored_polygon(west_wall, EP1_WALL_MID)
	draw_colored_polygon(east_wall, EP1_WALL_MID)
	draw_polyline(PackedVector2Array([Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30), Vector2(-505, 95), Vector2(-475, 205)]), EP1_WALL_RIM, 2.0, false)
	draw_polyline(PackedVector2Array([Vector2(505, -260), Vector2(530, -165), Vector2(500, -45), Vector2(525, 80), Vector2(485, 195)]), EP1_WALL_RIM, 2.0, false)


func _draw_ep3_caverns() -> void:
	# Dark subterranean magma-lit cave bedrock.
	draw_rect(Rect2(-620, -440, 1240, 880), EP3_GROUND_BASE)
	var shelf_a: PackedVector2Array = PackedVector2Array([
		Vector2(-440, -220), Vector2(-120, -260), Vector2(60, -120), Vector2(-300, -40)
	])
	var shelf_b: PackedVector2Array = PackedVector2Array([
		Vector2(140, -210), Vector2(450, -160), Vector2(420, 110), Vector2(120, 30)
	])
	var shelf_c: PackedVector2Array = PackedVector2Array([
		Vector2(-380, 90), Vector2(-60, 130), Vector2(-140, 260), Vector2(-430, 190)
	])
	draw_colored_polygon(shelf_a, EP3_GROUND_SHELF)
	draw_colored_polygon(shelf_b, EP3_GROUND_DARK)
	draw_colored_polygon(shelf_c, EP3_GROUND_SHELF)

	# Glowing subterranean magma vein seams crisscrossing the cave floor.
	var veins: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-410, -170), Vector2(-260, -110), Vector2(-145, -140), Vector2(-80, -85)]),
		PackedVector2Array([Vector2(90, -195), Vector2(215, -120), Vector2(335, -135), Vector2(420, -70)]),
		PackedVector2Array([Vector2(-290, 55), Vector2(-150, 90), Vector2(-40, 50)]),
		PackedVector2Array([Vector2(130, 70), Vector2(270, 125), Vector2(390, 95)]),
	]
	for pts: PackedVector2Array in veins:
		draw_polyline(pts, MAGMA_CRUST, 4.0, false)
		draw_polyline(pts, MAGMA_GLOW, 2.0, false)
		draw_polyline(pts, MAGMA_CORE, 1.0, false)

	_draw_deployment_pad()
	_draw_magma_fissures()

	# Jagged obsidian cave walls framing the subterranean chamber.
	var north_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -430), Vector2(610, -430), Vector2(610, -250), Vector2(510, -270),
		Vector2(430, -315), Vector2(280, -335), Vector2(120, -320), Vector2(0, -340),
		Vector2(-150, -325), Vector2(-310, -340), Vector2(-440, -305), Vector2(-525, -255),
		Vector2(-610, -240)
	])
	var west_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -260), Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30),
		Vector2(-505, 95), Vector2(-475, 205), Vector2(-520, 280), Vector2(-610, 280)
	])
	var east_wall: PackedVector2Array = PackedVector2Array([
		Vector2(610, -260), Vector2(610, 290), Vector2(515, 290), Vector2(485, 195),
		Vector2(525, 80), Vector2(500, -45), Vector2(530, -165), Vector2(505, -260)
	])
	draw_colored_polygon(north_wall, EP3_CLIFF_WALL)
	draw_colored_polygon(west_wall, EP3_CLIFF_SHADOW)
	draw_colored_polygon(east_wall, EP3_CLIFF_SHADOW)
	draw_polyline(PackedVector2Array([Vector2(-525, -255), Vector2(-440, -305), Vector2(-310, -340), Vector2(-150, -325), Vector2(0, -340), Vector2(120, -320), Vector2(280, -335), Vector2(430, -315), Vector2(510, -270)]), EP3_CLIFF_RIM, 2.0, false)
	# Overhead stalactite shadows & warm cave bounce glow.
	draw_rect(Rect2(-460, -330, 120, 16), EP3_CLIFF_SHADOW)
	draw_rect(Rect2(140, -328, 160, 18), EP3_CLIFF_SHADOW)
	draw_rect(Rect2(-60, -340, 110, 14), EP3_CRACK_DARK)


func _draw_ep4_outskirts() -> void:
	# Bleak wind-swept ochre wasteland outside Plantation 13.
	draw_rect(Rect2(-620, -440, 1240, 880), EP4_GROUND_BASE)
	draw_colored_polygon(PackedVector2Array([Vector2(-480, -240), Vector2(-120, -290), Vector2(-60, -90), Vector2(-380, -40)]), EP4_GROUND_DARK)
	draw_colored_polygon(PackedVector2Array([Vector2(140, -260), Vector2(450, -190), Vector2(420, 80), Vector2(160, 10)]), EP4_GROUND_DUST)
	draw_colored_polygon(PackedVector2Array([Vector2(-320, 100), Vector2(120, 140), Vector2(80, 260), Vector2(-390, 220)]), EP4_GROUND_DUST)

	# Wind-swept sand striations.
	for sy: int in range(-220, 220, 44):
		draw_rect(Rect2(-380 + posmod(sy * 3, 160), sy, 86, 2), EP4_GROUND_DUST)
		draw_rect(Rect2(110 - posmod(sy * 5, 140), sy + 18, 72, 2), EP4_GROUND_DARK)

	# 3 Subterranean Worm tunnel sinkholes carved into the outskirts floor.
	var holes: Array[Vector2] = [EP4_CENTER_HOLE, EP4_LEFT_HOLE, EP4_RIGHT_HOLE]
	var radii: Array[float] = [44.0, 32.0, 32.0]
	for i: int in range(holes.size()):
		var hp: Vector2 = holes[i]
		var r: float = radii[i]
		draw_set_transform(hp, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, r + 8.0, EP4_CLIFF_SHELF)
		draw_circle(Vector2.ZERO, r + 2.0, EP4_CRACK_DARK)
		draw_circle(Vector2.ZERO, r - 6.0, EP4_HOLE_VOID)
		draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 24, EP4_CLIFF_RIM, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(EP4_CENTER_HOLE + Vector2(-46, 0), EP4_LEFT_HOLE + Vector2(36, 0), EP4_CRACK_DARK, 1.5, false)
	draw_line(EP4_CENTER_HOLE + Vector2(46, 0), EP4_RIGHT_HOLE + Vector2(-36, 0), EP4_CRACK_DARK, 1.5, false)

	# Dry south canyon shadow & staging ramp.
	var south_drop: PackedVector2Array = PackedVector2Array([
		Vector2(-610, 265), Vector2(-475, 205), Vector2(-360, 275), Vector2(-220, 295),
		Vector2(-96, 320), Vector2(-80, 342), Vector2(80, 342), Vector2(96, 320),
		Vector2(235, 295), Vector2(380, 270), Vector2(485, 195), Vector2(610, 275),
		Vector2(610, 430), Vector2(-610, 430)
	])
	draw_colored_polygon(south_drop, EP4_HOLE_VOID)
	_draw_deployment_pad()

	# Jagged dry canyon walls + faint distant Plantation 13 dome rim on north horizon.
	var north_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -430), Vector2(610, -430), Vector2(610, -250), Vector2(510, -270),
		Vector2(430, -315), Vector2(280, -335), Vector2(120, -320), Vector2(0, -340),
		Vector2(-150, -325), Vector2(-310, -340), Vector2(-440, -305), Vector2(-525, -255),
		Vector2(-610, -240)
	])
	draw_colored_polygon(north_wall, EP4_CLIFF_WALL)
	draw_arc(Vector2(0.0, -318.0), 175.0, PI, TAU, 32, Color(0.56, 0.64, 0.72, 0.25), 2.0)
	draw_polyline(PackedVector2Array([Vector2(-525, -255), Vector2(-440, -305), Vector2(-310, -340), Vector2(-150, -325), Vector2(0, -340), Vector2(120, -320), Vector2(280, -335), Vector2(430, -315), Vector2(510, -270)]), EP4_CLIFF_RIM, 2.0, false)

	var west_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -260), Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30),
		Vector2(-505, 95), Vector2(-475, 205), Vector2(-520, 280), Vector2(-610, 280)
	])
	var east_wall: PackedVector2Array = PackedVector2Array([
		Vector2(610, -260), Vector2(610, 290), Vector2(515, 290), Vector2(485, 195),
		Vector2(525, 80), Vector2(500, -45), Vector2(530, -165), Vector2(505, -260)
	])
	draw_colored_polygon(west_wall, EP4_CLIFF_SHADOW)
	draw_colored_polygon(east_wall, EP4_CLIFF_SHADOW)
	draw_polyline(PackedVector2Array([Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30), Vector2(-505, 95), Vector2(-475, 205)]), EP4_CLIFF_RIM, 2.0, false)
	draw_polyline(PackedVector2Array([Vector2(505, -260), Vector2(530, -165), Vector2(500, -45), Vector2(525, 80), Vector2(485, 195)]), EP4_CLIFF_RIM, 2.0, false)


func _draw_ep6_defense() -> void:
	_draw_scorched_basin()
	_draw_deployment_pad()
	_draw_magma_fissures()
	_draw_basalt_cliffs()


func _draw_scorched_basin() -> void:
	draw_rect(Rect2(-620, -440, 1240, 880), GROUND_BASE)

	var strata_dark_a: PackedVector2Array = PackedVector2Array([
		Vector2(-460, -240), Vector2(-180, -290), Vector2(-90, -140), Vector2(-340, -80)
	])
	var strata_dark_b: PackedVector2Array = PackedVector2Array([
		Vector2(140, -260), Vector2(430, -210), Vector2(460, 40), Vector2(210, -30)
	])
	var strata_dark_c: PackedVector2Array = PackedVector2Array([
		Vector2(-380, 70), Vector2(-110, 120), Vector2(-150, 250), Vector2(-420, 190)
	])
	var strata_warm_a: PackedVector2Array = PackedVector2Array([
		Vector2(-150, -110), Vector2(160, -130), Vector2(210, 90), Vector2(-120, 110)
	])
	var strata_warm_b: PackedVector2Array = PackedVector2Array([
		Vector2(120, 110), Vector2(410, 90), Vector2(360, 240), Vector2(110, 250)
	])
	draw_colored_polygon(strata_dark_a, GROUND_DARK)
	draw_colored_polygon(strata_dark_b, GROUND_DARK)
	draw_colored_polygon(strata_dark_c, GROUND_DARK)
	draw_colored_polygon(strata_warm_a, GROUND_WARM)
	draw_colored_polygon(strata_warm_b, GROUND_WARM)

	draw_line(Vector2(-320, -210), Vector2(-190, -150), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-190, -150), Vector2(-110, -175), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-190, -150), Vector2(-155, -95), CRACK_DARK, 1.0, false)
	draw_line(Vector2(95, -210), Vector2(205, -145), CRACK_DARK, 1.0, false)
	draw_line(Vector2(205, -145), Vector2(290, -165), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-260, 35), Vector2(-130, 75), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-130, 75), Vector2(-75, 45), CRACK_DARK, 1.0, false)
	draw_line(Vector2(145, 55), Vector2(265, 115), CRACK_DARK, 1.0, false)
	draw_line(Vector2(265, 115), Vector2(335, 95), CRACK_DARK, 1.0, false)

	for gx: int in range(-440, 441, 80):
		for gy: int in range(-260, 221, 70):
			var h: int = posmod(gx * 3 + gy * 7, 5)
			if h == 0:
				draw_rect(Rect2(gx + 11, gy - 7, 4, 2), CLIFF_WALL)
			elif h == 2:
				draw_rect(Rect2(gx - 13, gy + 9, 3, 2), CRACK_DARK)


func _draw_deployment_pad() -> void:
	var pad_outer: PackedVector2Array = PackedVector2Array([
		Vector2(-68, 224), Vector2(68, 224), Vector2(82, 342), Vector2(-82, 342)
	])
	var pad_inner: PackedVector2Array = PackedVector2Array([
		Vector2(-60, 228), Vector2(60, 228), Vector2(72, 336), Vector2(-72, 336)
	])
	draw_colored_polygon(pad_outer, PAD_DARK)
	draw_colored_polygon(pad_inner, PAD_SLATE)
	draw_rect(Rect2(-60, 228, 120, 2), PAD_RIM)
	draw_rect(Rect2(-44, 240, 88, 1), PAD_RIM)
	draw_rect(Rect2(-48, 276, 96, 1), PAD_RIM)

	for i: int in range(-3, 4):
		draw_rect(Rect2(i * 14 - 3, 232, 6, 2), Color(0.76, 0.48, 0.24, 0.45))
	draw_rect(Rect2(-66, 250, 14, 18), Color(0.29, 0.17, 0.15, 0.65))
	draw_rect(Rect2(52, 268, 16, 22), Color(0.29, 0.17, 0.15, 0.65))

	draw_rect(Rect2(-64, 220, 8, 8), PAD_DARK)
	draw_rect(Rect2(56, 220, 8, 8), PAD_DARK)


func _draw_magma_fissures() -> void:
	var chasm_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-610, 265), Vector2(-475, 205), Vector2(-360, 275), Vector2(-220, 295),
		Vector2(-96, 320), Vector2(-80, 342), Vector2(80, 342), Vector2(96, 320),
		Vector2(235, 295), Vector2(380, 270), Vector2(485, 195), Vector2(610, 275),
		Vector2(610, 430), Vector2(-610, 430)
	])
	draw_colored_polygon(chasm_poly, MAGMA_CHASM)

	var lava_sw_outer: PackedVector2Array = PackedVector2Array([
		Vector2(-560, 295), Vector2(-468, 228), Vector2(-355, 292), Vector2(-215, 312),
		Vector2(-108, 336), Vector2(-125, 385), Vector2(-560, 385)
	])
	var lava_sw_core: PackedVector2Array = PackedVector2Array([
		Vector2(-520, 312), Vector2(-462, 248), Vector2(-352, 306), Vector2(-210, 326),
		Vector2(-135, 348), Vector2(-240, 360), Vector2(-480, 352)
	])
	draw_colored_polygon(lava_sw_outer, MAGMA_CRUST)
	draw_colored_polygon(lava_sw_core, MAGMA_GLOW)
	draw_line(Vector2(-462, 254), Vector2(-352, 310), MAGMA_CORE, 2.0, false)
	draw_line(Vector2(-352, 310), Vector2(-150, 344), MAGMA_CORE, 2.0, false)

	var lava_se_outer: PackedVector2Array = PackedVector2Array([
		Vector2(108, 336), Vector2(232, 312), Vector2(378, 288), Vector2(480, 220),
		Vector2(575, 295), Vector2(575, 385), Vector2(125, 385)
	])
	var lava_se_core: PackedVector2Array = PackedVector2Array([
		Vector2(138, 346), Vector2(236, 324), Vector2(382, 302), Vector2(476, 242),
		Vector2(535, 308), Vector2(470, 352), Vector2(240, 358)
	])
	draw_colored_polygon(lava_se_outer, MAGMA_CRUST)
	draw_colored_polygon(lava_se_core, MAGMA_GLOW)
	draw_line(Vector2(150, 344), Vector2(382, 306), MAGMA_CORE, 2.0, false)
	draw_line(Vector2(382, 306), Vector2(476, 248), MAGMA_CORE, 2.0, false)


func _draw_basalt_cliffs() -> void:
	var north_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -430), Vector2(610, -430), Vector2(610, -250), Vector2(510, -270),
		Vector2(430, -315), Vector2(280, -335), Vector2(120, -320), Vector2(0, -340),
		Vector2(-150, -325), Vector2(-310, -340), Vector2(-440, -305), Vector2(-525, -255),
		Vector2(-610, -240)
	])
	var north_shelf: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -430), Vector2(610, -430), Vector2(610, -282), Vector2(512, -300),
		Vector2(432, -342), Vector2(280, -362), Vector2(120, -348), Vector2(0, -368),
		Vector2(-150, -352), Vector2(-310, -366), Vector2(-442, -334), Vector2(-528, -285),
		Vector2(-610, -272)
	])
	var north_rim: PackedVector2Array = PackedVector2Array([
		Vector2(-528, -285), Vector2(-442, -334), Vector2(-310, -366), Vector2(-150, -352),
		Vector2(0, -368), Vector2(120, -348), Vector2(280, -362), Vector2(432, -342),
		Vector2(512, -300)
	])
	draw_colored_polygon(north_wall, CLIFF_WALL)
	draw_colored_polygon(north_shelf, CLIFF_SHELF)
	draw_polyline(north_rim, CLIFF_RIM, 2.0, false)

	var west_wall: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -260), Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30),
		Vector2(-505, 95), Vector2(-475, 205), Vector2(-520, 280), Vector2(-610, 280)
	])
	var west_shelf: PackedVector2Array = PackedVector2Array([
		Vector2(-610, -260), Vector2(-542, -260), Vector2(-522, -150), Vector2(-556, -30),
		Vector2(-532, 95), Vector2(-504, 205), Vector2(-548, 280), Vector2(-610, 280)
	])
	var west_rim: PackedVector2Array = PackedVector2Array([
		Vector2(-515, -260), Vector2(-495, -150), Vector2(-530, -30),
		Vector2(-505, 95), Vector2(-475, 205)
	])
	draw_colored_polygon(west_wall, CLIFF_WALL)
	draw_colored_polygon(west_shelf, CLIFF_SHADOW)
	draw_polyline(west_rim, CLIFF_RIM, 2.0, false)

	var east_wall: PackedVector2Array = PackedVector2Array([
		Vector2(610, -260), Vector2(610, 290), Vector2(515, 290), Vector2(485, 195),
		Vector2(525, 80), Vector2(500, -45), Vector2(530, -165), Vector2(505, -260)
	])
	var east_shelf: PackedVector2Array = PackedVector2Array([
		Vector2(610, -260), Vector2(610, 290), Vector2(544, 290), Vector2(514, 195),
		Vector2(552, 80), Vector2(528, -45), Vector2(556, -165), Vector2(534, -260)
	])
	var east_rim: PackedVector2Array = PackedVector2Array([
		Vector2(505, -260), Vector2(530, -165), Vector2(500, -45),
		Vector2(525, 80), Vector2(485, 195)
	])
	draw_colored_polygon(east_wall, CLIFF_WALL)
	draw_colored_polygon(east_shelf, CLIFF_SHADOW)
	draw_polyline(east_rim, CLIFF_RIM, 2.0, false)


# --- Low-Rate Animated FX ---

func _draw_floor_fx() -> void:
	var pulse: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(float(_fx_step) * 0.45))

	var beacon_col: Color = CORE_CYAN if _cleared else Color(1.0, 0.58, 0.22, 0.85)
	floor_fx.draw_rect(Rect2(-61, 223, 2, 2), beacon_col)
	floor_fx.draw_rect(Rect2(59, 223, 2, 2), beacon_col)

	match _sortie:
		Sortie.EP1_BREACH:
			# Pulsing red-amber breach alarm beacons flanking the torn wall.
			var alarm_col: Color = Color(1.0, 0.24, 0.20, 0.35 + 0.60 * pulse)
			floor_fx.draw_rect(Rect2(-142, -266, 6, 4), alarm_col)
			floor_fx.draw_rect(Rect2(136, -266, 6, 4), alarm_col)
			floor_fx.draw_circle(Vector2(-139, -264), 14.0 * pulse, Color(1.0, 0.26, 0.18, 0.10))
			floor_fx.draw_circle(Vector2(139, -264), 14.0 * pulse, Color(1.0, 0.26, 0.18, 0.10))

		Sortie.EP3_CAVERNS:
			var hot_col: Color = Color(1.0, 0.78, 0.42, 0.80 * pulse)
			floor_fx.draw_rect(Rect2(-415, 282, 16, 2), hot_col)
			floor_fx.draw_rect(Rect2(-280, 322, 22, 2), hot_col)
			floor_fx.draw_rect(Rect2(250, 320, 20, 2), hot_col)
			floor_fx.draw_rect(Rect2(422, 274, 16, 2), hot_col)
			floor_fx.draw_rect(Rect2(-220, -128, 12, 2), hot_col)
			floor_fx.draw_rect(Rect2(226, -126, 14, 2), hot_col)
			if _next_wave_pending and _next_wave_timer <= 0.55:
				var r_prog: float = clampf(1.0 - _next_wave_timer / 0.55, 0.0, 1.0)
				var r_sz: float = 8.0 + r_prog * 18.0
				var spots: Array[Vector2] = EP3_WAVE2_SPAWNS if _next_wave_id == 2 else EP3_WAVE3_SPAWNS
				for sp_c: Vector2 in spots:
					floor_fx.draw_arc(sp_c, r_sz, 0.0, TAU, 20, Color(0.22, 0.91, 1.0, 0.75), 1.5)

		Sortie.EP4_OUTSKIRTS:
			var hole_pulse: Color = Color(1.0, 0.54, 0.24, 0.22 + 0.35 * pulse)
			for hp: Vector2 in [EP4_CENTER_HOLE, EP4_LEFT_HOLE, EP4_RIGHT_HOLE]:
				floor_fx.draw_set_transform(hp, 0.0, Vector2(1.0, 0.62))
				floor_fx.draw_arc(Vector2.ZERO, 34.0 + pulse * 8.0, 0.0, TAU, 24, hole_pulse, 1.5)
				floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if _next_wave_pending and _next_wave_timer <= 0.55:
				var t_prog: float = clampf(1.0 - _next_wave_timer / 0.55, 0.0, 1.0)
				for hp2: Vector2 in [EP4_CENTER_HOLE, EP4_LEFT_HOLE, EP4_RIGHT_HOLE]:
					floor_fx.draw_arc(hp2, 12.0 + t_prog * 34.0, 0.0, TAU, 24, Color(1.0, 0.42, 0.22, 0.85), 2.0)

		Sortie.EP6_DEFENSE:
			var hot_col6: Color = Color(1.0, 0.78, 0.42, 0.75 * pulse)
			floor_fx.draw_rect(Rect2(-415, 282, 16, 2), hot_col6)
			floor_fx.draw_rect(Rect2(-280, 322, 22, 2), hot_col6)
			floor_fx.draw_rect(Rect2(250, 320, 20, 2), hot_col6)
			floor_fx.draw_rect(Rect2(422, 274, 16, 2), hot_col6)
			# Kissing Bridge horizontal defense threshold & breach zone tint.
			var zone_tint: Color = Color(1.0, 0.20, 0.22, 0.14 + 0.12 * pulse) if (_rig_contested or _breach_flash > 0.1) else Color(1.0, 0.62, 0.24, 0.06)
			floor_fx.draw_rect(Rect2(-420.0, -202.0, 840.0, BRIDGE_DEFENSE_Y - (-202.0)), zone_tint)
			var line_col: Color = Color(1.0, 0.28, 0.26, 0.85 * pulse) if (_rig_contested or _breach_flash > 0.1) else (Color(0.22, 0.91, 1.0, 0.62) if _rig_sealed else Color(1.0, 0.72, 0.28, 0.58))
			for lx: int in range(-420, 420, 24):
				floor_fx.draw_rect(Rect2(float(lx), BRIDGE_DEFENSE_Y, 14.0, 2.0), line_col)
			floor_fx.draw_rect(Rect2(-140.0, BRIDGE_DEFENSE_Y - 4.0, 2.0, 10.0), line_col)
			floor_fx.draw_rect(Rect2(138.0, BRIDGE_DEFENSE_Y - 4.0, 2.0, 10.0), line_col)

	if _boss_spawn_pending and _boss_spawn_timer <= 0.90:
		var ratio: float = clampf(1.0 - _boss_spawn_timer / 0.90, 0.0, 1.0)
		if _pending_boss_kind == "moho":
			floor_fx.draw_arc(EP1_MOHO_POS, 18.0 + ratio * 38.0, 0.0, TAU, 32, Color(1.0, 0.46, 0.24, 0.80), 2.0)
			floor_fx.draw_arc(EP1_MOHO_POS, 8.0 + ratio * 22.0, 0.0, TAU, 24, Color(0.22, 0.91, 1.0, 0.85), 1.5)
		elif _pending_boss_kind == "worm":
			floor_fx.draw_arc(EP4_CENTER_HOLE, 20.0 + ratio * 44.0, 0.0, TAU, 32, Color(1.0, 0.56, 0.24, 0.85), 2.0)
			floor_fx.draw_arc(EP4_CENTER_HOLE, 10.0 + ratio * 24.0, 0.0, TAU, 24, Color(0.22, 0.91, 1.0, 0.85), 1.5)
		elif _pending_boss_kind == "gutenberg":
			var half_s: float = roundf(20.0 + ratio * 26.0)
			var sp: Vector2 = _get_gutenberg_spawn_pos()
			floor_fx.draw_rect(Rect2(sp.x - half_s, sp.y - half_s, half_s * 2.0, half_s * 2.0), Color(0.22, 0.91, 1.0, 0.22 * ratio))
			floor_fx.draw_rect(Rect2(sp.x - half_s, sp.y - half_s, half_s * 2.0, 2.0), Color(0.22, 0.91, 1.0, 0.85))
			floor_fx.draw_rect(Rect2(sp.x - half_s, sp.y + half_s - 2.0, half_s * 2.0, 2.0), Color(0.22, 0.91, 1.0, 0.85))
			floor_fx.draw_rect(Rect2(sp.x - half_s, sp.y - half_s, 2.0, half_s * 2.0), Color(0.22, 0.91, 1.0, 0.85))
			floor_fx.draw_rect(Rect2(sp.x + half_s - 2.0, sp.y - half_s, 2.0, half_s * 2.0), Color(0.22, 0.91, 1.0, 0.85))


func _draw_ash_fx() -> void:
	for i: int in range(ASH_SEEDS.size()):
		var seed_pos: Vector2 = ASH_SEEDS[i]
		var fi: float = float(i)
		var speed_x: float = 14.0
		var speed_y: float = -8.0
		var col: Color = MAGMA_CORE
		var w: int = 2 if i % 2 == 0 else 1

		match _sortie:
			Sortie.EP1_BREACH:
				speed_x = 18.0 + float(i % 4) * 3.5
				speed_y = -6.0 - float(i % 3) * 2.0
				col = Color(0.95, 0.56, 0.24, 0.70) if i % 4 == 0 else Color(0.66, 0.70, 0.76, 0.45)
			Sortie.EP3_CAVERNS:
				speed_x = 9.0 + float(i % 4) * 2.5
				speed_y = -11.0 - float(i % 3) * 3.0
				col = MAGMA_HOT if i % 3 == 0 else MAGMA_GLOW
			Sortie.EP4_OUTSKIRTS:
				speed_x = 32.0 + float(i % 4) * 6.0
				speed_y = 3.0
				col = Color(0.84, 0.64, 0.46, 0.50)
				w = 3 if i % 2 == 0 else 2
			Sortie.EP6_DEFENSE:
				speed_x = 14.0 + float(i % 4) * 3.0
				speed_y = -8.0 - float(i % 3) * 2.5
				col = MAGMA_CORE if i % 3 == 0 else Color(0.85, 0.45, 0.24, 0.65)

		var drift_x: float = fposmod(seed_pos.x + 560.0 + _anim_time * speed_x, 1120.0) - 560.0
		var drift_y: float = fposmod(seed_pos.y + 380.0 + _anim_time * speed_y + sin(_anim_time * 1.4 + fi) * 6.0, 760.0) - 380.0
		col.a *= 0.62 + 0.38 * sin(_anim_time * 2.1 + fi)
		ash_fx.draw_rect(Rect2(int(roundf(drift_x)), int(roundf(drift_y)), w, 1), col)
