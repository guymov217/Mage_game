extends "res://scripts/duel/pairs/hot_blood.gd"
## Earth supplies the blunt contact in either order. One body, one paid
## strike. The two ways the stone expends its force live in the children.
const Art := preload("res://scripts/duel/pairs/stone_force_art.gd")
var whole := false
var pulses := []


func start() -> void:
	whole = spec.subject == "arcane"
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.STRATA, "sparks": [Art.WHITE, Art.PEARL], "light": Art.WHITE, "n":12}


func stone_mass() -> float:
	return float(Grammar.element("earth").mass) * (Tuning.f("combo.payload_share") if whole else 1.0)


func launch_stone(dir: Vector3, k := 1.0) -> void:
	var p := throw_body(spec.subject, budget * k, _land, Art.shell if whole else Art.hammer, ev.tip, dir, float(cfg.strike_mps))
	if p == null:
		return
	p.mass_kg = stone_mass()
	p.g = 0.0
	p.can_sever = false
	p.hits = p.bounces + 1
	p.set_meta(&"strike_k", k)


func bolt() -> void:
	launch_stone(ev.aim_dir)
	cue("hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var k := float(p.get_meta(&"strike_k", 1.0))
	if p.has_meta(&"unbound"):
		k /= Tuning.f("spell.arcane_payload_power")
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if punch(f, hit.part, hit.at, hit.dir, k):
			after(f, hit.at, hit.dir)
	elif not p.has_meta(&"unbound"):
		surface(hit, k)


func after(_f: Fighter, _at: Vector3, _d: Vector3) -> void: pass
func surface(_hit: Dictionary, _k: float) -> void: pass
func build(_at: Vector3, _post: bool) -> void: pass


func pulse(at: Vector3, d: Vector3, mode: String, end := Vector3.INF) -> void:
	pulses.append({"at":at, "end":end, "d":d.normalized() if not d.is_zero_approx() else flat_aim(),
		"mode":mode, "born":age})
	if pulses.size() == 1 or float(pulses[-2].born) < age - 0.06:
		cue("rock_knock", at)


func punch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k := 1.0) -> bool:
	if retired or not supports(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	var share_k := Tuning.f("combo.payload_share") if whole else float(cfg.hit_k)
	var J := minf(left_for(f), budget * share_k * k)
	var h := blow(f, p, at, way, J, spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	# Preserve the impulse after a glancing hit. No extra sever, plate
	# bypass or forced fracture. Bone sees the single unsplit mass.
	h.mass_kg = stone_mass()
	h.velocity = way * J / h.mass_kg
	eats(h, float(cfg.pit_m) * sqrt(k))
	var flat := way.slide(UP).normalized()
	var dv := float(cfg.push_mps) * k * clampf(spec.power, 0.72, 1.26) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	if flat.is_zero_approx():
		flat = flat_aim()
	if not whole and spec.form in ["rune", "raise"]:
		flat = (flat + UP * 0.51).normalized()
	pay_off(f, flat, dv, Art.mark(whole), spec.subject)
	pulse(h.point, way, "case" if whole else "split")
	note("thud" if whole else "hammer", p)
	return true


func receive(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> void:
	if punch(f, p, at, d):
		after(f, at, d)


func imbue() -> void:
	lasting = true
	set_coat(worn)
	cue("palm_runes_seal", ev.tip)


func _cross() -> void:
	if not trap.is_empty():
		var f := intruder()
		if f != null:
			var p := leg(f)
			var d := -UP if whole else UP
			pulse(trap.at + UP * 0.07, d, "drop" if whole else "heel")
			receive(f, p, p.global_position, d)
			trap = {}
	if line.is_empty() or age < cross_at:
		return
	cross_at = age + float(cfg.scan_s)
	# The rising lip can shove before the solid is installed, but never
	# before the warning ends. The solid cannot be fitted through a body.
	for q: Dictionary in line:
		var a: Vector3 = q.at + UP * 0.86
		for item: Array in near(a, float(q.r)):
			var p: VoxelPart = item[2]
			var d := a.direction_to(p.global_position).slide(UP).normalized() if q.post else flat_aim()
			receive(item[0], p, p.global_position, d)
	var centre: Dictionary = line[line.size() >> 1]
	var foot: Vector3 = centre.at
	if not centre.post and line.size() > 1:
		foot = (line[0].at as Vector3).lerp(line.back().at, 0.5)
	build(foot, bool(centre.post))
	line.clear()


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r:
			var side := 1.0 if (p.pos - at).dot(p.vel.cross(UP)) > 0.0 else -1.0
			p.vel = p.vel.rotated(UP, side * deg_to_rad(float(cfg.air_deg)))
			note("deflected")


func stop_at(at: Vector3, r: float) -> bool:
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0
		counters.clear()
		return true
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}
		return true
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) < r:
		held = -1.0
		jet = {}
		return true
	for q: Dictionary in line:
		if near_flat(q.at, at, r):
			line.clear()
			return true
	return false


func work(dt: float) -> void:
	pulses = pulses.filter(func(x): return age - float(x.born) < 0.45)
	super(dt)


func busy() -> bool:
	return super() or not pulses.is_empty()


func paint(out: Array) -> void:
	Art.common(self, out)


func glows() -> Array:
	if pulses.is_empty():
		return []
	var q: Dictionary = pulses.back()
	return [{"at":q.end if q.end.is_finite() else q.at, "c":Art.PEARL, "e":maxf(0.0, 1.38 - (age - float(q.born)) * 3.4), "r":1.85}]
