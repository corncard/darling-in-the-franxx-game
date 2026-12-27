extends Node2D

const PLAZA_RECT: Rect2 = Rect2(-480.0, -300.0, 960.0, 600.0)
const CONCRETE_BASE: Color = Color("#2A303C")
const CONCRETE_ALT: Color = Color("#3B4352")
const CONCRETE_DARK: Color = Color("#212630")
const SLAB_JOINT: Color = Color("#1E232D")
const CRACK_DARK: Color = Color("#181C24")
const CURB_DARK: Color = Color("#141820")
const CURB_LIGHT: Color = Color("#465062")
const ROAD_CYAN: Color = Color(0.22, 0.91, 1.0, 0.34)
const ROAD_AMBER: Color = Color(0.898, 0.722, 0.294, 0.38)
const GOLD_BAR: Color = Color("#E5B84B")
const CRIMSON_BAR: Color = Color("#FF3B5C")

const BOSS_SPAWN_PRIMARY: Vector2 = Vector2(0.0, -150.0)
const BOSS_SPAWN_FALLBACK: Vector2 = Vector2(0.0, -30.0)

var WAVE1_SPAWNS: Array[Vector2] = [
	Vector2(-240.0, 40.0),
	Vector2(240.0, 40.0),
	Vector2(0.0, -180.0),
]

var DUST_SEEDS: Array[Vector2] = [
	Vector2(-410, -210), Vector2(-240, -140), Vector2(-70, -220), Vector2(140, -190),
	Vector2(340, -200), Vector2(410, -40), Vector2(-360, 50), Vector2(-150, 30),
	Vector2(80, -30), Vector2(270, 90), Vector2(-220, 200), Vector2(60, 190),
]

@export var hound_scene: PackedScene
@export var nines_scene: PackedScene
@export var hitstop_duration: float = 0.06
@export var heavy_hitstop_duration: float = 0.085
@export var hitstop_time_scale: float = 0.05
@export var shake_decay: float = 28.0

@onready var floor_fx: Node2D = $FloorFX
@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var camera: Camera2D = $Entities/Player/Camera2D
@onready var dust_fx: Node2D = $DustFX
@onready var combat_hud: CanvasLayer = $CombatHUD
@onready var wave_label: Label = $CombatHUD/WaveLabel
@onready var zone_title: Label = $UI/ZoneTitle
@onready var banner_label: Label = $UI/BannerLabel
@onready var boss_bar: Control = $UI/BossBar
@onready var boss_label: Label = $UI/BossBar/BossLabel
@onready var damage_edge: Control = $UI/DamageEdge
@onready var fade_rect: ColorRect = $UI/FadeRect

var _alive_hounds: int = 0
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
var _dust_accum: float = 0.0
var _fx_step: int = 0
var _blink_timer: float = 0.0
var _damage_edge_alpha: float = 0.0
var _last_dodge_slam_id: int = -1
var _active_hounds: Array[Node2D] = []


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
	dust_fx.draw.connect(_draw_dust_fx)
	boss_bar.draw.connect(_draw_boss_bar)
	damage_edge.draw.connect(_draw_damage_edge)

	_on_player_hp_changed(int(player.get("hp")), int(player.get("max_hp")))
	_on_player_sync_changed(float(player.get("sync")), float(player.get("max_sync")))
	wave_label.text = "WAVE 1/2"
	wave_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.74, 0.96))
	floor_fx.queue_redraw()

	fade_rect.modulate.a = 1.0
	var ft: Tween = create_tween()
	ft.tween_property(fade_rect, "modulate:a", 0.0, 0.24)

	var tt: Tween = create_tween()
	tt.tween_interval(1.25)
	tt.tween_property(zone_title, "modulate:a", 0.0, 0.45)
	tt.tween_callback(zone_title.hide)

	for pos: Vector2 in WAVE1_SPAWNS:
		_spawn_hound(pos)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	if _transitioning or _cleared:
		return
	var is_invuln: bool = is_instance_valid(player) and player.get("invulnerable") == true
	if not is_invuln:
		return
	for h: Node2D in _active_hounds:
		if not is_instance_valid(h):
			continue
		if is_instance_valid(h) and h.get("slam_active") == true:
			var sid: int = int(h.get("slam_id"))
			if sid != _last_dodge_slam_id and h.global_position.distance_to(player.global_position) <= 32.0:
				_last_dodge_slam_id = sid
				_shake = maxf(_shake, 2.0)
	if _active_boss != null and is_instance_valid(_active_boss):
		if is_instance_valid(_active_boss) and _active_boss.get("slam_active") == true:
			var boss_sid: int = int(_active_boss.get("slam_id"))
			if boss_sid != _last_dodge_slam_id and _active_boss.global_position.distance_to(player.global_position) <= 68.0:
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
			_shake = maxf(_shake, 2.4)
			floor_fx.queue_redraw()
		if _boss_timer <= 0.0:
			_boss_pending = false
			_spawn_nines_boss()

	if boss_bar.visible and _boss_chip_ratio > _boss_hp_ratio:
		_boss_chip_ratio = move_toward(_boss_chip_ratio, _boss_hp_ratio, delta * 0.85)
		boss_bar.queue_redraw()

	_floor_fx_accum += delta
	if _floor_fx_accum >= 0.20:
		_floor_fx_accum -= 0.20
		_fx_step = (_fx_step + 1) % 64
		floor_fx.queue_redraw()

	_dust_accum += delta
	if _dust_accum >= 0.065:
		_dust_accum = 0.0
		dust_fx.queue_redraw()


func _spawn_hound(pos: Vector2) -> void:
	if hound_scene == null:
		return
	var hound: CharacterBody2D = hound_scene.instantiate() as CharacterBody2D
	hound.position = pos
	hound.set("target_player", player)
	entities.add_child(hound)
	_alive_hounds += 1
	_active_hounds.append(hound)
	hound.connect("hit", _on_enemy_hit)
	hound.connect("died", _on_hound_died)
	if hound.has_signal("core_shattered"):
		hound.connect("core_shattered", _on_core_shattered)


func _on_core_shattered(_world_pos: Vector2) -> void:
	_hitstop_and_shake(7.2, 0.135, 0.035)


func _on_enemy_hit(_direction: Vector2, _damage: int, is_dash_attack: bool) -> void:
	var strength: float = 4.8 if is_dash_attack else 3.0
	var duration: float = heavy_hitstop_duration if is_dash_attack else hitstop_duration
	_hitstop_and_shake(strength, duration, hitstop_time_scale)


func _on_hound_died(_world_pos: Vector2) -> void:
	_alive_hounds = maxi(_alive_hounds - 1, 0)
	if _alive_hounds > 0:
		_hitstop_and_shake(4.4, 0.075, hitstop_time_scale)
		return
	_hitstop_and_shake(5.0, 0.09, hitstop_time_scale)
	_start_boss_intro(1.50)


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
	banner_label.text = "WARNING: 9'α RIVAL"
	banner_label.add_theme_color_override("font_color", GOLD_BAR)
	banner_label.modulate.a = 0.0
	banner_label.visible = true
	var hold_time: float = maxf(delay - 0.50, 0.25)
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(true)
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(hold_time)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.30)
	_banner_tween.tween_callback(banner_label.hide)


func _spawn_nines_boss() -> void:
	if nines_scene == null:
		return
	combat_hud.call("set_wave", 3)
	_shake = maxf(_shake, 5.2)
	var boss: CharacterBody2D = nines_scene.instantiate() as CharacterBody2D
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
	boss_label.text = "9'α — NINE MODEL"
	boss_bar.visible = true
	boss_bar.queue_redraw()
	floor_fx.queue_redraw()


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
	_shake = maxf(_shake, 5.5)

	banner_label.text = "RIVAL DEFEATED"
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62, 1.0))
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
	boss_bar.draw_rect(Rect2(24.0, 14.0, 192.0, 6.0), Color("#10141B"))
	boss_bar.draw_rect(Rect2(26.0, 15.0, 188.0, 4.0), Color("#24161A"))
	var chip_w: float = roundf(188.0 * _boss_chip_ratio)
	if chip_w > 0.0:
		boss_bar.draw_rect(Rect2(26.0, 15.0, chip_w, 4.0), Color(1.0, 0.94, 0.80, 0.85))
	var fill_w: float = roundf(188.0 * _boss_hp_ratio)
	if fill_w > 0.0:
		var overdrive_phase: bool = _boss_hp_ratio <= 0.50
		var fill_col: Color = CRIMSON_BAR if overdrive_phase else GOLD_BAR
		var hi_col: Color = Color(1.0, 0.82, 0.86, 0.88) if overdrive_phase else Color(1.0, 0.95, 0.72, 0.88)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 4.0), fill_col)
		boss_bar.draw_rect(Rect2(26.0, 15.0, fill_w, 1.0), hi_col)


func _draw_damage_edge() -> void:
	if _damage_edge_alpha <= 0.01:
		return
	var outer_col: Color = Color(0.95, 0.16, 0.22, 0.34 * _damage_edge_alpha)
	var inner_col: Color = Color(0.95, 0.16, 0.22, 0.14 * _damage_edge_alpha)
	damage_edge.draw_rect(Rect2(0, 0, 640, 8), outer_col)
	damage_edge.draw_rect(Rect2(0, 352, 640, 8), outer_col)
	damage_edge.draw_rect(Rect2(0, 8, 8, 344), outer_col)
	damage_edge.draw_rect(Rect2(632, 8, 8, 344), outer_col)
	damage_edge.draw_rect(Rect2(8, 8, 624, 6), inner_col)
	damage_edge.draw_rect(Rect2(8, 346, 624, 6), inner_col)
	damage_edge.draw_rect(Rect2(8, 14, 6, 332), inner_col)
	damage_edge.draw_rect(Rect2(626, 14, 6, 332), inner_col)


func _draw() -> void:
	# Outer ruined plaza frame & crumbling curb.
	draw_rect(PLAZA_RECT.grow(64.0), CURB_DARK)
	draw_rect(PLAZA_RECT.grow(10.0), CONCRETE_DARK)
	draw_rect(PLAZA_RECT, CONCRETE_BASE)

	# Alternating cracked slate concrete blocks.
	for gx: int in range(-480, 480, 64):
		for gy: int in range(-300, 300, 60):
			var h: int = posmod(gx * 3 + gy * 7, 5)
			if h == 0:
				draw_rect(Rect2(gx, gy, 64, 60), CONCRETE_ALT)
			elif h == 3:
				draw_rect(Rect2(gx, gy, 64, 60), CONCRETE_DARK)
	# Crisp slab joints.
	for x: int in range(-480, 481, 64):
		draw_rect(Rect2(x, -300, 1, 600), SLAB_JOINT)
	for y: int in range(-300, 301, 60):
		draw_rect(Rect2(-480, y, 960, 1), SLAB_JOINT)

	# Urban central avenue & faint cyan/amber road markings.
	draw_rect(Rect2(-84.0, -300.0, 168.0, 600.0), CONCRETE_DARK)
	draw_rect(Rect2(-84.0, -300.0, 2.0, 600.0), ROAD_CYAN)
	draw_rect(Rect2(82.0, -300.0, 2.0, 600.0), ROAD_CYAN)
	for dy: int in range(-280, 280, 40):
		draw_rect(Rect2(-2, dy, 4, 20), ROAD_AMBER)

	# Crosswalk stripes across center plaza intersection.
	for cx: int in range(-72, 68, 20):
		draw_rect(Rect2(cx, -24, 12, 48), ROAD_CYAN)

	# East-west cross lane.
	draw_rect(Rect2(-480.0, -52.0, 960.0, 2.0), ROAD_AMBER)
	draw_rect(Rect2(-480.0, 50.0, 960.0, 2.0), ROAD_AMBER)

	# Jagged concrete cracks.
	draw_line(Vector2(-340, -180), Vector2(-260, -120), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-260, -120), Vector2(-220, -150), CRACK_DARK, 1.0, false)
	draw_line(Vector2(180, 140), Vector2(280, 95), CRACK_DARK, 1.0, false)
	draw_line(Vector2(280, 95), Vector2(345, 130), CRACK_DARK, 1.0, false)
	draw_line(Vector2(-310, 160), Vector2(-190, 195), CRACK_DARK, 1.0, false)
	draw_line(Vector2(260, -210), Vector2(360, -165), CRACK_DARK, 1.0, false)

	# Ruined perimeter curb highlight & scattered rubble bricks.
	draw_rect(Rect2(-480.0, -300.0, 960.0, 4.0), CURB_LIGHT)
	draw_rect(Rect2(-480.0, 296.0, 960.0, 4.0), CURB_LIGHT)
	draw_rect(Rect2(-480.0, -300.0, 4.0, 600.0), CURB_LIGHT)
	draw_rect(Rect2(476.0, -300.0, 4.0, 600.0), CURB_LIGHT)
	draw_rect(Rect2(-454.0, -270.0, 10.0, 6.0), CONCRETE_ALT)
	draw_rect(Rect2(436.0, -264.0, 12.0, 5.0), CONCRETE_ALT)
	draw_rect(Rect2(-446.0, 250.0, 14.0, 6.0), CONCRETE_ALT)
	draw_rect(Rect2(428.0, 244.0, 10.0, 7.0), CONCRETE_ALT)


func _draw_floor_fx() -> void:
	# Flickering corner street beacons.
	var pulse: float = 0.40 + 0.55 * (0.5 + 0.5 * sin(float(_fx_step) * 0.35))
	floor_fx.draw_rect(Rect2(-476.0, -296.0, 4.0, 4.0), Color(0.898, 0.722, 0.294, pulse))
	floor_fx.draw_rect(Rect2(472.0, -296.0, 4.0, 4.0), Color(0.22, 0.91, 1.0, pulse))
	floor_fx.draw_rect(Rect2(-476.0, 292.0, 4.0, 4.0), Color(0.22, 0.91, 1.0, pulse))
	floor_fx.draw_rect(Rect2(472.0, 292.0, 4.0, 4.0), Color(0.898, 0.722, 0.294, pulse))

	# Expanding gold drop reticle before 9'α spawns.
	if _boss_pending and _boss_timer <= 0.85:
		var ratio: float = clampf(1.0 - _boss_timer / 0.85, 0.0, 1.0)
		var sp: Vector2 = _get_boss_spawn_pos()
		var r_out: float = 14.0 + ratio * 30.0
		var r_in: float = 6.0 + ratio * 16.0
		floor_fx.draw_arc(sp, r_out, 0.0, TAU, 28, Color(GOLD_BAR.r, GOLD_BAR.g, GOLD_BAR.b, 0.85), 2.0)
		floor_fx.draw_arc(sp, r_in, 0.0, TAU, 20, Color(CRIMSON_BAR.r, CRIMSON_BAR.g, CRIMSON_BAR.b, 0.78), 1.5)


func _draw_dust_fx() -> void:
	for i: int in range(DUST_SEEDS.size()):
		var seed_pos: Vector2 = DUST_SEEDS[i]
		var fi: float = float(i)
		var dx: float = fposmod(seed_pos.x + 500.0 + _anim_time * (10.0 + float(i % 3) * 3.0), 1000.0) - 500.0
		var dy: float = fposmod(seed_pos.y + 320.0 - _anim_time * (5.0 + float(i % 2) * 2.5) + sin(_anim_time * 1.2 + fi) * 5.0, 640.0) - 320.0
		var col: Color = Color(0.82, 0.85, 0.90, 0.35 + 0.22 * sin(_anim_time * 1.8 + fi))
		dust_fx.draw_rect(Rect2(int(roundf(dx)), int(roundf(dy)), 2 if i % 2 == 0 else 1, 1), col)
