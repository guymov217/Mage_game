extends RefCounted
## Only a wet part, a wet patch of cloth or intact iron can close the circuit.
## The closest point is measured against the *clipped* blade sweep.
const Sink := preload("res://scripts/duel/pairs/ground_arc.gd")
const Pulse := preload("res://scripts/duel/pairs/pulse_arc.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func _nearest(a: Vector3, b: Vector3, target: Vector3) -> Vector3:
	if a.distance_squared_to(b) < 0.000001:
		return a
	return Geometry3D.get_closest_point_to_segment(target, a, b)


static func _offer(c: Node, best: Dictionary, a: Vector3, b: Vector3, r: float, f: Fighter, p: VoxelPart, at: Vector3, kind: String) -> void:
	var u := Sink.entry(a, b, at, r)
	if not is_finite(u) or u > float(best.get("fraction", INF)):
		return
	var start := a.lerp(b, u)
	var gap := start.distance_squared_to(at)
	if u == float(best.get("fraction", INF)) and gap >= float(best.gap):
		return
	if not c.sees(start, at):
		return
	best.merge({"fraction": u, "gap": gap, "start": start, "at": at, "f": f, "part": p, "kind": kind}, true)


static func nearest(c: Node, f: Fighter, a: Vector3, b: Vector3, r: float, only: VoxelPart = null) -> Dictionary:
	var best := {}
	if not f.alive or DuelDodge.passing(f):
		return best
	var shins := RuneTrap.shins_of(f) if not f is Creature and not f.in_air() else []
	var wet_floor := false
	for shin: VoxelPart in shins:
		if c.home.soaked(shin.global_position.slide(Vector3.UP)):
			wet_floor = true
			break
	var threshold := float(c.cfg.wet_k)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or (only != null and only != p):
			continue
		var near := _nearest(a, b, p.global_position)
		if near.distance_to(p.global_position) > r + p.half_ext.length() + 0.21:
			continue
		var lp := p.to_local(near)
		var skin := lp.clamp(-p.half_ext, p.half_ext)
		if (wet_floor and p in shins) or (is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) > threshold):
			_offer(c, best, a, b, r, f, p, p.to_global(skin), "wet")
		var cloth := ClothLayer.surface(p, false) if not f is Creature and ClothLayer.on() else null
		if cloth != null:
			var cell := cloth.lay.nearest(skin, 0.12)
			if cell >= 0 and not cloth.opened(cell) and cloth.wet_of(cell) > threshold:
				_offer(c, best, a, b, r, f, p, p.to_global(cloth.lay.pos[cell]), "cloth")
		for plate: Dictionary in p.get_meta(&"armor", []):
			if plate.mat not in Pulse.METALS or Fighter._cosmetic(plate.get("id", "")):
				continue
			for i in plate.pts.size():
				if plate.on[i]:
					_offer(c, best, a, b, r, f, p, p.to_global(plate.pts[i]), "metal")
	return best


static func wetness(c: Node, f: Fighter) -> float:
	var weight := 0.0
	if is_instance_valid(Matter.current):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed:
				weight += float(Matter.current.read(p).wet)
	if not f is Creature and ClothLayer.on():
		weight += ClothLayer.soak_k(f)
	if not f.in_air():
		for sole: Vector3 in Growth.feet(f):
			if c.home.soaked(sole):
				weight += 0.5
				break
	return weight
