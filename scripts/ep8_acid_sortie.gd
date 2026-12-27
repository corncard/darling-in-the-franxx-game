extends Node2D

enum MissionPhase { PATROL, COMPLETE }

const ARENA_RECT: Rect2 = Rect2(-520.0, -300.0, 1040.0, 600.0)
const CANYON_BASE: Color = Color("#9A5739")
const CANYON_PLATE: Color = Color("#A96340")
const CANYON_SHADE: Color = Color("#784530")
const CANYON_RIM: Color = Color("#392823")
const DUST_LINE: Color = Color("#D18A5D")
const BOSS_SPAWN_POS: Vector2 = Vector2(0.0, -118.0)
const STRELIZIA_COLOR: Color = Color("#FF2442")
const SOLVENT_BLUE: Color = Color("#5CE1FF")
const ACTIVE_BAR_W: float = 122.0
const MINI_BAR_W: float = 42.0
const BOSS_BAR_W: float = 216.0
const BOSS_MAX_HP: int = 360
const ACID_BOSS_SCALE: float = 0.0485 # 1602px visible height -> ~77.7px (~1.7x Squad 13 mech height)
const ACID_BOSS_OFFSET: Vector2 = Vector2(0.0, -929.0) # centers feet at y = 0 (bbox bottom y = 1953, img center 1024)
const CORE_GOLD_OUTER: Color = Color("#FFB82E")
const CORE_GOLD_CENTER: Color = Color("#FFF6CC")

var ACID_BOSS_TEX_PATHS: Array[String] = [
	"res://assets/sprites/franxx/klaxosaur_acid_boss.png",
	"res://assets/sprites/klaxosaur_acid_boss.png",
]

@export var moho_scene: PackedScene
@export var hitstop_duration: float = 0.055
@export var heavy_hitstop_duration: float = 0.09
@export var hitstop_time_scale: float = 0.05
@export var shake_decay: float = 28.0

var DUST_SEEDS: Array[Vector2] = [
	Vector2(-460, -210), Vector2(-310, -80), Vector2(-120, -240), Vector2(80, -190),
	Vector2(290, -220), Vector2(440, -60), Vector2(-410, 110), Vector2(-180, 140),
	Vector2(50, 90), Vector2(260, 130), Vector2(410, 210), Vector2(-290, 240),
]

@onready var floor_fx: Node2D = $FloorFX
@onready var dust_fx: Node2D = $DustFX
@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $Entities
@onready var delphinium: CharacterBody2D = $Entities/Delphinium
@onready var argentea: CharacterBody2D = $Entities/Argentea
@onready var genista: CharacterBody2D = $Entities/Genista
@onready var chlorophytum: CharacterBody2D = $Entities/Chlorophytum
@onready var strelizia: CharacterBody2D = $Entities/Strelizia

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
@onready var roster3_border: ColorRect = $UI/HudBox/Roster3/Border
@onready var roster3_hp: ColorRect = $UI/HudBox/Roster3/HpFill
@onready var roster4_border: ColorRect = $UI/HudBox/Roster4/Border
@onready var roster4_hp: ColorRect = $UI/HudBox/Roster4/HpFill

@onready var boss_box: Control = $UI/BossBox
@onready var boss_status: Label = $UI/BossBox/BossStatus
@onready var boss_fill: ColorRect = $UI/BossBox/BossFill
@onready var wave_label: Label = $UI/WaveLabel
@onready var zone_title: Label = $UI/ZoneTitle
@onready var banner_label: Label = $UI/BannerLabel
@onready var dialogue_banner: Control = $UI/DialogueBanner
@onready var dialogue_text: Label = $UI/DialogueBanner/Text
@onready var damage_edge: Control = $UI/DamageEdge
@onready var fade_rect: ColorRect = $UI/FadeRect

var _squad: Array[CharacterBody2D] = []
var _roster_borders: Array[ColorRect] = []
var _roster_hp_fills: Array[ColorRect] = []
var _active_index: int = 4
var _active_unit: CharacterBody2D = null
var _strelizia_downed: bool = false
var _strelizia_hp_cached: int = 100
var _strelizia_max_hp_cached: int = 100
var _moho: CharacterBody2D = null
var _moho_visual: Node2D = null
var _acid_boss_sprite: Sprite2D = null
var _moho_hp_cached: int = BOSS_MAX_HP
var _moho_max_hp_cached: int = BOSS_MAX_HP
var _synergy_promoted: bool = false
var _distraction_started: bool = false

var _phase: MissionPhase = MissionPhase.PATROL
var _transitioning: bool = false
var _hitstop_timer: Timer = Timer.new()
var _shake: float = 0.0
var _damage_edge_alpha: float = 0.0
var _anim_time: float = 0.0
var _dust_accum: float = 0.0
var _escort_angle: float = 0.6
var _banner_tween: Tween
var _dialogue_tween: Tween
var _distraction_tween: Tween


func _ready() -> void:
	Engine.time_scale = 1.0
	_squad = [delphinium, argentea, genista, chlorophytum]
	_roster_borders = [roster0_border, roster1_border, roster2_border, roster3_border]
	_roster_hp_fills = [roster0_hp, roster1_hp, roster2_hp, roster3_hp]

	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	add_child(_hitstop_timer)

	for i: int in range(_squad.size()):
		var unit: CharacterBody2D = _squad[i]
		unit.set("ai_cap_nonlethal_on_heavy", true)
		unit.connect("unit_hit", _on_unit_hit)
		unit.connect("unit_downed", _on_unit_downed)
		unit.connect("hp_changed", _on_unit_hp_changed)
		unit.connect("attack_landed", _on_attack_landed)
		unit.connect("solvent_distracted", _on_unit_solvent_distracted)

	strelizia.connect("player_hit", _on_strelizia_hit)
	strelizia.connect("hp_changed", _on_strelizia_hp_changed)
	_strelizia_hp_cached = int(strelizia.get("hp"))
	_strelizia_max_hp_cached = maxi(int(strelizia.get("max_hp")), 1)

	floor_fx.draw.connect(_draw_floor_fx)
	dust_fx.draw.connect(_draw_dust_fx)
	damage_edge.draw.connect(_draw_damage_edge)

	_apply_initial_synergy()
	_select_strelizia(false)
	camera.global_position = _active_unit.global_position
	floor_fx.queue_redraw()

	fade_rect.modulate.a = 1.0
	var ft: Tween = create_tween()
	ft.tween_property(fade_rect, "modulate:a", 0.0, 0.24)

	var tt: Tween = create_tween()
	tt.tween_interval(1.6)
	tt.tween_property(zone_title, "modulate:a", 0.0, 0.45)
	tt.tween_callback(zone_title.hide)

	_start_sortie()


func _exit_tree() -> void:
	_clear_dynamic_nodes()
	Engine.time_scale = 1.0


func _apply_initial_synergy() -> void:
	# Clean Frontline -> Veteran synergy (promoted to full Veteran at <= 55% boss HP).
	delphinium.call("set_ai_tier", 2)
	argentea.call("set_ai_tier", 1)
	genista.call("set_ai_tier", 1)
	chlorophytum.call("set_ai_tier", 2)
	_synergy_promoted = false


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		var code: int = kev.keycode
		var phys: int = kev.physical_keycode
		if code == KEY_1 or phys == KEY_1:
			_select_squad_unit(0, true)
		elif code == KEY_2 or phys == KEY_2:
			_select_squad_unit(1, true)
		elif code == KEY_3 or phys == KEY_3:
			_select_squad_unit(2, true)
		elif code == KEY_4 or phys == KEY_4:
			_select_squad_unit(3, true)
		elif code == KEY_5 or phys == KEY_5:
			_select_strelizia(true)
		elif code == KEY_R or phys == KEY_R:
			_restart_sortie()


func _start_sortie() -> void:
	_phase = MissionPhase.PATROL
	_distraction_started = false
	if _distraction_tween != null and _distraction_tween.is_valid():
		_distraction_tween.kill()
	dialogue_banner.visible = false
	boss_box.visible = true
	wave_label.text = "EP 8 · PATROL"
	wave_label.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0, 0.98))
	_spawn_solvent_moho()
	_refresh_hud()
	_show_banner("SOLVENT MOHO-CLASS SPOTTED", Color("#63C5FF"), 1.65)


func _spawn_solvent_moho() -> void:
	if moho_scene == null:
		return
	var m: CharacterBody2D = moho_scene.instantiate() as CharacterBody2D
	m.position = BOSS_SPAWN_POS
	m.set("solvent_boss_variant", true)
	m.set("max_hp", BOSS_MAX_HP)
	m.set("target_player", _active_unit)
	entities.add_child(m)
	_moho = m
	_moho_hp_cached = int(m.get("max_hp"))
	_moho_max_hp_cached = maxi(_moho_hp_cached, 1)
	m.connect("hit", _on_moho_hit)
	m.connect("died", _on_moho_died)
	m.connect("hp_changed", _on_moho_hp_changed)
	m.connect("rumble_requested", _on_moho_rumble)
	m.connect("core_shattered", _on_core_shattered)
	_attach_acid_boss_sprite(m)
	if m.has_method("spawn_flash"):
		m.call("spawn_flash")


func _attach_acid_boss_sprite(boss: CharacterBody2D) -> void:
	_moho_visual = null
	_acid_boss_sprite = null
	var loaded_tex: Texture2D = null
	for path: String in ACID_BOSS_TEX_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			loaded_tex = res as Texture2D
			break
	if loaded_tex == null:
		return
	var vis: Node2D = boss.get_node_or_null("Visual") as Node2D
	if vis != null:
		vis.visible = false
		for child: Node in vis.get_children():
			if child is Polygon2D or child is Line2D:
				(child as CanvasItem).visible = false
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "AcidBossSprite"
	sp.texture = loaded_tex
	sp.hframes = 1
	sp.vframes = 1
	sp.centered = true
	sp.offset = ACID_BOSS_OFFSET
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(ACID_BOSS_SCALE, ACID_BOSS_SCALE)
	boss.add_child(sp)
	_moho_visual = vis
	_acid_boss_sprite = sp


func _select_squad_unit(index: int, with_banner: bool) -> void:
	if index < 0 or index >= _squad.size():
		return
	var target: CharacterBody2D = _squad[index]
	if is_instance_valid(target) and target.get("downed") == true:
		return
	_active_index = index
	_active_unit = target
	if is_instance_valid(strelizia):
		strelizia.set_physics_process(false)
		strelizia.velocity = Vector2.ZERO
		strelizia.collision_layer = 0
		strelizia.set("invulnerable", true)
	for i: int in range(_squad.size()):
		var unit: CharacterBody2D = _squad[i]
		unit.set("leader_ref", _active_unit)
		unit.call("set_player_controlled", i == _active_index)
	if _moho != null and is_instance_valid(_moho):
		_moho.set("target_player", _active_unit)
	_refresh_hud()
	if with_banner:
		var uname: String = str(_active_unit.get("display_name"))
		var sig_col: Color = _active_unit.get("signature_color") as Color
		_show_banner(uname, sig_col, 0.68)


func _select_strelizia(with_banner: bool) -> void:
	if not is_instance_valid(strelizia) or _strelizia_downed:
		return
	_active_index = 4
	_active_unit = strelizia
	strelizia.collision_layer = 2
	strelizia.set("invulnerable", false)
	strelizia.set_physics_process(true)
	for unit: CharacterBody2D in _squad:
		unit.set("leader_ref", strelizia)
		unit.call("set_player_controlled", false)
	if _moho != null and is_instance_valid(_moho):
		_moho.set("target_player", strelizia)
	_refresh_hud()
	if with_banner:
		_show_banner("STRELIZIA", STRELIZIA_COLOR, 0.68)


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(_shake - shake_decay * delta, 0.0)
	if _active_unit != null and is_instance_valid(_active_unit):
		camera.global_position = camera.global_position.lerp(_active_unit.global_position, minf(delta * 8.5, 1.0))
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	if _damage_edge_alpha > 0.0:
		_damage_edge_alpha = maxf(_damage_edge_alpha - delta * 3.5, 0.0)
		damage_edge.queue_redraw()

	if _active_index != 4 and not _strelizia_downed and not _transitioning and _phase == MissionPhase.PATROL:
		_update_strelizia_escort(delta)

	if _acid_boss_sprite != null and is_instance_valid(_acid_boss_sprite) and _moho_visual != null and is_instance_valid(_moho_visual):
		_acid_boss_sprite.position = _moho_visual.position
		_acid_boss_sprite.modulate = _moho_visual.modulate
		_acid_boss_sprite.flip_h = _moho_visual.scale.x < 0.0
		_acid_boss_sprite.scale = Vector2(
			absf(_moho_visual.scale.x) * ACID_BOSS_SCALE,
			absf(_moho_visual.scale.y) * ACID_BOSS_SCALE
		)

	_refresh_hud()

	_dust_accum += delta
	if _dust_accum >= 0.06:
		_dust_accum = 0.0
		dust_fx.queue_redraw()


func _update_strelizia_escort(delta: float) -> void:
	if not is_instance_valid(strelizia):
		return
	_escort_angle += delta * 0.9
	var anchor: Vector2 = _moho.global_position if (_moho != null and is_instance_valid(_moho)) else _active_unit.global_position
	var orbit_pt: Vector2 = anchor + Vector2(cos(_escort_angle) * 86.0, sin(_escort_angle) * 62.0)
	orbit_pt.x = clampf(orbit_pt.x, ARENA_RECT.position.x + 36.0, ARENA_RECT.end.x - 36.0)
	orbit_pt.y = clampf(orbit_pt.y, ARENA_RECT.position.y + 36.0, ARENA_RECT.end.y - 36.0)
	strelizia.global_position = strelizia.global_position.lerp(orbit_pt, minf(delta * 3.2, 1.0))


func _refresh_hud() -> void:
	if _active_unit != null and is_instance_valid(_active_unit):
		if _active_index == 4 and is_instance_valid(strelizia):
			var s_hp: int = _strelizia_hp_cached
			var s_max: int = maxi(_strelizia_max_hp_cached, 1)
			var s_ratio: float = clampf(float(s_hp) / float(s_max), 0.0, 1.0)
			active_label.text = "[5] STRELIZIA · QUEEN PIKE"
			hp_fill.size.x = roundf(ACTIVE_BAR_W * s_ratio)
			hp_fill.color = Color("#FF4A4A") if s_ratio <= 0.25 else STRELIZIA_COLOR
			hp_value.text = "%d/%d" % [s_hp, s_max]

			var raw_sync: Variant = strelizia.get("sync")
			var raw_max_sync: Variant = strelizia.get("max_sync")
			var raw_od: Variant = strelizia.get("is_overdrive")
			var cur_sync: float = float(raw_sync) if raw_sync != null else 0.0
			var max_sync: float = maxf(float(raw_max_sync) if raw_max_sync != null else 100.0, 1.0)
			var in_od: bool = bool(raw_od) if raw_od != null else false
			spec_fill.size.x = roundf(ACTIVE_BAR_W * clampf(cur_sync / max_sync, 0.0, 1.0))
			spec_fill.color = STRELIZIA_COLOR if (in_od or cur_sync >= max_sync) else Color("#38E8FF")
			spec_label.text = "OVERDRIVE!" if in_od else ("SYNC READY [Q]" if cur_sync >= max_sync else "SYNC")
			spec_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.48, 0.98) if (in_od or cur_sync >= max_sync) else Color(0.55, 0.92, 1.0, 0.96))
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

			if _active_index == 3:
				var cur_heat: float = float(_active_unit.get("heat"))
				var m_heat: float = maxf(float(_active_unit.get("max_heat")), 1.0)
				var is_ov: bool = is_instance_valid(_active_unit) and _active_unit.get("overheated") == true
				var h_ratio: float = clampf(cur_heat / m_heat, 0.0, 1.0)
				spec_fill.size.x = roundf(ACTIVE_BAR_W * h_ratio)
				if is_ov:
					var blink: bool = floori(_anim_time * 10.0) % 2 == 0
					spec_fill.color = Color("#FF3B5C") if blink else Color("#38E8FF")
					spec_label.text = "OVERHEAT · VENTING"
					spec_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45, 1.0))
				else:
					spec_fill.color = Color("#FF7A24") if h_ratio >= 0.72 else Color("#B388FF")
					spec_label.text = "HEAT %d%%" % roundi(h_ratio * 100.0)
					spec_label.add_theme_color_override("font_color", Color(0.92, 0.80, 1.0, 0.96) if h_ratio < 0.72 else Color(1.0, 0.72, 0.40, 0.98))
			elif not is_instance_valid(_active_unit) or _active_unit.get("has_ranged") != true:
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
				spec_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42, 0.96) if ready_ratio >= 1.0 else Color(0.76, 0.78, 0.82, 0.75))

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

	var sr: float = clampf(float(_strelizia_hp_cached) / float(maxi(_strelizia_max_hp_cached, 1)), 0.0, 1.0)
	roster4_hp.size.x = roundf(MINI_BAR_W * sr)
	roster4_hp.color = Color("#4A505C") if _strelizia_downed else (Color("#FF4A4A") if sr <= 0.25 else STRELIZIA_COLOR)
	roster4_border.color = STRELIZIA_COLOR if _active_index == 4 else Color(0.20, 0.24, 0.30, 0.65)

	if _moho != null and is_instance_valid(_moho):
		var mr: float = clampf(float(_moho_hp_cached) / float(maxi(_moho_max_hp_cached, 1)), 0.0, 1.0)
		boss_fill.size.x = roundf(BOSS_BAR_W * mr)
		var exposed: bool = bool(_moho.call("is_core_exposed"))
		boss_fill.color = Color("#FFD54F") if exposed else Color("#2E7BFF")
		boss_status.text = str(_moho.call("get_status_text"))
		boss_status.add_theme_color_override("font_color", Color("#FFD54F") if exposed else Color("#63C5FF"))


func _on_moho_hp_changed(cur_hp: int, max_val: int) -> void:
	_moho_hp_cached = cur_hp
	_moho_max_hp_cached = maxi(max_val, 1)
	if not _synergy_promoted and cur_hp > 0 and float(cur_hp) / float(_moho_max_hp_cached) <= 0.55:
		_synergy_promoted = true
		for unit: CharacterBody2D in _squad:
			unit.call("set_ai_tier", 2)
		_show_dialogue_banner("Squad 13 syncing cleanly — full Veteran formation!", 2.2)


func _on_moho_hit(_direction: Vector2, _damage: int, is_heavy: bool) -> void:
	var strength: float = 4.6 if is_heavy else 2.6
	var dur: float = heavy_hitstop_duration if is_heavy else hitstop_duration
	_hitstop_and_shake(strength, dur, hitstop_time_scale)


func _on_moho_rumble(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _on_core_shattered(_world_pos: Vector2) -> void:
	_hitstop_and_shake(7.2, 0.135, 0.035)


func _on_moho_died(world_pos: Vector2) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_moho_hp_cached = 0
	boss_fill.size.x = 0.0
	boss_status.text = "SHATTERED"
	_acid_boss_sprite = null
	_moho_visual = null
	_moho = null
	_spawn_acid_death_shatter(world_pos)
	_trigger_mission_complete()


func _spawn_acid_death_shatter(world_pos: Vector2) -> void:
	var burst: Node2D = Node2D.new()
	burst.z_index = 4
	burst.position = world_pos + Vector2(0.0, -34.0)
	entities.add_child(burst)

	var goo: CPUParticles2D = CPUParticles2D.new()
	goo.one_shot = true
	goo.explosiveness = 0.92
	goo.amount = 34
	goo.lifetime = 0.68
	goo.direction = Vector2.UP
	goo.spread = 180.0
	goo.gravity = Vector2(0.0, 220.0)
	goo.initial_velocity_min = 65.0
	goo.initial_velocity_max = 185.0
	goo.scale_amount_min = 2.4
	goo.scale_amount_max = 4.5
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.24, Color("#63C5FF"))
	grad.add_point(0.65, Color("#1C5CE8"))
	grad.set_color(1, Color(0.11, 0.36, 0.91, 0.0))
	goo.color_ramp = grad
	goo.emitting = true
	burst.add_child(goo)

	var ring: Line2D = Line2D.new()
	ring.width = 3.5
	ring.default_color = CORE_GOLD_CENTER
	ring.closed = true
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for r_i: int in range(20):
		var a: float = (TAU / 20.0) * float(r_i)
		ring_pts.append(Vector2(cos(a) * 18.0, sin(a) * 18.0))
	ring.points = ring_pts
	burst.add_child(ring)

	var bt: Tween = burst.create_tween().set_parallel(true)
	bt.tween_property(ring, "scale", Vector2(3.8, 3.8), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring, "modulate:a", 0.0, 0.32)

	for i: int in range(10):
		var shard: Polygon2D = Polygon2D.new()
		shard.color = CORE_GOLD_CENTER if i % 2 == 0 else CORE_GOLD_OUTER
		shard.polygon = PackedVector2Array([
			Vector2(-6.0, -4.0), Vector2(7.0, 0.0), Vector2(-2.0, 5.0)
		])
		var angle: float = (TAU / 10.0) * float(i) + 0.14
		shard.rotation = angle
		burst.add_child(shard)
		var dist: float = 36.0 + float((i * 13) % 30)
		bt.tween_property(shard, "position", Vector2.from_angle(angle) * dist, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(shard, "scale", Vector2(0.15, 0.15), 0.44)
		bt.tween_property(shard, "modulate:a", 0.0, 0.44)

	bt.chain().set_parallel(false)
	bt.tween_interval(0.50)
	bt.tween_callback(burst.queue_free)


func _on_unit_solvent_distracted(_unit: CharacterBody2D) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	if _distraction_started:
		return
	_distraction_started = true
	_show_banner("COCKPIT SOLVENT LEAK — STAMEN DISTRACTED!", SOLVENT_BLUE, 2.15)
	_show_dialogue_banner("Ichigo: Eyes on the Klaxosaur, you idiots!", 2.0)
	for distracted_unit: CharacterBody2D in [argentea, genista, chlorophytum]:
		if is_instance_valid(distracted_unit):
			distracted_unit.call("_spawn_status_popup", "!?", Color("#FFE68A"))
	for squad_unit: CharacterBody2D in _squad:
		if is_instance_valid(squad_unit):
			squad_unit.call("pause_ai_for_solvent_distraction", 2.0)
	_distraction_tween = create_tween()
	_distraction_tween.set_ignore_time_scale(true)
	_distraction_tween.tween_interval(2.0)
	_distraction_tween.tween_callback(_restore_distraction_ai)


func _restore_distraction_ai() -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	for squad_unit: CharacterBody2D in _squad:
		if is_instance_valid(squad_unit):
			squad_unit.call("set_ai_tier", 2)


func _trigger_mission_complete() -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_phase = MissionPhase.COMPLETE
	_transitioning = true
	_clear_hazards()
	wave_label.text = "SORTIE COMPLETE"
	wave_label.add_theme_color_override("font_color", Color("#FFD54F"))
	if is_instance_valid(strelizia):
		strelizia.set_physics_process(false)
		strelizia.velocity = Vector2.ZERO
		strelizia.modulate = Color.WHITE
	for u: CharacterBody2D in _squad:
		u.call("set_player_controlled", false)
		u.set_physics_process(false)
		u.velocity = Vector2.ZERO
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
	_clear_dynamic_nodes()
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	if _dialogue_tween != null and _dialogue_tween.is_valid():
		_dialogue_tween.kill()
	dialogue_banner.visible = false
	if is_instance_valid(strelizia):
		strelizia.set_physics_process(false)
		strelizia.velocity = Vector2.ZERO
	for u: CharacterBody2D in _squad:
		u.call("set_player_controlled", false)
		u.set_physics_process(false)
		u.velocity = Vector2.ZERO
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
		if is_instance_valid(strelizia):
			strelizia.set_physics_process(false)
			strelizia.collision_layer = 0
		_swap_to_standing_unit(null)
	_refresh_hud()


func _on_unit_downed(unit: CharacterBody2D) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_swap_to_standing_unit(unit)


func _swap_to_standing_unit(exclude: CharacterBody2D) -> void:
	if not _strelizia_downed and is_instance_valid(strelizia) and exclude != strelizia:
		_select_strelizia(true)
		return
	for i: int in range(_squad.size()):
		if _squad[i] != exclude and (not is_instance_valid(_squad[i]) or _squad[i].get("downed") != true):
			_select_squad_unit(i, true)
			return
	_start_emergency_recall()


func _restart_sortie() -> void:
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	_transitioning = false
	_clear_dynamic_nodes()
	_strelizia_downed = false
	delphinium.position = Vector2(-44.0, 156.0)
	argentea.position = Vector2(-102.0, 178.0)
	genista.position = Vector2(44.0, 178.0)
	chlorophytum.position = Vector2(104.0, 156.0)
	strelizia.position = Vector2(0.0, 138.0)
	strelizia.set("hp", int(strelizia.get("max_hp")))
	_strelizia_hp_cached = int(strelizia.get("max_hp"))
	for unit: CharacterBody2D in _squad:
		unit.set_physics_process(true)
		unit.call("restore_full")
	_apply_initial_synergy()
	_select_strelizia(false)
	_start_sortie()


func _clear_hazards() -> void:
	if get_tree() != null:
		for puddle: Node in get_tree().get_nodes_in_group("acid_puddle"):
			if is_instance_valid(puddle):
				puddle.queue_free()
		for proj: Node in get_tree().get_nodes_in_group("franxx_projectile"):
			if is_instance_valid(proj):
				proj.queue_free()


func _clear_dynamic_nodes() -> void:
	if _moho != null and is_instance_valid(_moho):
		_moho.queue_free()
	_moho = null
	_moho_visual = null
	_acid_boss_sprite = null
	_clear_hazards()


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


func _draw_floor_fx() -> void:
	floor_fx.draw_rect(Rect2(-552.0, -332.0, 1104.0, 664.0), CANYON_RIM)
	floor_fx.draw_rect(Rect2(-536.0, -316.0, 1072.0, 632.0), Color("#694235"))
	floor_fx.draw_rect(ARENA_RECT, CANYON_BASE)
	for row: int in range(10):
		for col: int in range(16):
			var px: float = ARENA_RECT.position.x + float(col) * 65.0
			var py: float = ARENA_RECT.position.y + float(row) * 60.0
			if (row + col) % 3 == 0:
				floor_fx.draw_rect(Rect2(px + 2.0, py + 2.0, 61.0, 56.0), CANYON_PLATE)
			elif (row * 3 + col) % 5 == 0:
				floor_fx.draw_rect(Rect2(px + 4.0, py + 4.0, 57.0, 52.0), CANYON_SHADE)
			if (row + col * 2) % 4 == 0:
				floor_fx.draw_line(Vector2(px + 10.0, py + 28.0), Vector2(px + 46.0, py + 31.0), Color(DUST_LINE.r, DUST_LINE.g, DUST_LINE.b, 0.32), 2.0)

	# Layered cliff faces follow the existing perimeter collision.
	floor_fx.draw_rect(Rect2(-520.0, -300.0, 1040.0, 28.0), Color("#6F3E2D"))
	floor_fx.draw_rect(Rect2(-520.0, 272.0, 1040.0, 28.0), Color("#6F3E2D"))
	floor_fx.draw_rect(Rect2(-520.0, -272.0, 28.0, 544.0), Color("#75432F"))
	floor_fx.draw_rect(Rect2(492.0, -272.0, 28.0, 544.0), Color("#75432F"))
	for ledge_x: float in [-520.0, 492.0]:
		for strata_y: float in [-286.0, 278.0]:
			floor_fx.draw_line(Vector2(ledge_x, strata_y), Vector2(ledge_x + 28.0, strata_y), Color("#D18A5D", 0.72), 2.0)
	for strata_x: float in [-506.0, 506.0]:
		floor_fx.draw_line(Vector2(strata_x, -272.0), Vector2(strata_x, 272.0), Color("#D18A5D", 0.42), 2.0)

	# Broken aggregate and wind-scoured fissures break up the packed dirt.
	for i: int in range(22):
		var gx: float = -472.0 + float((i * 173) % 920)
		var gy: float = -244.0 + float((i * 97) % 476)
		var pebble: float = 3.0 + float(i % 4)
		floor_fx.draw_colored_polygon(PackedVector2Array([
			Vector2(gx - pebble, gy), Vector2(gx - 1.0, gy - pebble),
			Vector2(gx + pebble, gy - 1.0), Vector2(gx + 1.0, gy + pebble)
		]), Color("#754632", 0.82))
	for i: int in range(12):
		var crack_x: float = -440.0 + float((i * 149) % 860)
		var crack_y: float = -230.0 + float((i * 113) % 440)
		floor_fx.draw_line(Vector2(crack_x, crack_y), Vector2(crack_x + 8.0, crack_y + 3.0), Color("#55352A", 0.62), 1.0)
		floor_fx.draw_line(Vector2(crack_x + 8.0, crack_y + 3.0), Vector2(crack_x + 12.0, crack_y + 8.0), Color("#55352A", 0.62), 1.0)

	# Old highway piers and their broken footings remain as canyon landmarks.
	_draw_highway_pillar(Vector2(-360.0, -188.0), 22.0, 64.0)
	_draw_highway_pillar(Vector2(360.0, -188.0), 22.0, 64.0)
	_draw_highway_pillar(Vector2(-360.0, 188.0), 22.0, 52.0)
	_draw_highway_pillar(Vector2(360.0, 188.0), 22.0, 52.0)

	# Existing collision rocks sit over these broader boulder shadows.
	_draw_desert_boulder(Vector2(-220.0, -30.0), 29.0)
	_draw_desert_boulder(Vector2(220.0, -30.0), 29.0)
	_draw_desert_boulder(Vector2(-430.0, 74.0), 13.0)
	_draw_desert_boulder(Vector2(426.0, -58.0), 16.0)
	_draw_desert_boulder(Vector2(308.0, 242.0), 11.0)

	floor_fx.draw_rect(Rect2(-520.0, -300.0, 1040.0, 600.0), Color("#E0A070", 0.52), false, 2.0)
	floor_fx.draw_set_transform(BOSS_SPAWN_POS, 0.0, Vector2(1.0, 0.62))
	floor_fx.draw_circle(Vector2.ZERO, 42.0, Color(0.08, 0.14, 0.26, 0.40))
	floor_fx.draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 24, Color(0.24, 0.56, 0.96, 0.48), 2.0)
	floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_highway_pillar(base: Vector2, width: float, height: float) -> void:
	var half_width: float = width / 2.0
	floor_fx.draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - half_width - 8.0, base.y + 2.0),
		Vector2(base.x + half_width + 10.0, base.y + 2.0),
		Vector2(base.x + half_width + 4.0, base.y - height - 4.0),
		Vector2(base.x - half_width - 5.0, base.y - height - 4.0)
	]), Color("#60392D", 0.72))
	floor_fx.draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - half_width, base.y),
		Vector2(base.x + half_width, base.y),
		Vector2(base.x + half_width - 2.0, base.y - height),
		Vector2(base.x - half_width + 2.0, base.y - height)
	]), Color("#C08055"))
	floor_fx.draw_rect(Rect2(base.x - half_width - 4.0, base.y - height - 4.0, width + 8.0, 5.0), Color("#D39566"))
	floor_fx.draw_rect(Rect2(base.x - half_width - 5.0, base.y - 5.0, width + 10.0, 5.0), Color("#83503A"))
	floor_fx.draw_line(Vector2(base.x - 2.0, base.y - height + 10.0), Vector2(base.x + 1.0, base.y - height + 23.0), Color("#684333"), 1.0)
	floor_fx.draw_rect(Rect2(base.x - 15.0, base.y - 2.0, 30.0, 4.0), Color("#9B6849", 0.8))


func _draw_desert_boulder(center: Vector2, radius: float) -> void:
	var cx: float = roundf(center.x)
	var cy: float = roundf(center.y)
	var r: float = roundf(radius)
	floor_fx.draw_colored_polygon(PackedVector2Array([
		Vector2(roundf(cx - r), roundf(cy + 2.0)),
		Vector2(roundf(cx - r * 0.76), roundf(cy - r * 0.54)),
		Vector2(roundf(cx - r * 0.18), roundf(cy - r)),
		Vector2(roundf(cx + r * 0.60), roundf(cy - r * 0.72)),
		Vector2(roundf(cx + r), roundf(cy + 1.0)),
		Vector2(roundf(cx + r * 0.54), roundf(cy + r * 0.34)),
		Vector2(roundf(cx - r * 0.58), roundf(cy + r * 0.30))
	]), Color("#663B2D", 0.84))
	floor_fx.draw_line(Vector2(roundf(cx - r * 0.42), roundf(cy - r * 0.44)), Vector2(roundf(cx + r * 0.12), roundf(cy - r * 0.78)), Color("#C08055", 0.62), 2.0)


func _draw_dust_fx() -> void:
	for i: int in range(DUST_SEEDS.size()):
		var seed_p: Vector2 = DUST_SEEDS[i]
		var spd: float = 24.0 + float(i % 4) * 8.0
		var dx: float = fposmod(seed_p.x + _anim_time * spd + 520.0, 1040.0) - 520.0
		var dy: float = seed_p.y + sin(_anim_time * 1.4 + float(i)) * 6.0
		var alpha: float = 0.20 + 0.14 * sin(_anim_time * 2.2 + float(i) * 1.7)
		dust_fx.draw_rect(Rect2(roundf(dx), roundf(dy), 5.0 if i % 3 == 0 else 3.0, 2.0), Color(0.72, 0.68, 0.78, alpha))


func _draw_damage_edge() -> void:
	if _damage_edge_alpha <= 0.01:
		return
	var col: Color = Color(1.0, 0.18, 0.22, _damage_edge_alpha * 0.42)
	damage_edge.draw_rect(Rect2(0.0, 0.0, 640.0, 12.0), col)
	damage_edge.draw_rect(Rect2(0.0, 348.0, 640.0, 12.0), col)
	damage_edge.draw_rect(Rect2(0.0, 12.0, 12.0, 336.0), col)
	damage_edge.draw_rect(Rect2(628.0, 12.0, 12.0, 336.0), col)
