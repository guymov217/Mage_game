extends "res://scripts/duel/pairs/waxing_flight.gd"
## The three mass orders share a paid front. An accepted contact may carry a
## rider but cannot hit the same body again as the field grows around them.
const Emblem := preload("res://scripts/duel/pairs/ballast_emblem.gd")


func release_look() -> Dictionary:
	var ink := Emblem.palette(spec.subject, spec.payload)
	return {"chunks":ink, "sparks":[ink[1], ink[2]], "light":ink[1], "n":13}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	var out := []
	Emblem.icon(out, spec.subject, spec.payload, Vector3.ZERO, lens.k, 0.0 if quiet else t)
	return out


func flare(at: Vector3, k: float) -> void:
	if pops.size() < 7:
		pops.append({"at":at, "k":k, "born":age})
	splash(at, UP, 6, 1.48, 0.043, Emblem.palette(spec.subject, spec.payload), 0.62)
	if not told.has("snap"):
		cue("impact_floor", at)
		note("snap", at)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var strength := clampf(frac * load_k(level), 0.13, 1.0)
	var cells: int = (f as Creature).visual.cell_count() if _check_scales and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * float(cfg.impact) * strength, spec.subject)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"measured_cast", get_instance_id())
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * strength), 0.52, 1.0))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(strength))
	_reserve_front(f, p, h)
	if _check_scales:
		_watch_section(h, f, p, cells, {"at":h.point, "flat":flat, "k":level, "push":push})
	else:
		_mass_contact(f, p, h.point, flat, level, push)
	return true


# A Pinweight must sample incoming geometry before the damage queue
# changes the limb. Do not apply any force or spawn a stud at this point.
func _reserve_front(_f: Fighter, _p: VoxelPart, _h: HitEvent) -> void: pass


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section != null and not q.f.untouchable and BodyStep.hostile(self, q.f):
			_mass_contact(q.f, section, q.at, q.flat, q.k, q.push)


func _mass_contact(f: Fighter, p: VoxelPart, face: Vector3, flat: Vector3, k: float, push: float) -> void:
	note("pressure", f.get_instance_id())
	note("scale_hit", k)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	flare(face, k)
	var look := DrawGauge.pay(spec.subject)
	look.colors = Emblem.palette(spec.subject, spec.payload)
	pay_off_at(f, flat, push / maxf(0.1, Tuning.f("knockback.gain_hit")), look, spec.subject, p, face)
	rider(f, p, face, flat, k)


func rider(_f: Fighter, _p: VoxelPart, _face: Vector3, _d: Vector3, _k: float) -> void: pass


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and not _sampled and not is_instance_valid(jet.hit.get("fighter")):
		_sampled = true
		on_surface({"at":jet.to, "dir":jet.dir, "normal":-jet.dir, "collider":jet.hit.get("collider")}, at_range(jet.from.distance_to(jet.to)))


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	# A grounded spark belongs to Waxing Flight. Nothing here conducts into Earth.
	if retired or school != "size":
		return
	for q: Dictionary in loans.duplicate():
		if Loose.valid(q) and q.body.global_position.distance_to(at) <= r + 0.39:
			give_back(q)
	for q: Dictionary in changes.values():
		if touches(q, at, r):
			shrink_back(q)
	if distance_body:
		reverse_at(at, r)


func touches(q: Dictionary, at: Vector3, r: float) -> bool:
	return is_instance_valid(q.f) and is_instance_valid(q.f.torso) and (q.f.torso.global_position.distance_to(at) <= r + 0.73 or (is_instance_valid(q.p) and q.p.global_position.distance_to(at) <= r + 0.27))


func paint(out: Array) -> void:
	Emblem.show(self, out)
	details(out)


func glows() -> Array:
	var ink := Emblem.palette(spec.subject, spec.payload)
	var lamps := []
	for q: Dictionary in pops + marks + fields:
		lamps.append({"at":q.at + UP * 0.27, "e":1.14, "r":1.9, "c":ink[1]})
		if lamps.size() == 3:
			break
	return lamps
