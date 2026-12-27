extends CanvasLayer

signal state_changed(phase_name: String)
signal outcome(caught: bool, fish_name: String, rarity: String)
signal closed()

enum Phase { CLOSED, WAIT, HOOK, REEL, RESULT }

const TARGET_LEFT: float = 22.0
const TARGET_RIGHT: float = 54.0
const NOTE_SIZE: float = 20.0
const NOTE_SPEED: float = 112.0
const NOTE_COUNT: int = 6
const MAX_MISSES: int = 3
const TARGET_IDLE_COLOR: Color = Color(0.11, 0.18, 0.23, 1.0)
const FLASH_HIT_COLOR: Color = Color("#38E8FF")
const FLASH_MISS_COLOR: Color = Color("#FF4A4A")

var KEY_LABELS: Array[String] = ["W", "A", "S", "D"]
var KEY_COLORS: Array[Color] = [
	Color("#47B5FF"),
	Color("#F5A623"),
	Color("#52D17C"),
	Color("#E85D75"),
]
var COMMON_FISH: Array[String] = ["Pond Minnow", "Moss Bream", "Reed Loach"]
var RARE_FISH: Array[String] = ["Silver Carp", "Glass Koi"]
var GOLDEN_FISH: Array[String] = ["Golden Carp", "Sunscale Koi"]

@onready var status_label: Label = $PanelBox/StatusLabel
@onready var track_box: Control = $PanelBox/TrackBox
@onready var target_zone: ColorRect = $PanelBox/TrackBox/TargetZone
@onready var notes_layer: Control = $PanelBox/TrackBox/NotesLayer
@onready var meta_label: Label = $PanelBox/MetaLabel
@onready var note_sfx: AudioStreamPlayer = $NoteSfx
@onready var bite_sfx: AudioStreamPlayer = $BiteSfx

var _phase: Phase = Phase.CLOSED
var _timer: float = 0.0
var _flash_timer: float = 0.0
var _hits: int = 0
var _misses: int = 0
var _note_nodes: Array[ColorRect] = []
var _note_keys: Array[int] = []


func open() -> void:
	visible = true
	_clear_notes()
	_misses = 0
	_hits = 0
	_flash_timer = 0.0
	target_zone.color = TARGET_IDLE_COLOR
	track_box.visible = false
	_phase = Phase.WAIT
	_timer = randf_range(1.0, 2.2)
	status_label.text = "Waiting..."
	status_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.88, 1.0))
	meta_label.text = "[Esc] Cancel"
	state_changed.emit("wait")


func cancel_and_close() -> void:
	_clear_notes()
	_phase = Phase.CLOSED
	visible = false
	state_changed.emit("closed")
	closed.emit()


func _input(event: InputEvent) -> void:
	if _phase == Phase.CLOSED:
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	var code: int = int(key_event.physical_keycode) if key_event.physical_keycode != 0 else int(key_event.keycode)
	if code == KEY_ESCAPE or key_event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _phase == Phase.REEL:
			GameState.fish_streak = 0
		cancel_and_close()
		return

	if _phase == Phase.HOOK:
		if code == KEY_SPACE or key_event.is_action_pressed("dash"):
			get_viewport().set_input_as_handled()
			_start_reel()
		return

	if _phase == Phase.REEL:
		var key_idx: int = _map_wasd_key(code, int(key_event.keycode))
		if key_idx >= 0:
			get_viewport().set_input_as_handled()
			_check_reel_input(key_idx)


func _map_wasd_key(physical_code: int, logical_code: int) -> int:
	if physical_code == KEY_W or logical_code == KEY_W:
		return 0
	if physical_code == KEY_A or logical_code == KEY_A:
		return 1
	if physical_code == KEY_S or logical_code == KEY_S:
		return 2
	if physical_code == KEY_D or logical_code == KEY_D:
		return 3
	return -1


func _process(delta: float) -> void:
	if _phase == Phase.CLOSED:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			target_zone.color = TARGET_IDLE_COLOR

	match _phase:
		Phase.WAIT:
			_timer -= delta
			if _timer <= 0.0:
				_phase = Phase.HOOK
				_timer = 0.8
				status_label.text = "!  SPACE  !"
				status_label.add_theme_color_override("font_color", Color("#FFE648"))
				meta_label.text = "Press Space to hook!"
				bite_sfx.pitch_scale = 1.6
				bite_sfx.play()
				state_changed.emit("hook")

		Phase.HOOK:
			_timer -= delta
			if _timer <= 0.0:
				_finish_escape()

		Phase.REEL:
			for tile: ColorRect in _note_nodes:
				tile.position.x -= NOTE_SPEED * delta
			while not _note_nodes.is_empty() and _note_nodes[0].position.x + NOTE_SIZE < TARGET_LEFT:
				_pop_front_note()
				_register_miss()
				if _phase != Phase.REEL:
					return
			if _phase == Phase.REEL and _note_nodes.is_empty():
				_finish_catch()

		Phase.RESULT:
			_timer -= delta
			if _timer <= 0.0:
				cancel_and_close()


func _start_reel() -> void:
	_phase = Phase.REEL
	_misses = 0
	_hits = 0
	_clear_notes()
	track_box.visible = true
	status_label.text = "REEL!  [W A S D]"
	status_label.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0, 1.0))

	var cursor_x: float = 264.0
	for i: int in range(NOTE_COUNT):
		var key_idx: int = randi() % 4
		var tile: ColorRect = ColorRect.new()
		tile.color = KEY_COLORS[key_idx]
		tile.position = Vector2(cursor_x, 6.0)
		tile.size = Vector2(NOTE_SIZE, NOTE_SIZE)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var lbl: Label = Label.new()
		lbl.text = KEY_LABELS[key_idx]
		lbl.size = Vector2(NOTE_SIZE, NOTE_SIZE)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1, 0.96))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(lbl)

		notes_layer.add_child(tile)
		_note_nodes.append(tile)
		_note_keys.append(key_idx)
		cursor_x += randf_range(58.0, 74.0)

	_update_reel_meta()
	note_sfx.pitch_scale = 1.2
	note_sfx.play()
	state_changed.emit("reel")


func _check_reel_input(key_idx: int) -> void:
	if _note_nodes.is_empty():
		return
	var front: ColorRect = _note_nodes[0]
	var overlaps: bool = (front.position.x + NOTE_SIZE >= TARGET_LEFT) and (front.position.x <= TARGET_RIGHT)
	if overlaps and _note_keys[0] == key_idx:
		_pop_front_note()
		_hits += 1
		_flash_target(FLASH_HIT_COLOR)
		note_sfx.pitch_scale = 1.4 + float(_hits) * 0.08
		note_sfx.play()
		_update_reel_meta()
		if _note_nodes.is_empty():
			_finish_catch()
	else:
		if overlaps:
			_pop_front_note()
		_register_miss()
		if _phase == Phase.REEL and _note_nodes.is_empty():
			_finish_catch()


func _register_miss() -> void:
	_misses += 1
	_flash_target(FLASH_MISS_COLOR)
	note_sfx.pitch_scale = 0.55
	note_sfx.play()
	_update_reel_meta()
	if _misses >= MAX_MISSES:
		_finish_escape()


func _finish_catch() -> void:
	_clear_notes()
	track_box.visible = false
	_phase = Phase.RESULT
	_timer = 1.2

	var roll: float = randf()
	var rarity: String = "Common"
	var fish_name: String = ""
	var col: Color = Color("#F2EFE4")
	if roll < 0.15:
		rarity = "Golden"
		fish_name = GOLDEN_FISH[randi() % GOLDEN_FISH.size()]
		col = Color("#FFD65A")
	elif roll < 0.45:
		rarity = "Rare"
		fish_name = RARE_FISH[randi() % RARE_FISH.size()]
		col = Color("#5CE6FF")
	else:
		fish_name = COMMON_FISH[randi() % COMMON_FISH.size()]

	GameState.fish_caught += 1
	GameState.fish_streak += 1
	GameState.catch_count = GameState.fish_caught

	status_label.text = "[%s] %s!" % [rarity, fish_name]
	status_label.add_theme_color_override("font_color", col)
	meta_label.text = "Caught: %d · Streak: %d" % [GameState.fish_caught, GameState.fish_streak]
	note_sfx.pitch_scale = 1.85
	note_sfx.play()
	state_changed.emit("catch")
	outcome.emit(true, fish_name, rarity)


func _finish_escape() -> void:
	_clear_notes()
	track_box.visible = false
	_phase = Phase.RESULT
	_timer = 0.9
	GameState.fish_streak = 0
	status_label.text = "Escaped!"
	status_label.add_theme_color_override("font_color", Color("#FF6B6B"))
	meta_label.text = "Streak reset"
	note_sfx.pitch_scale = 0.50
	note_sfx.play()
	state_changed.emit("escape")
	outcome.emit(false, "", "")


func _update_reel_meta() -> void:
	meta_label.text = "Misses: %d/%d   Left: %d" % [_misses, MAX_MISSES, _note_nodes.size()]


func _flash_target(col: Color) -> void:
	target_zone.color = col
	_flash_timer = 0.14


func _pop_front_note() -> void:
	var node: ColorRect = _note_nodes.pop_front() as ColorRect
	_note_keys.pop_front()
	if node != null:
		node.queue_free()


func _clear_notes() -> void:
	for node: ColorRect in _note_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_note_nodes.clear()
	_note_keys.clear()
