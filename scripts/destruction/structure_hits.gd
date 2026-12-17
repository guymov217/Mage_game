class_name StructureHits
extends RefCounted
## Spell area hits on structure (docs/tech/destruction.md section 14): a HitEvent with radius_m > 0 (Burst, Nova, a
## blast payload, a Rune going off) finds the Breakables in its sphere (a shape query on the world layer, at most
## structure.area_max, by distance then pid); each takes J = P (1 - d/r)^1.5 at the point of its solid nearest the centre
## (as SpellHits.area does for a wizard's parts), nothing under Breakable.J_MIN. Floor tiles take it only within the
## crater radius (spell.blast_crater_m: a + b P; a crater is one tile deep, the bedrock never breaks). The academy ward
## cuts it: nothing behind a ward plane (a ray from the centre, the ward's layer only) is reached, and the ward itself is
## never a Breakable. The blows go through HitQueue's Breakable lane (structure.hits_per_tick a step, nearest first).
## Loose rubble in the sphere is pushed (a heap gives the piece back first: Debris.take).
## Returns what it reached: [{b, at, J, d}] (tests).

static func area(ev: HitEvent, world: World3D) -> Array:
	var out := []
	var r := ev.radius_m
	if r <= 0.0 or world == null:
		return out
	var P := ev.momentum()
	var space := world.direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis(), ev.point)
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.collide_with_areas = false
	var hits := space.intersect_shape(q, Tuning.i("structure.area_max") * 2)
	var cl: Array = Tuning.arr("spell.blast_crater_m")
	var crater_r := float(cl[0]) + float(cl[1]) * P
	var seen := {}
	var cands := []
	var ward_hit := false
	for h: Dictionary in hits:
		var b = h.collider
		if b is AcademyWard and not ward_hit:
			# The ward is struck (never broken): its ripple where the blast meets it.
			ward_hit = true
			(b as AcademyWard).touched((b as AcademyWard).nearest(ev.point), clampf(P / Tuning.f("ward.full_power_Ns"), 0.2, 1.0))
			continue
		if not (b is Breakable) or seen.has(b) or (b as Breakable).broken:
			continue
		seen[b] = true
		var br := b as Breakable
		var at := _nearest(br, ev.point)
		var d := at.distance_to(ev.point)
		var rr := minf(r, crater_r) if br.family == "tile" else r
		if d > rr:
			continue
		cands.append({"b": br, "at": at, "d": d, "rr": rr})
	cands.sort_custom(func(a, b): return float(a.d) < float(b.d) or (float(a.d) == float(b.d) and (a.b as Breakable).pid < (b.b as Breakable).pid))
	cands = cands.slice(0, Tuning.i("structure.area_max"))
	for c: Dictionary in cands:
		var at: Vector3 = c.at
		if _warded(space, ev.point, at):
			continue
		var J := P * pow(1.0 - float(c.d) / float(c.rr), 1.5)
		if J < Breakable.J_MIN:
			continue
		var dir := (at - ev.point)
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.DOWN
		out.append({"b": c.b, "at": at, "J": J, "d": c.d})
		if HitQueue.current != null and is_instance_valid(HitQueue.current):
			HitQueue.current.push_prop(c.b, at, J, dir, float(c.d))
		else:
			(c.b as Breakable).struck(at, J, dir)
	_push_rubble(space, ev, P)
	return out


## The point of `b`'s solid box nearest `p` (world).
static func _nearest(b: Breakable, p: Vector3) -> Vector3:
	var lp := b.to_local(p)
	var bx := b.local_box
	if bx.size == Vector3.ZERO:
		return b.global_position
	var q := lp.clamp(bx.position, bx.end)
	return b.to_global(q)


## A ward plane between the blast and the point (the ward's layer only).
static func _warded(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var rq := PhysicsRayQueryParameters3D.create(from, to)
	rq.collision_mask = SpellLayers.LAYER_WARD
	rq.collide_with_areas = false
	return not space.intersect_ray(rq).is_empty()


## Loose rubble in the sphere is pushed away from the centre (fixed pieces woken; a heap's piece taken out first).
static func _push_rubble(space: PhysicsDirectSpaceState3D, ev: HitEvent, P: float) -> void:
	var sph := SphereShape3D.new()
	sph.radius = ev.radius_m
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.transform = Transform3D(Basis(), ev.point)
	q.collision_mask = Breakable.LAYER_RUBBLE
	var hits := space.intersect_shape(q, Tuning.i("structure.area_max"))
	var bodies := []
	for h: Dictionary in hits:
		var c = h.collider
		if c is StaticBody3D and (c as Node).is_in_group("heaps") and Debris.current != null:
			var hp := c as StaticBody3D
			var owner_id := hp.shape_find_owner(int(h.shape))
			var cs = hp.shape_owner_get_owner(owner_id)
			var idx := Debris.member_of(hp, cs)
			if idx >= 0:
				var p := Debris.current.take(hp, idx)
				if p != null:
					bodies.append(p)
		elif c is RigidBody3D and not bodies.has(c):
			bodies.append(c)
	bodies.sort_custom(func(a, b): return (a as Node3D).global_position.distance_to(ev.point) < (b as Node3D).global_position.distance_to(ev.point))
	for rb: RigidBody3D in bodies:
		if not is_instance_valid(rb):
			continue
		var d := rb.global_position.distance_to(ev.point)
		if d > ev.radius_m:
			continue
		var J := P * pow(1.0 - d / ev.radius_m, 1.5)
		if J < Breakable.J_MIN:
			continue
		var dir := (rb.global_position - ev.point)
		dir = (dir.normalized() if dir.length() > 0.01 else Vector3.UP) + Vector3(0, 0.3, 0)
		if rb.freeze:
			rb.freeze = false
			if rb is Breakable.Piece:
				(rb as Breakable.Piece).still = 0.0
				(rb as Breakable.Piece).age = 0.0
				rb.set_physics_process(true)
			if Debris.current != null:
				Debris.current.live.append(rb)
		rb.apply_central_impulse(dir.normalized() * minf(J, rb.mass * 6.0))
