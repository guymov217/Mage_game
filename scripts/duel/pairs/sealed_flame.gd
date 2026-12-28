extends "res://scripts/duel/pairs/heated_force.gd"
## A narrow fire spot in the full Fire.tick simulation, with one live
## membrane. The membrane is attached to this spot, never the whole body.
var flames := []
var unbound := false
var seared := {}


func resolve(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	if q.wet or _wet(f, p):
		note("wet", f)
		cue("steam_hiss", q.at)
		return
	if not q.plate.is_empty():
		note("protected", p)
		cue("brand_clang", q.at)
		return
	if unbound:
		if not f is Creature and not ClothLayer.ignite(f, p, q.at, minf(1.0, spec.power)):
			Fire.add_spot(p, "fire", Tuning.f("matter.burn_spot_s"), q.at)
		note("ordinary", p)
		return
	if seared.has(f.get_instance_id()):
		return
	if p.spots.any(func(s): return s.kind == "sealed_fire" and s.t > 0.0):
		return
	# Grammar has already applied spell.arcane_payload_power. Use it
	# for the burn strength. Never add another factor to push or price.
	var heat := clampf(spec.power * SpellHits.damage_scale(ev.slot, f), 0.0, 1.26)
	var span := Tuning.f("matter.burn_spot_s")
	if heat <= 0.0:
		return
	var spot := {}
	if not f is Creature:
		spot = Fire.add_spot(p, "sealed_fire", span, q.at)
		if spot.is_empty():
			return
		spot.film_k = heat
		spot.film_id = get_instance_id()
	var lp: Vector3 = spot.get("lp", p.to_local(q.at).clamp(-p.half_ext, p.half_ext))
	flames.append({"p": p, "f": f, "lp": lp, "spot": spot, "dir": q.dir, "heat": heat,
		"end": age + span, "ticks": 0, "next": age + 0.48, "born": age})
	seared[f.get_instance_id()] = true
	note("sealed", p)
	cue("prism_ray", p.to_global(lp))


func _wet(f: Fighter, p: VoxelPart) -> bool:
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		return true
	if not f.in_air():
		for sole: Vector3 in Growth.feet(f):
			if home.soaked(sole):
				return true
	return false


func trace(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if not seared.has(f.get_instance_id()) or unbound:
		return
	# Sweeping the Beam can move the original tongue along a limb or
	# onto its neighbour. It cannot buy a second flame or reset time.
	for q: Dictionary in flames:
		if q.f != f or not live_part(q.p) or not live_part(p):
			continue
		if _wet(f, p) or not plate(f, p, at).is_empty():
			return
		if f is Creature:
			q.lp = p.to_local(at).clamp(-p.half_ext, p.half_ext)
		else:
			if q.p != p and p.spots.any(func(s): return s.kind == "sealed_fire" and s.t > 0.0):
				return
			if not _owns(q):
				return
			var where: Variant = Fire._spot_on(p, at)
			if where == null:
				return
			if q.p != p:
				_detach(q)
				p.spots.append(q.spot)
			q.lp = where
			q.spot.lp = where
		q.p = p
		q.dir = d
		note("traced", p)
		return


func _owns(q: Dictionary) -> bool:
	return is_instance_valid(q.p) and not q.spot.is_empty() and q.spot.kind == "sealed_fire" \
		and q.spot.get("film_id", 0) == get_instance_id() and q.p.spots.any(func(s): return is_same(s, q.spot))


func _detach(q: Dictionary) -> void:
	if _owns(q):
		q.p.spots = q.p.spots.filter(func(s): return not is_same(s, q.spot))
		if q.p.spots.is_empty():
			Fire.cool(q.p)


func _extinguish(q: Dictionary, why: String) -> void:
	flames.erase(q)
	_detach(q)
	if why != "":
		note(why)


func _open(q: Dictionary) -> void:
	if _owns(q):
		var p: VoxelPart = q.p
		q.spot.kind = "fire"
		q.spot.erase("film_k")
		q.spot.erase("film_id")
		# No fresh duration. A robe which catches only gets the
		# fraction of ordinary fire that the membrane still contained.
		if q.spot.t > 0.0 and is_instance_valid(q.f):
			ClothLayer.ignite(q.f, p, p.to_global(q.lp), minf(1.0, float(q.spot.t) / Tuning.f("cloth.burn_s")))
	elif is_instance_valid(q.f) and q.f is Creature and live_part(q.p) and home.can_hit(q.f) and not q.f.boss and not q.f.reactor().guarded():
		var heat := clampf((float(q.end) - age) / Tuning.f("matter.burn_spot_s"), 0.0, 1.0)
		var hot := blow(q.f, q.p, q.p.to_global(q.lp), q.dir, budget * float(cfg.beast_k), "fire", "burn", heat)
		if hot != null:
			hot.set_meta(&"school_trial", true)
			hot.set_meta(&"bone_safe", true)
	flames.erase(q)
	note("unbound")


func water(at: Vector3, r: float) -> void:
	wet_field(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius and not p.has_meta(&"extinguished"):
			p.set_meta(&"extinguished", true)
			p.vel = p.vel.rotated(UP, 0.97) * 0.58
			note("deflected")
			cue("steam_hiss", p.pos)
	for q: Dictionary in flames.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) <= r + 0.19 and sees(at, q.p.global_position):
			_extinguish(q, "doused")
			cue("steam_hiss", at)


func cold(_at: Vector3, _r: float) -> void:
	pass


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "space":
		return
	for q: Dictionary in flames.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp)) <= r + 0.2 and sees(at, q.p.global_position):
			_open(q)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			unbound = true
			note("stripped")
	dispel_field(at, r)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in flames.duplicate():
		if retired or not live_part(q.p) or not home.can_hit(q.f) or age >= float(q.end):
			_extinguish(q, "expired")
			continue
		if _wet(q.f, q.p):
			cue("steam_hiss", q.p.to_global(q.lp))
			_extinguish(q, "doused")
			continue
		if not q.f is Creature:
			if not _owns(q) or q.spot.t <= 0.0:
				_extinguish(q, "expired")
			continue
		if int(q.ticks) >= int(cfg.max_ticks) or age < float(q.next) or q.f.reactor().guarded():
			continue
		# The director resolves every ember under the same spell ID,
		# guard and remaining physical budget as its original impact.
		q.next = age + 1.04
		q.ticks += 1
		var h := blow(q.f, q.p, q.p.to_global(q.lp), q.dir, budget * float(cfg.beast_k), "fire")
		if h != null:
			h.set_meta(&"school_trial", true)
			h.set_meta(&"bone_safe", true)
			note("ember")


func busy() -> bool:
	return super() or not flames.is_empty()


func retire() -> void:
	for q: Dictionary in flames.duplicate():
		_extinguish(q, "")
	super()


func _exit_tree() -> void:
	for q: Dictionary in flames.duplicate():
		_extinguish(q, "")
	super()


func paint(out: Array) -> void:
	Art.seal(self, out)


func glows() -> Array:
	var out := []
	for q: Dictionary in flames.slice(0, 2):
		if is_instance_valid(q.p):
			out.append({"at":q.p.to_global(q.lp) + UP * 0.19, "c":Art.AMBER, "e":0.71, "r":1.66})
	if not line.is_empty():
		out.append({"at":line[0].at + UP, "c":Art.HOT, "e":0.78, "r":2.18})
	return out
