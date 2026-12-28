extends "res://scripts/duel/pairs/lime_cast.gd"
## One grabbed object remains visible on the struck limb. Force it against
## masonry to spend the weight immediately. No attraction after impact.


# The hand has already spent its grip on the load. Apply the bounded
# recoil as the adhesive payload, never as a second victim grab. The
# actual impact keeps its Telekinesis school, mass and damage.
func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	return super(f, way, dv, look, "alchemy" if school == "telekinesis" else school)


func supply(at: Vector3) -> Dictionary:
	var from := at if spec.form in ["nova", "rune", "raise", "wall"] else ev.tip
	var obj := {} if spec.form == "rune" else Cargo.pick(self, from, spec.form in ["bolt", "burst"])
	if obj.is_empty():
		obj = Cargo.slab(self, from)
	if trips.size() < 7:
		trips.append({"at":obj.at, "to":from, "born":age})
	return obj


func _send(goal: Vector3, fraction: float) -> void:
	var d := ev.tip.direction_to(goal)
	if d.is_zero_approx():
		return
	var obj := supply(ev.tip)
	var speed := float(cfg.speed_mps) * clampf(sqrt(float(cfg.chip_kg) / float(obj.kg)), 0.84, 1.06)
	var p := throw_body("telekinesis", budget * fraction, _arrive, Amber.flight.bind(obj, quiet), ev.tip, d, speed)
	if p == null:
		Cargo.drop(self, obj, ev.tip)
		return
	p.hits = p.bounces + 1
	p.g = 0.0
	p.g_after = 0.0
	p.energy = false
	p.kind = "blunt"
	p.can_sever = false
	p.set_meta(&"lime_block", obj)
	note("hurled", p.id)
	cue("hand_open", ev.tip)


func primer(h: Dictionary) -> void:
	if not add_cargo(h, h.item, centre(h)):
		Cargo.drop(self, h.item, centre(h))
		_undo(h, "saturated")
		return
	var damp := is_instance_valid(Matter.current) and float(Matter.current.read(h.p).wet) >= Tuning.f("matter.douse_wet")
	if damp or (not h.f is Creature and ClothLayer.on() and ClothLayer.soak_k(h.f) >= Tuning.f("matter.douse_wet")):
		h.end = minf(h.end, age + 0.34)
		h.until = minf(h.until, age + 0.14)
		note("slipping")


func water(at: Vector3, r: float) -> void:
	for h: Dictionary in bonds.values():
		if valid_bond(h) and _touches(h, at, r):
			_undo(h, "washed")
	for q: Dictionary in fields.duplicate():
		if at.distance_to(centre(q)) <= r + float(q.r):
			finish(q)


func feed(q: Dictionary) -> void:
	if spec.form != "beam" or jet.is_empty() or jet.hit.get("fighter") != q.f:
		return
	var obj := supply(centre(q))
	if add_cargo(q, obj, centre(q), true):
		note("thickened", q.stock.size())
	else:
		Cargo.drop(self, obj, centre(q))


func update_grip(h: Dictionary, dt: float) -> void:
	if h.stock.is_empty() or h.floor:
		return
	var p: VoxelPart = h.p
	var at := cargo_at(h, h.stock[0])
	var v := p.linear_velocity
	# No broad invisible field. It must be this load that snags at the
	# edge. A moving arm can strike a post while its owner runs clear.
	var start := p.global_position
	var offset := (at - start).normalized()
	var end := at + offset * 0.156 + v.limit_length(6.0) * dt
	var ray := PhysicsRayQueryParameters3D.create(start, end, VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.normal.y) > 0.72:
		return
	if mobile(h.f) and age < float(h.until) and not p.freeze:
		var into := maxf(0.0, -v.dot(hit.normal))
		p.apply_central_impulse(hit.normal * p.mass * minf(1.63, into))
		carry(h.f, Vector3.ZERO, 42.0, dt)
	glint(at, hit.normal)
	_undo(h, "snagged")


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school not in ["earth", "metal", "telekinesis", "gravity"] or energy < Tuning.f("combo.birdlime.bond") * 3.0:
		return
	for h: Dictionary in bonds.values():
		if valid_bond(h) and _touches(h, at, minf(0.29, r)):
			_undo(h, "smashed")
