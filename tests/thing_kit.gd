extends RefCounted
## Who sees whom past a map's special thing at the start (test_thing_cactus and its like): how much of a foe its solids leave to
## be seen, from a seat's own eye and from its own camera. Nothing else in the room counts.
const ONLY := 1 << 29


## The thing's solids answer these rays, nothing else does.
static func mark(thing: Node3D, on := true) -> void:
	for b: Breakable in thing.shells:
		b.collision_layer = b.collision_layer | ONLY if on else b.collision_layer & ~ONLY


## The share of `foe` that `at` sees: five points on every part of him. `thick`: so far its look stands out of its solids (needles).
static func share(at: Vector3, foe: Fighter, thick := 0.0) -> float:
	var space := foe.get_world_3d().direct_space_state
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	(ball.shape as SphereShape3D).radius = maxf(thick, 0.001)
	ball.collision_mask = ONLY
	ball.transform.origin = at
	var n := 0
	var free_ := 0
	for q: VoxelPart in foe.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		for c: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			n += 1
			var p := q.global_transform * Vector3(q.half_ext.x * c.x * 0.8, q.half_ext.y * c.y * 0.8, 0)
			ball.motion = p - at
			if space.cast_motion(ball)[1] >= 1.0:
				free_ += 1
	return float(free_) / maxi(1, n)


## Every seat and every foe of it: [who, whom, share from the eye, share from the camera].
static func views(m: DuelMatch, thick := 0.0) -> Array:
	var out := []
	for w: Wizard in m.court.wizards:
		var cam: MagisterCam = m.cams[w.slot]
		var eye: Vector3 = (w.f.by_name.head as VoxelPart).global_position
		for foe: Wizard in m.court.wizards:
			if foe != w:
				cam.place(0.0)
				out.append([w.slot, foe.slot, share(eye, foe.f, thick), share(cam.global_position, foe.f, thick)])
	return out


static func least(rows: Array) -> float:
	return rows.reduce(func(a: float, r: Array) -> float: return minf(a, minf(r[2], r[3])), 1.0)


## Who passes through solids of a map's thing now: {slot: [which solid, how often it is written down in his trunk's list]}. Nobody, once it is over.
static func let_through(m: DuelMatch) -> Dictionary:
	var out := {}
	for w: Wizard in m.court.wizards:
		for q: Variant in w.f.parts:
			if not is_instance_valid(q):
				continue
			for thing: Node3D in m.court.things.things:
				for i in thing.shells.size():
					var n := (q as VoxelPart).get_collision_exceptions().count(thing.shells[i])
					if n > 0:
						var row: Dictionary = out.get_or_add(w.slot, {})
						row[i] = maxi(n, row.get(i, 0))
	return out
