extends "res://scripts/duel/pairs/gravity_cast.gd"
## The same bounded cast owns every opening. Only Space-first hands
## project from the wand, reserve an exit and sound the entrance chime.
const Mouth := preload("res://scripts/duel/pairs/portal_mouth.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")


func release_look() -> Dictionary:
	return Lip.release(spec.subject == "water" or spec.payload == "water")


func bolt() -> void:
	if spec.subject == "space":
		var at := spot_ahead()
		if at.is_finite() and sees(ev.tip, at + UP * 0.32):
			_point(at, float(cfg.bolt_m), 1.0)
		return
	var p := throw_body(spec.subject, budget, _arrive, Lip.carrier.bind(wet), ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.g_after = 0.0
		p.can_sever = false
		p.kind = "blunt"
		if not wet:
			p.mass_kg = float(Grammar.element("earth").mass)
	cue("rain_blown" if wet else "rock_knock", ev.tip)


func burst() -> void:
	var start_at := feet_point()
	for i: int in [0, 1, -1]:
		var p := ground(start_at + flat_aim().rotated(UP, i * 0.72) * float(cfg.blast_m))
		if p.is_finite() and sees(start_at + UP * 0.48, p + UP * 0.48):
			_point(p, float(cfg.burst_m), 0.68, 0.13)


func nova() -> void:
	for p: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_point(p, float(cfg.nova_m), 0.72, 0.16)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	_sampled = true
	var f: Fighter = jet.hit.get("fighter")
	if spec.subject != "space" and is_instance_valid(f) and (not eligible(f) or warded(f, jet.dir, jet.to, spec.subject)):
		return
	var at := ground(jet.to - jet.dir * 0.08 if not jet.hit.is_empty() else ev.lock_point)
	if not at.is_finite():
		return
	var n := clampi(floori(feet_point().distance_to(at) / 1.19), 1, 4)
	for i in n:
		var a := ground(at - flat_aim() * (i * 1.22))
		if a.is_finite() and sees(jet.from, a + UP * 0.48):
			_point(a, float(cfg.bolt_m), 0.84 - float(i) * 0.087, 0.15 + 0.08 * i)


func exit_vector(_at: Vector3) -> Vector3:
	return UP * float(cfg.drop_m)


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	if retired or not at.is_finite() or _count >= int(cfg.damage_n):
		return
	var g := {}
	var side := exit_vector(at)
	if spec.subject == "space":
		g = Mouth.gate(self, at, at + side, 0.31)
		if g.is_empty():
			note("blocked_exit", at)
			return
		wait = maxf(wait, float(g.due) - age)
	var count := marks.size()
	super(at, r, k, wait, single)
	if marks.size() <= count:
		return
	var q: Dictionary = marks.back()
	q["gate"] = g
	q["axis"] = flat_aim()
	q["exit"] = at + side if g.is_empty() else g.exit
	q["dir"] = -UP if g.is_empty() else g.dir
	if not g.is_empty():
		g.due = q.due


func _open(q: Dictionary) -> void:
	if not q.gate.is_empty() and not Mouth.pass_once(self, q.gate):
		note("blocked_exit", q.exit)
		return
	if spec.subject == "space" and _caught_roll(q):
		return
	q.t = age
	q["end"] = age + 0.25
	fields.append(q)
	unfold(q)


func unfold(_q: Dictionary) -> void: pass


func near_door(q: Dictionary, at: Vector3, r: float) -> bool:
	return q.exit.distance_to(at) <= 0.62 + r or q.at.distance_to(at) <= minf(1.27, float(q.r)) + r


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in marks.duplicate():
		if near_door(q, at, r):
			marks.erase(q)
			note("sealed", at)
	for q: Dictionary in fields.duplicate():
		if near_door(q, at, r):
			finish(q)
			note("sealed", at)


func wet_body(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var strength := clampf(spec.power, 0.46, 1.0)
	if spec.subject == "space":
		strength *= Tuning.f("combo.payload_share")
	ClothLayer.soak(f, p, at, strength)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p, strength)
	Matter.douse_part(p)
	note("soaked", f.get_instance_id())


func deliver(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, push: Vector3, k: float, speed: float) -> HitEvent:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.freeze or p.fighter != f:
		return null
	var h := blow(f, p, at, way, budget * float(cfg.hit_k) * k, "water" if wet else "earth")
	if h == null:
		return null
	var id := f.get_instance_id()
	h.set_meta(&"school_trial", true)
	if wet or p == f.head or p == f.torso or spec.form in ["rune", "wall", "imbue"] or spec.size_class == RecognitionResult.Size.SMALL:
		h.set_meta(&"bone_safe", true)
	if wet:
		wet_body(f, p, at)
	elif spec.subject == "earth":
		h.mass_kg = float(Grammar.element("earth").mass)
		h.velocity = way * budget * float(cfg.hit_k) * k / h.mass_kg
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.64, 1.0))
	var dv := minf(Tuning.f("combo.max_push"), speed * clampf(sqrt(k * spec.power), 0.69, 1.0))
	pay_off(f, push, dv / maxf(0.1, Tuning.f("knockback.gain_hit")), Lip.mark(wet), "water" if wet else "earth")
	note("pressure", id)
	if spec.form == "imbue":
		note("returned", id)
	cue("rain_blown" if wet else "rock_knock", h.point)
	return h


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or warded(f, d, at, spec.subject):
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	var flat := way.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	return deliver(f, p, at, way, flat, k, float(cfg.push_mps)) != null


func paint(out: Array) -> void:
	Lip.equipment(self, out, wet)
	for q: Dictionary in marks:
		Lip.guide(out, q, age)
	details(out)


func glows() -> Array:
	var out := []
	for q: Dictionary in marks + fields:
		out.append({"at":q.exit, "c":Lip.JADE, "e":0.37, "r":1.8})
		if out.size() >= 2:
			break
	return out
