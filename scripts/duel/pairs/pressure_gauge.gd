extends "res://scripts/duel/pairs/measured_cast.gd"
## AO. One ward payment, one wound and one physical response per victim.
## The front, size lease and missile grip have independent lifetimes.
const Loose := preload("res://scripts/duel/pairs/loose_measure.gd")
const Haul := preload("res://scripts/duel/pairs/hour_cargo.gd")
const DrawGauge := preload("res://scripts/duel/pairs/gauge_art.gd")
const Brace := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
var loans := []
var taken := 0
var sample_due := 0.0


func release_look() -> Dictionary:
	var ink := DrawGauge.palette(spec.subject)
	return {"chunks":ink, "sparks":[ink[2], ink[3]], "light":ink[1], "n":13}


func _size(_p: SolidPieces.Piece) -> void:
	# Neither a shard nor a flying stone changes size in flight.
	pass


func borrow(b: Node3D, k: float, span: float, carried := false) -> bool:
	var q := Loose.change(self, b, k, age + span, carried)
	if q.is_empty():
		return false
	loans.append(q)
	taken += 1
	flare(b.global_position, k)
	return true


func give_back(q: Dictionary) -> void:
	loans.erase(q)
	Loose.finish(q)


func after(dt: float) -> void:
	for q: Dictionary in loans.duplicate():
		if age >= float(q.end) or not Loose.valid(q):
			give_back(q)
	super(dt)


func busy() -> bool:
	return not loans.is_empty() or super()


func retire() -> void:
	if not retired:
		for q: Dictionary in loans.duplicate():
			give_back(q)
	super()


func felt(school: String, at: Vector3, radius: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "size":
		return
	for q: Dictionary in loans.duplicate():
		if Loose.valid(q) and q.body.global_position.distance_to(at) <= radius + 0.39:
			give_back(q)
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and (q.f.torso.global_position.distance_to(at) <= radius + 0.73 or (is_instance_valid(q.p) and q.p.global_position.distance_to(at) <= radius + 0.27)):
			shrink_back(q)
	reverse_at(at, radius)


func flare(at: Vector3, k: float) -> void:
	if pops.size() < 7:
		pops.append({"at":at, "k":k, "born":age})
	splash(at, UP, 6, 1.62, 0.043, DrawGauge.palette(spec.subject), 0.68)
	if not told.has("snap"):
		cue("impact_floor", at)
		note("snap", at)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.missing or p.severed:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var strength := clampf(frac, 0.08, 1.0)
	var cold: bool = spec.subject == "ice"
	var cells: int = (f as Creature).visual.cell_count() if _check_scales and trial_id <= 0 and f is Creature else 0
	var h := blow(f, p, at, d, budget * float(cfg.impact) * strength, spec.subject, "stab" if cold else "blunt", -1.0 if cold and not _check_scales else 0.0)
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"measured_cast", get_instance_id())
	if _check_scales and f is Creature and trial_id > 0:
		h.set_meta(&"gauge_body", true)
	var pit := float(cfg.pit_m) * clampf(sqrt(spec.power * strength), 0.52, 1.0)
	var k := level
	if spec.subject == "telekinesis":
		h.set_meta(&"mark_motion", "time")
		h.set_meta(&"depth_k", float(cfg.shallow_k if reverse else cfg.deep_k))
		k = Tuning.f("size.payload_step_up" if reverse else "size.payload_step_down")
		pit *= 1.29 if reverse else 0.75
	elif not _check_scales and (cold or (spec.subject == "air" and not told.has("pressure"))):
		k = measure(f, p)
	eats(h, pit)
	var push := minf(Tuning.f("combo.max_push"), float(cfg.push_mps) * sqrt(strength))
	if distance_body:
		push = spread(push, k, f, flat)
	if _check_scales:
		# Reserve the share now. Broad Front never draws a second budget
		# from the remaining impulse when several people stand in its lane.
		_measure_hits.watch(h, f, p, cells, self, {"upon_receipt":true, "k":k, "flat":flat, "push":push, "lp":p.to_local(h.point)})
	else:
		_drive_pressure(f, p, h.point, flat, k, push)
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		if not BodyStep.hostile(self, q.f) or not eligible(q.f):
			continue
		var receiver: VoxelPart = q.p
		if q.has("arrival"):
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival", {})
			receiver = stamp.get("receiver")
		if not is_instance_valid(receiver) or receiver.fighter != q.f or receiver.severed or receiver.missing or receiver.stone or receiver.freeze:
			continue
		if not _held_contact(q.h):
			continue
		var k: float = q.k
		var at: Vector3 = q.p.to_global(q.lp) if q.p == receiver else q.h.point
		if spec.subject == "ice" or (spec.subject == "air" and not told.has("pressure")):
			k = measure(q.f, receiver)
		if spec.subject == "ice":
			# Only the confirmed contact frosts a limb, once. Never
			# pre-coat a refused receiver on the director's way in.
			q.h.heat = -1.0
			SpellHits.element_side(q.h, q.f, receiver, at)
		_drive_pressure(q.f, receiver, at, q.flat, k, q.push)


func _held_contact(_h: HitEvent) -> bool:
	return true


func _drive_pressure(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, k: float, push: float) -> void:
	if not distance_body and spec.subject == "air" and k > 1.0:
		push *= 0.82
	note("pressure", f.get_instance_id())
	note("scale_hit", k)
	note("drive", push)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	received(f, p, at, flat, k)
	var school := "air" if distance_body else ("time" if spec.subject == "telekinesis" else String(spec.subject))
	pay_off(f, flat, push / maxf(0.1, Tuning.f("knockback.gain_hit")), DrawGauge.pay(spec.subject), school)


func spread(push: float, _k: float, _f: Fighter, _flat: Vector3) -> float:
	return push


func paint(out: Array) -> void:
	DrawGauge.paint(self, out)
	details(out)


func glows() -> Array:
	var ink := DrawGauge.palette(spec.subject)
	var lights := []
	for site: Dictionary in pops + marks + fields:
		lights.append({"at":site.at + UP * 0.36, "e":0.95, "r":1.86, "c":ink[1]})
		if lights.size() == 3:
			break
	return lights
