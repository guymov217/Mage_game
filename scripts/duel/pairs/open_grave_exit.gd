extends RefCounted
## A portal is offered only to an exit the whole ragdoll can occupy.
## Preview and passage run the same clearance checks on the same spot.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const SOLID := WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE


## (past_loose: the broken stones that lie about on the floor are looked through, the floor under them is what counts.)
static func _floor(c: Node, point: Vector3, past_loose := false) -> Vector3:
	var ward: Variant = c.court.ward
	if ward != null and (point.x < ward.x0 + 0.22 or point.x > ward.x1 - 0.22 or point.z < ward.z0 + 0.22 or point.z > ward.z1 - 0.22):
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(point + UP * 0.3, point - UP * 0.42, WORLD)
	query.hit_from_inside = true
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(query)
	for n in 8:
		if not past_loose or hit.is_empty() or not hit.collider is RigidBody3D or (hit.collider as RigidBody3D).freeze:
			break
		query.exclude += [hit.rid]
		hit = c.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.8:
		return Vector3.INF
	var lake: Node = c.court.get_node_or_null("LakeIce")
	if lake != null and not lake.frozen(lake.cell_at(point)):
		return Vector3.INF
	var b := hit.collider as Breakable
	if b != null and b.family != "tile" and b.get_meta("tag", "") != "floor":
		return Vector3.INF
	return hit.position


static func _stand(c: Node, foot: Vector3) -> bool:
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var p := _floor(c, foot + offset * 0.53)
		if not p.is_finite() or absf(foot.y - p.y) > 0.16:
			return false
	return true


static func limbs(f: Fighter) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			out.append(p)
	if not f is Creature:
		for hand in f.weapons:
			var w: Variant = f.weapons[hand]
			if is_instance_valid(w) and w.holder == f and w not in out:
				out.append(w)
	return out


static func clear(c: Node, f: Fighter, base: Vector3, to: Vector3, rise: float) -> bool:
	if not _stand(c, base) or not _stand(c, to):
		return false
	var centre := f.torso.global_position
	var skip: Array[RID] = []
	var ext := Vector3(0.39, 1.92, 0.39)
	for item: RigidBody3D in limbs(f):
		if item.freeze:
			return false
		skip.append(item.get_rid())
		var half: Vector3 = item.half_ext if item is VoxelPart else Vector3.ONE * 0.12
		var b := item.global_basis
		var span := b.x.abs() * half.x + b.y.abs() * half.y + b.z.abs() * half.z
		var off := (item.global_position - centre).abs()
		off.y = item.global_position.y - base.y
		ext = ext.max(off + span)
	if f.air != null:
		ext = f.air.room(ext, centre.y - base.y).max(Vector3(0.39, 1.92, 0.39))
	# A great creature with no room through the threshold is not dragged.
	if ext.x > 1.67 or ext.z > 1.67 or ext.y > 2.93:
		return false
	var box := BoxShape3D.new()
	box.size = Vector3(2.0 * ext.x + 0.08, ext.y + rise + 0.07, 2.0 * ext.z + 0.08)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.exclude = skip
	q.collision_mask = SOLID
	q.transform = Transform3D(Basis.IDENTITY, to + UP * (box.size.y * 0.5 + 0.083))
	return c.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


static func opens(c: Node, f: Fighter, base: Vector3) -> Dictionary:
	var bone := Hands.nearest(c, base, float(c.cfg.reach_m))
	if bone.is_empty():
		var h := float(c.by_size("drop_m"))
		return {"at": base, "rise": h, "bone": {}} if clear(c, f, base, base, h) else {}
	var here: Vector3 = bone.at
	var normal := (base - here).slide(UP).normalized()
	if normal.is_zero_approx():
		normal = c.flat_aim()
	for i in [0, 1, -1, 2, -2, 3, -3, 4]:
		var off := normal.rotated(UP, float(i) * TAU / 8.0) * float(c.cfg.exit_offset_m)
		var p := _floor(c, Vector3(here.x, base.y, here.z) + off)
		if not p.is_finite() or p.distance_to(base) < 1.62 or p.distance_to(base) > float(c.cfg.reach_m):
			continue
		if c.sees(here + UP * 0.1, p + UP * 0.27) and clear(c, f, base, p, 0.12):
			return {"at": p, "rise": 0.12, "bone": bone}
	return {}


static func available(c: Node, g: Dictionary) -> bool:
	var f: Fighter = g.f
	var base: Vector3 = c.ground(f.torso.global_position)
	if not base.is_finite() or absf(base.y - g.base.y) > 0.16:
		return false
	if not g.bone.is_empty():
		var p := Hands.position(g.bone)
		if not p.is_finite() or p.distance_to(g.bone.at) > float(c.cfg.anchor_shift_m):
			return false
		if not c.sees(p + UP * 0.1, g.to + UP * 0.27):
			return false
	return clear(c, f, base, g.to, float(g.rise))


## Translate only attached limbs and the held wand. The entry and exit
## play on the floor. No physics body ever intersects the floor plane.
static func move(c: Node, g: Dictionary) -> void:
	var f: Fighter = g.f
	var center := f.torso.global_position
	var offset := Vector3(g.to.x - center.x, g.to.y - g.base.y + g.rise, g.to.z - center.z)
	var speed := f.torso.linear_velocity
	var dy := -0.36 if g.bone.is_empty() else float(c.cfg.exit_mps)
	var change := -speed.limit_length(4.5) + UP * dy
	for body: RigidBody3D in limbs(f):
		var v := body.linear_velocity
		var spin := body.angular_velocity
		body.global_position += offset
		body.linear_velocity = v + change
		body.angular_velocity = spin
		body.snap_drawing()
	if not f is Creature:
		for ft in f.feet.values():
			if ft != null:
				for key in ["from", "anchor", "land"]:
					ft[key] += offset
		if g.bone.is_empty():
			f.jump_t = maxf(f.jump_t, 0.2)
