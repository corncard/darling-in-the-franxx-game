class_name KlaxosaurBase
extends CharacterBody2D

signal hit(direction: Vector2, damage: int, is_dash_attack: bool)
signal died(world_pos: Vector2)
signal hp_changed(current_hp: int, max_hp: int)
signal rumble_requested(strength: float)
signal core_shattered(world_pos: Vector2)

const KLAXO_BLUE_BLOOD: Color = Color("#00E5FF")
const KLAXO_BLUE_HOT: Color = Color("#E8FFFF")
const KLAXO_CORE_GOLD: Color = Color("#FFD54F")
const KLAXO_ARMOR_DARK: Color = Color("#111622")
const KLAXO_ARMOR_MID: Color = Color("#1B2434")

static var _next_base_attack_id: int = 8000

@export var max_hp: int = 120
@export var move_speed: float = 95.0
@export var contact_damage: int = 16
@export var core_threshold: float = 0.35

## Shared hazard and Strelizia Hook contract fields.
var hook_stop_distance: float = 52.0
var slam_id: int = 0
var slam_active: bool = false
var current_attack_damage: int = 16
var target_player: Node2D = null

var _hp: int = 120
var _dead: bool = false
var _core_exposed: bool = false


func _alloc_slam_id() -> int:
	_next_base_attack_id += 1
	return _next_base_attack_id


func _vector_to_player() -> Vector2:
	if target_player != null and is_instance_valid(target_player):
		return target_player.global_position - global_position
	return Vector2.DOWN


func _spawn_damage_label(amount: int, is_heavy: bool, is_crit: bool, is_armored: bool, y_off: float = -42.0) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var lbl: Label = Label.new()
	lbl.z_index = 8
	lbl.text = str(amount)
	if is_crit:
		lbl.text = str(amount) + "!"
	lbl.add_theme_font_size_override("font_size", 10 if (is_crit or is_heavy) else 8)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.96))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(44, 14)
	var jitter_x: float = randf_range(-14.0, 14.0)
	lbl.position = (global_position + Vector2(-22.0 + jitter_x, y_off)).round()
	if is_crit:
		lbl.modulate = KLAXO_CORE_GOLD
	elif is_armored:
		lbl.modulate = Color("#8D99AE")
	elif is_heavy:
		lbl.modulate = Color("#38E8FF")
	else:
		lbl.modulate = Color("#FFF4E0")
	host.add_child(lbl)

	var t: Tween = lbl.create_tween().set_parallel(true)
	t.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(lbl, "modulate:a", 0.0, 0.48)
	t.chain().set_parallel(false)
	t.tween_callback(lbl.queue_free)


func _spawn_core_blood_burst(world_pos: Vector2, big: bool, core_tint: Color) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.z_index = 6
	burst.position = world_pos.round()
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 38 if big else 18
	burst.lifetime = 0.62 if big else 0.34
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 180.0)
	burst.initial_velocity_min = 65.0 if big else 45.0
	burst.initial_velocity_max = 215.0 if big else 120.0
	burst.scale_amount_min = 2.0 if big else 1.5
	burst.scale_amount_max = 4.2 if big else 2.8
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.add_point(0.28, core_tint)
	grad.add_point(0.62, KLAXO_BLUE_BLOOD)
	grad.set_color(1, Color(0.0, 0.90, 1.0, 0.0))
	burst.color_ramp = grad
	burst.emitting = true
	host.add_child(burst)

	var t: Tween = burst.create_tween()
	t.tween_interval(burst.lifetime + 0.16)
	t.tween_callback(burst.queue_free)
