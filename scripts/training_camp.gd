extends Node2D

const FLOOR_RECT: Rect2 = Rect2(-384, -152, 768, 384)
const DUMMY_CENTER: Vector2 = Vector2(0, 24)
const GRID_SIZE: int = 32

const WALL_OUTER: Color = Color("#CBD3DE")
const WALL_UPPER: Color = Color("#F3F6FA")
const WALL_SIDE: Color = Color("#EAEFF6")
const WALL_RIB: Color = Color("#DCE3ED")
const WALL_DADO: Color = Color("#E8EEF5")
const WALL_TRIM: Color = Color("#B8C4D4")
const WALL_EMBLEM: Color = Color("#D4DCE8")
const FLOOR_BASE: Color = Color("#DFE5ED")
const FLOOR_ALT_DARK: Color = Color("#D9E0E9")
const FLOOR_ALT_LIGHT: Color = Color("#E4EAF1")
const FLOOR_GRID: Color = Color("#C7D0DC")
const FLOOR_APRON: Color = Color("#CBD4E0")
const TEST_RING_OUTER: Color = Color("#BAC5D4")
const TEST_RING_INNER: Color = Color("#CCD5E2")
const APE_SAFETY: Color = Color("#D94E38")
const BOOTH_INTERIOR: Color = Color("#1A2433")
const BOOTH_BACK_WALL: Color = Color("#243247")
const BOOTH_CONSOLE: Color = Color("#31425B")
const BOOTH_FRAME: Color = Color("#9BA8BA")
const BOOTH_FRAME_DARK: Color = Color("#5A687D")
const DOOR_FRAME: Color = Color("#BAC5D4")
const DOOR_SLAB: Color = Color("#EAEFF5")
const CYAN_LIGHT: Color = Color("#38E8FF")

const ZERO_TWO_FRONT_RECT: Rect2 = Rect2(300, 203, 394, 608)
const ZERO_TWO_RIGHT_RECT: Rect2 = Rect2(2198, 220, 379, 606)
const ZERO_TWO_FRONT_OFF: Vector2 = Vector2(-197, -606)
const ZERO_TWO_RIGHT_OFF: Vector2 = Vector2(-219, -604)

const YELLOW_BOT_TEX: Texture2D = preload("res://assets/sprites/training_bot_yellow.png")

var WEAPON_NAMES: Array[String] = [
	"QUEEN PIKE LANCE",
	"ENVY SHOP DUAL BLADES",
	"NIGHT CLAW",
	"ROOK SPARROW CANNON",
	"WING SPAN BLASTERS",
]

var WEAPON_COLORS: Array[Color] = [
	Color("#FF3B5C"),
	Color("#38B6FF"),
	Color("#FF6D8A"),
	Color("#FFB020"),
	Color("#B388FF"),
]

@export var show_zero_two_observer: bool = true
@export var hitstop_duration: float = 0.06
@export var dash_attack_hitstop: float = 0.085
@export var hitstop_time_scale: float = 0.05
@export var shake_strength: float = 3.0
@export var dash_attack_shake: float = 4.8
@export var shake_decay: float = 30.0
@export var player_hit_shake: float = 2.0

@onready var camera: Camera2D = $Camera2D
@onready var booth_back: Node2D = $ObservationBooth/BoothBack
@onready var zero_two_observer: Sprite2D = $ObservationBooth/ZeroTwoObserver
@onready var booth_glass: Node2D = $ObservationBooth/BoothGlass
@onready var floor_fx: Node2D = $FloorFX
@onready var dummy: Node = $Entities/TrainingDummy
@onready var rack_canvas: Node2D = $Entities/WeaponRack/RackCanvas
@onready var equipped_label: Label = $Entities/WeaponRack/EquippedLabel
@onready var player: CharacterBody2D = $Entities/Player
@onready var player_hurtbox: Area2D = $Entities/Player/Hurtbox
@onready var practice_rig: CharacterBody2D = $Entities/PracticeRig
@onready var rig_hurtbox: Area2D = $Entities/PracticeRig/Hurtbox
@onready var elevator_trigger: Area2D = $ElevatorTrigger
@onready var elevator_prompt: Label = $ElevatorTrigger/PromptLabel
@onready var rack_trigger: Area2D = $WeaponRackTrigger
@onready var rack_prompt: Label = $WeaponRackTrigger/PromptLabel
@onready var rack_sfx: AudioStreamPlayer = $RackSfx
@onready var fade_rect: ColorRect = $TransitionUI/FadeRect

var _active_actor: CharacterBody2D = null
var _weapon_idx: int = 0
var _observer_visible: bool = false
var _observer_looking_right: bool = false
var _shake: float = 0.0
var _hitstop_timer: Timer = Timer.new()
var _anim_time: float = 0.0
var _fx_accum: float = 0.0
var _fx_step: int = 0
var _in_elevator_range: bool = false
var _in_weapon_rack: bool = false
var _transitioning: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	_active_actor = player
	_observer_visible = show_zero_two_observer and GameState.campaign_stage <= 3
	zero_two_observer.visible = _observer_visible and zero_two_observer.texture != null

	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(func() -> void: Engine.time_scale = 1.0)
	add_child(_hitstop_timer)

	# Keep PracticeRig parked cleanly until the player cycles past Queen Pike Lance.
	_deactivate_practice_rig()

	dummy.hit.connect(_on_dummy_hit)
	player.connect("player_hit", _on_player_hit)
	practice_rig.connect("unit_hit", _on_rig_hit)
	practice_rig.connect("attack_landed", _on_rig_attack_landed)

	booth_back.draw.connect(_draw_booth_back)
	booth_glass.draw.connect(_draw_booth_glass)
	floor_fx.draw.connect(_draw_floor_fx)
	rack_canvas.draw.connect(_draw_weapon_rack)

	elevator_trigger.body_entered.connect(_on_elevator_body_entered)
	elevator_trigger.body_exited.connect(_on_elevator_body_exited)
	rack_trigger.body_entered.connect(_on_rack_body_entered)
	rack_trigger.body_exited.connect(_on_rack_body_exited)

	_update_equipped_label()
	camera.global_position = _active_actor.global_position
	camera.reset_smoothing()

	queue_redraw()
	booth_back.queue_redraw()
	booth_glass.queue_redraw()
	floor_fx.queue_redraw()
	rack_canvas.queue_redraw()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if _in_weapon_rack and event.is_action_pressed("interact"):
		_cycle_weapon()
	elif _in_elevator_range and event.is_action_pressed("interact"):
		GameState.arrival_mode = "from_training"
		_start_scene_transition("res://scenes/hangar.tscn")


func _start_scene_transition(target_scene: String) -> void:
	_transitioning = true
	elevator_prompt.visible = false
	rack_prompt.visible = false
	_hitstop_timer.stop()
	Engine.time_scale = 1.0
	fade_rect.visible = true
	fade_rect.modulate.a = 0.0
	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.25)
	t.tween_callback(func() -> void:
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file(target_scene)
	)


func _deactivate_player() -> void:
	player.call("_cancel_attack_visuals")
	player.call("_finish_hook")
	player_hurtbox.set_deferred("monitoring", false)
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector2.ZERO
	player.visible = false
	player.set_physics_process(false)


func _deactivate_practice_rig() -> void:
	practice_rig.call("set_player_controlled", false)
	rig_hurtbox.set_deferred("monitoring", false)
	practice_rig.collision_layer = 0
	practice_rig.collision_mask = 0
	practice_rig.velocity = Vector2.ZERO
	practice_rig.visible = false
	practice_rig.set_physics_process(false)


func _clear_practice_projectiles() -> void:
	if get_tree() == null:
		return
	for proj: Node in get_tree().get_nodes_in_group("franxx_projectile"):
		if is_instance_valid(proj):
			proj.queue_free()


func _cycle_weapon() -> void:
	var prev_pos: Vector2 = _active_actor.global_position
	var raw_dir: Variant = _active_actor.get("_facing_dir")
	var facing_dir: int = clampi(int(raw_dir) if raw_dir != null else 0, 0, 3)

	_weapon_idx = (_weapon_idx + 1) % WEAPON_NAMES.size()
	_clear_practice_projectiles()

	if _weapon_idx == 0:
		_deactivate_practice_rig()
		player.global_position = prev_pos
		player.collision_layer = 2
		player.collision_mask = 5
		player_hurtbox.monitoring = true
		player.visible = true
		player.set_physics_process(true)
		player.call("_cancel_attack_visuals")
		player.call("_apply_facing_dir", facing_dir)
		_active_actor = player
	else:
		_deactivate_player()
		practice_rig.global_position = prev_pos
		practice_rig.call("apply_training_kit", _weapon_idx - 1, YELLOW_BOT_TEX, facing_dir)
		rig_hurtbox.monitoring = true
		practice_rig.collision_layer = 2
		practice_rig.collision_mask = 5
		practice_rig.visible = true
		practice_rig.set_physics_process(true)
		practice_rig.call("set_player_controlled", true)
		_active_actor = practice_rig

	_in_weapon_rack = rack_trigger.overlaps_body(_active_actor)
	_in_elevator_range = elevator_trigger.overlaps_body(_active_actor)
	_update_prompts()
	_update_equipped_label()
	rack_canvas.queue_redraw()
	if rack_sfx.stream != null:
		rack_sfx.pitch_scale = 1.18 + float(_weapon_idx) * 0.08
		rack_sfx.play()
	_spawn_weapon_popup()


func _update_equipped_label() -> void:
	equipped_label.text = WEAPON_NAMES[_weapon_idx]
	equipped_label.add_theme_color_override("font_color", WEAPON_COLORS[_weapon_idx])


func _spawn_weapon_popup() -> void:
	var lbl: Label = Label.new()
	lbl.z_index = 6
	lbl.text = WEAPON_NAMES[_weapon_idx]
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.12, 0.96))
	lbl.add_theme_color_override("font_color", WEAPON_COLORS[_weapon_idx])
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(140, 14)
	var start_pos: Vector2 = _active_actor.global_position + Vector2(-70.0, -56.0)
	lbl.position = start_pos
	add_child(lbl)
	var t: Tween = lbl.create_tween().set_parallel(true)
	t.tween_property(lbl, "position:y", start_pos.y - 18.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(lbl, "modulate:a", 0.0, 0.95).set_delay(0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().set_parallel(false)
	t.tween_callback(lbl.queue_free)


func _update_prompts() -> void:
	var free: bool = not _transitioning
	elevator_prompt.visible = _in_elevator_range and free
	rack_prompt.visible = _in_weapon_rack and free


func _on_elevator_body_entered(body: Node) -> void:
	if body == _active_actor:
		_in_elevator_range = true
		_update_prompts()


func _on_elevator_body_exited(body: Node) -> void:
	if body == _active_actor:
		_in_elevator_range = false
		_update_prompts()


func _on_rack_body_entered(body: Node) -> void:
	if body == _active_actor:
		_in_weapon_rack = true
		_update_prompts()


func _on_rack_body_exited(body: Node) -> void:
	if body == _active_actor:
		_in_weapon_rack = false
		_update_prompts()


func _on_dummy_hit(_direction: Vector2, is_dash_attack: bool = false) -> void:
	var strength: float = dash_attack_shake if is_dash_attack else shake_strength
	var duration: float = dash_attack_hitstop if is_dash_attack else hitstop_duration
	_hitstop_and_shake(strength, duration)


func _on_player_hit(_direction: Vector2) -> void:
	_hitstop_and_shake(player_hit_shake, hitstop_duration)


func _on_rig_hit(_unit: CharacterBody2D, _direction: Vector2) -> void:
	# Keep the training rig topped up so practice sessions never lock in downed state.
	var max_hp_val: int = maxi(int(practice_rig.get("max_hp")), 1)
	practice_rig.set("hp", max_hp_val)
	_hitstop_and_shake(player_hit_shake, hitstop_duration)


func _on_rig_attack_landed(is_heavy: bool) -> void:
	var strength: float = dash_attack_shake if is_heavy else shake_strength
	var duration: float = dash_attack_hitstop if is_heavy else hitstop_duration
	_hitstop_and_shake(strength, duration)


func _hitstop_and_shake(strength: float, duration: float = hitstop_duration) -> void:
	Engine.time_scale = hitstop_time_scale
	_hitstop_timer.start(maxf(_hitstop_timer.time_left, duration))
	_shake = maxf(_shake, strength)


func _process(delta: float) -> void:
	_shake = maxf(_shake - shake_decay * delta, 0.0)
	if _active_actor != null and is_instance_valid(_active_actor):
		camera.global_position = _active_actor.global_position
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	_anim_time += delta
	if _observer_visible and zero_two_observer.texture != null and _active_actor != null:
		var want_right: bool = _active_actor.global_position.x > -170.0
		if want_right != _observer_looking_right:
			_observer_looking_right = want_right
			zero_two_observer.region_rect = ZERO_TWO_RIGHT_RECT if want_right else ZERO_TWO_FRONT_RECT
			zero_two_observer.offset = ZERO_TWO_RIGHT_OFF if want_right else ZERO_TWO_FRONT_OFF
		zero_two_observer.position.y = -187.0 - roundf(maxf(sin(_anim_time * 1.8), 0.0))

	_fx_accum += delta
	if _fx_accum >= 0.24:
		_fx_accum -= 0.24
		_fx_step = (_fx_step + 1) % 64
		floor_fx.queue_redraw()
		if _observer_visible:
			booth_back.queue_redraw()


func _draw() -> void:
	# Outer structural surround & full-white high-walled APE chamber.
	draw_rect(Rect2(-432, -272, 864, 536), WALL_OUTER)
	draw_rect(FLOOR_RECT, FLOOR_BASE)

	# Alternating subtle 64x64 padded test mat tiles.
	for gx: int in range(-384, 384, 64):
		for gy: int in range(-152, 232, 64):
			var h: int = posmod(gx * 5 + gy * 11, 7)
			var ph: int = mini(64, 232 - gy)
			if h == 0:
				draw_rect(Rect2(gx, gy, 64, ph), FLOOR_ALT_DARK)
			elif h == 3:
				draw_rect(Rect2(gx, gy, 64, ph), FLOOR_ALT_LIGHT)

	# Clean floor apron strips.
	draw_rect(Rect2(-384, -152, 768, 12), FLOOR_APRON)
	draw_rect(Rect2(-384, 220, 768, 12), FLOOR_APRON)
	draw_rect(Rect2(-384, -140, 12, 360), FLOOR_APRON)
	draw_rect(Rect2(372, -140, 12, 360), FLOOR_APRON)

	# 1px padded floor mat grid lines.
	for x: int in range(-384, 385, GRID_SIZE):
		draw_rect(Rect2(x, -152, 1, 384), FLOOR_GRID)
	for y: int in range(-152, 233, GRID_SIZE):
		draw_rect(Rect2(-384, y, 768, 1), FLOOR_GRID)

	# Central test octagons around TrainingDummy at (0, 24).
	var dc: Vector2 = DUMMY_CENTER
	var inner_oct: PackedVector2Array = PackedVector2Array([
		dc + Vector2(-36, -86), dc + Vector2(36, -86), dc + Vector2(86, -36), dc + Vector2(86, 36),
		dc + Vector2(36, 86), dc + Vector2(-36, 86), dc + Vector2(-86, 36), dc + Vector2(-86, -36),
		dc + Vector2(-36, -86),
	])
	var outer_oct: PackedVector2Array = PackedVector2Array([
		dc + Vector2(-40, -96), dc + Vector2(40, -96), dc + Vector2(96, -40), dc + Vector2(96, 40),
		dc + Vector2(40, 96), dc + Vector2(-40, 96), dc + Vector2(-96, 40), dc + Vector2(-96, -40),
		dc + Vector2(-40, -96),
	])
	draw_polyline(inner_oct, TEST_RING_INNER, 1.0, false)
	draw_polyline(outer_oct, TEST_RING_OUTER, 1.0, false)
	draw_rect(Rect2(dc.x - 1, dc.y - 102, 2, 18), APE_SAFETY)
	draw_rect(Rect2(dc.x - 1, dc.y + 84, 2, 18), APE_SAFETY)
	draw_rect(Rect2(dc.x - 102, dc.y - 1, 18, 2), APE_SAFETY)
	draw_rect(Rect2(dc.x + 84, dc.y - 1, 18, 2), APE_SAFETY)

	# Corner APE safety ticks.
	var cxs: Array[int] = [-368, 344]
	var cys: Array[int] = [-146, 224]
	for cx: int in cxs:
		for cy: int in cys:
			for i: int in range(3):
				draw_rect(Rect2(cx + i * 8, cy, 5, 2), APE_SAFETY)

	# Tall upper sterile white wall (y: -272..-152).
	draw_rect(Rect2(-384, -272, 768, 120), WALL_UPPER)
	draw_rect(Rect2(-384, -272, 768, 3), WALL_TRIM)
	draw_rect(Rect2(-384, -182, 768, 30), WALL_DADO)
	draw_rect(Rect2(-384, -182, 768, 1), WALL_TRIM)
	draw_rect(Rect2(-384, -156, 768, 2), APE_SAFETY)
	draw_rect(Rect2(-384, -152, 768, 3), Color(0.18, 0.24, 0.34, 0.14))

	# Acoustic vertical wall ribs.
	for wx: int in range(-320, 321, 64):
		if wx > -356 and wx < -176:
			continue
		draw_rect(Rect2(wx, -269, 2, 117), WALL_RIB)
		draw_rect(Rect2(wx + 2, -269, 1, 117), Color("#FFFFFF"))

	# Subtle centered APE geometric emblem on the high white wall.
	draw_polyline(PackedVector2Array([
		Vector2(-24, -214), Vector2(0, -238), Vector2(24, -214), Vector2(-24, -214),
	]), WALL_EMBLEM, 2.0, false)
	draw_polyline(PackedVector2Array([
		Vector2(-12, -220), Vector2(0, -202), Vector2(12, -220), Vector2(-12, -220),
	]), WALL_EMBLEM, 1.5, false)

	# 4 bright white ceiling light strip fixtures along the upper cornice.
	var strip_xs: Array[int] = [-272, -96, 96, 272]
	for sx: int in strip_xs:
		draw_rect(Rect2(sx - 44, -268, 88, 6), WALL_TRIM)
		draw_rect(Rect2(sx - 42, -267, 84, 4), Color("#FFFFFF"))

	# Tall left & right side walls (#EAEFF6) + south parapet lip.
	draw_rect(Rect2(-432, -272, 48, 504), WALL_SIDE)
	draw_rect(Rect2(384, -272, 48, 504), WALL_SIDE)
	draw_rect(Rect2(-385, -272, 1, 504), WALL_TRIM)
	draw_rect(Rect2(384, -272, 1, 504), WALL_TRIM)
	for wy: int in range(-192, 224, 64):
		draw_rect(Rect2(-432, wy, 48, 2), WALL_RIB)
		draw_rect(Rect2(384, wy, 48, 2), WALL_RIB)
	draw_rect(Rect2(-432, 232, 864, 32), WALL_SIDE)
	draw_rect(Rect2(-384, 232, 768, 2), WALL_TRIM)
	draw_rect(Rect2(-384, 235, 768, 2), APE_SAFETY)

	# Clean lower-left return doorway to Hangar (x: -406..-384, y: 104..168).
	draw_rect(Rect2(-406, 100, 22, 72), DOOR_FRAME)
	draw_rect(Rect2(-402, 104, 18, 64), Color("#233247"))
	draw_rect(Rect2(-400, 106, 14, 60), DOOR_SLAB)
	draw_rect(Rect2(-393, 106, 1, 60), WALL_TRIM)
	draw_rect(Rect2(-387, 106, 3, 60), CYAN_LIGHT)
	draw_rect(Rect2(-384, 108, 12, 56), Color("#CFD6E0"))
	draw_rect(Rect2(-384, 108, 2, 56), APE_SAFETY)
	draw_rect(Rect2(-372, 108, 2, 56), APE_SAFETY)
	for dy: int in range(114, 158, 10):
		draw_rect(Rect2(-380, dy, 6, 3), Color("#D8962C"))


func _draw_booth_back() -> void:
	# Recessed dark observation booth interior high on the left wall (x: -348..-184, y: -244..-196).
	booth_back.draw_rect(Rect2(-348, -244, 164, 48), BOOTH_INTERIOR)
	booth_back.draw_rect(Rect2(-344, -240, 156, 32), BOOTH_BACK_WALL)
	# Overhead interior light bar inside observation gallery.
	booth_back.draw_rect(Rect2(-324, -241, 116, 3), Color(0.76, 0.90, 1.0, 0.52))
	# Background control desk silhouettes & blinking telemetry LEDs.
	booth_back.draw_rect(Rect2(-342, -214, 42, 18), BOOTH_CONSOLE)
	booth_back.draw_rect(Rect2(-232, -214, 42, 18), BOOTH_CONSOLE)
	var blink_a: float = 0.45 + 0.50 * (0.5 + 0.5 * sin(float(_fx_step) * 0.45))
	booth_back.draw_rect(Rect2(-334, -211, 8, 4), Color(0.28, 0.88, 1.0, blink_a * 0.75))
	booth_back.draw_rect(Rect2(-322, -211, 6, 3), Color(1.0, 0.52, 0.34, 0.75))
	booth_back.draw_rect(Rect2(-224, -211, 10, 4), Color(0.28, 0.88, 1.0, 0.65))
	booth_back.draw_rect(Rect2(-210, -211, 4, 3), Color(0.95, 0.78, 0.25, blink_a * 0.8))


func _draw_booth_glass() -> void:
	# Mask lower wall below the window sill so Zero Two's lower body stays cleanly behind the glass parapet.
	booth_glass.draw_rect(Rect2(-356, -196, 180, 44), WALL_UPPER)
	booth_glass.draw_rect(Rect2(-356, -182, 180, 30), WALL_DADO)
	booth_glass.draw_rect(Rect2(-356, -182, 180, 1), WALL_TRIM)
	booth_glass.draw_rect(Rect2(-356, -156, 180, 2), APE_SAFETY)

	# Procedural Zero Two silhouette fallback if sprite sheet is unavailable.
	if _observer_visible and zero_two_observer.texture == null:
		booth_glass.draw_rect(Rect2(-271, -212, 14, 16), Color("#D6333B"))
		booth_glass.draw_rect(Rect2(-269, -222, 10, 10), Color("#F6D6C4"))
		booth_glass.draw_rect(Rect2(-272, -225, 16, 8), Color("#F5A6B8"))
		booth_glass.draw_rect(Rect2(-270, -227, 12, 2), Color("#FFFFFF"))
		booth_glass.draw_rect(Rect2(-268, -231, 2, 4), Color("#E63946"))
		booth_glass.draw_rect(Rect2(-262, -231, 2, 4), Color("#E63946"))

	# Leaning interior rail along sill.
	booth_glass.draw_rect(Rect2(-348, -199, 164, 3), Color("#6E7E94"))
	# Translucent observation glass tint & crisp diagonal white reflections.
	booth_glass.draw_rect(Rect2(-348, -244, 164, 48), Color(0.76, 0.91, 0.98, 0.14))
	booth_glass.draw_colored_polygon(PackedVector2Array([
		Vector2(-334, -244), Vector2(-316, -244), Vector2(-336, -196), Vector2(-348, -196),
	]), Color(1.0, 1.0, 1.0, 0.16))
	booth_glass.draw_colored_polygon(PackedVector2Array([
		Vector2(-232, -244), Vector2(-218, -244), Vector2(-236, -196), Vector2(-250, -196),
	]), Color(1.0, 1.0, 1.0, 0.13))

	# Vertical glass mullions.
	booth_glass.draw_rect(Rect2(-294, -244, 3, 48), BOOTH_FRAME_DARK)
	booth_glass.draw_rect(Rect2(-238, -244, 3, 48), BOOTH_FRAME_DARK)

	# Heavy recessed APE window bezel.
	booth_glass.draw_rect(Rect2(-354, -250, 176, 6), BOOTH_FRAME)
	booth_glass.draw_rect(Rect2(-354, -196, 176, 6), BOOTH_FRAME)
	booth_glass.draw_rect(Rect2(-354, -244, 6, 48), BOOTH_FRAME)
	booth_glass.draw_rect(Rect2(-184, -244, 6, 48), BOOTH_FRAME)
	booth_glass.draw_rect(Rect2(-348, -244, 164, 2), BOOTH_FRAME_DARK)
	booth_glass.draw_rect(Rect2(-348, -197, 164, 1), Color("#FFFFFF"))
	booth_glass.draw_rect(Rect2(-354, -191, 176, 2), APE_SAFETY)


func _draw_weapon_rack() -> void:
	# Sleek white/orange APE Weapon Rack (origin at base center (0, 0)).
	rack_canvas.draw_rect(Rect2(-48, -2, 96, 6), Color(0.16, 0.22, 0.30, 0.22))
	rack_canvas.draw_rect(Rect2(-46, -38, 92, 38), Color("#B8C4D4"))
	rack_canvas.draw_rect(Rect2(-45, -37, 90, 36), Color("#F3F6FA"))
	rack_canvas.draw_rect(Rect2(-46, -38, 92, 5), APE_SAFETY)
	rack_canvas.draw_rect(Rect2(-42, -31, 84, 26), Color("#243042"))
	rack_canvas.draw_rect(Rect2(-42, -31, 84, 1), Color("#141C28"))

	# Five miniature weapon silhouettes with active slot highlight bar.
	var slot_xs: Array[int] = [-34, -17, 0, 17, 34]
	for i: int in range(slot_xs.size()):
		var sx: int = slot_xs[i]
		var is_active: bool = i == _weapon_idx
		var col: Color = WEAPON_COLORS[i] if is_active else Color("#7A8BA3")
		if is_active:
			rack_canvas.draw_rect(Rect2(sx - 6, -30, 12, 24), Color(col.r, col.g, col.b, 0.22))
			rack_canvas.draw_rect(Rect2(sx - 5, -4, 10, 2), col)
		match i:
			0:
				# Queen Pike Lance
				rack_canvas.draw_rect(Rect2(sx - 1, -24, 2, 17), col)
				rack_canvas.draw_rect(Rect2(sx - 2, -28, 4, 5), Color("#FFFFFF") if is_active else col)
			1:
				# Envy Shop Dual Blades
				rack_canvas.draw_rect(Rect2(sx - 3, -25, 2, 16), col)
				rack_canvas.draw_rect(Rect2(sx + 1, -25, 2, 16), col)
			2:
				# Night Claw
				rack_canvas.draw_rect(Rect2(sx - 3, -24, 1, 14), col)
				rack_canvas.draw_rect(Rect2(sx, -26, 1, 16), col)
				rack_canvas.draw_rect(Rect2(sx + 3, -24, 1, 14), col)
			3:
				# Rook Sparrow Cannon
				rack_canvas.draw_rect(Rect2(sx - 2, -26, 4, 18), col)
				rack_canvas.draw_rect(Rect2(sx - 4, -14, 8, 4), Color("#FFFFFF") if is_active else col)
			4:
				# Wing Span Blasters
				rack_canvas.draw_rect(Rect2(sx - 4, -22, 3, 12), col)
				rack_canvas.draw_rect(Rect2(sx + 1, -22, 3, 12), col)
				rack_canvas.draw_rect(Rect2(sx - 2, -25, 4, 3), col)


func _draw_floor_fx() -> void:
	# Soft top-down white ceiling strip-light highlights on the wall and padded floor.
	var strip_xs: Array[int] = [-272, -96, 96, 272]
	for sx: int in strip_xs:
		var cone: PackedVector2Array = PackedVector2Array([
			Vector2(sx - 42, -264), Vector2(sx + 42, -264),
			Vector2(sx + 68, -116), Vector2(sx - 68, -116),
		])
		floor_fx.draw_colored_polygon(cone, Color(1.0, 1.0, 1.0, 0.14))
		floor_fx.draw_rect(Rect2(sx - 56, -124, 112, 32), Color(1.0, 1.0, 1.0, 0.16))

	# Center floor soft light pool over Dummy sparring zone.
	floor_fx.draw_set_transform(DUMMY_CENTER, 0.0, Vector2(1.0, 0.7))
	floor_fx.draw_circle(Vector2.ZERO, 96.0, Color(1.0, 1.0, 1.0, 0.14))
	floor_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Subtle doorway threshold pulse.
	var pulse_a: float = 0.22 + 0.16 * (0.5 + 0.5 * sin(float(_fx_step) * 0.4))
	floor_fx.draw_rect(Rect2(-384, 108, 12, 56), Color(0.22, 0.91, 1.0, pulse_a))
