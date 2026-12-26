extends RefCounted
## A joint has two live endpoints. The first is always a particular
## armour cell. Neither a robe nor a metal-coloured costume qualifies.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP


static func worn(f: Fighter, at: Vector3, radius: float, exclude: VoxelPart = null) -> Dictionary:
	var found := {}
	if f is Creature:
		return found
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p == exclude or p.severed or p.missing or not p.has_meta(&"armor"):
			continue
		# Nearest surviving cell gets the most heat. A fold already
		# buckled by Dent cannot take another binding effect here.
		for item: Array in f._armor_near(p, p.to_local(at), radius):
			var ad: Dictionary = item[0]
			var i := int(item[1])
			if Fighter._cosmetic(ad.id) or not ClashSound.is_metal(ad.mat) or ad.get("anvil", {}).has(i):
				continue
			radius = float(item[2])
			found = {"p": p, "ad": ad, "i": i}
			break
	return found


static func intact(tile: Dictionary) -> bool:
	if tile.is_empty() or not is_instance_valid(tile.p) or tile.p.severed or tile.p.missing:
		return false
	var ad: Dictionary = tile.ad
	return ad.on[tile.i] == 1 and not ad.get("anvil", {}).has(tile.i) and ad in tile.p.get_meta(&"armor", [])


static func point(tile: Dictionary) -> Vector3:
	return tile.p.to_global(tile.ad.pts[tile.i])


static func _loose(c: Node, at: Vector3, limit: float, list: Array) -> void:
	if not is_instance_valid(Combat.current):
		return
	for w: Weapon in Combat.current.loose_weapons:
		if not is_instance_valid(w) or is_instance_valid(w.holder) or not w.is_inside_tree() or w.get_world_3d() != c.get_world_3d():
			continue
		if w.global_position.distance_to(at) > limit or w.linear_velocity.length() > 2.1:
			continue
		for i in mini(w.vox.size(), w.alive.size()):
			if w.alive[i] and String(w.vox[i][3]) in Iron.METAL:
				list.append({"at": w.global_position, "blade": w})
				break


static func _target(c: Node, f: Fighter, tile: Dictionary) -> Dictionary:
	var here := point(tile)
	var limit := Tuning.f("metal.home_range")
	var best := {}
	var list := Iron.targets(c, f)
	_loose(c, here, limit, list)
	for site: Dictionary in list:
		# A passing projectile or another person's moving hand cannot
		# become a fixed wall. Use iron at rest and real attached slugs.
		if site.has("f") or site.has("piece") or (site.has("post") and site.post.spent):
			continue
		# A loose magnetic waypoint is not a piece of iron one can
		# follow or tear off. Only attach to a trackable endpoint.
		if not (site.has("prop") or site.has("blade") or site.has("slug") or site.has("post")):
			continue
		var target: Vector3 = site.at
		if site.has("prop"):
			var box := Growth.box_of(site.prop)
			target = here.clamp(box.position, box.end)
			# Read the actual face of a rotated grate or column.
			var ray := PhysicsRayQueryParameters3D.create(here, target.lerp(box.get_center(), 0.24), c.MASK)
			var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or SolidPieces.breakable_of(hit.collider) != site.prop:
				ray.to = box.get_center()
				hit = c.get_world_3d().direct_space_state.intersect_ray(ray)
				if hit.is_empty() or SolidPieces.breakable_of(hit.collider) != site.prop:
					continue
			target = hit.position + hit.normal * 0.033
		var dist := here.distance_to(target)
		if dist >= limit or not c.sees(here, target):
			continue
		best = site.duplicate()
		best.at = target
		limit = dist
	if best.is_empty():
		var other := worn(f, here, 1.93 * f.S, tile.p)
		if not other.is_empty():
			best = {"at": point(other), "tile": other, "own": true}
	return best


static func goal(anchor: Dictionary) -> Vector3:
	if anchor.has("post") and anchor.post.spent:
		return Vector3.INF
	if anchor.has("host") and (not is_instance_valid(anchor.host) or anchor.host.retired):
		return Vector3.INF
	if anchor.has("slug"):
		return Vector3.INF if anchor.slug.fell else anchor.slug.at
	if anchor.has("tile"):
		return point(anchor.tile) if intact(anchor.tile) else Vector3.INF
	if anchor.has("blade"):
		if not is_instance_valid(anchor.blade) or is_instance_valid(anchor.blade.holder):
			return Vector3.INF
		return anchor.blade.global_position
	if anchor.has("prop") and (not is_instance_valid(anchor.prop) or anchor.prop.broken):
		return Vector3.INF
	if anchor.has("sleeve"):
		if not is_instance_valid(anchor.sleeve) or anchor.sleeve.missing or anchor.sleeve.severed:
			return Vector3.INF
		return anchor.sleeve.global_position
	return anchor.at


static func take(c: Node, f: Fighter, tile: Dictionary, anchor: Dictionary) -> void:
	if not intact(tile) or f.state != "stand" or Knockback.guarded(f) or DuelDodge.passing(f):
		return
	if anchor.is_empty():
		anchor = _target(c, f, tile)
	if anchor.is_empty():
		c.note("alone")
		return
	var a := point(tile)
	var b := goal(anchor)
	if not b.is_finite() or not c.sees(a, b) or c.home.soaked(a):
		return
	var dur := Tuning.f("combo.weld.hold_s") * minf(1.0, float(c.home.room.dazes(f)))
	if c.spec.form == "rune":
		dur = minf(dur, Tuning.f("rune.control_max_s"))
	if not RuneTrap.claim_control(f, dur):
		return
	var own := bool(anchor.get("own", false))
	var force := Tuning.f("combo.payload_share") * clampf(float(c.spec.power), 0.59, 1.25)
	c.joints.append({"tile": tile, "f": f, "anchor": anchor, "born": c.age, "at": a, "to": b,
		"end": float(c.age) + dur, "fused": -1.0, "next": float(c.age) + float(c.cfg.burn_s),
		"own": own, "force": force, "hand": tile.p.part_name.begins_with("forearm"), "hits": 0})
	c.note("pull", int(c.told.get("pull", 0)) + 1)
	if own:
		c.note("self_lock", tile.p)
	c.cue("brand_out", a)


static func _draw_parts(c: Node, j: Dictionary, dt: float) -> void:
	var p: VoxelPart = j.tile.p
	var other: VoxelPart = j.anchor.tile.p if j.own else null
	var d: Vector3 = j.to - j.at
	var desired := (d * 11.0).limit_length(float(c.cfg.hand_mps))
	var limit := float(c.cfg.hand_mps2) * float(j.force) * dt
	if p.freeze:
		return
	if is_instance_valid(other):
		if other.freeze:
			return
		# An internal lock mustn't move his centre of mass. The light
		# gauntlet travels further than the much heavier breastplate.
		var relative := p.linear_velocity - other.linear_velocity
		var dv := (desired - relative).limit_length(limit)
		var impulse := dv * (p.mass * other.mass / (p.mass + other.mass))
		p.apply_central_impulse(impulse)
		other.apply_central_impulse(-impulse)
	else:
		var dv := (desired - p.linear_velocity).limit_length(limit)
		p.apply_central_impulse(dv * p.mass)


static func step(c: Node, j: Dictionary, dt: float) -> String:
	if c.retired or c.age >= float(j.end):
		return "cool"
	if not is_instance_valid(j.f) or not c.home.can_hit(j.f) or not intact(j.tile):
		return "torn"
	var f: Fighter = j.f
	var p: VoxelPart = j.tile.p
	j.at = point(j.tile)
	var b := goal(j.anchor)
	if not b.is_finite() or not c.sees(j.at, b):
		return "separated"
	j.to = b
	if DuelDodge.passing(f):
		f._knock_plate(p, j.tile.ad, int(j.tile.i), (j.at - p.global_position).normalized(), 39.0)
		f.armor_changed()
		return "torn"
	if f.state != "stand" or not f.alive:
		return "separated"
	if c.home.soaked(j.at):
		return "quenched"
	var offset: Vector3 = j.to - j.at
	if offset.length() > Tuning.f("metal.home_range") or (c.spec.form == "imbue" and offset.length() > float(c.cfg.grab_m) + 0.47):
		return "separated"
	var planar := offset.slide(UP)
	if float(j.fused) < 0.0 and (offset.length() <= float(c.cfg.reach_m) or (not j.own and planar.length() <= 0.28)):
		j.fused = c.age
		c.note("welded", p)
		c.flash(j.at, j.to)
		c.cue("brand_clang", j.at)
	if float(c.age) - float(j.born) > float(c.cfg.latch_s):
		# The initial shove is visible before the pull takes over.
		# An arm on the wearer's own breastplate leaves the feet free.
		if j.own or j.hand:
			_draw_parts(c, j, dt)
		if not j.own:
			var speed := minf(float(c.cfg.pull_mps), float(c.home.room.limits().dv_mps))
			var v := (planar * 7.8).limit_length(speed)
			if not c.carry(f, v, float(c.cfg.pull_mps2) * float(j.force), dt) and planar.length() > 0.62:
				return "separated"
		if not j.own or p.part_name.begins_with("shin"):
			if f.slow_timer <= dt or f.slow_factor >= float(c.cfg.pin_k):
				f.slow(2.0 * dt, float(c.cfg.pin_k))
	if c.age >= float(j.next):
		j.next = float(c.age) + float(c.cfg.burn_s)
		c.sear(j)
	return ""
