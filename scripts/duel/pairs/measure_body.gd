extends RefCounted
## One live volume and mass adjustment per body. A wizard's whole body truly grows (GrowingWizard); of a boot, a single limb and a beast only the
## volume and the mass change: the joint anchors, existing prosthetics, wand, locomotion and player camera stay in their own frames.
const BUSY := &"measure_owner"
const BULK := &"measure_bulk"
const PART_OWNER := &"measure_limb_owner"
const Growing := preload("res://scripts/ordan/growing_wizard.gd")


# A sweep can reserve a hit which never reaches the intended living part.
# Neither blocking that contact nor changing the summoner gives a rider.
static func hostile(c: Node, f: Fighter) -> bool:
	if not is_instance_valid(c.source) or not c.source.alive or not is_instance_valid(f) or not f.alive or f == c.source:
		return false
	if not f is Creature:
		return not c.friend(f)
	var owner := int((f as Creature).memory.get("summoner", -1))
	return owner < 0 or (owner != c.source.slot and not SpellHits.teammate(owner, c.source))


class Contacts extends RefCounted:
	const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
	var waiting := {}


	func watch(h: HitEvent, f: Fighter, p: VoxelPart, cells: int, c: Node, extra: Dictionary) -> void:
		extra.merge({"h":h, "f":f, "p":p, "before":cells, "until":c.age + 0.3, "landed":false})
		if f is Creature and c.trial_id > 0:
			# Each edge and each travelling surface has its own receipt.
			# The room may combine momentum, but only the contact it
			# actually delivered may sew a limb or change its weight.
			extra["arrival"] = Plate.ticket(c, h, f, p)
		waiting[h] = extra


	func read(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> bool:
		if not waiting.has(h) or waiting[h].has("arrival"):
			return false
		var q: Dictionary = waiting[h]
		if q.f != f or q.p != p or result.is_empty() or result.get("blocked", false) or result.get("stone", false) \
				or result.get("cocoon", false) or result.get("clot", false) or result.get("stopped", false):
			waiting.erase(h)
			return false
		if result.has("contact_point") and q.has("at"):
			q.at = result.contact_point
		q.landed = true
		return true


	func take(c: Node) -> Array:
		var ready := []
		for h: HitEvent in waiting.keys():
			var q: Dictionary = waiting[h]
			if c.age >= float(q.until) or c.source.slot != h.caster_id or not is_instance_valid(q.f) or not q.f.alive \
					or not is_instance_valid(q.p) or q.p.fighter != q.f or q.p.missing or q.p.severed or q.p.stone:
				waiting.erase(h)
				continue
			if q.has("arrival"):
				var decision := Plate.outcome(c, q.arrival)
				if decision < 0:
					waiting.erase(h)
					continue
				if decision == 0:
					continue
			elif not q.landed or (q.f is Creature and (q.f as Creature).visual.cell_count() >= int(q.before)):
				continue
			waiting.erase(h)
			ready.append(q)
		return ready


static func begin(c: Node, f: Fighter, p: VoxelPart, k: float, span: float, whole := false) -> Dictionary:
	if f.has_meta(BUSY) or f.torso.freeze or not c.mobile(f) or k == 1.0:
		return {}
	var duration: float = span if f == c.source else c.control(f, span)
	if duration <= 0.0:
		return {}
	var lease := {"p":p, "f":f, "k":k, "end":c.age + duration, "id":f.get_instance_id(),
		"parts":[], "feet":c.spec.form == "rune" and not whole, "vel":Vector3.ZERO, "at":p.global_position}
	var beast := f is Creature
	# The whole of a living wizard truly grows (GrowingWizard): bones, joints, robe, weight and reach. A boot or a beast is done as before.
	var him := f.get_parent() as Wizard
	var true_size: bool = not lease.feet and not beast and Growing.grow_by(him, k, {"by": c}) != null
	var boots := RuneTrap.shins_of(f) if lease.feet and not beast else []
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.severed or limb.missing or limb.freeze or limb.has_meta(PART_OWNER) or (lease.feet and limb != p and limb not in boots):
			continue
		# A bounded additive contribution coexists with an iron cuff. Never
		# put a saved snapshot of the entire mass back over a newer injury.
		if true_size:
			limb.set_meta(PART_OWNER, c.get_instance_id())
			lease.parts.append([limb, 0.0])
			continue
		var delta := limb.mass * clampf((k - 1.0) * 0.46, -0.14, 0.19)
		if delta < 0.0:
			delta = maxf(delta, -0.14 * minf(limb.mass, limb.nominal_mass))
		limb.mass += delta
		limb.set_meta(BULK, k)
		limb.set_meta(PART_OWNER, c.get_instance_id())
		lease.parts.append([limb, delta])
	if lease.parts.is_empty():
		if true_size:
			Growing.let_go(him, c)
		return {}
	if true_size:
		lease["him"] = him
	f.set_meta(BUSY, c.get_instance_id())
	if beast and not lease.feet and is_instance_valid((f as Creature).visual):
		var v := (f as Creature).visual
		lease["skin"] = v
		lease["factor"] = lerpf(1.0, k, 0.53)
		v.scale *= float(lease.factor)
	c.note("measured", k)
	return lease


## Opt in when the animated root needs the step reapplied after each pose rebuild.
static func track_pose(q: Dictionary) -> void:
	if q.has("skin"):
		q.skin.set_meta(&"measure_pose_scale", q.factor)


static func finish(c: Node, q: Dictionary) -> void:
	if q.is_empty() or q.get("finished", false):
		return
	q["finished"] = true
	if is_instance_valid(q.f) and q.f.get_meta(BUSY, 0) == c.get_instance_id():
		q.f.remove_meta(BUSY)
	if is_instance_valid(q.get("him")):
		Growing.let_go(q.him, c)
	for row: Array in q.parts:
		var p: VoxelPart = row[0] if is_instance_valid(row[0]) else null
		if p != null and p.get_meta(PART_OWNER, 0) == c.get_instance_id():
			p.remove_meta(PART_OWNER)
			p.mass = maxf(0.001, p.mass - float(row[1]))
			p.remove_meta(BULK)
	if is_instance_valid(q.get("skin")):
		if q.skin.has_meta(&"measure_pose_scale"):
			q.skin.remove_meta(&"measure_pose_scale")
		q.skin.scale /= float(q.factor)
	c.note("restored", q.id)
