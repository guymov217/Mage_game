extends RefCounted
## Pin a crossed cloth cell, never a joint. The wall can crumble, the cloth
## can be cut and the end of an icicle can melt independently.
const UP := Vector3.UP
var f: Fighter
var links := []
var body0 := Vector3.ZERO
var remaining := 0.0
var strain := 0.0


## Choose cloth on the exit side of the actual narrow stab. A close arm may
## cover a robe, so look at both. No hat, bare skin or armour proxy.
static func _exit_cell(victim: Fighter, at: Vector3, d: Vector3, width: float) -> Dictionary:
	if not ClothLayer.on() or victim is Creature:
		return {}
	var best := {}
	var far := -INF
	var a := at - d * 0.12
	var b := at + d * 0.64
	for p: VoxelPart in victim.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var q := Geometry3D.get_closest_point_to_segment(p.global_position, a, b)
		if p.global_position.distance_to(q) > p.half_ext.length() + width + 0.24:
			continue
		var surf := ClothLayer.surface(p)
		if surf == null:
			continue
		var layout := surf.lay
		var cell := -1
		for i in layout.along_segment(p.to_local(a), p.to_local(b), width):
			if not surf.is_cloth(i) or surf.opened(i) or ClothLayout.cls(layout.cl[i]) == ClothLayout.BOOT:
				continue
			var point := p.to_global(layout.pos[i])
			var dist := d.dot(point - at)
			if dist > far:
				cell = i
				far = dist
		if cell >= 0:
			best = {"p": p, "surf": surf, "cell": cell, "at": p.to_global(layout.pos[cell])}
	return best


static func pierce(c: Node, victim: Fighter, at: Vector3, dir: Vector3, size: float, floor_pin: bool) -> Dictionary:
	var link := _exit_cell(victim, at, dir, float(c.cfg.radius_m) * size)
	if link.is_empty():
		return {}
	var excluded: Array[RID] = []
	for limb: VoxelPart in victim.parts:
		if is_instance_valid(limb):
			excluded.append(limb.get_rid())
	var d := Vector3.DOWN if floor_pin else dir
	var ray := PhysicsRayQueryParameters3D.create(link.at, link.at + d * float(c.cfg.back_m), SolidPieces.mask(), excluded)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is StaticBody3D:
		return {}
	var wall := hit.collider as StaticBody3D
	link.wall = wall
	link.anchor = hit.position
	link.local = wall.to_local(hit.position)
	link.start = link.at
	return link


func attach(c: Node, victim: Fighter, link: Dictionary) -> bool:
	if links.is_empty():
		var span := float(c.cfg.hold_s)
		if victim.state != "stand" or Knockback.guarded(victim) or not RuneTrap.claim_control(victim, span):
			return false
		f = victim
		body0 = f.torso.global_position
		remaining = span
	elif links.size() >= 3:
		return false
	for old: Dictionary in links:
		if old.p == link.p and old.at.distance_to(link.at) < 0.045:
			return false
	links.append(link)
	c.cue("impact_stone", link.anchor)
	c.note("pinned", links.size())
	return true


func _tear(c: Node) -> void:
	var lost := 0
	for link: Dictionary in links:
		var surf: ClothSurface = link.surf
		if not ClothLayer.on() or not surf.live():
			continue
		var d: Vector3 = link.p.global_basis.inverse() * (link.start as Vector3).direction_to(link.anchor)
		var result := ClothLayer.current._op(f, surf, "hole", {"c": surf.lay.pos[link.cell], "ld": d,
			"r": float(c.cfg.tear_r), "d": 0.046})
		lost += int(result.get("_opened", 0))
		c.shards(link.at)
	c.cue("vine_snap", links[0].at)
	c.note("torn", lost)


func cut(c: Node, at: Vector3, r: float, fire: bool) -> void:
	for link: Dictionary in links.duplicate():
		var nearest := Geometry3D.get_closest_point_to_segment(at, link.at, link.anchor)
		if nearest.distance_to(at) <= r:
			c.shards(nearest)
			c.note("thawed" if fire else "snapped", nearest)
			links.erase(link)


func step(c: Node, dt: float) -> bool:
	if not c.home.can_hit(f) or f.state != "stand":
		return false
	remaining -= dt
	if remaining <= 0.0:
		c.note("released")
		return false
	for link: Dictionary in links.duplicate():
		var p: VoxelPart = link.p as VoxelPart
		var wall: StaticBody3D = link.wall as StaticBody3D
		if not is_instance_valid(wall) or wall.is_queued_for_deletion() or wall.collision_layer == 0 or (wall is Breakable and (wall as Breakable).broken):
			links.erase(link)
			c.note("unbacked")
			continue
		if not is_instance_valid(p) or p.severed or p.missing or not link.surf.live() or link.surf.opened(link.cell):
			links.erase(link)
			c.note("loose")
			continue
		link.at = p.to_global(link.surf.lay.pos[link.cell])
		link.anchor = wall.to_global(link.local)
	if links.is_empty():
		return false
	var away := body0 - (links[0].anchor as Vector3)
	away = away.slide(UP)
	var move := f.last_move.slide(UP)
	var pulling := move.length() > 0.25 and (away.length() < 0.21 or move.normalized().dot(away.normalized()) > 0.15)
	strain = strain + dt if pulling else maxf(0.0, strain - dt * 2.0)
	if DuelDodge.passing(f) or strain >= float(c.cfg.tear_s) or body0.distance_to(f.torso.global_position) > float(c.cfg.tear_m):
		_tear(c)
		return false
	# Short leases let another slow survive a melt. Multiple pins share
	# one pull, one expiry and one control attempt for this entire cast.
	f.slow(2.0 * dt, 0.06)
	for link: Dictionary in links:
		var p: VoxelPart = link.p
		var correction := ((link.start as Vector3) - (link.at as Vector3)).slide(UP)
		if correction.length() > 0.085 and not p.freeze:
			p.apply_central_impulse(correction.normalized() * p.mass * float(c.cfg.pull_mps2) * dt / links.size())
	return true
