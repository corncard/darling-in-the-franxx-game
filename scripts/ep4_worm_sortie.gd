extends Node2D

enum MissionPhase { PIN_DOWN, STRELIZIA_ARRIVAL, COMPLETE }

const ARENA_RECT: Rect2 = Rect2(-520.0, -300.0, 1040.0, 600.0)
const CANYON_BASE: Color = Color("#3D281F")
const CANYON_PLATE: Color = Color("#4B3227")
const CANYON_SHADE: Color = Color("#2C1C15")
const CANYON_RIM: Color = Color("#1F130E")
const DUST_LINE: Color = Color("#8D5B3E")
const DOME_WALL: Color = Color("#4A5564")
const DOME_TRIM: Color = Color("#718096")
const CRANE_YELLOW: Color = Color("#D69E2E")

const STRELIZIA_LANDING_POS: Vector2 = Vector2(0.0, 40.0)
const STRELIZIA_COLOR: Color = Color("#FF2442")
const RIDE2_HP_RATIO: float = 0.40
const RIDE2_SHOCK_RADIUS: float = 200.0

const ACTIVE_BAR_W: float = 122.0
const MINI_BAR_W: float = 42.0
const BOSS_BAR_W: float = 216.0

@export var worm_scene: PackedScene
@export var strelizia_scene: PackedScene = preload("res://scenes/player.tscn")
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
@onready var roster4: Control = $UI/HudBox/Roster4
@onready var roster4_border: ColorRect = $UI/HudBox/Roster4/Border
@onready var roster4_hp: ColorRect = $UI/HudBox/Roster4/HpFill

@onready var boss_box: Control = $UI/BossBox
@onready var boss_label: Label = $UI/BossBox/BossLabel
@onready var boss_status: Label = $UI/BossBox/BossStatus
@onready var boss_fill: ColorRect = $UI/BossBox/BossFill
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
var _worm: CharacterBody2D = null
var _worm_hp_cached: int = 680
var _worm_max_hp_cached: int = 680

var _phase: MissionPhase = MissionPhase.PIN_DOWN
var _ride2_triggered: bool = false
var _transitioning: bool = false

var _hitstop_timer: Timer = Timer.new()
var _shake: float = 0.0
var _damage_edge_alpha: float = 0.0
var _anim_time: float = 0.0
var _dust_accum: float = 0.0
var _banner_tween: Tween
var _dialogue_tween: Tween


func _ready() -> void:
	Engine.time_scale = 1.0
	_squad = [delphinium, argentea, genista, chlorophytum]
	_roster_borders = [roster0_border, roster1_border, roster2_border, roster3_border]
	_roster_hp_fills = [roster0_hp, roster1_hp, roster2_hp, roster3_hp]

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
	dust_fx.draw.connect(_draw_dust_fx)
	damage_edge.draw.connect(_draw_damage_edge)

	_select_squad_unit(0, false)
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
		elif code == KEY_4 or phys == KEY_4:
			_select_squad_unit(3, true)
		elif (code == KEY_5 or phys == KEY_5) and _strelizia != null and is_instance_valid(_strelizia):
			_select_strelizia(true)
		elif code == KEY_R or phys == KEY_R:
			_restart_sortie()


func _start_sortie() -> void:
	_phase = MissionPhase.PIN_DOWN
	_ride2_triggered = false
	roster4.visible = false
	dialogue_banner.visible = false
	complete_overlay.visible = false
	boss_box.visible = true
	wave_label.text = "EP 4 · PIN DOWN"
	wave_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.62, 0.98))
	_spawn_worm()
	_refresh_hud()
	_show_banner("WARNING: WORM-CLASS KLAXOSAUR", Color(1.0, 0.72, 0.32, 1.0), 1.8)


func _spawn_worm() -> void:
	if worm_scene == null:
		return
	var w: CharacterBody2D = worm_scene.instantiate() as CharacterBody2D
	w.position = Vector2(0.0, -145.0)
	w.set("target_player", _active_unit)
	entities.add_child(w)
	_worm = w
	_worm_hp_cached = int(w.get("max_hp"))
	_worm_max_hp_cached = maxi(_worm_hp_cached, 1)
	w.connect("hit", _on_worm_hit)
	w.connect("died", _on_worm_died)
	w.connect("hp_changed", _on_worm_hp_changed)
	w.connect("rumble_requested", _on_worm_rumble)
	w.connect("core_shattered", _on_core_shattered)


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
	if _worm != null and is_instance_valid(_worm):
		_worm.set("target_player", _active_unit)
	_refresh_hud()
	if with_banner:
		var uname: String = str(_active_unit.get("display_name"))
		var sig_col: Color = _active_unit.get("signature_color") as Color
		_show_banner(uname, sig_col, 0.68)


func _select_strelizia(with_banner: bool) -> void:
	if _strelizia == null or not is_instance_valid(_strelizia) or _strelizia_downed:
		return
	_active_index = 4
	_active_unit = _strelizia
	_strelizia.collision_layer = 2
	_strelizia.set_physics_process(true)
	for unit: CharacterBody2D in _squad:
		unit.set("leader_ref", _strelizia)
		unit.call("set_player_controlled", false)
	if _worm != null and is_instance_valid(_worm):
		_worm.set("target_player", _strelizia)
	_refresh_hud()
	if with_banner:
		_show_banner("STRELIZIA · RIDE 2/3", STRELIZIA_COLOR, 0.72)


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(_shake - shake_decay * delta, 0.0)
	if _active_unit != null and is_instance_valid(_active_unit):
		camera.global_position = camera.global_position.lerp(_active_unit.global_position, minf(delta * 8.5, 1.0))
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	if _damage_edge_alpha > 0.0:
		_damage_edge_alpha = maxf(_damage_edge_alpha - delta * 3.5, 0.0)
		damage_edge.queue_redraw()

	_refresh_hud()

	_dust_accum += delta
	if _dust_accum >= 0.06:
		_dust_accum = 0.0
		dust_fx.queue_redraw()


func _refresh_hud() -> void:
	if _active_unit != null and is_instance_valid(_active_unit):
		if _active_index == 4 and _strelizia != null and is_instance_valid(_strelizia):
			var s_hp: int = _strelizia_hp_cached
			var s_max: int = maxi(_strelizia_max_hp_cached, 1)
			var s_ratio: float = clampf(float(s_hp) / float(s_max), 0.0, 1.0)
			active_label.text = "[5] STRELIZIA · RIDE 2/3"
			hp_fill.size.x = roundf(ACTIVE_BAR_W * s_ratio)
			hp_fill.color = Color("#FF4A4A") if s_ratio <= 0.25 else STRELIZIA_COLOR
			hp_value.text = "%d/%d" % [s_hp, s_max]

			var raw_sync: Variant = _strelizia.get("sync")
			var raw_max_sync: Variant = _strelizia.get("max_sync")
			var raw_od: Variant = _strelizia.get("is_overdrive")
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

	if roster4.visible:
		var sr: float = clampf(float(_strelizia_hp_cached) / float(maxi(_strelizia_max_hp_cached, 1)), 0.0, 1.0)
		roster4_hp.size.x = roundf(MINI_BAR_W * sr)
		roster4_hp.color = Color("#4A505C") if _strelizia_downed else (Color("#FF4A4A") if sr <= 0.25 else STRELIZIA_COLOR)
		roster4_border.color = STRELIZIA_COLOR if _active_index == 4 else Color(0.20, 0.24, 0.30, 0.65)

	if _worm != null and is_instance_valid(_worm):
		var wr: float = clampf(float(_worm_hp_cached) / float(maxi(_worm_max_hp_cached, 1)), 0.0, 1.0)
		boss_fill.size.x = roundf(BOSS_BAR_W * wr)
		var exposed: bool = bool(_worm.call("is_core_exposed"))
		var burrowed: bool = bool(_worm.call("is_burrowed"))
		boss_fill.color = Color("#FFD54F") if exposed else (Color("#5C6678") if burrowed else Color("#00E5FF"))
		boss_status.text = str(_worm.call("get_status_text"))
		boss_status.add_theme_color_override("font_color", Color("#FFD54F") if exposed else (Color("#9AA5B4") if burrowed else Color("#66E8FF")))


func _on_worm_hp_changed(cur_hp: int, max_val: int) -> void:
	_worm_hp_cached = cur_hp
	_worm_max_hp_cached = maxi(max_val, 1)
	if not _ride2_triggered and _phase == MissionPhase.PIN_DOWN and cur_hp > 0:
		if float(cur_hp) / float(_worm_max_hp_cached) <= RIDE2_HP_RATIO:
			_trigger_strelizia_ride2()


func _trigger_strelizia_ride2() -> void:
	if _ride2_triggered or _phase == MissionPhase.COMPLETE:
		return
	_ride2_triggered = true
	_phase = MissionPhase.STRELIZIA_ARRIVAL
	_hitstop_and_shake(8.8, 0.11, 0.06)
	_spawn_ride2_shockwave(STRELIZIA_LANDING_POS)

	if _worm != null and is_instance_valid(_worm):
		if _worm.has_method("force_stagger_surface"):
			_worm.call("force_stagger_surface", STRELIZIA_LANDING_POS, 18)

	if strelizia_scene != null:
		var s: CharacterBody2D = strelizia_scene.instantiate() as CharacterBody2D
		s.position = STRELIZIA_LANDING_POS
		s.set("dash_speed", 500.0)
		s.set("dash_cooldown", 0.32)
		s.set("thrust_length", 60.0)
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
		roster4.visible = true
		_select_strelizia(false)

	wave_label.text = "RIDE 2/3 · STRELIZIA"
	wave_label.add_theme_color_override("font_color", STRELIZIA_COLOR)
	_show_dialogue_banner("Strelizia (Hiro & Zero Two) — Ride 2/3 engaged!", 3.2)


func _spawn_ride2_shockwave(origin: Vector2) -> void:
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
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 16.0))
	ring_outer.points = pts
	ring_inner.points = pts
	burst.add_child(ring_outer)
	burst.add_child(ring_inner)

	var flash: Polygon2D = Polygon2D.new()
	flash.color = Color.WHITE
	flash.polygon = PackedVector2Array([
		Vector2(-24, -190), Vector2(24, -190), Vector2(18, 0), Vector2(-18, 0)
	])
	burst.add_child(flash)

	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.94
	sparks.amount = 36
	sparks.lifetime = 0.65
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.gravity = Vector2(0.0, 220.0)
	sparks.initial_velocity_min = 95.0
	sparks.initial_velocity_max = 265.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.8
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.32, STRELIZIA_COLOR)
	grad.set_color(1, Color(1.0, 0.14, 0.26, 0.0))
	sparks.color_ramp = grad
	sparks.emitting = true
	burst.add_child(sparks)

	var bt: Tween = burst.create_tween().set_parallel(true)
	bt.tween_property(ring_outer, "scale", Vector2(RIDE2_SHOCK_RADIUS / 26.0, RIDE2_SHOCK_RADIUS / 26.0), 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring_outer, "modulate:a", 0.0, 0.42)
	bt.tween_property(ring_inner, "scale", Vector2(6.8, 6.8), 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	bt.tween_property(ring_inner, "modulate:a", 0.0, 0.34)
	bt.tween_property(flash, "scale:x", 0.15, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.26)
	bt.chain().set_parallel(false)
	bt.tween_interval(0.50)
	bt.tween_callback(burst.queue_free)


func _on_worm_hit(_direction: Vector2, _damage: int, is_heavy: bool) -> void:
	var strength: float = 4.6 if is_heavy else 2.6
	var dur: float = heavy_hitstop_duration if is_heavy else hitstop_duration
	_hitstop_and_shake(strength, dur, hitstop_time_scale)


func _on_worm_rumble(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _on_core_shattered(_world_pos: Vector2) -> void:
	_hitstop_and_shake(7.2, 0.135, 0.035)


func _on_worm_died(_world_pos: Vector2) -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_worm_hp_cached = 0
	boss_fill.size.x = 0.0
	boss_status.text = "SHATTERED"
	_worm = null
	_trigger_mission_complete()


func _trigger_mission_complete() -> void:
	if _transitioning or _phase == MissionPhase.COMPLETE:
		return
	_phase = MissionPhase.COMPLETE
	_transitioning = true
	wave_label.text = "SORTIE COMPLETE"
	wave_label.add_theme_color_override("font_color", Color("#FFD54F"))
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.set_physics_process(false)
		_strelizia.velocity = Vector2.ZERO
		_strelizia.modulate = Color.WHITE
	for u: CharacterBody2D in _squad:
		u.call("set_player_controlled", false)
		u.set_physics_process(false)
		u.velocity = Vector2.ZERO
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
	_clear_dynamic_nodes()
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


func _restart_sortie() -> void:
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	_transitioning = false
	_clear_dynamic_nodes()
	if _strelizia != null and is_instance_valid(_strelizia):
		_strelizia.queue_free()
	_strelizia = null
	_strelizia_downed = false
	delphinium.position = Vector2(-36.0, 152.0)
	argentea.position = Vector2(-92.0, 178.0)
	genista.position = Vector2(36.0, 178.0)
	chlorophytum.position = Vector2(98.0, 154.0)
	for unit: CharacterBody2D in _squad:
		unit.set_physics_process(true)
		unit.call("set_ai_tier", 0)
		unit.call("restore_full")
	_select_squad_unit(0, false)
	_start_sortie()


func _clear_dynamic_nodes() -> void:
	if _worm != null and is_instance_valid(_worm):
		_worm.queue_free()
	_worm = null
	if get_tree() != null:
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


func _draw_floor_fx() -> void:
	# Outer dark canyon rim border.
	floor_fx.draw_rect(Rect2(ARENA_RECT.position.x - 160.0, ARENA_RECT.position.y - 160.0, ARENA_RECT.size.x + 320.0, ARENA_RECT.size.y + 320.0), CANYON_RIM)
	floor_fx.draw_rect(ARENA_RECT, CANYON_BASE)

	# Distant Plantation 13 armored dome silhouette & cranes along north cliff edge.
	floor_fx.draw_rect(Rect2(-520.0, -346.0, 1040.0, 58.0), Color("#231919"))
	floor_fx.draw_arc(Vector2(0.0, -288.0), 178.0, PI, TAU, 32, DOME_WALL, 22.0)
	floor_fx.draw_arc(Vector2(0.0, -288.0), 186.0, PI, TAU, 32, DOME_TRIM, 3.0)
	floor_fx.draw_rect(Rect2(-240.0, -318.0, 38.0, 30.0), Color("#323B48"))
	floor_fx.draw_rect(Rect2(202.0, -318.0, 38.0, 30.0), Color("#323B48"))
	floor_fx.draw_line(Vector2(-220.0, -318.0), Vector2(-180.0, -342.0), CRANE_YELLOW, 3.0)
	floor_fx.draw_line(Vector2(220.0, -318.0), Vector2(180.0, -342.0), CRANE_YELLOW, 3.0)

	# Layered sandstone floor plates & erosion streaks.
	for row: int in range(10):
		for col: int in range(16):
			var px: float = ARENA_RECT.position.x + float(col) * 65.0
			var py: float = ARENA_RECT.position.y + float(row) * 60.0
			if (row + col) % 3 == 0:
				floor_fx.draw_rect(Rect2(px + 2.0, py + 2.0, 61.0, 56.0), CANYON_PLATE)
			elif (row * 3 + col) % 5 == 0:
				floor_fx.draw_rect(Rect2(px + 4.0, py + 4.0, 57.0, 52.0), CANYON_SHADE)
			if (row + col * 2) % 4 == 0:
				floor_fx.draw_line(Vector2(px + 10.0, py + 28.0), Vector2(px + 46.0, py + 31.0), Color(DUST_LINE.r, DUST_LINE.g, DUST_LINE.b, 0.28), 2.0)

	# Subtle canyon wall lip & southern drop shadow.
	floor_fx.draw_rect(Rect2(ARENA_RECT.position.x, ARENA_RECT.position.y, ARENA_RECT.size.x, 12.0), Color("#261812"))
	floor_fx.draw_rect(Rect2(ARENA_RECT.position.x, ARENA_RECT.end.y - 8.0, ARENA_RECT.size.x, 8.0), Color("#22150F"))
	floor_fx.draw_rect(ARENA_RECT, Color("#613E2C"), false, 3.0)

	# Center burrow sinkhole markings for readability.
	floor_fx.draw_set_transform(Vector2(0.0, -140.0), 0.0, Vector2(1.0, 0.56))
	floor_fx.draw_circle(Vector2.ZERO, 44.0, Color(0.14, 0.08, 0.05, 0.52))
	floor_fx.draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 24, Color(0.45, 0.28, 0.18, 0.55), 2.0)
	floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_dust_fx() -> void:
	for i: int in range(DUST_SEEDS.size()):
		var seed_p: Vector2 = DUST_SEEDS[i]
		var spd: float = 28.0 + float(i % 4) * 9.0
		var dx: float = fposmod(seed_p.x + _anim_time * spd + 520.0, 1040.0) - 520.0
		var dy: float = seed_p.y + sin(_anim_time * 1.4 + float(i)) * 6.0
		var alpha: float = 0.22 + 0.16 * sin(_anim_time * 2.2 + float(i) * 1.7)
		dust_fx.draw_rect(Rect2(roundf(dx), roundf(dy), 6.0 if i % 3 == 0 else 3.0, 2.0), Color(0.84, 0.62, 0.44, alpha))


func _draw_damage_edge() -> void:
	if _damage_edge_alpha <= 0.01:
		return
	var col: Color = Color(1.0, 0.18, 0.22, _damage_edge_alpha * 0.42)
	damage_edge.draw_rect(Rect2(0.0, 0.0, 640.0, 12.0), col)
	damage_edge.draw_rect(Rect2(0.0, 348.0, 640.0, 12.0), col)
	damage_edge.draw_rect(Rect2(0.0, 12.0, 12.0, 336.0), col)
	damage_edge.draw_rect(Rect2(628.0, 12.0, 12.0, 336.0), col)
