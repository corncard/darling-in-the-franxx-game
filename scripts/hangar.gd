extends Node2D

const FLOOR_BG: Color = Color("#CFD6E0")
const FLOOR_PLATE_ALT: Color = Color("#C6CED9")
const FLOOR_GRID: Color = Color("#B5BFCE")
const FLOOR_TRIM: Color = Color("#96A3B5")
const WALL_OUTER: Color = Color("#BCC6D4")
const WALL_FACE: Color = Color("#EAEFF5")
const WALL_PANEL: Color = Color("#DCE3EC")
const WALL_RIM: Color = Color("#9BA8BA")
const BAY_VOID: Color = Color("#1B2433")
const BAY_STEEL: Color = Color("#344256")
const BAY_STRUT: Color = Color("#263244")
const PIPE_HOUSING: Color = Color("#283446")
const PIPE_RIM: Color = Color("#9BA8BA")
const APE_SAFETY: Color = Color("#D94E38")
const MAGMA_DIM: Color = Color("#8A3410")
const MAGMA_GLOW: Color = Color("#FF6B1A")
const MAGMA_CORE: Color = Color("#FFB84D")
const CYAN_LIGHT: Color = Color("#38E8FF")
const WARM_LIGHT: Color = Color("#FFD584")
const AMBER_WARN: Color = Color("#FFB020")
const CRACK_DARK: Color = Color("#3B4556")
const CRACK_RIM: Color = Color("#EAEEF4")
const VINE_DARK: Color = Color("#2B4736")
const VINE_MID: Color = Color("#3D7A47")
const VINE_LIGHT: Color = Color("#5C8A47")

const DECK_RECT: Rect2 = Rect2(66, 124, 508, 208)
const DEFAULT_SPAWN: Vector2 = Vector2(320.0, 218.0)
const MISTILTEINN_SPAWN: Vector2 = Vector2(102.0, 252.0)
const TRAINING_SPAWN: Vector2 = Vector2(538.0, 252.0)
const BAY_FOOT_Y: float = 112.0

# Per-frame crop rects & shoe-aligned offsets for hiro_4dir.png (4096x1024).
# Order: 0 = Front, 1 = 3/4 Left, 2 = 3/4 Right, 3 = Back.
var HIRO_REGIONS: Array[Rect2] = [
	Rect2(270, 51, 483, 944),
	Rect2(1296, 51, 486, 944),
	Rect2(2314, 51, 486, 944),
	Rect2(3342, 51, 483, 944),
]

var HIRO_OFFSETS: Array[Vector2] = [
	Vector2(-242, -939),
	Vector2(-242, -939),
	Vector2(-243, -939),
	Vector2(-241, -939),
]

# Five North Docking Bays (front idle frame = 0, scaled cleanly to ~49 px tall).
var BAY_XS: Array[float] = [116.0, 218.0, 320.0, 422.0, 524.0]
var BAY_CODES: Array[String] = ["01", "02", "03", "04", "05"]
var BAY_TEX_PATHS: Array[String] = [
	"res://assets/sprites/chibi_mecha_robot_inspir-Idle.png.png.png",
	"res://assets/sprites/delphinium_sheet.png",
	"res://assets/sprites/argentea_sheet.png",
	"res://assets/sprites/genista_sheet.png",
	"res://assets/sprites/franxx/chlorophytum_sheet.png",
]
var BAY_SCALES: Array[float] = [0.80, 0.0515, 0.051, 0.055, 0.80]
var BAY_OFFSETS: Array[Vector2] = [
	Vector2(-32.0, -62.0),
	Vector2(-512.0, -993.0),
	Vector2(-512.0, -993.0),
	Vector2(-410.0, -1024.0),
	Vector2(-32.5, -64.0),
]
var BAY_ACCENTS: Array[Color] = [
	Color("#FF3B5C"),
	Color("#38B6FF"),
	Color("#FF6D8A"),
	Color("#66D49A"),
	Color("#A78BFA"),
]

# Passive left-wall Kill-Board tracking cleared bosses by campaign_stage.
var BOSS_NAMES: Array[String] = ["MOHO", "CONRAD", "WORM", "GUTENBERG", "ACID"]
var BOSS_CLEAR_STAGES: Array[int] = [1, 2, 3, 4, 5]

@export var preview_ruins: bool = false
@export var pilot_speed: float = 110.0
@export var pilot_accel: float = 950.0

@onready var camera: Camera2D = $Camera2D
@onready var floor_fx: Node2D = $FloorFX
@onready var kill_board: Node2D = $KillBoard
@onready var kill_header: Label = $KillBoard/Header
@onready var kill_row_0: Label = $KillBoard/Row0
@onready var kill_row_1: Label = $KillBoard/Row1
@onready var kill_row_2: Label = $KillBoard/Row2
@onready var kill_row_3: Label = $KillBoard/Row3
@onready var kill_row_4: Label = $KillBoard/Row4
@onready var sync_fail_label: Label = $SyncFailLabel
@onready var docking_bays: Node2D = $Entities/DockingBays
@onready var pilot: CharacterBody2D = $Entities/PilotPlayer
@onready var pilot_visual: Node2D = $Entities/PilotPlayer/Visual
@onready var pilot_sprite: Sprite2D = $Entities/PilotPlayer/Visual/Sprite2D
@onready var mistilteinn_trigger: Area2D = $MistilteinnTrigger
@onready var mistilteinn_prompt: Label = $MistilteinnTrigger/PromptLabel
@onready var training_trigger: Area2D = $TrainingTrigger
@onready var training_prompt: Label = $TrainingTrigger/PromptLabel
@onready var catapult_trigger: Area2D = $CatapultTrigger
@onready var catapult_prompt: Label = $CatapultTrigger/PromptLabel
@onready var ruins_fx: Node2D = $RuinsFX
@onready var launch_sfx: AudioStreamPlayer = $LaunchSfx
@onready var fade_rect: ColorRect = $TransitionUI/FadeRect

var _pilot_dir: int = -1
var _walk_time: float = 0.0
var _in_mistilteinn: bool = false
var _in_training: bool = false
var _in_catapult: bool = false
var _transitioning: bool = true
var _catapult_flashing: bool = false
var _shake: float = 0.0
var _anim_time: float = 0.0
var _fx_accum: float = 0.0
var _fx_step: int = 0
var _ruins_active: bool = false
var _sync_fail_active: bool = false
var _kill_rows: Array[Label] = []


func _ready() -> void:
	Engine.time_scale = 1.0
	GameState.session_active = true
	GameState.title_dismissed = true
	_ruins_active = _is_ruins_active()
	_sync_fail_active = GameState.campaign_stage <= 1
	_kill_rows = [kill_row_0, kill_row_1, kill_row_2, kill_row_3, kill_row_4]

	var arrival: String = GameState.arrival_mode
	GameState.arrival_mode = "default"
	var spawn_facing: int = 0
	if arrival == "from_mistilteinn":
		pilot.position = MISTILTEINN_SPAWN
		spawn_facing = 2
	elif arrival == "from_training":
		pilot.position = TRAINING_SPAWN
		spawn_facing = 1
	else:
		pilot.position = DEFAULT_SPAWN
		spawn_facing = 0
	_apply_pilot_dir(spawn_facing)

	floor_fx.draw.connect(_draw_floor_fx)
	kill_board.draw.connect(_draw_kill_board)
	ruins_fx.draw.connect(_draw_ruins_fx)

	mistilteinn_trigger.body_entered.connect(_on_mistilteinn_entered)
	mistilteinn_trigger.body_exited.connect(_on_mistilteinn_exited)
	training_trigger.body_entered.connect(_on_training_entered)
	training_trigger.body_exited.connect(_on_training_exited)
	catapult_trigger.body_entered.connect(_on_catapult_entered)
	catapult_trigger.body_exited.connect(_on_catapult_exited)

	_setup_docking_bays()
	_update_kill_board_labels()
	queue_redraw()
	floor_fx.queue_redraw()
	kill_board.queue_redraw()
	ruins_fx.queue_redraw()

	fade_rect.visible = true
	fade_rect.modulate.a = 1.0
	var t: Tween = create_tween()
	t.tween_property(fade_rect, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void:
		_transitioning = false
		_update_prompts()
	)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _is_ruins_active() -> bool:
	return GameState.campaign_stage >= 8 or preview_ruins


func _setup_docking_bays() -> void:
	for child: Node in docking_bays.get_children():
		child.queue_free()

	for i: int in range(BAY_XS.size()):
		var bay_node: Node2D = Node2D.new()
		bay_node.name = "Bay_%s" % BAY_CODES[i]
		bay_node.position = Vector2(BAY_XS[i], BAY_FOOT_Y)

		var shadow: Polygon2D = Polygon2D.new()
		shadow.color = Color(0.0, 0.0, 0.0, 0.42)
		shadow.polygon = PackedVector2Array([
			Vector2(-20, 1), Vector2(-14, -4), Vector2(0, -6), Vector2(14, -4),
			Vector2(20, 1), Vector2(14, 4), Vector2(0, 5), Vector2(-14, 4),
		])
		bay_node.add_child(shadow)

		var tex_path: String = BAY_TEX_PATHS[i]
		var loaded_tex: Texture2D = null
		if ResourceLoader.exists(tex_path):
			var res: Resource = ResourceLoader.load(tex_path)
			if res is Texture2D:
				loaded_tex = res as Texture2D

		if loaded_tex != null:
			var sp: Sprite2D = Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.texture = loaded_tex
			sp.centered = false
			sp.hframes = 4
			sp.vframes = 1
			sp.frame = 0
			var sc: float = BAY_SCALES[i]
			sp.scale = Vector2(sc, sc)
			sp.offset = BAY_OFFSETS[i]
			if i == 4 and _sync_fail_active:
				sp.modulate = Color(0.72, 0.78, 0.88, 0.92)
			elif _ruins_active:
				sp.modulate = Color(0.68, 0.72, 0.74, 0.92)
			bay_node.add_child(sp)
		else:
			var fallback: Node2D = Node2D.new()
			var accent: Color = BAY_ACCENTS[i]
			fallback.draw.connect(_draw_mech_fallback.bind(fallback, accent))
			bay_node.add_child(fallback)

		docking_bays.add_child(bay_node)


func _draw_mech_fallback(node: Node2D, accent: Color) -> void:
	node.draw_rect(Rect2(-12, -16, 8, 16), Color("#263349"))
	node.draw_rect(Rect2(4, -16, 8, 16), Color("#263349"))
	node.draw_rect(Rect2(-10, -34, 20, 18), Color("#334460"))
	node.draw_rect(Rect2(-16, -34, 6, 12), accent.darkened(0.25))
	node.draw_rect(Rect2(10, -34, 6, 12), accent.darkened(0.25))
	node.draw_rect(Rect2(-6, -45, 12, 11), Color("#3E5272"))
	node.draw_rect(Rect2(-3, -41, 6, 2), accent)


func _update_kill_board_labels() -> void:
	kill_header.modulate = Color(0.76, 0.84, 0.9, 0.72) if _ruins_active else Color(1.0, 1.0, 1.0, 1.0)
	var count: int = mini(_kill_rows.size(), BOSS_NAMES.size())
	for i: int in range(count):
		var lbl: Label = _kill_rows[i]
		lbl.text = BOSS_NAMES[i]
		var cleared: bool = GameState.campaign_stage >= BOSS_CLEAR_STAGES[i]
		if cleared:
			lbl.add_theme_color_override("font_color", Color("#58C4D8") if _ruins_active else Color("#7CEEFF"))
		else:
			lbl.add_theme_color_override("font_color", Color("#223047") if _ruins_active else Color("#2B3F5C"))


func _apply_pilot_dir(dir: int) -> void:
	if _pilot_dir == dir:
		return
	_pilot_dir = dir
	pilot_sprite.region_rect = HIRO_REGIONS[dir]
	pilot_sprite.offset = HIRO_OFFSETS[dir]


func _physics_process(delta: float) -> void:
	if _transitioning:
		pilot.velocity = Vector2.ZERO
		pilot_visual.position.y = 0.0
		return

	if Input.is_action_just_pressed("interact"):
		if _in_mistilteinn:
			GameState.arrival_mode = "from_hangar"
			GameState.last_sortie_outcome = ""
			_start_scene_transition("res://scenes/mistilteinn.tscn")
			return
		if _in_training:
			GameState.arrival_mode = "from_training_entry"
			_start_scene_transition("res://scenes/training_camp.tscn")
			return
		if _in_catapult:
			_launch_catapult()
			return

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	pilot.velocity = pilot.velocity.move_toward(input_dir * pilot_speed, pilot_accel * delta)
	pilot.move_and_slide()

	if input_dir != Vector2.ZERO:
		if absf(input_dir.x) >= absf(input_dir.y):
			_apply_pilot_dir(1 if input_dir.x < 0.0 else 2)
		else:
			_apply_pilot_dir(3 if input_dir.y < 0.0 else 0)
		_walk_time += delta * 12.0
		pilot_visual.position.y = -roundf(absf(sin(_walk_time)) * 1.6)
	else:
		_walk_time = 0.0
		pilot_visual.position.y = 0.0


func _process(delta: float) -> void:
	_anim_time += delta
	_shake = maxf(_shake - 12.0 * delta, 0.0)
	if _shake > 0.01:
		camera.offset = Vector2(
			roundf(randf_range(-1.0, 1.0) * _shake),
			roundf(randf_range(-1.0, 1.0) * _shake)
		)
	else:
		camera.offset = Vector2.ZERO

	var interval: float = 0.08 if _catapult_flashing else 0.16
	_fx_accum += delta
	if _fx_accum >= interval:
		_fx_accum -= interval
		_fx_step = (_fx_step + 1) % 64
		if _sync_fail_active:
			sync_fail_label.visible = (_fx_step % 6) < 3
		else:
			sync_fail_label.visible = false
		floor_fx.queue_redraw()
		if _ruins_active:
			ruins_fx.queue_redraw()


func _resolve_deploy_scene() -> String:
	var stage_idx: int = posmod(maxi(GameState.campaign_stage, 0), 5)
	match stage_idx:
		0:
			return "res://scenes/magma_wastes.tscn"
		1:
			return "res://scenes/ep3_cavern_test.tscn"
		2:
			return "res://scenes/ep4_worm_sortie.tscn"
		3:
			return "res://scenes/magma_wastes.tscn"
		4:
			return "res://scenes/ep8_acid_sortie.tscn"
		_:
			return "res://scenes/magma_wastes.tscn"


func _launch_catapult() -> void:
	_transitioning = true
	_catapult_flashing = true
	_shake = 3.2
	_update_prompts()
	if launch_sfx.stream != null:
		launch_sfx.play()
	floor_fx.queue_redraw()
	var target_scene: String = _resolve_deploy_scene()
	var t: Tween = create_tween()
	t.set_ignore_time_scale(true)
	t.tween_interval(0.36)
	t.tween_property(fade_rect, "modulate:a", 1.0, 0.22)
	t.tween_callback(func() -> void:
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file(target_scene)
	)


func _start_scene_transition(target_scene: String) -> void:
	_transitioning = true
	_update_prompts()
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


func _update_prompts() -> void:
	var free: bool = not _transitioning
	mistilteinn_prompt.visible = _in_mistilteinn and free
	training_prompt.visible = _in_training and free
	catapult_prompt.visible = _in_catapult and free and not _in_mistilteinn and not _in_training


func _on_mistilteinn_entered(body: Node) -> void:
	if body == pilot:
		_in_mistilteinn = true
		_update_prompts()


func _on_mistilteinn_exited(body: Node) -> void:
	if body == pilot:
		_in_mistilteinn = false
		_update_prompts()


func _on_training_entered(body: Node) -> void:
	if body == pilot:
		_in_training = true
		_update_prompts()


func _on_training_exited(body: Node) -> void:
	if body == pilot:
		_in_training = false
		_update_prompts()


func _on_catapult_entered(body: Node) -> void:
	if body == pilot:
		_in_catapult = true
		_update_prompts()


func _on_catapult_exited(body: Node) -> void:
	if body == pilot:
		_in_catapult = false
		_update_prompts()


func _draw() -> void:
	# Sterile APE off-white outer bulkhead & cool pale-grey decking.
	draw_rect(Rect2(0, 0, 640, 360), WALL_OUTER)
	draw_rect(DECK_RECT, FLOOR_BG)

	# Alternating subtle 32x32 deck plates.
	for gx: int in range(66, 574, 32):
		for gy: int in range(124, 332, 32):
			var h: int = posmod(gx * 3 + gy * 7, 5)
			if h == 0:
				var pw: int = mini(32, 574 - gx)
				var ph: int = mini(32, 332 - gy)
				draw_rect(Rect2(gx, gy, pw, ph), FLOOR_PLATE_ALT)

	# 1px floor plate seams.
	for x: int in range(66, 575, 32):
		draw_rect(Rect2(x, 124, 1, 208), FLOOR_GRID)
	for y: int in range(124, 333, 32):
		draw_rect(Rect2(66, y, 508, 1), FLOOR_GRID)

	# Inner deck apron border.
	draw_rect(Rect2(66, 124, 508, 1), WALL_RIM)
	draw_rect(Rect2(66, 331, 508, 1), FLOOR_TRIM)
	draw_rect(Rect2(66, 124, 1, 208), FLOOR_TRIM)
	draw_rect(Rect2(573, 124, 1, 208), FLOOR_TRIM)

	# Canon red-orange APE safety datum line across upper deck apron & perimeter guide ticks.
	draw_rect(Rect2(76, 141, 239, 2), APE_SAFETY)
	draw_rect(Rect2(325, 141, 239, 2), APE_SAFETY)
	draw_rect(Rect2(74, 141, 1, 79), APE_SAFETY)
	draw_rect(Rect2(74, 284, 1, 40), APE_SAFETY)
	draw_rect(Rect2(565, 141, 1, 79), APE_SAFETY)
	draw_rect(Rect2(565, 284, 1, 40), APE_SAFETY)
	draw_rect(Rect2(74, 323, 188, 1), APE_SAFETY)
	draw_rect(Rect2(378, 323, 188, 1), APE_SAFETY)
	draw_rect(Rect2(66, 219, 10, 1), APE_SAFETY)
	draw_rect(Rect2(66, 284, 10, 1), APE_SAFETY)
	draw_rect(Rect2(564, 219, 10, 1), APE_SAFETY)
	draw_rect(Rect2(564, 284, 10, 1), APE_SAFETY)

	# North wall sterile APE off-white bulkhead & 5 docking bay alcoves.
	draw_rect(Rect2(62, 16, 516, 108), WALL_FACE)
	draw_rect(Rect2(62, 16, 516, 2), WALL_RIM)
	draw_rect(Rect2(62, 118, 516, 6), WALL_PANEL)
	draw_rect(Rect2(62, 124, 516, 3), Color(0.18, 0.24, 0.34, 0.16))

	# White overhead ceiling light strip housings above the 5 bays.
	for i: int in range(BAY_XS.size()):
		var lx: int = roundi(BAY_XS[i])
		draw_rect(Rect2(lx - 26, 18, 52, 4), Color("#AEBCCE"))
		draw_rect(Rect2(lx - 24, 19, 48, 2), Color("#FFFFFF"))

	for i: int in range(BAY_XS.size()):
		var cx: int = roundi(BAY_XS[i])
		var left: int = cx - 41
		# Pale APE bay surround pillars framing a dark recessed alcove for white FRANXX contrast.
		draw_rect(Rect2(left - 2, 24, 86, 98), Color("#B8C3D1"))
		draw_rect(Rect2(left - 1, 25, 84, 96), WALL_FACE)
		draw_rect(Rect2(left, 26, 82, 92), BAY_STEEL)
		draw_rect(Rect2(left + 3, 29, 76, 87), BAY_VOID)
		# Interior vertical struts & mooring beams.
		draw_rect(Rect2(left + 8, 30, 3, 85), BAY_STRUT)
		draw_rect(Rect2(left + 71, 30, 3, 85), BAY_STRUT)
		draw_rect(Rect2(left + 4, 48, 74, 2), BAY_STRUT)
		draw_rect(Rect2(left + 4, 78, 74, 2), BAY_STRUT)
		draw_rect(Rect2(left + 3, 29, 76, 4), Color("#2B394E"))
		# Bay threshold apron with subtle APE red-orange trim.
		draw_rect(Rect2(left + 12, 116, 58, 6), Color("#AEB9C8"))
		draw_rect(Rect2(left + 14, 118, 54, 1), WALL_RIM)
		draw_rect(Rect2(left + 14, 121, 54, 1), APE_SAFETY)

	# Side structural pilasters.
	draw_rect(Rect2(58, 124, 8, 208), WALL_FACE)
	draw_rect(Rect2(574, 124, 8, 208), WALL_FACE)
	draw_rect(Rect2(65, 124, 1, 208), WALL_RIM)
	draw_rect(Rect2(574, 124, 1, 208), WALL_RIM)

	# Purely decorative magma floor pipe housing feeding all 5 bays + south catapult stub.
	draw_rect(Rect2(112, 129, 416, 7), PIPE_HOUSING)
	draw_rect(Rect2(112, 129, 416, 1), PIPE_RIM)
	draw_rect(Rect2(112, 135, 416, 1), PIPE_RIM)
	for i: int in range(BAY_XS.size()):
		var px: int = roundi(BAY_XS[i])
		draw_rect(Rect2(px - 3, 116, 6, 16), PIPE_HOUSING)
		draw_rect(Rect2(px - 3, 116, 1, 14), PIPE_RIM)
		draw_rect(Rect2(px + 2, 116, 1, 14), PIPE_RIM)
		draw_rect(Rect2(px - 2, 116, 4, 17), MAGMA_DIM)
	draw_rect(Rect2(114, 131, 412, 3), MAGMA_DIM)

	# Center vertical pipe feeding down to the Catapult bay.
	draw_rect(Rect2(317, 135, 6, 139), PIPE_HOUSING)
	draw_rect(Rect2(317, 135, 1, 139), PIPE_RIM)
	draw_rect(Rect2(322, 135, 1, 139), PIPE_RIM)
	draw_rect(Rect2(318, 134, 4, 140), MAGMA_DIM)

	# Left Wall doorway (Mistilteinn — warm Bird's Nest light).
	draw_rect(Rect2(46, 220, 20, 64), WALL_PANEL)
	draw_rect(Rect2(46, 220, 20, 2), WALL_RIM)
	draw_rect(Rect2(46, 282, 20, 2), WALL_RIM)
	draw_rect(Rect2(48, 224, 16, 56), Color("#5D4428"))
	draw_rect(Rect2(50, 226, 14, 52), Color("#9B7240"))
	draw_rect(Rect2(62, 226, 4, 52), WARM_LIGHT)
	draw_rect(Rect2(66, 228, 6, 48), Color(1.0, 0.84, 0.52, 0.24))

	# Right Wall doorway (Training Room — cool cyan light).
	draw_rect(Rect2(574, 220, 20, 64), WALL_PANEL)
	draw_rect(Rect2(574, 220, 20, 2), WALL_RIM)
	draw_rect(Rect2(574, 282, 20, 2), WALL_RIM)
	draw_rect(Rect2(576, 224, 16, 56), Color("#23495E"))
	draw_rect(Rect2(576, 226, 14, 52), Color("#357D9B"))
	draw_rect(Rect2(574, 226, 4, 52), CYAN_LIGHT)
	draw_rect(Rect2(568, 228, 6, 48), Color(0.22, 0.91, 1.0, 0.22))

	# Bottom-Center Launch Catapult bay (clean APE steel collar + dark launch pit).
	draw_rect(Rect2(262, 270, 116, 62), Color("#AEB9C8"))
	draw_rect(Rect2(262, 270, 116, 2), APE_SAFETY)
	draw_rect(Rect2(262, 270, 2, 62), APE_SAFETY)
	draw_rect(Rect2(376, 270, 2, 62), APE_SAFETY)
	draw_rect(Rect2(266, 274, 108, 58), Color("#1C2534"))
	draw_rect(Rect2(266, 274, 108, 1), Color("#3B4B64"))
	draw_rect(Rect2(266, 274, 1, 58), Color("#3B4B64"))
	draw_rect(Rect2(373, 274, 1, 58), Color("#3B4B64"))
	# Twin launch rails.
	draw_rect(Rect2(292, 278, 8, 52), Color("#111722"))
	draw_rect(Rect2(340, 278, 8, 52), Color("#111722"))
	draw_rect(Rect2(294, 278, 2, 52), Color("#637694"))
	draw_rect(Rect2(344, 278, 2, 52), Color("#637694"))
	# Stepped caution chevron stripes flanking the catapult.
	for cy: int in range(280, 328, 10):
		draw_rect(Rect2(271, cy, 14, 4), Color("#9B6418"))
		draw_rect(Rect2(274, cy + 2, 11, 2), Color("#D8962C"))
		draw_rect(Rect2(355, cy, 14, 4), Color("#9B6418"))
		draw_rect(Rect2(355, cy + 2, 11, 2), Color("#D8962C"))
	# Center catapult launch arrow markings.
	draw_rect(Rect2(314, 290, 12, 2), Color("#586E91"))
	draw_rect(Rect2(310, 294, 20, 2), Color("#586E91"))
	draw_rect(Rect2(314, 306, 12, 2), Color("#586E91"))
	draw_rect(Rect2(310, 310, 20, 2), Color("#586E91"))

	if _ruins_active:
		_draw_floor_cracks()


func _draw_floor_cracks() -> void:
	var crack_sets: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(146, 126), Vector2(158, 142), Vector2(152, 160), Vector2(168, 178)]),
		PackedVector2Array([Vector2(158, 142), Vector2(174, 148), Vector2(182, 158)]),
		PackedVector2Array([Vector2(258, 204), Vector2(272, 214), Vector2(266, 232), Vector2(280, 248)]),
		PackedVector2Array([Vector2(384, 168), Vector2(398, 184), Vector2(392, 202), Vector2(414, 218)]),
		PackedVector2Array([Vector2(476, 246), Vector2(462, 260), Vector2(470, 276), Vector2(450, 296)]),
		PackedVector2Array([Vector2(192, 286), Vector2(210, 298), Vector2(226, 292), Vector2(244, 308)]),
		PackedVector2Array([Vector2(312, 188), Vector2(328, 198), Vector2(322, 212)]),
	]
	for pts: PackedVector2Array in crack_sets:
		draw_polyline(pts, CRACK_RIM, 2.0, false)
		draw_polyline(pts, CRACK_DARK, 1.0, false)


func _draw_floor_fx() -> void:
	# Glowing magma pulse segments travelling along the decorative floor pipe.
	var magma_mult: float = 0.42 if _ruins_active else 1.0
	var base_glow: Color = Color(MAGMA_GLOW.r, MAGMA_GLOW.g, MAGMA_GLOW.b, 0.72 * magma_mult)
	var core_glow: Color = Color(MAGMA_CORE.r, MAGMA_CORE.g, MAGMA_CORE.b, 0.88 * magma_mult)
	floor_fx.draw_rect(Rect2(114, 132, 412, 1), Color(MAGMA_GLOW.r, MAGMA_GLOW.g, MAGMA_GLOW.b, 0.32 * magma_mult))
	floor_fx.draw_rect(Rect2(319, 134, 2, 140), Color(MAGMA_GLOW.r, MAGMA_GLOW.g, MAGMA_GLOW.b, 0.30 * magma_mult))

	for k: int in range(6):
		var pulse_x: int = 114 + ((_fx_step * 9 + k * 70) % 404)
		var seg_w: int = mini(14, 526 - pulse_x)
		if seg_w > 0:
			floor_fx.draw_rect(Rect2(pulse_x, 131, seg_w, 3), base_glow)
			floor_fx.draw_rect(Rect2(pulse_x + 2, 132, maxi(seg_w - 4, 2), 1), core_glow)

	for k: int in range(3):
		var pulse_y: int = 136 + ((_fx_step * 6 + k * 46) % 128)
		floor_fx.draw_rect(Rect2(318, pulse_y, 4, 10), base_glow)
		floor_fx.draw_rect(Rect2(319, pulse_y + 2, 2, 6), core_glow)

	for i: int in range(BAY_XS.size()):
		var bx: int = roundi(BAY_XS[i])
		var flicker_ok: bool = true
		if _ruins_active:
			flicker_ok = ((_fx_step + i * 3) % 7) != 0 and ((_fx_step * 2 + i) % 11) != 0
		if flicker_ok:
			floor_fx.draw_rect(Rect2(bx - 1, 118, 2, 12), base_glow)
			# Bright white overhead strip light glow + soft bay light cone.
			var cone_alpha: float = 0.045 if _ruins_active else 0.095
			if i == 4 and _sync_fail_active:
				cone_alpha = 0.045
			var cone: PackedVector2Array = PackedVector2Array([
				Vector2(bx - 24, 30), Vector2(bx + 24, 30),
				Vector2(bx + 36, 126), Vector2(bx - 36, 126),
			])
			floor_fx.draw_colored_polygon(cone, Color(0.92, 0.96, 1.0, cone_alpha))
			# Top bay status LED.
			var led_col: Color = BAY_ACCENTS[i]
			if i == 4 and _sync_fail_active:
				var blink_on: bool = (_fx_step % 6) < 3
				led_col = AMBER_WARN if blink_on else Color("#4A320C")
				floor_fx.draw_rect(Rect2(bx - 34, 32, 68, 2), AMBER_WARN if blink_on else Color(0.28, 0.18, 0.04, 0.7))
			floor_fx.draw_rect(Rect2(bx - 3, 28, 6, 2), led_col)

	# Twin sterile white deck ceiling light strip washes (flicker in Ruins mode).
	var deck_strips: Array[int] = [132, 368]
	for s_i: int in range(deck_strips.size()):
		var sx: int = deck_strips[s_i]
		var strip_ok: bool = (not _ruins_active) or (((_fx_step + s_i * 5) % 9) != 0)
		if strip_ok:
			var strip_alpha: float = 0.12 if _ruins_active else 0.24
			floor_fx.draw_rect(Rect2(sx, 148, 140, 26), Color(1.0, 1.0, 1.0, strip_alpha))
			floor_fx.draw_rect(Rect2(sx + 16, 155, 108, 12), Color(1.0, 1.0, 1.0, strip_alpha * 0.75))

	# Warm Bird's Nest light spill from left wall doorway.
	var left_spill: PackedVector2Array = PackedVector2Array([
		Vector2(66, 226), Vector2(124, 212), Vector2(124, 294), Vector2(66, 278),
	])
	floor_fx.draw_colored_polygon(left_spill, Color(1.0, 0.84, 0.52, 0.14))

	# Cool cyan Training Room light spill from right wall doorway.
	var right_spill: PackedVector2Array = PackedVector2Array([
		Vector2(574, 226), Vector2(516, 212), Vector2(516, 294), Vector2(574, 278),
	])
	floor_fx.draw_colored_polygon(right_spill, Color(0.22, 0.91, 1.0, 0.13))

	# Catapult caution chevron animation (brighter & rapid when launching).
	if _catapult_flashing:
		var flash_on: bool = (_fx_step % 2) == 0
		var chev_col: Color = Color(1.0, 0.94, 0.62, 0.95) if flash_on else Color(1.0, 0.56, 0.14, 0.9)
		for cy: int in range(280, 328, 10):
			floor_fx.draw_rect(Rect2(271, cy, 14, 4), chev_col)
			floor_fx.draw_rect(Rect2(355, cy, 14, 4), chev_col)
		floor_fx.draw_rect(Rect2(310, 290, 20, 4), chev_col)
		floor_fx.draw_rect(Rect2(310, 306, 20, 4), chev_col)
	elif _in_catapult:
		var pulse_a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(float(_fx_step) * 0.6))
		var hover_col: Color = Color(1.0, 0.72, 0.22, pulse_a)
		for cy: int in range(280, 328, 10):
			floor_fx.draw_rect(Rect2(271, cy, 14, 4), hover_col)
			floor_fx.draw_rect(Rect2(355, cy, 14, 4), hover_col)


func _draw_kill_board() -> void:
	# Dark-blue passive wall Kill-Board with cyan rim on left bulkhead (x=4..62, y=114..206).
	var rim_col: Color = Color(0.22, 0.91, 1.0, 0.30 if _ruins_active else 0.58)
	kill_board.draw_rect(Rect2(4, 114, 58, 92), Color("#060E1C"))
	kill_board.draw_rect(Rect2(5, 115, 56, 90), Color("#091426"))
	kill_board.draw_rect(Rect2(4, 114, 58, 1), rim_col)
	kill_board.draw_rect(Rect2(4, 205, 58, 1), rim_col)
	kill_board.draw_rect(Rect2(4, 114, 1, 92), rim_col)
	kill_board.draw_rect(Rect2(61, 114, 1, 92), rim_col)
	kill_board.draw_rect(Rect2(8, 128, 50, 1), Color(0.22, 0.91, 1.0, 0.35))

	for i: int in range(BOSS_CLEAR_STAGES.size()):
		var py: int = 136 + i * 14
		var cleared: bool = GameState.campaign_stage >= BOSS_CLEAR_STAGES[i]
		var pip_col: Color = Color("#1E2E45")
		if cleared:
			pip_col = Color("#48B2C8") if _ruins_active else CYAN_LIGHT
		kill_board.draw_rect(Rect2(9, py, 3, 3), pip_col)

	if _ruins_active:
		var board_crack: PackedVector2Array = PackedVector2Array([
			Vector2(54, 118), Vector2(46, 134), Vector2(50, 152), Vector2(40, 168),
		])
		kill_board.draw_polyline(board_crack, CRACK_DARK, 1.0, false)


func _draw_ruins_fx() -> void:
	if not _ruins_active:
		return

	# Hanging pixel vines from north bay lintels.
	var vine_xs: Array[int] = [78, 92, 156, 178, 252, 266, 356, 372, 468, 488, 558]
	for i: int in range(vine_xs.size()):
		var vx: int = vine_xs[i]
		var vlen: int = 24 + ((i * 19) % 34)
		for y: int in range(24, 24 + vlen, 6):
			var sway: int = 0
			if ((y + i) % 12) == 0:
				sway = 2
			ruins_fx.draw_rect(Rect2(vx + sway, y, 3, 6), VINE_DARK)
			ruins_fx.draw_rect(Rect2(vx + sway + 1, y + 1, 2, 3), VINE_MID)
			if (y % 18) == 0:
				ruins_fx.draw_rect(Rect2(vx + sway + 3, y + 2, 3, 2), VINE_LIGHT)

	# Creeping vines across left/right corners and Kill-Board corner.
	ruins_fx.draw_rect(Rect2(4, 112, 14, 4), VINE_DARK)
	ruins_fx.draw_rect(Rect2(4, 116, 8, 6), VINE_MID)
	ruins_fx.draw_rect(Rect2(12, 114, 5, 3), VINE_LIGHT)
	ruins_fx.draw_rect(Rect2(64, 124, 18, 6), VINE_DARK)
	ruins_fx.draw_rect(Rect2(66, 130, 10, 8), VINE_MID)
	ruins_fx.draw_rect(Rect2(556, 124, 18, 6), VINE_DARK)
	ruins_fx.draw_rect(Rect2(562, 130, 12, 8), VINE_MID)
	ruins_fx.draw_rect(Rect2(548, 322, 26, 10), VINE_DARK)
	ruins_fx.draw_rect(Rect2(558, 318, 14, 6), VINE_LIGHT)
	ruins_fx.draw_rect(Rect2(66, 318, 22, 14), VINE_DARK)
	ruins_fx.draw_rect(Rect2(74, 312, 12, 6), VINE_MID)

	# Subtle drifting ruins dust motes.
	for i: int in range(10):
		var mx: int = 90 + ((i * 53 + _fx_step * 2) % 460)
		var my: int = 90 + ((i * 37 + _fx_step) % 210)
		ruins_fx.draw_rect(Rect2(mx, my, 2, 2), Color(0.72, 0.78, 0.76, 0.28))
