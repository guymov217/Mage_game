extends RefCounted
## The actual thickness of each piece follows its visible ice. A melted
## panel leaves a real gap for walking, shooting and other people's rays.
const UP := Vector3.UP
var panels := []
var _next := 0.0


func _plant(c: Node, at: Vector3, w: float, tall: float, post: bool) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	b.set_meta(&"pair_ice", true)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	c.add_child(b)
	var row := {"body": b, "shape": shape, "base": at, "w": w, "h": tall, "post": post}
	_grow(c, row)
	panels.append(row)


func line(c: Node) -> void:
	var n := int(c.cfg.wall_n)
	var mid: Vector3 = c.spot_ahead()
	if not mid.is_finite():
		return
	var w := 2.0 * float(c.spec.radius_m) / (n - 1)
	var feet: Array = c.row(n, c.spec.radius_m)
	feet = feet.filter(func(p): return c.sees(mid + UP * 0.26, p + UP * 0.26))
	for at: Vector3 in feet:
		_plant(c, at, w, float(c.cfg.wall_tall_m), false)
	c.cue("ice_grow", mid)
	c.home.scar.mark(mid, 0.54, "frost")


func spire(c: Node) -> void:
	var mid: Vector3 = c.spot_ahead()
	if mid.is_finite():
		_plant(c, mid, 0.65, float(c.cfg.spire_tall_m), true)
		c.cue("ice_grow", mid)
		c.home.scar.mark(mid, 0.69, "frost")


func _grow(c: Node, row: Dictionary) -> void:
	var t := clampf(float(c.age) / float(c.cfg.thick_s), 0.0, 1.0)
	var size: float = c.scale_at(t * float(c.cfg.grow_range_m))
	var tall := float(row.h) * (0.34 + 0.66 * size * 0.5)
	var thick := size * (0.29 if row.post else 0.16)
	var w := thick if row.post else float(row.w)
	row.size = Vector3(w, tall, thick)
	row.shape.size = row.size
	row.scale = size
	row.at = row.base + UP * tall * 0.5
	row.body.global_transform = Transform3D(Basis.looking_at(c.flat_aim(), UP), row.at)


func _remove(row: Dictionary) -> void:
	if is_instance_valid(row.body):
		row.body.collision_layer = 0
		row.body.queue_free()
	panels.erase(row)


func clear() -> void:
	for row: Dictionary in panels.duplicate():
		_remove(row)


func melt(c: Node, at: Vector3, r: float) -> void:
	for row: Dictionary in panels.duplicate():
		var p: Vector3 = row.body.to_local(at)
		var half := (row.size as Vector3) * 0.5
		if p.distance_to(p.clamp(-half, half)) <= r:
			_remove(row)
			c.shards(row.at)
			c.note("gap", row.at)


func step(c: Node, _dt: float) -> void:
	if c.age >= c.spec.duration_s:
		clear()
		return
	if c.age < _next:
		return
	_next = float(c.age) + 0.042
	for row: Dictionary in panels:
		if float(c.age) <= float(c.cfg.thick_s) + 0.07:
			_grow(c, row)
		for f: Fighter in c.others():
			if c.struck.has(f.get_instance_id()) or DuelDodge.passing(f):
				continue
			if row.post:
				_base(c, row, f)
			else:
				_side(c, row, f)


func _clear(c: Node, row: Dictionary, at: Vector3, from: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, at, c.MASK)
	ray.exclude = [row.body.get_rid()]
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _base(c: Node, row: Dictionary, f: Fighter) -> void:
	var reach := float(c.cfg.spire_m) * float(row.scale) * 0.5
	if f.in_air() or c.flat_gap(f, row.base) > reach:
		return
	var p: VoxelPart = c.leg(f)
	if p == null or not _clear(c, row, p.global_position, row.base + UP * 0.14):
		return
	# A spur runs out along the stone and grows up through the hem.
	var foot: Vector3 = c.ground(p.global_position, 1.0)
	if not foot.is_finite() or absf(foot.y - float(row.base.y)) > 0.37:
		return
	var at := p.global_position + UP * p.half_ext.y * 0.42
	c.tips.append({"a": foot, "b": at + UP * 0.57, "size": row.scale, "born": c.age})
	c._stab(f, p, at, UP, row.scale, 1.0, true)


func _side(c: Node, row: Dictionary, f: Fighter) -> void:
	var mid: Vector3 = row.at
	var at: Vector3 = c.skin_at(f, mid)
	var local: Vector3 = row.body.to_local(at)
	if absf(local.x) > float(row.w) * 0.5 or absf(local.z) > float(c.cfg.wall_touch_m) or absf(local.y) > float(row.size.y) * 0.5:
		return
	var way: Vector3 = c.flat_aim()
	if way.dot(f.torso.global_position - mid) < 0.0:
		way = -way
	if not _clear(c, row, at, mid + way * 0.11):
		return
	var p: VoxelPart = c.brushes(f, at, 0.32) if f is Creature else f.torso
	if p != null:
		c._stab(f, p, at, way, row.scale, 1.0)
