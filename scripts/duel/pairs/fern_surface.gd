extends RefCounted
## Project each vein back onto the struck body's collision surface.
## Sampling stops at armour, air or another body, never through the back.
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const UP := Vector3.UP


static func covered(f: Fighter, p: VoxelPart, at: Vector3, radius: float) -> bool:
	if f is Creature or not p.has_meta(&"armor"):
		return false
	for row: Array in f._armor_near(p, p.to_local(at), radius):
		if not Fighter._cosmetic(row[0].get("id", "")):
			return true
	return false


static func _tip(c: Node, f: Fighter, part: VoxelPart, at: Vector3, out: Vector3) -> Dictionary:
	# A creature's own voxel is authoritative. Never search for a second
	# exposed section behind a creature's armour or a puzzle weak point.
	if f is Creature:
		var on := Lodged.new(f, part, at, out)
		if on.holds() and on.part == part and on.at().distance_to(at) < 0.18:
			return {"part": part, "at": on.at(), "out": out}
		return {}
	var q := PhysicsRayQueryParameters3D.create(at + out * 0.19, at - out * 0.19, SolidPieces.mask())
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var p := hit.collider as VoxelPart
	if p == null or p.fighter != f:
		return {}
	p = p.host_part(int(hit.get("shape", -1)))
	if p.missing or p.severed:
		return {}
	if covered(f, p, hit.position, float(c.cfg.plate_m)):
		c.note("plate", hit.position)
		return {}
	return {"part": p, "at": hit.position, "out": hit.normal}


static func pattern(c: Node, f: Fighter, part: VoxelPart, at: Vector3, out: Vector3, scale: float, beat: int) -> Array:
	var rows := []
	if covered(f, part, at, float(c.cfg.plate_m)):
		c.note("plate", at)
		return rows
	var up := UP.slide(out)
	if up.length_squared() < 0.015:
		up = Vector3.RIGHT.slide(out)
	up = up.normalized()
	var side := up.cross(out).normalized()
	var radius := Tuning.f("combo.fernmark.spread_m") * scale
	var n := Tuning.i("combo.fernmark.branches")
	var held: bool = c.spec.form == "beam"
	for i in n:
		# A held ray grows from the stem outwards, one pair of pinnae at a time.
		if held and i % int(c.cfg.beam_beats) != beat:
			continue
		var turn := 0.0
		if i > 0:
			turn = (1.0 if i % 2 else -1.0) * (0.79 + 0.53 * floorf((i - 1) / 2.0))
		var tip := up * cos(turn) + side * sin(turn)
		if c.spec.form != "rune" and at.y > f.torso.global_position.y + 0.11:
			tip = -tip
		var end := at
		var target := part
		var normal := out
		var distance := radius * (1.0 if i == 0 else 0.79)
		var steps := clampi(ceili(distance / 0.055), 1, 7)
		for j in range(1, steps + 1):
			var sample := _tip(c, f, part, at + tip * distance * float(j) / steps, out)
			if sample.is_empty() or end.distance_to(sample.at) > 0.14:
				break
			target = sample.part
			end = sample.at
			normal = sample.out
		# The entry itself can be on a tiny finger. Do not invent a
		# detached pattern if there is no surface for this branch.
		if end.distance_to(at) < 0.018:
			continue
		rows.append({"root": Lodged.new(f, part, at, out), "tip": Lodged.new(f, target, end, normal),
			"index": i, "born": c.age, "due": c.age + float(c.cfg.run_s) * (0.18 + 0.8 * i / maxi(1, n - 1)),
			"spent": false, "f": f})
	return rows
