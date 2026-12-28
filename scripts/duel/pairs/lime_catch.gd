extends Node
## SolidPieces offers the sweep only as far as its first real obstacle.
## A missed plate never acquires the missile just because its wearer was hit.
const Ray := preload("res://scripts/duel/pairs/ground_arc.gd")
var cast: Node
var solid: SolidPieces


func bind(owner_: Node) -> void:
	cast = owner_
	solid = cast.court.solid
	cast.add_child(self)
	solid.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)


func crossing(_a: Vector3, _b: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func _legal(p: SolidPieces.Piece) -> bool:
	if cast.retired or cast.is_queued_for_deletion() or p.ward_hit or p.state != SolidPieces.FLY or p.contacts != 0 or p.mass_kg <= 0.0:
		return false
	if p.has_meta(&"lime_feed"):
		return p.get_meta(&"lime_feed") == cast.get_instance_id()
	return p.cast != cast.cast_id and not p.energy and not p.has_meta(&"catcher_hold") and not p.has_meta(&"water_globe") and not p.has_meta(&"alchemy_bead") \
		and p.school not in ["fire", "light", "lightning", "air", "sound", "shadow", "arcane", "water", "alchemy"]


func _candidate(p: SolidPieces.Piece, motion: Vector3, q: Dictionary, here: Vector3, r: float, best: Dictionary) -> void:
	if p.has_meta(&"lime_destination") and not is_same(p.get_meta(&"lime_destination"), q):
		return
	var u := Ray.entry(p.pos, p.pos + motion, here, r + p.radius)
	if not is_finite(u) or u >= float(best.get("fraction", INF)):
		return
	var entry := p.pos + motion * u
	if not cast.sees(entry, here):
		return
	best.merge({"curtain":self, "fraction":u, "at":entry, "where":q}, true)


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if not _legal(p) or not cast.has_space():
		return {}
	var best := {}
	if cast.full:
		for h: Dictionary in cast.bonds.values():
			if not cast.valid_bond(h) or cast.filled(h):
				continue
			# Do not rob an outgoing throw still inside the wearer's own
			# palm. A ricochet or a remote stone travelling back can stick.
			if p.caster == h.f and p.age < 0.2 and p.pos.distance_to(cast.centre(h)) < 0.46 and p.vel.dot(p.pos - cast.centre(h)) >= 0.0:
				continue
			if DuelWard.covers(h.f, p.vel.normalized()) or DuelDodge.passing(h.f):
				continue
			_candidate(p, motion, h, cast.centre(h), float(cast.cfg.skin_m), best)
			# A whole garment catches against either end, not the next limb.
			if not h.cell.is_empty():
				var sleeve: VoxelPart = h.p
				var ends: Vector3 = h.ends
				for sign_: float in [-1.0, 1.0]:
					_candidate(p, motion, h, sleeve.to_global(h.mid + ends * sign_), 0.143, best)
	for q: Dictionary in cast.fields:
		if cast.filled(q):
			continue
		var height: float = cast.height(q)
		for i in clampi(ceili(height / 0.56), 1, 5):
			var at: Vector3 = q.at + Vector3.UP * minf(height, 0.24 + i * 0.54)
			_candidate(p, motion, q, at, 0.39 if height > 0.61 else minf(0.43, float(q.r)), best)
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not _legal(p) or not cast.has_space() or cast.filled(cut.where) or not cast.receive(cut.where, cut.at, p):
		return false
	p.contacts += 1
	p.on_contact = Callable()
	p.state = SolidPieces.GONE
	p.hits = p.bounces + 1
	p.pos = cut.at
	p.outcome = "glued"
	p.fade = 0.0
	return true
