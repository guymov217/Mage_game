extends RefCounted
## The split rides the actual part. Spread starts at the lips, never as a point fire
## on bare skin. Quenching or pulling the hem off cannot undo a cauterized wound.
const CHAR := Color("361815")


static func hand(f: Fighter, at: Vector3) -> VoxelPart:
	var nearest: VoxelPart
	var gap := INF
	for key: String in ["forearmL", "forearmR"]:
		var p: VoxelPart = f.by_name.get(key)
		if is_instance_valid(p) and not p.missing and not p.severed and p.hp > 0.0:
			var d := p.global_position.distance_squared_to(at)
			if d < gap:
				gap = d
				nearest = p
	return nearest


static func open(p: VoxelPart, h: HitEvent, cfg: Dictionary, cold: bool) -> Dictionary:
	var inv := p.global_basis.inverse()
	var edge := SpellHits.edge_of(h)
	var len := minf(edge.length() * 0.5, p.half_ext.length())
	var a := p.to_local(h.point).clamp(-p.half_ext, p.half_ext)
	return {"p": p, "a": a, "edge": (inv * edge).normalized(), "out": (inv * h.normal).normalized(),
		"len": len, "rim": float(cfg.rim_m), "t": 0.0, "seed": 0, "hold": 0.0, "cold": cold, "lit": false}


static func live(s: Dictionary) -> bool:
	return is_instance_valid(s.p) and not s.p.missing and not s.p.severed and s.p.is_inside_tree() and is_instance_valid(s.p.fighter)


static func place(s: Dictionary) -> Vector3:
	return s.p.to_global(s.a)


## A thin stripe on living cells of the two exposed lips. Leave deeper tissue, the
## far side of the limb and voxels of a different colour outside the cut alone.
static func char_edge(s: Dictionary) -> void:
	var p: VoxelPart = s.p
	var edge: Vector3 = s.edge
	var half_len := float(s.len)
	var r := float(s.rim)
	var changed := []
	for i in p.voxels_within(s.a, half_len + r):
		var delta := p.local_of(i) - (s.a as Vector3)
		if absf(delta.dot(edge)) > half_len or absf(delta.dot(s.out)) > r:
			continue
		if delta.slide(edge).length_squared() <= r * r:
			p.colors[i] = p.colors[i].lerp(CHAR, 0.78)
			changed.append(i)
	if not changed.is_empty():
		p.refresh_colors(changed)


static func quench(s: Dictionary) -> void:
	s.cold = true
	if not s.p.fighter is Creature:
		ClothLayer.douse(s.p)


static func step(s: Dictionary, cfg: Dictionary, dt: float, power: float) -> bool:
	s.t += dt
	var p: VoxelPart = s.p
	var f: Fighter = p.fighter
	if s.cold or f is Creature or float(s.t) > float(cfg.fire_s):
		return false
	var at := place(s)
	var edge: Vector3 = p.global_basis * s.edge
	var lip: Vector3 = edge.cross(p.global_basis * s.out).normalized() * float(s.rim)
	# Keep the spacing below the width of the fire front. Wet/open cells cannot
	# catch, and the fire gets no second chance at them later in the sweep.
	var steps := maxi(2, ceili(float(s.len) / float(cfg.rim_m)))
	while int(s.seed) <= steps and float(s.t) >= float(cfg.run_s) * float(s.seed) / steps:
		var reach := float(s.len) * float(s.seed) / steps
		for sign_ in [-1.0, 1.0]:
			var along: Vector3 = (edge * reach + lip) * float(sign_)
			if power > 0.0 and ClothLayer.ignite(f, p, at + along, power * float(cfg.heat)):
				s.lit = true
		s.seed += 1
	if not s.lit:
		return false
	# One free arm, Ward held, feet still for a beat. A moving guard does not tear.
	var guard := DuelWard.of_fighter(f)
	if guard == null or not guard.up or f.torso.linear_velocity.slide(Vector3.UP).length() > float(cfg.still_mps) or hand(f, at) == null:
		s.hold = 0.0
		return false
	s.hold += dt
	if float(s.hold) < float(cfg.tear_s):
		return false
	var span := edge * float(s.len)
	ClothLayer.sweep(f, at - span, at + span, float(s.rim), "cut", 0.0, lip * 2.0)
	quench(s)
	return true
