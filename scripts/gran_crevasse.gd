extends Node2D

const ARENA_RECT: Rect2 = Rect2(-480.0, -300.0, 960.0, 600.0)
const ABYSS_VOID: Color = Color("#070A12")
const ABYSS_LEDGE: Color = Color("#0D1320")
const ROCK_BASE: Color = Color("#141B29")
const ROCK_ALT: Color = Color("#1E2A3D")
const ROCK_DEEP: Color = Color("#101622")
const RIM_HIGHLIGHT: Color = Color("#2C3E58")
const VEIN_BLUE: Color = Color("#1D8FE1")
const VEIN_CYAN: Color = Color("#00E5FF")
const PALE_CYAN: Color = Color("#B8F2FF")

const BOSS_SPAWN_PRIMARY: Vector2 = Vector2(0.0, -140.0)
const BOSS_SPAWN_FALLBACK: Vector2 = Vector2(0.0, -20.0)

var SPORE_SEEDS: Array[Vector2] = [
	Vector2(-420, -210), Vector2(-260, -130), Vector2(-90, -230), Vector2(130, -180),
	Vector2(320, -210), Vector2(420, -60), Vector2(-380, 30), Vector2(-160, 50),
	Vector2(70, -20), Vector2(260, 70), Vector2(-230, 195), Vector2(50, 175),
]

@export var boss_scene: PackedScene
@export var hitstop_duration: float = 0.06
@export var heavy_hitstop_duration: float = 0.085
@export var hitstop_time_scale: float = 0.05
@export var shake_decay: float = 28.0

@onready var floor_fx: Node2D = $FloorFX
@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var camera: Camera2D = $Entities/Player/Camera2D
@onready var spore_fx: Node2D = $SporeFX
@onready var combat_hud: CanvasLayer = $CombatHUD
@onready var zone_title: Label = $UI/ZoneTitle
@onready var banner_label: Label = $UI/BannerLabel
@onready var boss_bar: Control = $UI/BossBar
@onready var boss_label: Label = $UI/BossBar/BossLabel
@onready var damage_edge: Control = $UI/DamageEdge
@onready var fade_rect: ColorRect = $UI/FadeRect

var _boss_pending: bool = false
var _boss_timer: float = 0.0
var _active_boss: CharacterBody2D = null
var _boss_hp_ratio: float = 1.0
var _boss_chip_ratio: float = 1.0
var _cleared: bool = false
var _transitioning: bool = false
var _banner_tween: Tween

var _shake: float = 0.0
var _hitstop_timer: Timer = Timer.new()
var _anim_time: float = 0.0
var _floor_fx_accum: float = 0.0
var _spore_accum: float = 0.0
var _fx_step: int = 0
var _blink_timer: float = 0.0
var _damage_edge_alpha: float = 0.0
var _last_dodge_slam_id: int = -1


func _ready() -> void:
	Engine.time_scale = 1.0

	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	add_child(_hitstop_timer)

	player.connect("player_hit", _on_player_hit)
	player.connect("hp_changed", _on_player_hp_changed)
	player.connect("sync_changed", _on_player_sync_changed)
	floor_fx.draw.connect(_draw_floor_fx)
	spore_fx.draw.connect(_draw_spore_fx)
	boss_bar.draw.connect(_draw_boss_bar)
	damage_edge.draw.connect(_draw_damage_edge)

	_on_player_hp_changed(int(player.get("hp")), int(player.get("max_hp")))
	_on_player_sync_changed(float(player.get("sync")), float(player.get("max_sync")))
	combat_hud.call("set_wave", 3)
	floor_fx.queue_redraw()

	fade_rect.modulate.a = 1.0
	var ft: Tween = create_tween()
	ft.tween_property(fade_rect, "modulate:a", 0.0, 0.24)

	var tt: Tween = create_tween()
	tt.tween_interval(1.10)
	tt.tween_property(zone_title, "modulate:a", 0.0, 0.35)
	tt.tween_callback(zone_title.hide)

	# Direct chasm entry into the 001 duel (no filler waves).
	_start_boss_intro(1.50)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	if _transitioning or _cleared:
		return
	var is_invuln: bool = is_instance_valid(player) and player.get("invulnerable") == true
	if not is_invuln:
		return
	if _active_boss != null and is_instance_valid(_active_boss):
		if is_instance_valid(_active_boss) and _active_boss.get("slam_active") == true:
			var boss_sid: int = int(_active_boss.get("slam_id"))
			if boss_sid != _last_dodge_slam_id and _active_boss.global_position.distance_to(player.global_position) <= 72.0:
				_last_dodge_slam_id = boss_sid
				_shake = maxf(_shake, 2.6)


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

	if _boss_pending and not _transitioning:
		_boss_timer -= delta
		if _boss_timer <= 0.85:
			_shake = maxf(_shake, 2.2)
			floor_fx.queue_redraw()
		if _boss_timer <= 0.0:
			_boss_pending = false
			_spawn_princess_boss()

	if boss_bar.visible and _boss_chip_ratio > _boss_hp_ratio:
		_boss_chip_ratio = move_toward(_boss_chip_ratio, _boss_hp_ratio, delta * 0.85)
		boss_bar.queue_redraw()

	_floor_fx_accum += delta
	if _floor_fx_accum >= 0.20:
		_floor_fx_accum -= 0.20
		_fx_step = (_fx_step + 1) % 64
		floor_fx.queue_redraw()

	_spore_accum += delta
	if _spore_accum >= 0.065:
		_spore_accum = 0.0
		spore_fx.queue_redraw()


func _get_boss_spawn_pos() -> Vector2:
	if is_instance_valid(player) and player.global_position.distance_to(BOSS_SPAWN_PRIMARY) < 64.0:
		return BOSS_SPAWN_FALLBACK
	return BOSS_SPAWN_PRIMARY


func _start_boss_intro(delay: float) -> void:
	_boss_pending = true
	_boss_timer = delay
	floor_fx.queue_redraw()
	if _banner_tween:
		_banner_tween.kill()
	banner_label.text = "KLAXOSAUR PRINCESS — 001"
	banner_label.add_theme_color_override("font_color", PALE_CYAN)
	banner_label.modulate.a = 0.0
	banner_label.visible = true
	var hold_time: float = maxf(delay - 0.50, 0.25)
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(hold_time)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.30)
	_banner_tween.tween_callback(banner_label.hide)


func _spawn_princess_boss() -> void:
	if boss_scene == null:
		return
	_shake = maxf(_shake, 5.4)
	var boss: CharacterBody2D = boss_scene.instantiate() as CharacterBody2D
	boss.position = _get_boss_spawn_pos()
	boss.set("target_player", player)
	entities.add_child(boss)
	_active_boss = boss
	boss.connect("hit", _on_enemy_hit)
	boss.connect("died", _on_boss_died)
	boss.connect("hp_changed", _on_boss_hp_changed)
	boss.connect("rumble_requested", _on_boss_rumble)
	if boss.has_method("spawn_flash"):
		boss.call("spawn_flash")
	_boss_hp_ratio = 1.0
	_boss_chip_ratio = 1.0
	boss_label.text = "001 — KLAXOSAUR PRINCESS"
	boss_bar.visible = true
	boss_bar.queue_redraw()
	floor_fx.queue_redraw()


func _on_enemy_hit(_direction: Vector2, _damage: int, is_dash_attack: bool) -> void:
	var strength: float = 4.8 if is_dash_attack else 3.0
	var duration: float = heavy_hitstop_duration if is_dash_attack else hitstop_duration
	_hitstop_and_shake(strength, duration, hitstop_time_scale)


func _on_boss_hp_changed(current_hp: int, max_hp_val: int) -> void:
	_boss_hp_ratio = clampf(float(current_hp) / maxf(float(max_hp_val), 1.0), 0.0, 1.0)
	if _boss_chip_ratio < _boss_hp_ratio:
		_boss_chip_ratio = _boss_hp_ratio
	boss_bar.queue_redraw()


func _on_boss_rumble(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _on_boss_died(_world_pos: Vector2) -> void:
	if _transitioning:
		return
	_active_boss = null
	boss_bar.visible = false
	_cleared = true
	_transitioning = true
	if _banner_tween:
		_banner_tween.kill()
	floor_fx.queue_redraw()

	GameState.reset_for_sortie_victory()

	Engine.time_scale = 0.22
	_hitstop_timer.start(0.25)
	_shake = maxf(_shake, 5.6)

	banner_label.text = "CREVASSE SILENCED"
	banner_label.add_theme_color_override("font_color", PALE_CYAN)
	banner_label.modulate.a = 0.0
	banner_label.visible = true

	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(banner_label, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.55)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.28)
	t.tween_callback(func() -> void:
		_hitstop_timer.stop()
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/mistilteinn.tscn")
	)


func _on_player_hp_changed(current_hp: int, max_hp_val: int) -> void:
	combat_hud.call("set_hp", current_hp, max_hp_val)


func _on_player_sync_changed(current_sync: float, max_sync_val: float) -> void:
	combat_hud.call("set_sync", current_sync, max_sync_val, is_instance_valid(player) and player.get("is_overdrive") == true)


func _on_player_hit(_direction: Vector2) -> void:
	if _cleared or _transitioning:
		return
	_blink_timer = 0.75
	_damage_edge_alpha = 1.0
	damage_edge.queue_redraw()
	_hitstop_and_shake(3.4, hitstop_duration, hitstop_time_scale)
	if int(player.get("hp")) <= 0:
		_start_emergency_recall()


func _start_emergency_recall() -> void:
	_transitioning = true
	_boss_pending = false
	boss_bar.visible = false
	player.set_physics_process(false)
	player.modulate.a = 1.0
	_hitstop_timer.stop()
	Engine.time_scale = 1.0

	banner_label.text = "EMERGENCY RECALL"
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34, 1.0))
	banner_label.modulate.a = 1.0
	banner_label.visible = true

	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_interval(0.55)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.30)
	t.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/training_camp.tscn"))


func _hitstop_and_shake(strength: float, duration: float, scale_val: float) -> void:
	if _transitioning:
		return
	Engine.time_scale = scale_val
	_hitstop_timer.start(maxf(_hitstop_timer.time_left, duration))
	_shake = maxf(_shake, strength)


func _draw_boss_bar() -> void:
	boss_bar.draw_rect(Rect2(24.0, 14.0, 192.0, 6.0), Color("#070B12"))
	boss_bar.draw_rect(Rect2(26.0, 15.0, 188.0, 4.0), Color("#142236"))
	var chip_w: float = roundf(188.0 * _boss_chip_ratio)
	if chip_w > 0.0:
		boss_bar.draw_rect(Rect2(26.0, 15.0, chip_w, 4.0), Color(0.72, 0.95, 1.0, 0.85))
	var fill_w: float = roundf(188.0 * _boss_hp_ratio)
	if fill_w > 0.0:
		var phase2: bool = _boss_hp_ratio <= 0.50
		var fill_col: Color = PALE_CYAN if phase2 else VEIN_CYAN
		var hi_col: Color = Color(1.0, 1.0, 1.0, 0.90) if phase2 else Color(0.72, 0.95, 1.0, 0.88)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 4.0), fill_col)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 1.0), hi_col)


func _draw_damage_edge() -> void:
	if _damage_edge_alpha <= 0.01:
		return
	var outer_col: Color = Color(0.18, 0.72, 1.0, 0.34 * _damage_edge_alpha)
	var inner_col: Color = Color(0.18, 0.72, 1.0, 0.14 * _damage_edge_alpha)
	damage_edge.draw_rect(Rect2(0, 0, 640, 8), outer_col)
	damage_edge.draw_rect(Rect2(0, 352, 640, 8), outer_col)
	damage_edge.draw_rect(Rect2(0, 8, 8, 344), outer_col)
	damage_edge.draw_rect(Rect2(632, 8, 8, 344), outer_col)
	damage_edge.draw_rect(Rect2(8, 8, 624, 6), inner_col)
	damage_edge.draw_rect(Rect2(8, 346, 624, 6), inner_col)
	damage_edge.draw_rect(Rect2(8, 14, 6, 332), inner_col)
	damage_edge.draw_rect(Rect2(626, 14, 6, 332), inner_col)


func _draw() -> void:
	# Stark abyss void & stepped chasm rim border framing the 960x600 ice-slate plateau.
	draw_rect(ARENA_RECT.grow(80.0), ABYSS_VOID)
	draw_rect(ARENA_RECT.grow(12.0), ABYSS_LEDGE)
	draw_rect(ARENA_RECT, ROCK_BASE)

	# Dark ice-slate fracture plates.
	for gx: int in range(-480, 480, 64):
		for gy: int in range(-300, 300, 60):
			var h: int = posmod(gx * 5 + gy * 11, 6)
			if h == 0:
				draw_rect(Rect2(gx, gy, 64, 60), ROCK_ALT)
			elif h == 3:
				draw_rect(Rect2(gx, gy, 64, 60), ROCK_DEEP)

	# Subtle carved abyss rim ridges along all 4 cliff edges.
	draw_rect(Rect2(-480.0, -300.0, 960.0, 4.0), RIM_HIGHLIGHT)
	draw_rect(Rect2(-480.0, 296.0, 960.0, 4.0), RIM_HIGHLIGHT)
	draw_rect(Rect2(-480.0, -300.0, 4.0, 600.0), RIM_HIGHLIGHT)
	draw_rect(Rect2(476.0, -300.0, 4.0, 600.0), RIM_HIGHLIGHT)

	# Faint blue magma-vein cracks radiating from the abyss edges toward center.
	var veins: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-476, -180), Vector2(-340, -140), Vector2(-210, -170), Vector2(-90, -110)]),
		PackedVector2Array([Vector2(476, -160), Vector2(330, -120), Vector2(180, -155), Vector2(80, -90)]),
		PackedVector2Array([Vector2(-476, 150), Vector2(-310, 120), Vector2(-170, 165), Vector2(-60, 110)]),
		PackedVector2Array([Vector2(476, 170), Vector2(320, 140), Vector2(190, 110), Vector2(90, 150)]),
		PackedVector2Array([Vector2(-40, -296), Vector2(-10, -190), Vector2(20, -140)]),
		PackedVector2Array([Vector2(-110, 296), Vector2(-50, 210), Vector2(0, 160)]),
	]
	for vein: PackedVector2Array in veins:
		draw_polyline(vein, VEIN_BLUE, 3.0, false)
		draw_polyline(vein, VEIN_CYAN, 1.0, false)

	# Recessed central Klaxosaur ring motif framing 001's arena anchor.
	draw_arc(Vector2(0.0, -20.0), 86.0, 0.0, TAU, 36, Color(VEIN_BLUE.r, VEIN_BLUE.g, VEIN_BLUE.b, 0.32), 2.0)
	draw_arc(Vector2(0.0, -20.0), 58.0, 0.0, TAU, 28, Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.24), 1.0)

	# Glowing abyss fissure glints just beyond the cliff walls.
	draw_rect(Rect2(-380, -310, 92, 2), Color(VEIN_BLUE.r, VEIN_BLUE.g, VEIN_BLUE.b, 0.45))
	draw_rect(Rect2(240, -310, 116, 2), Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.38))
	draw_rect(Rect2(-490, -80, 2, 120), Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.36))
	draw_rect(Rect2(488, 30, 2, 140), Color(VEIN_BLUE.r, VEIN_BLUE.g, VEIN_BLUE.b, 0.45))
	draw_rect(Rect2(-260, 308, 120, 2), Color(VEIN_BLUE.r, VEIN_BLUE.g, VEIN_BLUE.b, 0.42))
	draw_rect(Rect2(160, 308, 96, 2), Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.38))


func _draw_floor_fx() -> void:
	# Pulsing blue energy nodes along major magma-vein junctions.
	var pulse: float = 0.45 + 0.50 * (0.5 + 0.5 * sin(float(_fx_step) * 0.42))
	var glow_col: Color = Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.72 * pulse)
	floor_fx.draw_rect(Rect2(-212, -172, 4, 4), glow_col)
	floor_fx.draw_rect(Rect2(178, -157, 4, 4), glow_col)
	floor_fx.draw_rect(Rect2(-172, 163, 4, 4), glow_col)
	floor_fx.draw_rect(Rect2(188, 108, 4, 4), glow_col)

	# Expanding cyan summoning reticle before 001 descends.
	if _boss_pending and _boss_timer <= 0.85:
		var ratio: float = clampf(1.0 - _boss_timer / 0.85, 0.0, 1.0)
		var sp: Vector2 = _get_boss_spawn_pos()
		var r_out: float = 16.0 + ratio * 34.0
		var r_in: float = 6.0 + ratio * 18.0
		floor_fx.draw_arc(sp, r_out, 0.0, TAU, 32, Color(VEIN_CYAN.r, VEIN_CYAN.g, VEIN_CYAN.b, 0.88), 2.0)
		floor_fx.draw_arc(sp, r_in, 0.0, TAU, 24, Color(PALE_CYAN.r, PALE_CYAN.g, PALE_CYAN.b, 0.82), 1.5)


func _draw_spore_fx() -> void:
	for i: int in range(SPORE_SEEDS.size()):
		var seed_pos: Vector2 = SPORE_SEEDS[i]
		var fi: float = float(i)
		var dx: float = fposmod(seed_pos.x + 500.0 + _anim_time * (8.0 + float(i % 3) * 2.5), 1000.0) - 500.0
		var dy: float = fposmod(seed_pos.y + 320.0 - _anim_time * (6.0 + float(i % 2) * 3.0) + sin(_anim_time * 1.4 + fi) * 6.0, 640.0) - 320.0
		var col: Color = PALE_CYAN if i % 3 == 0 else VEIN_CYAN
		col.a = 0.28 + 0.24 * sin(_anim_time * 2.0 + fi)
		spore_fx.draw_rect(Rect2(int(roundf(dx)), int(roundf(dy)), 2 if i % 2 == 0 else 1, 1), col)
