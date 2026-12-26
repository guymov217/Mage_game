extends "res://scripts/duel/pairs/razor.gd"
## Blades → Metal. Gold on the outside, steel on the inside.
## The grit makes a real cut magnetic, even through an ordinary robe.
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Forge := preload("res://scripts/duel/pairs/iron_edge_art.gd")
var flecks := []
var chips := []
var _orders := []
var _leases := {}
var _coat_reply := {}
var _sleeve: VoxelPart
var _scrambled := false
var _quiet_until := -1.0


func release_look() -> Dictionary:
	return {"chunks": [Forge.STEEL, Forge.DARK], "sparks": [Forge.GOLD, Forge.WHITE], "light": Forge.GOLD, "n": 14}


func busy() -> bool:
	return super() or not flecks.is_empty() or not chips.is_empty() or not _orders.is_empty() or not _coat_reply.is_empty()


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Forge.GOLD, Forge.STEEL], "cold": [Forge.DARK, Forge.STEEL],
		"fill": 0.055, "size": 0.035, "emit": 1.1, "climb_s": 0.11, "burn_s": 0.17, "linger_s": 0.36, "top": 0.71}


func _impact_colors() -> Array:
	return [Forge.STEEL, Forge.GOLD]


func _drawing() -> Callable:
	return Forge.flight


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var before := thrown.size()
	super(at, way, k, turn, speed)
	if before == thrown.size():
		return
	var p: SolidPieces.Piece = thrown.back()
	# Heavier *at the original momentum*. Keep the whole shared
	# Razor budget for its oriented cut and do not add a blunt hit.
	p.mass_kg *= float(cfg.iron_k)
	p.vel /= float(cfg.iron_k)
	p.hits = p.bounces + 1
	if spec.form == "burst":
		p.set_meta(&"ice_orbit_share", k)
	p.set_meta(&"iron_edge", true)
	if spec.form != "burst" or absf(turn) < 0.01:
		cue("brand_out", at)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_scrambled = p.has_meta(&"lightning_bent") or p.has_meta(&"blunted")
	if not retired:
		super(p, hit, k, turn)
	_scrambled = false


func _prepare(h: HitEvent) -> void:
	if not _scrambled:
		var depth: Array = cfg.depth
		h.set_meta(&"depth_k", float(depth[clampi(spec.size_class + 1, 0, 2)]))
	if spec.form in ["wall", "rune", "raise"]:
		h.can_sever = false
		h.set_meta(&"bone_safe", true)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not is_instance_valid(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	super(f, p, at, way, k, turn)


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, J, school, kind, heat)
	if h == null or _scrambled or age < _quiet_until:
		return h
	# Attach only once to each part reached by a burst or a swept
	# beam. Wait for genuine contact before christening the wound.
	var order := {"f": f, "p": part, "a": part.to_local(h.point), "normal": part.global_basis.inverse() * -way,
		"step": 0, "sleeve": _sleeve if spec.form == "imbue" else null}
	if f is Creature:
		_orders.append(order)
	else:
		h.set_meta(&"iron_order", order)
	return h


func _landed(h: HitEvent, _f: Fighter, part: VoxelPart, result: Dictionary) -> void:
	if retired or int(h.get_meta(&"razor", -1)) != cast_id or not h.has_meta(&"iron_order"):
		return
	if result.is_empty() or result.get("blocked", false) or result.get("clot", false) or part.missing or part.severed:
		return
	_orders.append(h.get_meta(&"iron_order"))


func _seat(o: Dictionary) -> void:
	if not is_instance_valid(o.f) or not home.can_hit(o.f) or not is_instance_valid(o.p) or o.p.severed or o.p.missing:
		_orders.erase(o)
		return
	o.step += 1
	if o.f is Creature and o.step < 2:
		return
	_orders.erase(o)
	if age < _quiet_until or flecks.any(func(g): return g.link.part == o.p):
		return
	var p: VoxelPart = o.p
	var link := Lodged.new(o.f, p, p.to_global(o.a), p.global_basis * (o.normal as Vector3))
	if not link.holds():
		return
	var grit := {"link": link, "born": age, "end": age + Tuning.f("metal.lodge_s"),
		"goal": Vector3.INF, "sleeve": o.sleeve, "next": age, "at": link.at(), "draw": false}
	flecks.append(grit)
	note("grit", link.part)
	splash(link.at(), link.out(), 7, 1.94, 0.042, [Forge.WHITE, Forge.STEEL], 0.84, 0.94)


func _lease(f: Fighter) -> bool:
	var id := f.get_instance_id()
	if not _leases.has(id):
		var seconds := float(cfg.pull_s) * float(home.room.dazes(f))
		_leases[id] = age + seconds if not Knockback.guarded(f) and RuneTrap.claim_control(f, seconds) else -1.0
	return age < float(_leases[id])


func _draw_grit(g: Dictionary, dt: float) -> void:
	var link: Lodged = g.link
	if not link.holds() or age >= float(g.end) or not home.can_hit(link.f):
		flecks.erase(g)
		return
	var p := link.part
	var f := link.f
	var a := link.at()
	g.at = a
	g.draw = false
	if age >= float(g.next):
		g.next = age + float(cfg.scan_s)
		g.goal = Field.attractor(self, f, a)
		if is_instance_valid(g.sleeve) and not g.sleeve.severed and not g.sleeve.missing and a.distance_to(g.sleeve.global_position) <= float(cfg.anchor_arm_m):
			g.goal = g.sleeve.global_position
	if not g.goal.is_finite() or not sees(a, g.goal) or p.freeze or DuelDodge.passing(f):
		return
	if not f is Creature and f.state != "stand":
		return
	if not _lease(f):
		return
	var delta_m: Vector3 = g.goal - a
	if delta_m.length() > Tuning.f("combo.disarm_max_m"):
		return
	g.draw = true
	var power := Tuning.f("combo.payload_share") * float(home.room.yields(f)) * clampf(spec.power, 0.48, 1.12)
	var desired := (delta_m * 8.0).limit_length(float(cfg.arm_mps))
	var dv := (desired - p.linear_velocity).limit_length(float(cfg.arm_mps2) * dt * power)
	p.apply_central_impulse(dv * p.mass)
	told["grit_Ns"] = float(told.get("grit_Ns", 0.0)) + dv.length() * p.mass
	if not told.has("tug"):
		note("tug", g.goal)
		cue("hand_close", a)
	var foot := p.part_name.begins_with("shin")
	if foot or p == f.torso:
		var v := (delta_m.slide(UP) * 4.0).limit_length(float(cfg.draw_mps))
		carry(f, v, float(cfg.draw_mps2) * power, dt)
		if foot and delta_m.length() < float(cfg.bind_m) and (f.slow_timer <= dt or f.slow_factor >= float(cfg.foot_k)):
			f.slow(dt * 2.0, float(cfg.foot_k))
	if delta_m.length() < float(cfg.bind_m) and not told.has("stuck_to_iron"):
		note("stuck_to_iron", a)
		cue("brand_clang", a)


func _curtain() -> void:
	if age >= _quiet_until:
		for f: Fighter in others():
			if f is Creature or DuelDodge.passing(f) or friend(f) or f.state != "stand":
				continue
			var plate := Iron.armour(f)
			if plate == null:
				continue
			var target := Vector3.INF
			var best := float(cfg.gate_m)
			for foot: Vector3 in posts:
				var at := foot + UP * float(cfg.wall_high_m) * 0.54
				var dist := f.torso.global_position.distance_to(at)
				if dist < best and sees(at, plate.global_position):
					target = at
					best = dist
			if not target.is_finite() or not _lease(f):
				continue
			var desired := ((target - f.torso.global_position).slide(UP) * 5.0).limit_length(float(cfg.draw_mps))
			carry(f, desired, float(cfg.draw_mps2) * float(cfg.curtain_k), get_physics_process_delta_time())
			if not told.has("drawn_in"):
				note("drawn_in", plate)
	super()


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	_coat_reply = {"at": sleeve.global_position, "slot": h.caster_id}
	_sleeve = sleeve
	note("shed", sleeve.global_position)


func _answer() -> void:
	var at: Vector3 = _coat_reply.at
	for f: Fighter in others():
		if not f is Creature and f.slot != _coat_reply.slot:
			continue
		var p := brushes(f, at, float(cfg.reach_m)) if f is Creature else Lips.hand(f, at)
		if p != null and at.distance_to(p.global_position) <= float(cfg.reach_m) and sees(at, p.global_position):
			_slice(f, p, p.global_position, at.direction_to(p.global_position), 1.0)
			break
	_coat_reply.clear()


func iron_sites(list: Array, ignore: Fighter) -> void:
	for g: Dictionary in flecks:
		if g.link.holds() and g.link.f != ignore:
			list.append({"at": g.link.at(), "f": g.link.f, "grit": true})
	if age < _quiet_until:
		return
	for foot: Vector3 in posts:
		list.append({"at": foot + UP * float(cfg.wall_high_m) * 0.54, "magnet": true, "caster": source})


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if p not in thrown or not p.in_flight():
		return
	p.state = SolidPieces.GONE
	chips.append({"a": p.pos, "b": at, "born": age})
	splash(at, UP, 12, 1.81, 0.055, [Forge.STEEL, Forge.GOLD], 1.18)
	cue("brand_clang", at)
	note("caught_iron", at)


func spark(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			if p.has_meta(&"iron_edge"):
				p.remove_meta(&"iron_edge")
			p.set_meta(&"lightning_bent", true)
			note("demagnetised", p.pos)
	for g: Dictionary in flecks.duplicate():
		if (g.at as Vector3).distance_to(at) <= r:
			flecks.erase(g)
			note("scrambled", g.at)
			splash(g.at, UP, 6, 2.23, 0.036, [Forge.STEEL, Forge.WHITE], 1.35)
	for o: Dictionary in _orders.duplicate():
		if is_instance_valid(o.p) and o.p.global_position.distance_to(at) <= r:
			_orders.erase(o)
	for foot: Vector3 in posts:
		if near_flat(foot, at, r):
			_quiet_until = age + float(cfg.soft_s)
			note("scrambled", foot)
			break


func work(dt: float) -> void:
	if retired:
		held = -1.0
		coat = 0.0
		_orders.clear()
		flecks.clear()
		_coat_reply.clear()
	chips = chips.filter(func(x): return age - float(x.born) < float(cfg.glint_s))
	if not _coat_reply.is_empty():
		_answer()
	super(dt)
	if not thrown.is_empty():
		var fields := Field.active(self)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight():
				Field.field(self, p, fields, dt)
	for o: Dictionary in _orders.duplicate():
		_seat(o)
	for g: Dictionary in flecks.duplicate():
		_draw_grit(g, dt)


func paint(out: Array) -> void:
	Forge.paint(self, out)


func glows() -> Array:
	return Forge.glows(self)
