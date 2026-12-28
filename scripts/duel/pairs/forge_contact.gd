extends RefCounted
## A lease follows the actual armour mesh, never an id or the next
## replacement piece. One hot, clay or petrified section at a time.
static func pick(f: Fighter, p: VoxelPart, at: Vector3, r: float, metal := true) -> Dictionary:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed or f is Creature:
		return {}
	for cell: Array in f._armor_near(p, p.to_local(at), r):
		var ad: Dictionary = cell[0]
		if Fighter._cosmetic(ad.id) or (metal and not ClashSound.is_metal(ad.mat)) or not is_instance_valid(ad.node):
			continue
		# The nearest covering piece is the one struck. A claimed plate
		# cannot be used to reach another underneath it.
		if ad.node.is_queued_for_deletion() or ad.get("anvil", {}).has(cell[1]):
			return {}
		return {"ad":ad, "ci":int(cell[1]), "p":p, "f":f, "lp":ad.pts[cell[1]]}
	return {}


static func attached(q: Dictionary) -> bool:
	if q.is_empty() or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p):
		return false
	if q.p.severed or q.p.missing or q.p.fighter != q.f or not is_instance_valid(q.ad.node) or q.ad.node.is_queued_for_deletion():
		return false
	for ad: Dictionary in q.p.get_meta(&"armor", []):
		if is_same(ad, q.ad):
			return int(ad.alive) > 0
	return false


static func take(c: Node, q: Dictionary, whole := false) -> bool:
	if not attached(q) or not q.ad.on[q.ci] or q.ad.has("forge_owner") or (whole and not q.ad.get("anvil", {}).is_empty()):
		return false
	q.ad["forge_owner"] = c.get_instance_id()
	q["whole"] = whole
	return true


static func live(c: Node, q: Dictionary) -> bool:
	return attached(q) and q.ad.get("forge_owner", 0) == c.get_instance_id() and (bool(q.get("whole", false)) or bool(q.ad.on[q.ci]))


static func release(c: Node, q: Dictionary) -> void:
	if not q.is_empty() and q.ad.get("forge_owner", 0) == c.get_instance_id():
		q.ad.erase("forge_owner")


## A transferred missile is outside its former cast's control, including
## contact, deflection and eviction of the old zone.
static func own_flight(c: Node, p: SolidPieces.Piece) -> bool:
	return is_instance_valid(p) and not p.has_meta(&"catcher_hold") and is_instance_valid(c) and is_instance_valid(c.source) and p.caster == c.source and p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == c


## Live allegiance is independent of the colour the creature had at launch.
static func other_side(c: Node, f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(c.source) or f == c.source or not c.court.is_ancestor_of(f):
		return false
	return not c._allied_summon(f) if f is Creature else not c.friend(f)


## A queued hit is a reservation, not a second impact. A duel result
## must be this event on this limb. The story director stamps the id
## of the spell and records lost cells in its own independent queue.
static func ticket(c: Node, h: HitEvent, f: Fighter, p: VoxelPart) -> Dictionary:
	var story: bool = f is Creature and c.trial_id > 0
	if story:
		# The director can land another queued contact before the hot
		# plate settles. Only this event may confirm its own deposit.
		h.set_meta(&"forge_arrival", {"target":f.get_instance_id(), "trial":int(c.trial_id), "status":0})
	return {"h":h, "f":f, "p":p, "story":story, "until":c.age + 0.31, "result":0}


static func receive(entries: Array, h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	for q: Dictionary in entries:
		if q.h != h or q.story or q.result != 0:
			continue
		var accepted: bool = q.f == f and q.p == p and not result.is_empty() and not result.get("blocked", false) and not result.get("clot", false) and not result.get("cocoon", false) and not result.get("stopped", false)
		q.result = 1 if accepted else -1
		return


static func outcome(c: Node, q: Dictionary) -> int:
	if c.retired or c.age > q.until or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not is_instance_valid(c.source) or not c.source.alive:
		return -1
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if q.h.caster_id != c.source.slot or p.fighter != f or p.missing or p.severed or p.stone or p.freeze or p.is_queued_for_deletion() or not c.eligible(f) or not other_side(c, f):
		return -1
	if not q.story:
		return int(q.result)
	var arrival: Dictionary = q.h.get_meta(&"forge_arrival", {})
	if arrival.get("target") != f.get_instance_id() or arrival.get("trial") != c.trial_id:
		return -1
	return int(arrival.status)
