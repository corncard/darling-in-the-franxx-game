extends Node2D

const OUTER_POOL_COLOR: Color = Color(0.035, 0.106, 0.118, 0.78)
const INNER_POOL_COLOR: Color = Color(0.078, 0.784, 0.722, 0.48)
const HOT_POOL_COLOR: Color = Color(0.282, 1.0, 0.839, 0.48)
const RIM_COLOR: Color = Color("#38FFE0")
const VAPOR_COLOR: Color = Color("#66FFE6")

const SOLVENT_OUTER_COLOR: Color = Color(0.035, 0.075, 0.21, 0.80)
const SOLVENT_INNER_COLOR: Color = Color(0.12, 0.44, 1.0, 0.52)
const SOLVENT_HOT_COLOR: Color = Color(0.38, 0.74, 1.0, 0.56)
const SOLVENT_RIM_COLOR: Color = Color("#55EFFF")
const SOLVENT_VAPOR_COLOR: Color = Color("#8CC8FF")

static var _next_puddle_id: int = 3000

var slam_id: int = 0
var slam_active: bool = true
var current_attack_damage: int = 8
var puddle_radius: float = 30.0
var duration: float = 3.2
var solvent_blue_variant: bool = false
var is_solvent_puddle: bool = false

var _remaining: float = 3.2
var _tick_accum: float = 0.0
var _fading: bool = false
var _bubble_timer: float = 0.30
var _hazard_area: Area2D = null
var _particles: CPUParticles2D = null


func _ready() -> void:
	z_index = -1
	add_to_group("acid_puddle")
	if solvent_blue_variant:
		is_solvent_puddle = true
		add_to_group("solvent_puddle")
	_remaining = duration
	_next_puddle_id += 1
	slam_id = _next_puddle_id
	slam_active = true
	_build_visuals()
	_build_hitbox()
	modulate.a = 0.0
	var spawn_tween: Tween = create_tween()
	spawn_tween.tween_property(self, "modulate:a", 1.0, 0.14)


func _build_visuals() -> void:
	var outer_pts: PackedVector2Array = _ellipse_points(puddle_radius, puddle_radius * 0.62, 14)
	var inner_pts: PackedVector2Array = _ellipse_points(puddle_radius * 0.74, puddle_radius * 0.45, 12)
	var hot_pts: PackedVector2Array = _ellipse_points(puddle_radius * 0.42, puddle_radius * 0.25, 10)

	var outer_poly: Polygon2D = Polygon2D.new()
	outer_poly.color = SOLVENT_OUTER_COLOR if solvent_blue_variant else OUTER_POOL_COLOR
	outer_poly.polygon = outer_pts
	add_child(outer_poly)

	var inner_poly: Polygon2D = Polygon2D.new()
	inner_poly.color = SOLVENT_INNER_COLOR if solvent_blue_variant else INNER_POOL_COLOR
	inner_poly.polygon = inner_pts
	inner_poly.position = Vector2(0.0, -1.0)
	add_child(inner_poly)

	var hot_poly: Polygon2D = Polygon2D.new()
	hot_poly.color = SOLVENT_HOT_COLOR if solvent_blue_variant else HOT_POOL_COLOR
	hot_poly.polygon = hot_pts
	hot_poly.position = Vector2(-2.0, -1.0)
	add_child(hot_poly)

	var rim: Line2D = Line2D.new()
	rim.width = 2.0 if solvent_blue_variant else 1.5
	rim.default_color = SOLVENT_RIM_COLOR if solvent_blue_variant else RIM_COLOR
	rim.closed = true
	rim.joint_mode = Line2D.LINE_JOINT_SHARP
	rim.points = outer_pts
	add_child(rim)

	var vapor_col: Color = SOLVENT_VAPOR_COLOR if solvent_blue_variant else VAPOR_COLOR
	_particles = CPUParticles2D.new()
	_particles.amount = 8
	_particles.lifetime = 0.75
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(puddle_radius * 0.62, puddle_radius * 0.30)
	_particles.direction = Vector2(0.0, -1.0)
	_particles.spread = 18.0
	_particles.gravity = Vector2(0.0, -12.0)
	_particles.initial_velocity_min = 8.0
	_particles.initial_velocity_max = 18.0
	_particles.scale_amount_min = 1.5
	_particles.scale_amount_max = 2.5
	var grad: Gradient = Gradient.new()
	grad.set_color(0, vapor_col)
	grad.set_color(1, Color(vapor_col.r, vapor_col.g, vapor_col.b, 0.0))
	_particles.color_ramp = grad
	_particles.emitting = true
	add_child(_particles)


func _build_hitbox() -> void:
	_hazard_area = Area2D.new()
	_hazard_area.name = "AttackHitbox"
	_hazard_area.collision_layer = 16
	_hazard_area.collision_mask = 0
	_hazard_area.monitoring = false
	_hazard_area.monitorable = true
	var col: CollisionShape2D = CollisionShape2D.new()
	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = maxf(puddle_radius - 3.0, 8.0)
	col.shape = shape
	col.scale = Vector2(1.0, 0.68)
	_hazard_area.add_child(col)
	add_child(_hazard_area)


func _ellipse_points(rx: float, ry: float, steps: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(steps):
		var angle: float = (TAU / float(steps)) * float(i)
		var wobble: float = 1.0 + 0.08 * sin(angle * 3.0)
		pts.append(Vector2(roundf(cos(angle) * rx * wobble), roundf(sin(angle) * ry * wobble)))
	return pts


func _physics_process(delta: float) -> void:
	if _fading:
		return
	_remaining -= delta
	_tick_accum += delta
	if solvent_blue_variant:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_spawn_surface_bubble()
			_bubble_timer = randf_range(0.34, 0.66)
	if _tick_accum >= 0.85:
		_tick_accum -= 0.85
		_next_puddle_id += 1
		slam_id = _next_puddle_id
	if _remaining <= 0.40:
		_begin_fade()


func _spawn_surface_bubble() -> void:
	var bubble: Line2D = Line2D.new()
	bubble.width = 1.0
	bubble.default_color = Color("#9BF7FF", 0.82)
	bubble.closed = true
	bubble.points = PackedVector2Array([
		Vector2(-2.0, -1.0), Vector2(-1.0, -2.0), Vector2(1.0, -2.0),
		Vector2(2.0, -1.0), Vector2(2.0, 1.0), Vector2(1.0, 2.0),
		Vector2(-1.0, 2.0), Vector2(-2.0, 1.0)
	])
	var bubble_x: float = randf_range(-puddle_radius * 0.48, puddle_radius * 0.48)
	var bubble_y: float = randf_range(-puddle_radius * 0.22, puddle_radius * 0.22)
	bubble.position = Vector2(roundf(bubble_x), roundf(bubble_y))
	add_child(bubble)
	var bubble_tween: Tween = bubble.create_tween().set_parallel(true)
	bubble_tween.tween_property(bubble, "scale", Vector2(1.75, 1.45), 0.20)
	bubble_tween.tween_property(bubble, "modulate:a", 0.0, 0.20)
	bubble_tween.chain().set_parallel(false)
	bubble_tween.tween_callback(bubble.queue_free)


func _begin_fade() -> void:
	_fading = true
	slam_active = false
	if _hazard_area != null:
		_hazard_area.set_deferred("monitorable", false)
	if _particles != null:
		_particles.emitting = false
	var ft: Tween = create_tween()
	ft.tween_property(self, "modulate:a", 0.0, 0.40)
	ft.tween_callback(queue_free)
