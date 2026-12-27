extends StaticBody2D

signal hit(direction: Vector2, is_dash_attack: bool)

enum State { COOLDOWN, TELEGRAPH, ACTIVE }

@export var recoil_distance := 4.0
@export var attack_enabled := true
@export var cooldown_time := 2.1
@export var telegraph_time := 0.75
@export var active_time := 0.12
@export var slam_radius := 80.0

const EYE_ON := Color(1.0, 0.6, 0.15)
const EYE_WINDUP := Color(1.0, 0.2, 0.15)
const EYE_OFF := Color(0.35, 0.4, 0.48)

@onready var visual: Node2D = $Visual
@onready var eye: Polygon2D = $Visual/Eye
@onready var slam_zone: Node2D = $SlamZone
@onready var slam_shape: CollisionShape2D = $SlamHitbox/CollisionShape2D

## Incremented per slam so the player is checked at most once per attack.
var slam_id := 0
var slam_active := false
var _state := State.COOLDOWN
var _state_time := 0.0
var _tween: Tween


func _ready() -> void:
	(slam_shape.shape as CircleShape2D).radius = slam_radius
	slam_zone.draw.connect(_draw_slam_zone)
	_set_state(State.COOLDOWN)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_dummy_attack"):
		attack_enabled = not attack_enabled
		_set_state(State.COOLDOWN)


func _physics_process(delta: float) -> void:
	if not attack_enabled:
		return
	_state_time -= delta
	if _state == State.TELEGRAPH:
		slam_zone.queue_redraw()
	if _state_time > 0.0:
		return
	match _state:
		State.COOLDOWN:
			_set_state(State.TELEGRAPH)
		State.TELEGRAPH:
			slam_id += 1
			_set_state(State.ACTIVE)
		State.ACTIVE:
			_set_state(State.COOLDOWN)


func _set_state(new_state: State) -> void:
	_state = new_state
	match new_state:
		State.COOLDOWN:
			_state_time = cooldown_time
		State.TELEGRAPH:
			_state_time = telegraph_time
		State.ACTIVE:
			_state_time = active_time
	slam_active = attack_enabled and new_state == State.ACTIVE
	if not attack_enabled:
		eye.color = EYE_OFF
	elif new_state == State.COOLDOWN:
		eye.color = EYE_ON
	else:
		eye.color = EYE_WINDUP
	slam_zone.queue_redraw()


func _draw_slam_zone() -> void:
	if not attack_enabled:
		return
	if _state == State.TELEGRAPH:
		var progress := clampf(1.0 - _state_time / telegraph_time, 0.0, 1.0)
		slam_zone.draw_circle(Vector2.ZERO, slam_radius * progress, Color(1.0, 0.15, 0.15, 0.25))
		slam_zone.draw_arc(Vector2.ZERO, slam_radius, 0.0, TAU, 64, Color(1.0, 0.2, 0.2, 0.6), 1.0)
	elif _state == State.ACTIVE:
		slam_zone.draw_circle(Vector2.ZERO, slam_radius, Color(1.0, 0.45, 0.1, 0.35))
		slam_zone.draw_arc(Vector2.ZERO, slam_radius, 0.0, TAU, 64, Color(1.0, 0.65, 0.2, 1.0), 3.0)


func take_hit(direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _tween:
		_tween.kill()
	# Over-bright modulate clamps to white = hit flash.
	visual.modulate = Color(4, 4, 4)
	var recoil := recoil_distance * (1.5 if is_dash_attack else 1.0)
	visual.position = direction * recoil
	_tween = create_tween().set_parallel()
	_tween.tween_property(visual, "modulate", Color.WHITE, 0.14 if is_dash_attack else 0.12)
	_tween.tween_property(visual, "position", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_spawn_damage_number(damage, is_dash_attack)
	hit.emit(direction, is_dash_attack)


func _spawn_damage_number(damage: int, is_dash_attack: bool) -> void:
	var label := Label.new()
	label.z_index = 2
	label.text = str(damage)
	label.add_theme_font_size_override("font_size", 9 if is_dash_attack else 8)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.11, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(32, 14)
	label.pivot_offset = Vector2(16, 7)
	var start_y := -46.0
	label.position = Vector2(-16.0 + randf_range(-5.0, 5.0), start_y)
	label.self_modulate = Color(0.35, 1.0, 1.0) if is_dash_attack else Color(1.0, 0.88, 0.45)
	if is_dash_attack:
		label.scale = Vector2(1.35, 1.35)
	add_child(label)
	var t := label.create_tween().set_parallel()
	t.tween_property(label, "position:y", start_y - 16.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if is_dash_attack:
		t.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(label, "self_modulate", Color(1.0, 0.3, 0.35), 0.25)
	t.chain().tween_callback(label.queue_free)
