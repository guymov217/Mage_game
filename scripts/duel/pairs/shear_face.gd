extends RefCounted
## Only the front surface of a body can catch a sliver. The cone fixes its
## lines as the pressure front arrives. The defender can move out of them.
const UP := Vector3.UP
const STEEL := ["iron", "bronze", "gold", "steel", "metal"]
const LINES := [Vector2(-0.065, 0.08), Vector2(0.08, -0.076), Vector2(-0.145, -0.19),
	Vector2(0.15, 0.13), Vector2(-0.226, 0.061), Vector2(0.224, -0.24)]


static func shown(width: Vector3, front: Vector3, direction: Vector3, high: float) -> float:
	var flat := direction.slide(UP).normalized()
	if flat.is_zero_approx():
		return 1.0
	var face := absf(front.dot(flat))
	var side := absf(width.dot(flat))
	var area := 0.52 + 0.48 * clampf(face - 0.15 * side, 0.0, 1.0)
	return area * clampf(high / 1.48, 0.53, 1.0)


static func exposure(f: Fighter, direction: Vector3) -> float:
	if f is Creature or not is_instance_valid(f.head):
		return 1.0
	var low := f.torso.global_position.y
	for foot: Vector3 in RuneTrap.feet_of(f):
		low = minf(low, foot.y)
	var h := (f.head.global_position.y - low) / maxf(f.S, 0.1)
	return shown(f.torso.global_basis.x, f.torso.global_basis.z, direction, h)


static func plate(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, reach: float) -> bool:
	if not p.has_meta(&"armor"):
		return false
	var lp := p.to_local(at)
	var ld := p.global_basis.inverse() * way
	for row: Array in f._armor_near(p, lp, reach):
		var armor: Dictionary = row[0]
		var offset: Vector3 = armor.pts[row[1]] - lp
		if armor.mat in STEEL and offset.dot(ld) <= 0.035:
			if armor.has("anvil") and (armor.anvil as Dictionary).has(row[1]):
				return false
			return true
	return false


static func through(c: Node, a: Vector3, b: Vector3, f: Fighter) -> Dictionary:
	var way := a.direction_to(b)
	var ray := PhysicsRayQueryParameters3D.create(a, b + way * 0.12, SolidPieces.mask(), c.home.room.own_rids(c.source.slot))
	ray.hit_from_inside = true
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return {}
	var p := hit.collider as VoxelPart
	if p == null or p.fighter != f or p.severed or p.missing:
		return {}
	return {"p": p, "at": hit.position, "way": way}


## A real sweep along surviving brim cells, not a random knock-off.
static func brim(c: Node, f: Fighter, eye: Vector3, g: Dictionary) -> void:
	if f is Creature or not ClothLayer.on() or not is_instance_valid(f.head) or f.head.severed:
		return
	var hat := ClothLayer.hat_surface(f)
	if hat == null or hat.hat.flown:
		return
	var layout := hat.lay
	var local := hat.mi.to_local(eye)
	var r := INF
	var at := Vector3.INF
	for i in layout.n:
		if ClothLayout.region(layout.cl[i]) != ClothLayout.R_HAT_BRIM or hat.opened(i):
			continue
		var ds := local.distance_squared_to(layout.pos[i])
		if ds < r:
			r = ds
			at = hat.mi.to_global(layout.pos[i])
	if not at.is_finite() or not c.sees(eye, at):
		return
	if not g.is_empty() and not within(g, at):
		return
	var way := eye.direction_to(at)
	var edge := way.cross(UP).normalized() * 0.145
	var n := ClothLayer.sweep(f, at - way * 0.11, at + way * 0.037, float(c.cfg.brim_m), "cut", 0.0, edge)
	if n > 0:
		c.note("brim", n)
		c.floss(at, way)


static func within(g: Dictionary, at: Vector3) -> bool:
	var d: Vector3 = at - g.from
	if g.ring:
		return d.slide(UP).length() <= float(g.far) and absf(d.y) <= 1.5
	return d.length() <= float(g.far) and (d.length() < 0.6 or d.angle_to(g.dir) <= float(g.half))


static func comb(c: Node, f: Fighter, eye: Vector3, target: Vector3, k: float, g: Dictionary) -> void:
	var d := eye.direction_to(target)
	var side := d.cross(UP)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
	var up := side.cross(d).normalized()
	var total := mini(int(c.cfg.teeth), LINES.size())
	var count := clampi(roundi(total * exposure(f, d)), 1, total)
	var height := clampf(f.S, 0.65, 1.2)
	# The teeth do not retarget once the gale has arrived. The smaller
	# projected area of a turned or crouched wizard saves the missing share.
	for i in count:
		var line: Vector2 = LINES[i]
		var point := target + (side * line.x + up * line.y) * height
		if not g.is_empty() and not within(g, point):
			continue
		c.pending.append({"eye": eye, "to": point, "f": f, "power": k / total, "turn": i * 1.83,
			"due": float(c.age) + float(c.cfg.slit_s) * (i + 1), "gust": g})
	c.note("presented", count)
	brim(c, f, eye, g)
