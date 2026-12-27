extends "res://scripts/klaxosaur_base.gd"

enum State {
	SURFACE_SLITHER,
	BURROW_DIVE,
	BURROW_TRACK,
	ERUPT_LOCK,
	ERUPT_LUNGE,
	COIL_TELEGRAPH,
	COIL_SWEEP,
	BEAM_TELEGRAPH,
	BEAM_FIRE,
	MAW_EXPOSED,
}

const SEGMENT_COUNT: int = 16
const SEGMENT_SPACING: float = 18.0
const HISTORY_STEP_MIN: float = 3.0
const HISTORY_MAX_POINTS: int = 240
const BASE_SPRITE_SCALE: float = 0.05
var WORM_TEX_PATHS: Array[String] = [
	"res://assets/sprites/franxx/klaxosaur_worm_parts.png",
	"res://assets/sprites/klaxosaur_worm_parts.png",
]
const SAFE_BOUNDS: Rect2 = Rect2(-468.0, -248.0, 936.0, 496.0)
const ERUPT_RADIUS: float = 76.0
const COIL_RADIUS: float = 98.0
const BEAM_MAX_LEN: float = 470.0
const BEAM_HALF_WIDTH: float = 11.0
const CORE_GOLD_MID: Color = Color("#FFD54F")
const CIRCUIT_CYAN: Color = Color("#00E5FF")
const WARN_RED: Color = Color("#FF3B5C")
const DUST_OCHRE: Color = Color("#9B6B47")
const CRATER_DARK: Color = Color("#120A07")
const CRATER_RIM: Color = Color("#7A5236")

@export var head_rotation_offset_deg: float = 0.0

@onready var shadow_canvas: Node2D = $ShadowCanvas
@onready var telegraph_zone: Node2D = $TelegraphZone
@onready var segments_root: Node2D = $Segments
@onready var head_sprite: Sprite2D = $HeadSprite
@onready var beam_canvas: Node2D = $BeamCanvas
@onready var dust_particles: CPUParticles2D = $DustTrailParticles
@onready var hurtbox: Area2D = $Hurtbox
@onready var body_shape_1: CollisionShape2D = $Hurtbox/BodyShape1
@onready var body_shape_2: CollisionShape2D = $Hurtbox/BodyShape2
@onready var body_shape_3: CollisionShape2D = $Hurtbox/BodyShape3
@onready var body_shape_4: CollisionShape2D = $Hurtbox/BodyShape4
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var slam_shape: CollisionShape2D = $AttackHitbox/BodySlamShape
@onready var beam_shape: CollisionShape2D = $AttackHitbox/BeamShape
@onready var roar_sfx: AudioStreamPlayer = $RoarSfx
@onready var impact_sfx: AudioStreamPlayer = $ImpactSfx

var _state: State = State.SURFACE_SLITHER
var _state_time: float = 1.05
var _state_elapsed: float = 0.0
var _anim_time: float = 0.0
var _slither_phase: float = 0.0
var _head_dir: Vector2 = Vector2.DOWN
var _next_is_beam: bool = false
var _enraged: bool = false
var _hit_flash: float = 0.0
var _beam_angle: float = 0.0
var _beam_length: float = BEAM_MAX_LEN
var _coil_angle: float = 0.0
var _sinkhole_pos: Vector2 = Vector2.ZERO
var _sinkhole_alpha: float = 0.0
var _lunge_start: Vector2 = Vector2.ZERO
var _lunge_end: Vector2 = Vector2.ZERO

var _seg_sprites: Array[Sprite2D] = []
var _seg_pos: Array[Vector2] = []
var _seg_ang: Array[float] = []
var _seg_submerge: Array[float] = []
var _seg_scale: Array[float] = []
var _pos_history: Array[Vector2] = []
var _dust_trail: Array[Vector2] = []
var _trail_accum: float = 0.0


func _init() -> void:
	max_hp = 680
	move_speed = 115.0
	contact_damage = 18
	core_threshold = 0.35
	hook_stop_distance = 52.0


func _ready() -> void:
	_hp = max_hp
	current_attack_damage = contact_damage
	add_to_group("heavy_enemy")
	add_to_group("klaxosaur_worm")

	_try_load_worm_override()
	head_sprite.hframes = 3
	head_sprite.vframes = 1
	head_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head_sprite.frame = 0
	head_sprite.scale = Vector2(BASE_SPRITE_SCALE, BASE_SPRITE_SCALE)

	_build_body_segments()
	_reset_history_trail()

	shadow_canvas.draw.connect(_draw_shadows)
	telegraph_zone.draw.connect(_draw_telegraphs)
	beam_canvas.draw.connect(_draw_beam)

	slam_shape.disabled = true
	beam_shape.disabled = true
	_enter_state(State.SURFACE_SLITHER)
	_sync_visuals()
	hp_changed.emit(_hp, max_hp)


func _try_load_worm_override() -> void:
	for path: String in WORM_TEX_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Texture2D:
			head_sprite.texture = loaded as Texture2D
			_hide_procedural_children(head_sprite)
			_hide_procedural_children(segments_root)
			return
	push_warning("Worm texture could not be loaded from WORM_TEX_PATHS")


func _hide_procedural_children(root: Node) -> void:
	if root == null:
		return
	for child: Node in root.get_children():
		if child is Polygon2D or child is Line2D:
			(child as CanvasItem).visible = false


func _build_body_segments() -> void:
	for child: Node in segments_root.get_children():
		child.queue_free()
	_seg_sprites.clear()
	_seg_pos.clear()
	_seg_ang.clear()
	_seg_submerge.clear()
	_seg_scale.clear()

	for i: int in range(SEGMENT_COUNT):
		var t: float = float(i) / float(maxi(SEGMENT_COUNT - 1, 1))
		var taper: float = lerpf(0.94, 0.42, t)
		var seg: Sprite2D = Sprite2D.new()
		seg.texture = head_sprite.texture
		seg.hframes = 3
		seg.vframes = 1
		seg.frame = 2
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seg.scale = Vector2(BASE_SPRITE_SCALE * taper, BASE_SPRITE_SCALE * taper)
		# Insert at index 0 so earlier segments always draw above later trailing segments at z_index 0.
		segments_root.add_child(seg)
		segments_root.move_child(seg, 0)
		_seg_sprites.append(seg)
		_seg_pos.append(global_position + Vector2(0.0, -float(i + 1) * SEGMENT_SPACING))
		_seg_ang.append(PI * 0.5)
		_seg_submerge.append(0.0)
		_seg_scale.append(BASE_SPRITE_SCALE * taper)


func _reset_history_trail() -> void:
	_pos_history.clear()
	var total_pts: int = 120
	for i: int in range(total_pts):
		_pos_history.append(global_position + Vector2(0.0, -float(i) * 3.2))


func _record_history_point() -> void:
	if _pos_history.is_empty():
		_pos_history.append(global_position)
		return
	var head_pt: Vector2 = _pos_history[0]
	var dist: float = head_pt.distance_to(global_position)
	if dist < HISTORY_STEP_MIN:
		_pos_history[0] = global_position
		return
	var steps: int = clampi(int(dist / HISTORY_STEP_MIN), 1, 8)
	for s: int in range(1, steps + 1):
		var frac: float = float(s) / float(steps)
		_pos_history.insert(0, head_pt.lerp(global_position, frac))
	while _pos_history.size() > HISTORY_MAX_POINTS:
		_pos_history.pop_back()


func _sample_history_at_distance(target_dist: float) -> Vector2:
	if _pos_history.is_empty():
		return global_position
	var accum: float = 0.0
	for i: int in range(_pos_history.size() - 1):
		var a: Vector2 = _pos_history[i]
		var b: Vector2 = _pos_history[i + 1]
		var seg_len: float = a.distance_to(b)
		if accum + seg_len >= target_dist:
			var rem: float = target_dist - accum
			var frac: float = rem / maxf(seg_len, 0.001)
			return a.lerp(b, frac)
		accum += seg_len
	return _pos_history[_pos_history.size() - 1]


func is_burrowed() -> bool:
	return _state == State.BURROW_DIVE or _state == State.BURROW_TRACK or _state == State.ERUPT_LOCK


func is_core_exposed() -> bool:
	return _core_exposed


func get_status_text() -> String:
	match _state:
		State.BURROW_DIVE, State.BURROW_TRACK:
			return "BURROWED"
		State.ERUPT_LOCK:
			return "ERUPTION!"
		State.ERUPT_LUNGE:
			return "LUNGE"
		State.COIL_TELEGRAPH, State.COIL_SWEEP:
			return "COIL SWEEP"
		State.BEAM_TELEGRAPH, State.BEAM_FIRE:
			return "MOUTH BEAM"
		State.MAW_EXPOSED:
			return "GOLDEN CORE EXPOSED!"
	return "ENRAGED" if _enraged else "SURFACED"


func spawn_flash() -> void:
	_hit_flash = 1.0


func force_stagger_surface(from_pos: Vector2, impact_damage: int) -> void:
	if _dead:
		return
	_enraged = true
	_dust_trail.clear()
	dust_particles.emitting = false
	for i: int in range(SEGMENT_COUNT):
		_seg_submerge[i] = 0.0
	var away: Vector2 = global_position - from_pos
	if away.length() < 4.0:
		away = Vector2.UP
	away = away.normalized()
	_head_dir = -away
	global_position = _clamp_arena(global_position + away * 38.0)
	_record_history_point()
	_update_segments_from_history()
	_sync_hurtbox_state(true)
	_hit_flash = 1.0
	if impact_damage > 0 and _hp > 1:
		var applied: int = mini(impact_damage, _hp - 1)
		_hp -= applied
		_spawn_damage_label(applied, true, false, false, -52.0)
		hp_changed.emit(_hp, max_hp)
	_enter_state(State.MAW_EXPOSED)
	_state_time = 2.15


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_anim_time += delta
	_state_time -= delta
	_state_elapsed += delta
	_hit_flash = maxf(_hit_flash - delta * 4.5, 0.0)
	_sinkhole_alpha = maxf(_sinkhole_alpha - delta * 0.42, 0.0)

	if not _enraged and float(_hp) / float(maxi(max_hp, 1)) <= core_threshold:
		_enraged = true

	match _state:
		State.SURFACE_SLITHER:
			_tick_surface_slither(delta)
		State.BURROW_DIVE:
			_tick_burrow_dive(delta)
		State.BURROW_TRACK:
			_tick_burrow_track(delta)
		State.ERUPT_LOCK:
			_tick_erupt_lock(delta)
		State.ERUPT_LUNGE:
			_tick_erupt_lunge(delta)
		State.COIL_TELEGRAPH:
			_tick_coil_telegraph(delta)
		State.COIL_SWEEP:
			_tick_coil_sweep(delta)
		State.BEAM_TELEGRAPH:
			_tick_beam_telegraph(delta)
		State.BEAM_FIRE:
			_tick_beam_fire(delta)
		State.MAW_EXPOSED:
			_tick_maw_exposed(delta)

	if _state != State.COIL_TELEGRAPH and _state != State.COIL_SWEEP:
		_record_history_point()
		_update_segments_from_history()

	_sync_segment_shapes()
	_sync_visuals()
	shadow_canvas.queue_redraw()
	telegraph_zone.queue_redraw()
	beam_canvas.queue_redraw()


func _enter_state(next: State) -> void:
	_state = next
	_state_elapsed = 0.0
	slam_active = false
	slam_shape.disabled = true
	beam_shape.disabled = true
	_core_exposed = false

	match next:
		State.SURFACE_SLITHER:
			_state_time = 0.85 if _enraged else 1.15
			_sync_hurtbox_state(true)
			dust_particles.emitting = false

		State.BURROW_DIVE:
			_state_time = 0.46
			_sinkhole_pos = global_position
			_sinkhole_alpha = 1.0
			_dust_trail.clear()
			_dust_trail.append(global_position)
			_sync_hurtbox_state(false)
			dust_particles.emitting = true
			roar_sfx.pitch_scale = 0.62
			roar_sfx.play()
			rumble_requested.emit(2.6)

		State.BURROW_TRACK:
			_state_time = 1.30 if _enraged else 1.65
			_sync_hurtbox_state(false)
			dust_particles.emitting = true

		State.ERUPT_LOCK:
			_state_time = 0.44 if _enraged else 0.54
			_sync_hurtbox_state(false)
			dust_particles.emitting = true
			impact_sfx.pitch_scale = 0.72
			impact_sfx.play()

		State.ERUPT_LUNGE:
			_state_time = 0.36
			_sync_hurtbox_state(true)
			_core_exposed = true
			dust_particles.emitting = false
			_sinkhole_pos = global_position
			_sinkhole_alpha = 1.0
			_dust_trail.clear()
			var to_p: Vector2 = _vector_to_player()
			var dir: Vector2 = to_p.normalized() if to_p.length() > 1.0 else Vector2.DOWN
			_head_dir = dir
			_lunge_start = global_position
			_lunge_end = _clamp_arena(global_position + dir * 116.0)
			slam_id = _alloc_slam_id()
			current_attack_damage = contact_damage + 2
			slam_active = true
			slam_shape.position = Vector2.ZERO
			var circle_s: CircleShape2D = slam_shape.shape as CircleShape2D
			if circle_s != null:
				circle_s.radius = ERUPT_RADIUS
			slam_shape.disabled = false
			for i: int in range(SEGMENT_COUNT):
				_seg_submerge[i] = maxf(_seg_submerge[i] - 0.50, 0.0)
			_spawn_dust_burst(global_position)
			impact_sfx.pitch_scale = 0.48
			impact_sfx.play()
			rumble_requested.emit(6.2)

		State.COIL_TELEGRAPH:
			_state_time = 0.54 if _enraged else 0.64
			_sync_hurtbox_state(true)
			_coil_angle = _head_dir.angle()
			roar_sfx.pitch_scale = 0.80
			roar_sfx.play()

		State.COIL_SWEEP:
			_state_time = 0.34
			_sync_hurtbox_state(true)
			slam_id = _alloc_slam_id()
			current_attack_damage = contact_damage
			slam_active = true
			slam_shape.position = Vector2.ZERO
			var circle_c: CircleShape2D = slam_shape.shape as CircleShape2D
			if circle_c != null:
				circle_c.radius = COIL_RADIUS
			slam_shape.disabled = false
			impact_sfx.pitch_scale = 0.64
			impact_sfx.play()
			rumble_requested.emit(4.2)

		State.BEAM_TELEGRAPH:
			_state_time = 0.62 if _enraged else 0.74
			_sync_hurtbox_state(true)
			var tp: Vector2 = _vector_to_player()
			_beam_angle = tp.angle() if tp.length() > 1.0 else _head_dir.angle()
			_beam_length = _compute_beam_length(_beam_angle)
			roar_sfx.pitch_scale = 1.18
			roar_sfx.play()

		State.BEAM_FIRE:
			_state_time = 0.52 if _enraged else 0.58
			_sync_hurtbox_state(true)
			_core_exposed = true
			_beam_length = _compute_beam_length(_beam_angle)
			slam_id = _alloc_slam_id()
			current_attack_damage = contact_damage + 4
			slam_active = true
			var b_rect: RectangleShape2D = beam_shape.shape as RectangleShape2D
			if b_rect != null:
				b_rect.size = Vector2(_beam_length, BEAM_HALF_WIDTH * 2.0)
			var b_dir: Vector2 = Vector2.from_angle(_beam_angle)
			beam_shape.rotation = _beam_angle
			beam_shape.position = b_dir * (_beam_length * 0.5)
			beam_shape.disabled = false
			impact_sfx.pitch_scale = 1.32
			impact_sfx.play()
			rumble_requested.emit(3.6)

		State.MAW_EXPOSED:
			_state_time = 2.10 if _enraged else 1.90
			_sync_hurtbox_state(true)
			_core_exposed = true
			for i: int in range(SEGMENT_COUNT):
				_seg_submerge[i] = 0.0


func _tick_surface_slither(delta: float) -> void:
	var to_p: Vector2 = _vector_to_player()
	var dist: float = to_p.length()
	var goal_dir: Vector2 = to_p / dist if dist > 2.0 else _head_dir
	_slither_phase += delta * 5.2
	var perp: Vector2 = Vector2(-goal_dir.y, goal_dir.x)
	var weave: Vector2 = (goal_dir + perp * sin(_slither_phase) * 0.44).normalized()
	_head_dir = _head_dir.slerp(weave, minf(delta * 4.5, 1.0)).normalized()
	global_position = _clamp_arena(global_position + _head_dir * move_speed * delta)
	for i: int in range(SEGMENT_COUNT):
		_seg_submerge[i] = maxf(_seg_submerge[i] - delta * 4.2, 0.0)
	if _state_time <= 0.0:
		_enter_state(State.BURROW_DIVE)


func _tick_burrow_dive(delta: float) -> void:
	var prog: float = clampf(_state_elapsed / 0.46, 0.0, 1.0)
	for i: int in range(SEGMENT_COUNT):
		var seg_start: float = float(i) * 0.045
		_seg_submerge[i] = clampf((prog - seg_start) / 0.28, 0.0, 1.0)
	global_position = _clamp_arena(global_position + _head_dir * 48.0 * delta)
	if _state_time <= 0.0:
		_enter_state(State.BURROW_TRACK)


func _tick_burrow_track(delta: float) -> void:
	for i: int in range(SEGMENT_COUNT):
		_seg_submerge[i] = 1.0
	var to_p: Vector2 = _vector_to_player()
	var dist: float = to_p.length()
	var track_speed: float = 218.0 if _enraged else 188.0
	var dir: Vector2 = to_p / dist if dist > 2.0 else _head_dir
	_head_dir = _head_dir.lerp(dir, minf(delta * 6.0, 1.0)).normalized()
	if dist > 18.0:
		global_position = _clamp_arena(global_position + _head_dir * track_speed * delta)
	_trail_accum += delta
	if _trail_accum >= 0.055:
		_trail_accum = 0.0
		_dust_trail.append(global_position)
		if _dust_trail.size() > 18:
			_dust_trail.remove_at(0)
	if _state_time <= 0.0 or (dist <= 32.0 and _state_elapsed >= 0.60):
		_enter_state(State.ERUPT_LOCK)


func _tick_erupt_lock(_delta: float) -> void:
	if _state_time <= 0.0:
		_enter_state(State.ERUPT_LUNGE)


func _tick_erupt_lunge(delta: float) -> void:
	var prog: float = clampf(_state_elapsed / 0.36, 0.0, 1.0)
	var ease_p: float = 1.0 - pow(1.0 - prog, 2.0)
	global_position = _clamp_arena(_lunge_start.lerp(_lunge_end, ease_p))
	for i: int in range(SEGMENT_COUNT):
		_seg_submerge[i] = maxf(_seg_submerge[i] - delta * 5.0, 0.0)
	if _state_time <= 0.0:
		if _next_is_beam:
			_next_is_beam = false
			_enter_state(State.BEAM_TELEGRAPH)
		else:
			_next_is_beam = true
			_enter_state(State.COIL_TELEGRAPH)


func _tick_coil_telegraph(delta: float) -> void:
	_coil_angle += delta * 4.5
	var center: Vector2 = global_position
	for i: int in range(SEGMENT_COUNT):
		var a: float = _coil_angle + float(i + 1) * 0.38
		var r: float = 28.0 + float(i) * 4.4
		var target_pt: Vector2 = center + Vector2(cos(a) * r, sin(a) * r * 0.70)
		_seg_pos[i] = _seg_pos[i].lerp(target_pt, minf(delta * 9.0, 1.0))
		var prev_p: Vector2 = center if i == 0 else _seg_pos[i - 1]
		var diff: Vector2 = prev_p - _seg_pos[i]
		if diff.length() > 0.5:
			_seg_ang[i] = diff.angle()
	if _state_time <= 0.0:
		_enter_state(State.COIL_SWEEP)


func _tick_coil_sweep(delta: float) -> void:
	_coil_angle += delta * 17.5
	var center: Vector2 = global_position
	for i: int in range(SEGMENT_COUNT):
		var a: float = _coil_angle + float(i + 1) * 0.34
		var r: float = 34.0 + float(i) * 5.0
		_seg_pos[i] = center + Vector2(cos(a) * r, sin(a) * r * 0.74)
		var prev_p: Vector2 = center if i == 0 else _seg_pos[i - 1]
		var diff: Vector2 = prev_p - _seg_pos[i]
		if diff.length() > 0.5:
			_seg_ang[i] = diff.angle()
	if _state_time <= 0.0:
		_enter_state(State.MAW_EXPOSED)


func _tick_beam_telegraph(delta: float) -> void:
	if _state_time > 0.24:
		var tp: Vector2 = _vector_to_player()
		if tp.length() > 1.0:
			_beam_angle = lerp_angle(_beam_angle, tp.angle(), minf(delta * 3.8, 1.0))
	_head_dir = Vector2.from_angle(_beam_angle)
	_beam_length = _compute_beam_length(_beam_angle)
	if _state_time <= 0.0:
		_enter_state(State.BEAM_FIRE)


func _tick_beam_fire(_delta: float) -> void:
	_beam_length = _compute_beam_length(_beam_angle)
	var b_rect: RectangleShape2D = beam_shape.shape as RectangleShape2D
	if b_rect != null:
		b_rect.size = Vector2(_beam_length, BEAM_HALF_WIDTH * 2.0)
	beam_shape.rotation = _beam_angle
	beam_shape.position = Vector2.from_angle(_beam_angle) * (_beam_length * 0.5)
	if _state_time <= 0.0:
		_enter_state(State.MAW_EXPOSED)


func _tick_maw_exposed(_delta: float) -> void:
	if _state_time <= 0.0:
		_enter_state(State.SURFACE_SLITHER)


func _update_segments_from_history() -> void:
	for i: int in range(SEGMENT_COUNT):
		var target_pt: Vector2 = _sample_history_at_distance(float(i + 1) * SEGMENT_SPACING)
		_seg_pos[i] = target_pt
		var prev_pt: Vector2 = global_position if i == 0 else _seg_pos[i - 1]
		var seg_dir: Vector2 = prev_pt - target_pt
		if seg_dir.length() > 0.2:
			_seg_ang[i] = seg_dir.angle()


func _sync_visuals() -> void:
	var rot_off: float = deg_to_rad(head_rotation_offset_deg)
	var flash_col: Color = Color.WHITE.lerp(Color(2.4, 3.6, 4.2, 1.0), _hit_flash)
	var head_hidden: bool = _state == State.BURROW_TRACK or _state == State.ERUPT_LOCK
	head_sprite.visible = not head_hidden
	head_sprite.frame = 1 if _core_exposed else 0
	head_sprite.rotation = _head_dir.angle() + rot_off
	var h_scale: float = BASE_SPRITE_SCALE
	if _state == State.BURROW_DIVE:
		h_scale *= clampf(1.0 - _state_elapsed / 0.30, 0.25, 1.0)
	elif _state == State.ERUPT_LUNGE:
		h_scale *= 1.08
	head_sprite.scale = Vector2(h_scale, h_scale)
	head_sprite.position = Vector2(0.0, -8.0 if not head_hidden else 6.0)
	head_sprite.modulate = flash_col

	for i: int in range(SEGMENT_COUNT):
		var seg: Sprite2D = _seg_sprites[i]
		var sub: float = _seg_submerge[i]
		if sub >= 0.94:
			seg.visible = false
			continue
		seg.visible = true
		var vis_f: float = 1.0 - sub
		seg.global_position = _seg_pos[i] + Vector2(0.0, -6.0 * vis_f + 8.0 * sub)
		seg.rotation = _seg_ang[i] + rot_off
		var sc: float = _seg_scale[i] * (0.45 + 0.55 * vis_f)
		seg.scale = Vector2(sc, sc)
		seg.modulate = flash_col


func _compute_beam_length(angle: float) -> float:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var origin: Vector2 = global_position + Vector2.from_angle(angle) * 20.0
	var dest: Vector2 = origin + Vector2.from_angle(angle) * BEAM_MAX_LEN
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(origin, dest, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var res: Dictionary = space.intersect_ray(query)
	if not res.is_empty():
		var hit_pt: Vector2 = res.get("position") as Vector2
		return maxf(global_position.distance_to(hit_pt), 28.0)
	return BEAM_MAX_LEN


func _sync_hurtbox_state(active: bool) -> void:
	collision_layer = 4 if active else 0
	hurtbox.collision_layer = 4 if active else 0
	hurtbox.monitorable = active


func _sync_segment_shapes() -> void:
	var shapes: Array[CollisionShape2D] = [body_shape_1, body_shape_2, body_shape_3, body_shape_4]
	var idxs: Array[int] = [3, 7, 11, 15]
	for k: int in range(shapes.size()):
		var si: int = idxs[k]
		shapes[k].global_position = _seg_pos[si]
		shapes[k].disabled = _seg_submerge[si] > 0.65


func _clamp_arena(pt: Vector2) -> Vector2:
	return Vector2(
		clampf(pt.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(pt.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)


func take_hit(hit_direction: Vector2, damage: int = 12, is_dash_attack: bool = false) -> void:
	if _dead or is_burrowed():
		return

	var is_crit: bool = _core_exposed
	var is_armored: bool = not _core_exposed
	var mult: float = 1.50 if is_crit else 0.45
	var final_dmg: int = maxi(roundi(float(damage) * mult), 2)
	_hp = maxi(_hp - final_dmg, 0)
	_hit_flash = 1.0
	_spawn_damage_label(final_dmg, is_dash_attack, is_crit, is_armored, -52.0)
	hit.emit(hit_direction, final_dmg, is_dash_attack)
	hp_changed.emit(_hp, max_hp)

	if _hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	slam_active = false
	slam_shape.disabled = true
	beam_shape.disabled = true
	_sync_hurtbox_state(false)
	dust_particles.emitting = false
	_spawn_core_blood_burst(global_position + Vector2(0.0, -16.0), true, CORE_GOLD_MID)
	for i: int in range(0, SEGMENT_COUNT, 3):
		_spawn_core_blood_burst(_seg_pos[i] + Vector2(0.0, -8.0), false, CIRCUIT_CYAN)
	impact_sfx.pitch_scale = 0.42
	impact_sfx.play()
	rumble_requested.emit(9.0)
	core_shattered.emit(global_position)
	died.emit(global_position)
	queue_free()


func _spawn_dust_burst(world_pos: Vector2) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var p: CPUParticles2D = CPUParticles2D.new()
	p.z_index = 4
	p.position = world_pos.round()
	p.one_shot = true
	p.explosiveness = 0.90
	p.amount = 28
	p.lifetime = 0.52
	p.direction = Vector2.UP
	p.spread = 115.0
	p.gravity = Vector2(0.0, 260.0)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 175.0
	p.scale_amount_min = 2.5
	p.scale_amount_max = 5.0
	p.color = DUST_OCHRE
	p.emitting = true
	host.add_child(p)
	var t: Tween = p.create_tween()
	t.tween_interval(0.70)
	t.tween_callback(p.queue_free)


func _draw_shadows() -> void:
	for i: int in range(SEGMENT_COUNT - 1, -1, -1):
		if _seg_submerge[i] >= 0.92:
			continue
		var vis_f: float = 1.0 - _seg_submerge[i]
		var r: float = lerpf(26.0, 11.0, float(i) / float(maxi(SEGMENT_COUNT - 1, 1))) * vis_f
		var local_p: Vector2 = to_local(_seg_pos[i]) + Vector2(0.0, 6.0)
		shadow_canvas.draw_set_transform(local_p.round(), 0.0, Vector2(1.0, 0.48))
		shadow_canvas.draw_circle(Vector2.ZERO, r, Color(0.0, 0.0, 0.0, 0.34 * vis_f))
		shadow_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _state != State.BURROW_TRACK and _state != State.ERUPT_LOCK:
		shadow_canvas.draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.48))
		shadow_canvas.draw_circle(Vector2.ZERO, 30.0, Color(0.0, 0.0, 0.0, 0.38))
		shadow_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_telegraphs() -> void:
	# Dark crater decal left behind during dive / breach.
	if _sinkhole_alpha > 0.02:
		var sp: Vector2 = to_local(_sinkhole_pos).round()
		telegraph_zone.draw_set_transform(sp, 0.0, Vector2(1.0, 0.54))
		telegraph_zone.draw_circle(Vector2.ZERO, 44.0, Color(CRATER_DARK.r, CRATER_DARK.g, CRATER_DARK.b, 0.82 * _sinkhole_alpha))
		telegraph_zone.draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 24, Color(CRATER_RIM.r, CRATER_RIM.g, CRATER_RIM.b, 0.72 * _sinkhole_alpha), 3.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Moving dust & rumble telegraph trail heading toward active mech.
	if _dust_trail.size() > 1 and is_burrowed():
		for i: int in range(_dust_trail.size()):
			var tp: Vector2 = to_local(_dust_trail[i]).round()
			var ratio: float = float(i + 1) / float(_dust_trail.size())
			var rad: float = 14.0 + ratio * 18.0
			telegraph_zone.draw_set_transform(tp, 0.0, Vector2(1.0, 0.55))
			telegraph_zone.draw_circle(Vector2.ZERO, rad, Color(DUST_OCHRE.r, DUST_OCHRE.g, DUST_OCHRE.b, 0.28 + 0.34 * ratio))
			telegraph_zone.draw_arc(Vector2.ZERO, rad * 0.9, 0.0, TAU, 14, Color(CIRCUIT_CYAN.r, CIRCUIT_CYAN.g, CIRCUIT_CYAN.b, 0.22 * ratio), 1.5)
			telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _state == State.BURROW_TRACK:
		var pulse_b: float = 0.5 + 0.5 * sin(_anim_time * 18.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		telegraph_zone.draw_circle(Vector2.ZERO, 34.0 + pulse_b * 10.0, Color(DUST_OCHRE.r, DUST_OCHRE.g, DUST_OCHRE.b, 0.52))
		telegraph_zone.draw_arc(Vector2.ZERO, 40.0 + pulse_b * 8.0, 0.0, TAU, 20, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, 0.58), 2.0)
		telegraph_zone.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _state == State.ERUPT_LOCK:
		var dur_e: float = 0.44 if _enraged else 0.54
		var p_e: float = clampf(1.0 - _state_time / dur_e, 0.0, 1.0)
		telegraph_zone.draw_circle(Vector2.ZERO, ERUPT_RADIUS * p_e, Color(1.0, 0.25, 0.22, 0.26 + 0.18 * p_e))
		telegraph_zone.draw_arc(Vector2.ZERO, ERUPT_RADIUS, 0.0, TAU, 32, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, 0.92), 2.5)
		telegraph_zone.draw_arc(Vector2.ZERO, ERUPT_RADIUS * (0.4 + 0.5 * p_e), 0.0, TAU, 24, Color(CORE_GOLD_MID.r, CORE_GOLD_MID.g, CORE_GOLD_MID.b, 0.72), 1.5)

	elif _state == State.ERUPT_LUNGE:
		var pf: float = clampf(_state_time / 0.36, 0.0, 1.0)
		telegraph_zone.draw_arc(Vector2.ZERO, ERUPT_RADIUS * (1.15 - 0.15 * pf), 0.0, TAU, 32, Color(1.0, 0.85, 0.45, pf * 0.88), 4.0)

	elif _state == State.COIL_TELEGRAPH:
		var dur_c: float = 0.54 if _enraged else 0.64
		var p_c: float = clampf(1.0 - _state_time / dur_c, 0.0, 1.0)
		telegraph_zone.draw_circle(Vector2.ZERO, COIL_RADIUS * p_c, Color(1.0, 0.22, 0.32, 0.18 + 0.16 * p_c))
		telegraph_zone.draw_arc(Vector2.ZERO, COIL_RADIUS, 0.0, TAU, 36, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, 0.90), 2.5)

	elif _state == State.COIL_SWEEP:
		var sc_a: float = clampf(_state_time / 0.34, 0.0, 1.0)
		telegraph_zone.draw_arc(Vector2.ZERO, COIL_RADIUS * 0.96, 0.0, TAU, 36, Color(CIRCUIT_CYAN.r, CIRCUIT_CYAN.g, CIRCUIT_CYAN.b, sc_a * 0.85), 5.0)

	elif _state == State.BEAM_TELEGRAPH:
		var b_dir: Vector2 = Vector2.from_angle(_beam_angle)
		var b_perp: Vector2 = Vector2(-b_dir.y, b_dir.x)
		var end_pt: Vector2 = b_dir * _beam_length
		var locked: bool = _state_time <= 0.24
		var lane_col: Color = Color(1.0, 0.22, 0.32, 0.30 if locked else 0.18)
		var edge_col: Color = Color(1.0, 0.92, 0.55, 0.95) if locked else Color(CIRCUIT_CYAN.r, CIRCUIT_CYAN.g, CIRCUIT_CYAN.b, 0.88)
		telegraph_zone.draw_colored_polygon(PackedVector2Array([
			b_perp * BEAM_HALF_WIDTH,
			end_pt + b_perp * BEAM_HALF_WIDTH,
			end_pt - b_perp * BEAM_HALF_WIDTH,
			-b_perp * BEAM_HALF_WIDTH,
		]), lane_col)
		telegraph_zone.draw_line(b_perp * BEAM_HALF_WIDTH, end_pt + b_perp * BEAM_HALF_WIDTH, edge_col, 1.5)
		telegraph_zone.draw_line(-b_perp * BEAM_HALF_WIDTH, end_pt - b_perp * BEAM_HALF_WIDTH, edge_col, 1.5)
		telegraph_zone.draw_line(Vector2.ZERO, end_pt, edge_col, 1.0)


func _draw_beam() -> void:
	if _state != State.BEAM_FIRE:
		return
	var b_dir: Vector2 = Vector2.from_angle(_beam_angle)
	var b_perp: Vector2 = Vector2(-b_dir.y, b_dir.x)
	var start_p: Vector2 = b_dir * 26.0
	var end_p: Vector2 = b_dir * _beam_length
	var flicker: float = 0.88 + 0.22 * sin(_anim_time * 52.0)
	var w_out: float = BEAM_HALF_WIDTH * 1.25 * flicker
	var w_in: float = BEAM_HALF_WIDTH * 0.55 * flicker
	beam_canvas.draw_colored_polygon(PackedVector2Array([
		start_p + b_perp * w_out,
		end_p + b_perp * w_out,
		end_p - b_perp * w_out,
		start_p - b_perp * w_out,
	]), Color(0.0, 0.90, 1.0, 0.82))
	beam_canvas.draw_colored_polygon(PackedVector2Array([
		start_p + b_perp * w_in,
		end_p + b_perp * w_in,
		end_p - b_perp * w_in,
		start_p - b_perp * w_in,
	]), Color(0.95, 1.0, 1.0, 0.96))
	beam_canvas.draw_circle(start_p, 16.0 * flicker, Color(0.0, 0.90, 1.0, 0.85))
	beam_canvas.draw_circle(start_p, 8.5 * flicker, Color.WHITE)
	beam_canvas.draw_circle(end_p, 13.0 * flicker, Color(0.0, 0.90, 1.0, 0.72))
