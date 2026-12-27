extends CanvasLayer

const BAR_MAX_WIDTH: float = 112.0
const COLOR_NORMAL: Color = Color("#38E8FF")
const COLOR_CRITICAL: Color = Color("#FF4A4A")
const COLOR_SYNC_READY: Color = Color("#FF3B3B")
const COLOR_WAVE: Color = Color(0.96, 0.88, 0.74, 0.96)
const COLOR_BOSS: Color = Color(1.0, 0.42, 0.36, 0.98)

@onready var hp_label: Label = $HpBox/HpLabel
@onready var bar_fill: ColorRect = $HpBox/BarFill
@onready var sync_fill: ColorRect = $HpBox/SyncFill
@onready var wave_label: Label = $WaveLabel


func set_hp(current_hp: int, max_hp: int) -> void:
	var clamped_max: int = maxi(max_hp, 1)
	var clamped_hp: int = clampi(current_hp, 0, clamped_max)
	var ratio: float = float(clamped_hp) / float(clamped_max)
	hp_label.text = "HP %d/%d" % [clamped_hp, clamped_max]
	bar_fill.size.x = roundf(BAR_MAX_WIDTH * ratio)
	bar_fill.color = COLOR_CRITICAL if ratio <= 0.25 else COLOR_NORMAL


func set_sync(current: float, max_val: float, is_active: bool = false) -> void:
	var clamped_max: float = maxf(max_val, 1.0)
	var clamped_sync: float = clampf(current, 0.0, clamped_max)
	var ratio: float = clamped_sync / clamped_max
	sync_fill.size.x = roundf(BAR_MAX_WIDTH * ratio)
	sync_fill.color = COLOR_SYNC_READY if (is_active or ratio >= 1.0) else COLOR_NORMAL


func set_wave(wave_num: int) -> void:
	if wave_num >= 3:
		wave_label.text = "BOSS"
		wave_label.add_theme_color_override("font_color", COLOR_BOSS)
	else:
		wave_label.text = "WAVE %d/3" % clampi(wave_num, 1, 2)
		wave_label.add_theme_color_override("font_color", COLOR_WAVE)
