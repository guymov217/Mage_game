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


## No burying a fighter inside cover. Test the finished size even though
## only the first few stones will show at birth.
func plant(cast: Node, foot: Vector3, size: Vector3, facing: Vector3, moving: bool) -> bool:
	if not foot.is_finite():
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
	wind = 0.0
	target = null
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
	if not walks:
		_wall_touch()
		return
	pause = maxf(0.0, pause - dt)
	if pause > 0.0:
		return
	var from := global_position + UP * k * 1.16
	var reach := float(pair.cfg.reach_m) * k
	if wind > 0.0:
		wind = maxf(0.0, wind - dt)
		if wind <= 0.0:
			_swing(from, reach)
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
	if nearest <= reach:
		wind = float(pair.cfg.wind_s)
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
	if is_instance_valid(target) and not pair.unavailable(target):
		var at: Vector3 = pair.skin_at(target, from)
		var ahead := (at - from).slide(UP)
		if from.distance_to(at) <= reach + 0.16 and ahead.angle_to(way) < 0.76 and _clear(from, at):
			var p: VoxelPart = pair.brushes(target, from, reach + 0.34)
			if p != null and pair.slam(target, p, p.global_position, way):
				pair.note("fist", target)
				return
	pair.note("miss")
	pair.splash(global_position + way * reach, UP, 9, 2.8, 0.086, pair.Art.STONE)
	pair.cue("rock_knock", global_position)


func _wall_touch() -> void:
	for f: Fighter in pair.others():
		if pair.unavailable(f):
			continue
		var from := frame.global_position
		var at: Vector3 = pair.skin_at(f, from)
		if gap(at) > float(pair.cfg.touch_m) or not _clear(from, at):
			continue
		var p: VoxelPart = pair.brushes(f, from, 1.7)
		var dir := way if (at - from).dot(way) >= 0.0 else -way
		if p != null and pair.slam(f, p, p.global_position, dir):
			pair.note("ribs", f)
