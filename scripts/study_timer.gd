extends CanvasLayer

signal session_finished(was_focus: bool)

const FOCUS_25: float = 1500.0
const BREAK_5: float = 300.0
const FOCUS_50: float = 3000.0
const BREAK_10: float = 600.0
const MIN_SECONDS: float = 60.0
const MAX_SECONDS: float = 7200.0
const UNFOCUSED_FPS: int = 10

const ACCENT_FOCUS: Color = Color("#38E8FF")
const ACCENT_BREAK: Color = Color("#52D17C")
const ACCENT_PAUSED: Color = Color("#F5C451")
const BAR_BG_COLOR: Color = Color("#0B1120")

@onready var hint_label: Label = $HintLabel
@onready var panel_box: Control = $PanelBox
@onready var bg_frame: ColorRect = $PanelBox/BgFrame
@onready var accent_bar: ColorRect = $PanelBox/AccentBar
@onready var mode_label: Label = $PanelBox/ModeLabel
@onready var sessions_label: Label = $PanelBox/SessionsLabel
@onready var time_label: Label = $PanelBox/TimeLabel
@onready var start_btn: Button = $PanelBox/StartBtn
@onready var reset_btn: Button = $PanelBox/ResetBtn
@onready var mode_btn: Button = $PanelBox/ModeBtn
@onready var chime_sfx: AudioStreamPlayer = $ChimeSfx

var _is_focus: bool = true
var _running: bool = false
var _long_preset: bool = false
var _muted: bool = false
var _always_on_top: bool = false
var _window_focused: bool = true
var _remaining: float = FOCUS_25
var _last_whole_sec: int = -1
var _last_tick_msec: int = 0

var _extra_bar: PanelContainer
var _extra_style: StyleBoxFlat
var _preset_btn: Button
var _minus_btn: Button
var _plus_btn: Button
var _pin_btn: Button
var _mute_btn: Button


func _ready() -> void:
	start_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.focus_mode = Control.FOCUS_NONE
	mode_btn.focus_mode = Control.FOCUS_NONE
	start_btn.pressed.connect(_on_start_pressed)
	reset_btn.pressed.connect(_on_reset_pressed)
	mode_btn.pressed.connect(_on_mode_pressed)

	_build_extra_bar()

	var win: Window = get_window()
	if win != null:
		win.focus_entered.connect(_on_window_focus_entered)
		win.focus_exited.connect(_on_window_focus_exited)

	panel_box.visible = false
	hint_label.visible = true
	_refresh_ui(true)
	call_deferred("_position_extra_bar")


func _exit_tree() -> void:
	Engine.max_fps = 0
	var win: Window = get_window()
	if win != null and _always_on_top:
		win.always_on_top = false


func _process(_delta: float) -> void:
	if not _running:
		return
	var now_msec: int = Time.get_ticks_msec()
	var elapsed: float = maxf(float(now_msec - _last_tick_msec) / 1000.0, 0.0)
	_last_tick_msec = now_msec
	_remaining -= elapsed
	if _remaining <= 0.0:
		var finished_focus: bool = _is_focus
		if finished_focus:
			GameState.study_sessions += 1
		if not _muted:
			chime_sfx.pitch_scale = 1.6 if finished_focus else 1.15
			chime_sfx.play()
		_is_focus = not _is_focus
		_remaining = _current_block_seconds()
		session_finished.emit(finished_focus)
		_refresh_ui(true)
		return
	var whole_sec: int = maxi(ceili(_remaining), 0)
	if whole_sec != _last_whole_sec:
		_refresh_ui(false)


func toggle_panel() -> void:
	panel_box.visible = not panel_box.visible
	hint_label.visible = not panel_box.visible
	_position_extra_bar()
	_refresh_ui(true)


func _current_block_seconds() -> float:
	if _long_preset:
		return FOCUS_50 if _is_focus else BREAK_10
	return FOCUS_25 if _is_focus else BREAK_5


func _on_start_pressed() -> void:
	_running = not _running
	if _running:
		_last_tick_msec = Time.get_ticks_msec()
	_update_power_mode()
	_refresh_ui(true)


func _on_reset_pressed() -> void:
	_running = false
	_remaining = _current_block_seconds()
	_update_power_mode()
	_refresh_ui(true)


func _on_mode_pressed() -> void:
	_is_focus = not _is_focus
	_running = false
	_remaining = _current_block_seconds()
	_update_power_mode()
	_refresh_ui(true)


func _on_preset_pressed() -> void:
	_long_preset = not _long_preset
	if not _running:
		_remaining = _current_block_seconds()
	_refresh_ui(true)


func _on_adjust_pressed(delta_secs: float) -> void:
	_remaining = clampf(_remaining + delta_secs, MIN_SECONDS, MAX_SECONDS)
	_refresh_ui(true)


func _on_pin_pressed() -> void:
	_always_on_top = not _always_on_top
	var win: Window = get_window()
	if win != null:
		win.always_on_top = _always_on_top
	_refresh_ui(true)


func _on_mute_pressed() -> void:
	_muted = not _muted
	_refresh_ui(true)


func _on_window_focus_entered() -> void:
	_window_focused = true
	_update_power_mode()


func _on_window_focus_exited() -> void:
	_window_focused = false
	_update_power_mode()


func _update_power_mode() -> void:
	Engine.max_fps = UNFOCUSED_FPS if not _window_focused else 0


func _build_extra_bar() -> void:
	_extra_bar = PanelContainer.new()
	_extra_bar.name = "ExtraBar"
	_extra_style = StyleBoxFlat.new()
	_extra_style.bg_color = BAR_BG_COLOR
	_extra_style.border_color = ACCENT_FOCUS
	_extra_style.set_border_width_all(1)
	_extra_style.set_content_margin_all(2)
	_extra_bar.add_theme_stylebox_override("panel", _extra_style)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	_extra_bar.add_child(row)

	_preset_btn = _make_mini_btn("25/5", _on_preset_pressed)
	_minus_btn = _make_mini_btn("-5m", _on_adjust_pressed.bind(-300.0))
	_plus_btn = _make_mini_btn("+5m", _on_adjust_pressed.bind(300.0))
	_pin_btn = _make_mini_btn("Pin", _on_pin_pressed)
	_mute_btn = _make_mini_btn("SFX", _on_mute_pressed)

	row.add_child(_preset_btn)
	row.add_child(_minus_btn)
	row.add_child(_plus_btn)
	row.add_child(_pin_btn)
	row.add_child(_mute_btn)

	panel_box.add_child(_extra_bar)


func _make_mini_btn(label_text: String, callback: Callable) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 7)
	btn.pressed.connect(callback)
	return btn


func _position_extra_bar() -> void:
	if _extra_bar == null:
		return
	var bar_h: float = 20.0
	var bar_w: float = maxf(panel_box.size.x, 148.0)
	var place_above: bool = (panel_box.position.y + panel_box.size.y + bar_h + 6.0) > 356.0
	_extra_bar.size = Vector2(bar_w, bar_h)
	_extra_bar.position = Vector2(0.0, -(bar_h + 2.0) if place_above else (panel_box.size.y + 2.0))


func _refresh_ui(update_style: bool) -> void:
	var whole_sec: int = maxi(ceili(_remaining), 0)
	_last_whole_sec = whole_sec
	var mins: int = floori(float(whole_sec) / 60.0)
	var secs: int = whole_sec % 60
	var clock_text: String = "%02d:%02d" % [mins, secs]
	time_label.text = clock_text

	var is_mid_pause: bool = (not _running) and absf(_remaining - _current_block_seconds()) > 1.0
	if _running:
		var tag: String = "FOCUS" if _is_focus else "BREAK"
		hint_label.text = "● %s %s [T]" % [clock_text, tag]
	elif is_mid_pause:
		hint_label.text = "❚❚ %s [T]" % clock_text
	else:
		hint_label.text = "[T] Timer"

	if update_style:
		var accent: Color = ACCENT_FOCUS if _is_focus else ACCENT_BREAK
		mode_label.text = "FOCUS" if _is_focus else "BREAK"
		mode_label.add_theme_color_override("font_color", accent)
		hint_label.add_theme_color_override("font_color", accent if _running else (ACCENT_PAUSED if is_mid_pause else Color.WHITE))
		sessions_label.text = "#%d" % GameState.study_sessions
		start_btn.text = "Pause" if _running else "Start"
		bg_frame.color = accent
		accent_bar.color = accent
		if _extra_style != null:
			_extra_style.border_color = accent
		if _preset_btn != null:
			_preset_btn.text = "50/10" if _long_preset else "25/5"
		if _pin_btn != null:
			_pin_btn.text = "Pin*" if _always_on_top else "Pin"
			_pin_btn.add_theme_color_override("font_color", ACCENT_FOCUS if _always_on_top else Color.WHITE)
		if _mute_btn != null:
			_mute_btn.text = "Mute" if _muted else "SFX"
			_mute_btn.add_theme_color_override("font_color", ACCENT_PAUSED if _muted else Color.WHITE)
