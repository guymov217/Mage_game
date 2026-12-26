extends RefCounted
## A spark must reach a connected cell below the wearer's current boots.
## A lamp, dark paint on the floor, or the old position of a moving
## wearer cannot complete the circuit.
const Ground := preload("res://scripts/duel/pairs/ground_arc.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP


static func _link(c: Node, reached: Dictionary, f: Fighter, p: VoxelPart) -> bool:
	if not c.trail.feet_in(f, reached):
		return false
	var foot := Vector3.INF
	var best := INF
	for key: Vector2i in reached:
		var at: Vector3 = c.trail.place(key)
		var gap := at.distance_to(p.global_position)
		if gap < best:
			best = gap
			foot = at + UP * 0.083
	if not foot.is_finite() or not c.sees(foot, p.global_position):
		return false
	return not Ground.stop(c.court, foot, p.global_position).is_finite()


static func shock(c: Node, at: Vector3, r: float, seat: int) -> void:
	if c.retired or not c.home.live():
		return
	var reached: Dictionary = c.trail.network(at, r, Tuning.f("lightning.chain_range_m"))
	for q: Dictionary in c.slugs.duplicate():
		if not q.link.holds():
			continue
		var tip: Vector3 = q.link.at()
		if at.distance_to(tip) <= r and c.sees(at, tip):
			c.shed(q, "knocked_off")
	if reached.is_empty() or c.age - c.flashing < float(c.cfg.arc_s):
		return
	c.flashing = c.age
	c.path = reached
	c.note("conducted", reached.size())
	for f: Fighter in Growth.bodies():
		if not c.home.can_hit(f) or c.shocked.has(f) or DuelDodge.passing(f) or f.has_meta(&"shiver_ice"):
			continue
		if seat >= 0 and f.slot != seat and not f is Creature and SpellHits.teammate(seat, f):
			continue
		var p: VoxelPart = c.leg(f)
		if not is_instance_valid(p) or not _link(c, reached, f, p):
			continue
		var j := minf(float(c.left_for(f)), float(c.budget) * float(c.cfg.arc_k))
		if j <= 0.05 or c.warded(f, UP, p.global_position, "lightning"):
			continue
		var id := f.get_instance_id()
		c._given[id] = float(c._given.get(id, 0.0)) + j
		c.shocked[f] = true
		var h := HitEvent.new()
		h.caster_id = seat
		h.spell_name = c.spec.name
		h.school = "lightning"
		h.kind = "burn"
		h.point = p.global_position - UP * p.half_ext.y
		h.normal = -UP
		h.velocity = UP * float(c.cfg.strike_mps)
		h.mass_kg = j / float(c.cfg.strike_mps)
		h.charge_e = float(c.cfg.charge)
		h.can_sever = false
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"no_auto_ignite", true)
		h.set_meta(&"pair", "metal+water")
		if not c.home.room.strike(c, f, h, j) and is_instance_valid(HitQueue.current):
			HitQueue.current.push(h, f, p, j, h.point, -1, UP)
		c.splash(h.point, UP, 15, 2.75, 0.061, [Color("ffe275"), Color("ffffff")], 1.49)
		c.note("returned_arc", f)
		for q: Dictionary in c.slugs.duplicate():
			if q.link.f == f:
				c.shed(q, "knocked_off")


static func frost(c: Node, at: Vector3, r: float) -> void:
	if c.retired or not c.home.live():
		return
	var reached: Dictionary = c.trail.network(at, r, Tuning.f("lightning.chain_range_m"))
	for q: Dictionary in c.slugs:
		if not q.link.holds():
			continue
		var p: VoxelPart = q.link.part
		var f: Fighter = q.link.f
		if not (at.distance_to(q.link.at()) <= r and c.sees(at, q.link.at())) and not _link(c, reached, f, p):
			continue
		q.iced = true
		if RuneTrap.claim_control(f, float(c.cfg.freeze_s)):
			p.frozen_until = maxf(p.frozen_until, VoxelPart.clock() + float(c.cfg.freeze_s))
			if not f is Creature:
				ClothLayer.frost(f, p, q.link.at(), 0.43)
		c.note("crust", p)
	if reached.is_empty():
		return
	if c.ice == null:
		c.make_ice(float(c.cfg.ice_s))
	for key: Vector2i in reached:
		var cell: Dictionary = c.trail.cells[key]
		cell.t = 0.0
		c.ice.cells[key] = cell
		c.trail.cells.erase(key)
		c.path.erase(key)
	c.cue("ice_grow", at)
	c.note("frozen", reached.size())
