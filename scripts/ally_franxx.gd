extends CharacterBody2D

signal ko_rumble(strength: float)

enum State { FLANK, CHIP_FIRE, EVADE }

const OUTLINE_COL: Color = Color("#151A28")
const ARMOR_COL: Color = Color("#8E98A8")
const ARMOR_HI: Color = Color("#AEB7C6")
const JOINT_COL: Color = Color("#4A5363")
const MUZZLE_COL: Color = Color("#FFD166")
const MUZZLE_CORE: Color = Color("#FFF3C4")
const SAFE_BOUNDS: Rect2 = Rect2(-430.0, -245.0, 860.0, 475.0)

@export var max_hp: int = 45
@export var move_speed: float = 96.0
@export var evade_speed: float = 275.0
@export var evade_duration: float = 0.16
@export var evade_cooldown: float = 1.40
@export var evade_trigger_dist: float = 65.0
@export var flank_min_dist: float = 95.0
@export var flank_max_dist: float = 125.0
@export var chip_damage: int = 3
@export var bolt_speed: float = 540.0
@export var bolt_range: float = 230.0
@export var orbit_sign: float = 1.0
@export var hold_frontline: bool = false
@export var anchor_pos: Vector2 = Vector2.ZERO

var target_boss: Node2D = null

@onready var visual: Node2D = $Visual
@onready var body_canvas: Node2D = $Visual/BodyCanvas
@onready var hurtbox: Area2D = $Hurtbox
@onready var shoot_sfx: AudioStreamPlayer = $ShootSfx
@onready var hit_sfx: AudioStreamPlayer = $HitSfx

var _hp: int = 45
var _dead: bool = false
var _state: State = State.FLANK
var _state_time: float = 0.0
var _fire_cd: float = 1.0
var _evade_cd: float = 0.0
var _evade_dir: Vector2 = Vector2.RIGHT
var _hurt_invuln: float = 0.0
var _last_slam_id: int = -1
var _face_sign: float = 1.0
var _walk_phase: float = 0.0
var _muzzle_timer: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _flash_tween: Tween


func _ready() -> void:
	_hp = max_hp
	if not is_in_group("ally_franxx"):
		add_to_group("ally_franxx")
	_fire_cd = randf_range(0.75, 1.35)
	body_canvas.draw.connect(_draw_body)
	hurtbox.area_entered.connect(_check_hazard_area)
	body_canvas.queue_redraw()


func spawn_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	visual.modulate = Color(2.0, 2.2, 2.5, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(visual, "modulate", Color.WHITE, 0.22)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_evade_cd = maxf(_evade_cd - delta, 0.0)
	_hurt_invuln = maxf(_hurt_invuln - delta, 0.0)
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 480.0 * delta)

	if _muzzle_timer > 0.0:
		_muzzle_timer = maxf(_muzzle_timer - delta, 0.0)
		if _muzzle_timer <= 0.0:
			body_canvas.queue_redraw()

	var target: Node2D = _get_active_target()
	if target != null:
		var to_target: Vector2 = target.global_position - global_position
		var center_dist: float = to_target.length()
		var dir_to_target: Vector2 = to_target / center_dist if center_dist > 0.5 else Vector2.RIGHT

		if _evade_cd <= 0.0 and _state != State.EVADE:
			var hull_pad: float = 28.0 if target.is_in_group("heavy_enemy") else 0.0
			var clear_dist: float = center_dist - hull_pad
			var boss_vel: Variant = target.get("velocity")
			var charging: bool = (is_instance_valid(target) and target.get("slam_active") == true) or (boss_vel is Vector2 and (boss_vel as Vector2).length() > 220.0)
			if (charging and clear_dist <= evade_trigger_dist) or center_dist <= evade_trigger_dist:
				_start_evade(dir_to_target)

		if absf(to_target.x) > 2.0 and _state != State.EVADE:
			_face_sign = -1.0 if to_target.x < 0.0 else 1.0
		visual.scale = Vector2(_face_sign, 1.0)

		match _state:
			State.FLANK:
				_fire_cd -= delta
				var steer: Vector2 = _compute_flank_steer(dir_to_target, center_dist)
				velocity = steer * move_speed + _knockback_vel
				if steer.length() > 0.1:
					_walk_phase += delta * 12.0
					visual.position.y = -roundf(absf(sin(_walk_phase)) * 1.6)
				else:
					visual.position.y = 0.0
				if _fire_cd <= 0.0 and center_dist <= bolt_range:
					_enter_chip_fire(target)

			State.CHIP_FIRE:
				_state_time -= delta
				var strafe: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x) * orbit_sign
				velocity = strafe * (move_speed * 0.35) + _knockback_vel
				visual.position.y = 0.0
				if _state_time <= 0.0:
					_state = State.FLANK

			State.EVADE:
				_state_time -= delta
				velocity = _evade_dir * evade_speed
				visual.position.y = -3.0
				if _state_time <= 0.0:
					_state = State.FLANK
					visual.position.y = 0.0
	else:
		_state = State.FLANK
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		visual.position.y = 0.0

	move_and_slide()
	global_position = Vector2(
		clampf(global_position.x, SAFE_BOUNDS.position.x, SAFE_BOUNDS.end.x),
		clampf(global_position.y, SAFE_BOUNDS.position.y, SAFE_BOUNDS.end.y)
	)

	for area: Area2D in hurtbox.get_overlapping_areas():
		_check_hazard_area(area)


func _get_active_target() -> Node2D:
	if target_boss != null and is_instance_valid(target_boss) and not target_boss.is_queued_for_deletion():
		var boss_body: CollisionObject2D = target_boss as CollisionObject2D
		var boss_alive: bool = boss_body == null or boss_body.collision_layer != 0
		if boss_alive and (not hold_frontline or global_position.distance_to(target_boss.global_position) <= bolt_range + 35.0):
			return target_boss
	var host: Node = get_parent()
	if host == null:
		return null
	var nearest: Node2D = null
	var best_dist_sq: float = INF
	for child: Node in host.get_children():
		if child == self or child.is_queued_for_deletion():
			continue
		var co: CollisionObject2D = child as CollisionObject2D
		if co == null or co.collision_layer != 4:
			continue
		if not child.has_method("take_hit"):
			continue
		var d_sq: float = global_position.distance_squared_to(co.global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			nearest = co
	return nearest


func _compute_flank_steer(dir_to_target: Vector2, dist: float) -> Vector2:
	if hold_frontline:
		var to_home: Vector2 = anchor_pos - global_position
		var lat_x: float = sin(_walk_phase * 0.35 + orbit_sign) * 32.0
		var patrol_pt: Vector2 = Vector2(anchor_pos.x + lat_x, anchor_pos.y)
		var to_patrol: Vector2 = patrol_pt - global_position
		var front_steer: Vector2 = to_patrol.normalized() if to_patrol.length() > 8.0 else Vector2.ZERO
		if to_home.length() > 70.0:
			front_steer = to_home.normalized()
		for node_f: Node in get_tree().get_nodes_in_group("ally_franxx"):
			if node_f == self or not is_instance_valid(node_f):
				continue
			var other_f: Node2D = node_f as Node2D
			if other_f == null:
				continue
			var diff_f: Vector2 = global_position - other_f.global_position
			var df: float = diff_f.length()
			if df > 0.5 and df < 46.0:
				front_steer += (diff_f / df) * ((46.0 - df) / 46.0) * 1.4
		return front_steer.normalized() if front_steer.length() > 0.05 else Vector2.ZERO

	var radial_w: float = 0.0
	if dist > flank_max_dist:
		radial_w = 0.85
	elif dist < flank_min_dist:
		radial_w = -0.95
	var tangent: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x) * orbit_sign
	var steer: Vector2 = dir_to_target * radial_w + tangent * 0.9

	# Separate softly from neighboring allies.
	for node: Node in get_tree().get_nodes_in_group("ally_franxx"):
		if node == self or not is_instance_valid(node):
			continue
		var other: Node2D = node as Node2D
		if other == null:
			continue
		var diff: Vector2 = global_position - other.global_position
		var d: float = diff.length()
		if d > 0.5 and d < 46.0:
			steer += (diff / d) * ((46.0 - d) / 46.0) * 1.4

	# Soft margin push away from SAFE_BOUNDS edges.
	var margin: float = 28.0
	var pushed: bool = false
	if global_position.x < SAFE_BOUNDS.position.x + margin:
		steer.x += 1.3
		pushed = true
	elif global_position.x > SAFE_BOUNDS.end.x - margin:
		steer.x -= 1.3
		pushed = true
	if global_position.y < SAFE_BOUNDS.position.y + margin:
		steer.y += 1.3
		pushed = true
	elif global_position.y > SAFE_BOUNDS.end.y - margin:
		steer.y -= 1.3
		pushed = true
	if pushed and steer.dot(tangent) < -0.6:
		orbit_sign = -orbit_sign

	return steer.normalized() if steer.length() > 0.05 else Vector2.ZERO


func _start_evade(dir_to_target: Vector2) -> void:
	_state = State.EVADE
	_state_time = evade_duration
	_evade_cd = evade_cooldown
	var perp_a: Vector2 = Vector2(-dir_to_target.y, dir_to_target.x)
	var perp_b: Vector2 = -perp_a
	var proj_a: Vector2 = global_position + perp_a * 44.0
	var proj_b: Vector2 = global_position + perp_b * 44.0
	var a_in: bool = SAFE_BOUNDS.has_point(proj_a)
	var b_in: bool = SAFE_BOUNDS.has_point(proj_b)
	if a_in and not b_in:
		_evade_dir = perp_a
	elif b_in and not a_in:
		_evade_dir = perp_b
	else:
		_evade_dir = perp_a if orbit_sign >= 0.0 else perp_b


func _enter_chip_fire(target: Node2D) -> void:
	_state = State.CHIP_FIRE
	_state_time = 0.14
	_fire_cd = randf_range(1.7, 2.2)
	_muzzle_timer = 0.08
	body_canvas.queue_redraw()
	shoot_sfx.pitch_scale = randf_range(1.55, 1.65)
	shoot_sfx.volume_db = -14.0
	shoot_sfx.play()
	_spawn_tracer_bolt(target)


func _spawn_tracer_bolt(target: Node2D) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var start_pos: Vector2 = global_position + Vector2(_face_sign * 11.0, -11.0)
	var aim_pos: Vector2 = target.global_position + Vector2(0.0, -16.0)
	var to_aim: Vector2 = aim_pos - start_pos
	var bolt_dir: Vector2 = to_aim.normalized() if to_aim.length() > 0.5 else Vector2(_face_sign, 0.0)

	var bolt: Node2D = Node2D.new()
	bolt.add_to_group("ally_projectile")
	bolt.z_index = 2
	bolt.position = start_pos
	bolt.rotation = bolt_dir.angle()

	var outer_poly: Polygon2D = Polygon2D.new()
	outer_poly.color = OUTLINE_COL
	outer_poly.polygon = PackedVector2Array([
		Vector2(-5.0, -2.0), Vector2(5.0, -2.0), Vector2(5.0, 2.0), Vector2(-5.0, 2.0)
	])
	var inner_poly: Polygon2D = Polygon2D.new()
	inner_poly.color = MUZZLE_COL
	inner_poly.polygon = PackedVector2Array([
		Vector2(-4.0, -1.0), Vector2(4.0, -1.0), Vector2(4.0, 1.0), Vector2(-4.0, 1.0)
	])
	var tip_poly: Polygon2D = Polygon2D.new()
	tip_poly.color = MUZZLE_CORE
	tip_poly.polygon = PackedVector2Array([
		Vector2(2.0, -1.0), Vector2(4.0, -1.0), Vector2(4.0, 1.0), Vector2(2.0, 1.0)
	])
	bolt.add_child(outer_poly)
	bolt.add_child(inner_poly)
	bolt.add_child(tip_poly)
	host.add_child(bolt)

	var bolt_done: Array[bool] = [false]
	var travel_time: float = bolt_range / maxf(bolt_speed, 1.0)
	var bolt_tween: Tween = bolt.create_tween()
	bolt_tween.tween_method(func(progress: float) -> void:
		if bolt_done[0] or not is_instance_valid(bolt):
			return
		var cur_pos: Vector2 = start_pos + bolt_dir * (bolt_range * progress)
		bolt.position = cur_pos
		if is_instance_valid(target) and not target.is_queued_for_deletion():
			var hit_now: bool = false
			if target.is_in_group("heavy_enemy"):
				var rel_heavy: Vector2 = cur_pos - (target.global_position + Vector2(0.0, -16.0))
				hit_now = absf(rel_heavy.x) <= 32.0 and absf(rel_heavy.y) <= 32.0
			else:
				var rel_norm: Vector2 = cur_pos - (target.global_position + Vector2(0.0, -12.0))
				hit_now = rel_norm.length() <= 20.0
			if hit_now:
				bolt_done[0] = true
				# Guarantee allies never deal the lethal blow so Strelizia lands the finish.
				var raw_hp: Variant = target.get("_hp")
				if raw_hp != null:
					var cur_hp: int = int(raw_hp)
					if cur_hp > 1:
						var capped_dmg: int = mini(chip_damage, cur_hp - 1)
						if capped_dmg > 0:
							target.call("take_hit", bolt_dir, capped_dmg, false)
				_spawn_bolt_spark(host, cur_pos)
				bolt_tween.kill()
				bolt.queue_free()
	, 0.0, 1.0, travel_time)
	bolt_tween.tween_callback(func() -> void:
		if not bolt_done[0] and is_instance_valid(bolt):
			bolt.queue_free()
	)


func _spawn_bolt_spark(host: Node, world_pos: Vector2) -> void:
	if not is_instance_valid(host):
		return
	var spark: Polygon2D = Polygon2D.new()
	spark.add_to_group("ally_projectile")
	spark.z_index = 3
	spark.position = world_pos.round()
	spark.color = MUZZLE_COL
	spark.polygon = PackedVector2Array([
		Vector2(-2.0, -2.0), Vector2(2.0, -2.0), Vector2(2.0, 2.0), Vector2(-2.0, 2.0)
	])
	host.add_child(spark)
	var st: Tween = spark.create_tween().set_parallel()
	st.tween_property(spark, "scale", Vector2(2.0, 2.0), 0.12)
	st.tween_property(spark, "modulate:a", 0.0, 0.12)
	st.chain().tween_callback(spark.queue_free)


func _check_hazard_area(area: Area2D) -> void:
	if _dead or _state == State.EVADE or _hurt_invuln > 0.0:
		return
	var source: Node2D = area.get_parent() as Node2D
	if not is_instance_valid(source) or source.get("slam_active") != true:
		return
	var raw_id: Variant = source.get("slam_id")
	var id: int = int(raw_id) if raw_id != null else -1
	if id == _last_slam_id:
		return
	_last_slam_id = id

	var raw_dmg: Variant = source.get("current_attack_damage")
	var dmg: int = int(raw_dmg) if raw_dmg != null else 18
	_hp = maxi(_hp - dmg, 0)
	_hurt_invuln = 0.45

	var offset: Vector2 = global_position - source.global_position
	var push_dir: Vector2 = offset.normalized() if offset.length() > 0.5 else Vector2.DOWN
	_knockback_vel = push_dir * 165.0

	if _flash_tween:
		_flash_tween.kill()
	visual.modulate = Color(2.8, 1.1, 0.9, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(visual, "modulate", Color.WHITE, 0.16)

	if _hp <= 0:
		_die()


func _die() -> void:
	_dead = true
	collision_mask = 0
	hurtbox.set_deferred("monitoring", false)
	ko_rumble.emit(2.6)
	_spawn_ko_burst()
	queue_free()


func _spawn_ko_burst() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var burst: Node2D = Node2D.new()
	burst.add_to_group("ally_projectile")
	burst.z_index = 3
	burst.position = global_position + Vector2(0.0, -10.0)
	host.add_child(burst)

	var sfx: AudioStreamPlayer = AudioStreamPlayer.new()
	sfx.stream = hit_sfx.stream
	sfx.volume_db = -3.0
	sfx.pitch_scale = 0.85
	burst.add_child(sfx)
	sfx.play()

	var flash: Polygon2D = Polygon2D.new()
	flash.color = MUZZLE_COL
	flash.polygon = PackedVector2Array([
		Vector2(-8.0, -8.0), Vector2(8.0, -8.0), Vector2(8.0, 8.0), Vector2(-8.0, 8.0)
	])
	burst.add_child(flash)

	var bt: Tween = burst.create_tween().set_parallel()
	bt.tween_property(flash, "scale", Vector2(2.2, 2.2), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bt.tween_property(flash, "modulate:a", 0.0, 0.22)

	for i: int in range(8):
		var puff: Polygon2D = Polygon2D.new()
		var is_spark: bool = i % 2 == 0
		puff.color = MUZZLE_COL if is_spark else (ARMOR_COL if i % 4 == 1 else JOINT_COL)
		var r: float = 2.0 if is_spark else 4.0
		puff.polygon = PackedVector2Array([
			Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)
		])
		var angle: float = (TAU / 8.0) * float(i) + 0.2
		burst.add_child(puff)
		var dist: float = 22.0 if is_spark else 14.0
		bt.tween_property(puff, "position", Vector2.from_angle(angle) * dist, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bt.tween_property(puff, "scale", Vector2(0.3, 0.3), 0.40)
		bt.tween_property(puff, "modulate:a", 0.0, 0.40)

	bt.chain().tween_interval(0.04)
	bt.chain().tween_callback(burst.queue_free)


func _draw_body() -> void:
	# Compact 20x24 flat-pixel matte-grey mass-produced Franxx facing +X.
	# Legs / boots (y: -6..0).
	body_canvas.draw_rect(Rect2(-6.0, -6.0, 5.0, 6.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(1.0, -6.0, 5.0, 6.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(-5.0, -5.0, 3.0, 4.0), JOINT_COL)
	body_canvas.draw_rect(Rect2(2.0, -5.0, 3.0, 4.0), JOINT_COL)
	body_canvas.draw_rect(Rect2(-5.0, -4.0, 3.0, 2.0), ARMOR_COL)
	body_canvas.draw_rect(Rect2(2.0, -4.0, 3.0, 2.0), ARMOR_COL)

	# Mass-produced shoulder pods & torso (x: -10..10, y: -16..-5).
	body_canvas.draw_rect(Rect2(-10.0, -15.0, 4.0, 8.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(6.0, -15.0, 4.0, 8.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(-9.0, -14.0, 2.0, 6.0), ARMOR_COL)
	body_canvas.draw_rect(Rect2(7.0, -14.0, 2.0, 6.0), ARMOR_COL)
	body_canvas.draw_rect(Rect2(-9.0, -14.0, 2.0, 1.0), ARMOR_HI)
	body_canvas.draw_rect(Rect2(7.0, -14.0, 2.0, 1.0), ARMOR_HI)

	body_canvas.draw_rect(Rect2(-6.0, -16.0, 12.0, 11.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(-5.0, -15.0, 10.0, 9.0), ARMOR_COL)
	body_canvas.draw_rect(Rect2(-5.0, -15.0, 10.0, 1.0), ARMOR_HI)
	body_canvas.draw_rect(Rect2(-4.0, -9.0, 8.0, 3.0), JOINT_COL)
	body_canvas.draw_rect(Rect2(-1.0, -13.0, 2.0, 4.0), JOINT_COL)

	# Head & dark visor (y: -24..-16).
	body_canvas.draw_rect(Rect2(-1.0, -24.0, 2.0, 2.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(-6.0, -23.0, 12.0, 8.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(-5.0, -22.0, 10.0, 6.0), ARMOR_COL)
	body_canvas.draw_rect(Rect2(-5.0, -22.0, 10.0, 1.0), ARMOR_HI)
	body_canvas.draw_rect(Rect2(-2.0, -20.0, 7.0, 2.0), JOINT_COL)

	# Compact carbine barrel extending +X.
	body_canvas.draw_rect(Rect2(4.0, -12.0, 7.0, 3.0), OUTLINE_COL)
	body_canvas.draw_rect(Rect2(5.0, -11.0, 5.0, 1.0), JOINT_COL)

	# Pale-amber muzzle flash when firing.
	if _muzzle_timer > 0.0:
		body_canvas.draw_rect(Rect2(11.0, -13.0, 5.0, 3.0), MUZZLE_COL)
		body_canvas.draw_rect(Rect2(12.0, -14.0, 3.0, 5.0), MUZZLE_COL)
		body_canvas.draw_rect(Rect2(12.0, -12.0, 2.0, 2.0), MUZZLE_CORE)
