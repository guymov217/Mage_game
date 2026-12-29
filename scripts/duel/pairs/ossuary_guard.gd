extends CharacterBody3D
## A wall bay and a walking guardian both present their actual rising
## height to incoming spells. The guard spends its blow on the downswing.
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const UP := Vector3.UP
var pair: Node
var frame: CollisionShape3D
var box: BoxShape3D
var full := Vector3.ZERO
var way := Vector3.FORWARD
var k := 1.0
var standing := 0.0
var hp := 0.0
var walks := false
var spent := false
var stride := 0.0
var wind := 0.0
var pause := 0.0
var knees := 0.0
var target: Fighter
var origin := Vector3.INF
var number := 0

# The body has a rotated collision box. The cast itself uses world axes,
# so the visible hand and its swept volume agree even on the back of a bay.
var stone_palm := Vector3.INF
var stone_socket := Vector3.INF
var stone_axis := Vector3.FORWARD
var stone_side := -1
var stone_hit := {}
var _stone_start := Vector3.INF
var _stone_finish := Vector3.INF
var _stone_cast: ShapeCast3D
var _poise := 0.0


func stone_cancel() -> void:
	wind = 0.0
	target = null
	stone_palm = Vector3.INF
	stone_hit.clear()


func stone_wind(f: Fighter, socket: Vector3, wrist: Vector3, aim: Vector3, axis: Vector3, radius: float) -> void:
	if _stone_cast == null:
		_stone_cast = ShapeCast3D.new()
		_stone_cast.enabled = false
		_stone_cast.collision_mask = MASK | VoxelPart.LAYER_BODY
		_stone_cast.shape = SphereShape3D.new()
		_stone_cast.max_results = 1
		add_child(_stone_cast)
		_stone_cast.add_exception(self)
	(_stone_cast.shape as SphereShape3D).radius = radius
	stone_hit.clear()
	stone_socket = socket
	stone_axis = axis.normalized()
	_stone_start = wrist
	_stone_finish = aim
	if f is Creature:
		# skin_at returns the edge of a section's bounding box. A bent
		# leg or a crouching toad can leave that corner completely empty.
		# Pick a living cell once, just inboard of the skin, with bounded
		# lead. The visible fist must still hit a collider on the way.
		var beast := f as Creature
		var inward := (beast.pos() - aim).limit_length(0.22)
		var key := beast._nearest(aim + inward)
		if key.x >= 0:
			var lead := (beast.torso.linear_velocity * float(pair.cfg.wind_s) * 0.8).limit_length(0.23)
			var through := beast.cell_world(key) + lead
			_stone_finish = aim + (through - aim).limit_length(0.38)
			if walks and pair.cfg.has("reach_m"):
				# A small walker swings down. Commit through a live cell
				# towards the body, not just to the top of the old box.
				var core := beast._nearest(beast.pos().lerp(aim, 0.4))
				if core.x >= 0:
					var dest := beast.cell_world(core) + lead.slide(UP)
					var origin_at := global_position + UP * k * 1.16
					_stone_finish = origin_at + (dest - origin_at).limit_length(float(pair.cfg.reach_m) * k + radius)
	stone_palm = wrist
	target = f
	wind = float(pair.cfg.wind_s)


func stone_retract(dt: float) -> void:
	if stone_palm.is_finite() and wind <= 0.0:
		stone_palm = stone_palm.move_toward(_stone_start, dt * 6.4)
		if stone_palm.is_equal_approx(_stone_start):
			stone_palm = Vector3.INF


func stone_step(dt: float) -> bool:
	wind = maxf(0.0, wind - dt)
	var progress := 1.0 - wind / float(pair.cfg.wind_s)
	var next := _stone_start.lerp(_stone_finish, smoothstep(0.34, 1.0, progress))
	var motion := next - stone_palm
	if motion.is_zero_approx():
		return wind <= 0.0
	_stone_cast.global_transform = Transform3D(Basis.IDENTITY, stone_palm)
	_stone_cast.target_position = motion
	_stone_cast.force_shapecast_update()
	if not _stone_cast.is_colliding():
		stone_palm = next
		return wind <= 0.0
	# First obstruction consumes the stroke, including a new wall,
	# a bystander or a hand raised in front of the torso.
	wind = 0.0
	stone_palm += motion * _stone_cast.get_closest_collision_safe_fraction()
	var body := _stone_cast.get_collider(0) as VoxelPart
	if not is_instance_valid(body) or not is_instance_valid(target):
		return true
	var part := body.host_part(_stone_cast.get_collider_shape(0))
	var point := _stone_cast.get_collision_point(0)
	if is_instance_valid(part) and part.fighter == target and not part.missing and not part.severed \
			and point.is_finite() and _clear(stone_socket, point):
		stone_hit = {"part":part, "at":point, "way":motion.normalized()}
	return true


## No burying a fighter inside cover. Test the finished size even though
## only the first few stones will show at birth.
func plant(cast: Node, foot: Vector3, size: Vector3, facing: Vector3, moving: bool) -> bool:
	if not foot.is_finite() or preload("res://scripts/duel/pairs/bone_hands.gd").buried(cast, foot):
		return false
	var view := Basis.looking_at(facing, UP)
	var probe := PhysicsShapeQueryParameters3D.new()
	var volume := BoxShape3D.new()
	volume.size = size * Vector3(0.99, 1.0, 0.99)
	probe.shape = volume
	probe.transform = Transform3D(view, foot + UP * (size.y * 0.5 + 0.04))
	probe.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not cast.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
		return false
	pair = cast
	full = size
	way = facing
	walks = moving
	hp = float(pair.cfg.cover_J) * k if walks else float(pair.cfg.wall_J)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = MASK | VoxelPart.LAYER_BODY
	frame = CollisionShape3D.new()
	box = BoxShape3D.new()
	frame.shape = box
	_height(0.06)
	add_child(frame)
	pair.court.add_child(self)
	global_transform = Transform3D(view, foot)
	if walks:
		set_meta(&"raised_by", pair.source.get_instance_id())
	return true


func _height(ratio: float) -> void:
	if is_equal_approx(standing, ratio):
		return
	standing = ratio
	box.size = full * Vector3(1.0, ratio, 1.0)
	frame.position = UP * (box.size.y * 0.5 + 0.035)


func gap(at: Vector3) -> float:
	return ((frame.to_local(at)).abs() - box.size * 0.5).max(Vector3.ZERO).length()


func retire() -> void:
	if spent:
		return
	spent = true
	collision_layer = 0
	collision_mask = 0
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	queue_free()
	if is_instance_valid(pair) and not pair.is_queued_for_deletion():
		pair.collapse(self)


func stumble() -> void:
	if not walks or spent or knees > 0.0:
		return
	knees = float(pair.cfg.stumble_s)
	stone_cancel()
	pair.note("stumbled")
	pair.cue("rock_knock", global_position)
	pair.splash(global_position, UP, 10, 1.8, 0.097, pair.Art.STONE)


func _clear(a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b, MASK, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _floor(next: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(next + UP * 0.25, next - UP * 0.4, MASK, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.75:
		return Vector3.INF
	return hit.position


func step(dt: float) -> void:
	if spent:
		return
	var rise := clampf(pair.age / float(pair.cfg.rise_s), 0.06, 1.0)
	knees = maxf(0.0, knees - dt)
	_height(rise * (1.0 - smoothstep(0.0, 0.21, knees) * 0.52))
	if rise < 1.0 or knees > 0.0:
		return
	var bottom := _floor(global_position)
	if not bottom.is_finite():
		retire()
		return
	if bottom.y < global_position.y - 0.03:
		move_and_collide(Vector3.DOWN * minf(global_position.y - bottom.y, dt * 2.8))
	pause = maxf(0.0, pause - dt)
	stone_retract(dt)
	if pause > 0.0:
		return
	var from := global_position + UP * k * 1.16 if walks else frame.global_position
	var reach := float(pair.cfg.reach_m) * k
	if wind > 0.0:
		if stone_step(dt):
			_swing(from, reach)
		return
	if not walks:
		_wall_touch()
		return
	var nearest := INF
	var head := Vector3.ZERO
	for f: Fighter in pair.others():
		if pair.unavailable(f):
			continue
		var at: Vector3 = pair.skin_at(f, from)
		var d := from.distance_to(at)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, pair.source, target if is_finite(nearest) else null, d, nearest) and _clear(from, at):
			nearest = d
			head = (at - from).slide(UP).normalized()
			target = f
	if nearest == INF:
		return
	if not head.is_zero_approx():
		way = head
	if target is Creature and nearest <= reach:
		# Close the last fraction of a step before committing to a
		# dodging creature. Stay mobile as it jumps. The short wait
		# is bounded so even a constantly moving foe gets a swing.
		var pace := target.torso.linear_velocity
		var fast := pace.slide(UP).length() > 0.78 or pace.y > 0.45
		if _poise < float(pair.cfg.wind_s) and (fast or nearest > 0.78 * reach):
			_poise += dt
			nearest = INF
	else:
		_poise = 0.0
	if nearest <= reach:
		_poise = 0.0
		var side := way.cross(UP)
		var shoulder := global_position + (side * 0.581 + UP * 1.749) * k
		var wrist := shoulder + (UP * 0.24 - way * 0.10) * k
		stone_wind(target, shoulder, wrist, pair.skin_at(target, from), way, 0.211 * k)
		pair.cue("rock_roll", from)
		pair.note("windup")
		return
	var next := _floor(global_position + way * float(pair.cfg.walk_mps) * dt)
	if not next.is_finite():
		return
	var old := global_position
	move_and_collide(next - global_position)
	stride += old.distance_to(global_position) * 5.8


func _swing(from: Vector3, reach: float) -> void:
	pause = float(pair.cfg.retry_s)
	var f: Fighter = target if is_instance_valid(target) else null
	target = null
	if is_instance_valid(f) and not pair.unavailable(f) and not stone_hit.is_empty() \
			and _clear(from, stone_hit.at) and pair.slam(f, stone_hit.part, stone_hit.at, stone_hit.way):
		pair.note("fist" if walks else "ribs", f)
		return
	pair.note("miss")
	if walks:
		pair.splash(global_position + way * reach, UP, 9, 2.8, 0.086, pair.Art.STONE)
		pair.cue("rock_knock", global_position)


func _wall_touch() -> void:
	var from := frame.global_position
	for f: Fighter in pair.others():
		if pair.unavailable(f):
			continue
		var at: Vector3 = pair.skin_at(f, from)
		if gap(at) > float(pair.cfg.touch_m) or not _clear(from, at):
			continue
		var dir := way if (at - from).dot(way) >= 0.0 else -way
		var side := dir.cross(UP)
		var across := clampf((at - from).dot(side), -full.x * 0.30, full.x * 0.30)
		var point := from + side * across + dir * full.z * 0.49
		point.y = clampf(at.y, global_position.y + 0.24, global_position.y + full.y - 0.16)
		stone_wind(f, point, point + UP * 0.18 - dir * 0.08, at, dir, 0.103)
		pair.note("rib_windup", f)
		pair.cue("bone_click", point)
		return
