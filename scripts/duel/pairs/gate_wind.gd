extends "res://scripts/duel/pairs/wind_weight.gd"
## The incoming wind carries a body. The reverse order carries only
## smoke, and applies its impulse from the telegraphed side.
const Brace := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const Pennant := preload("res://scripts/duel/pairs/gate_wind_art.gd")
const Door := preload("res://scripts/duel/pairs/portal_mouth.gd")
const FloorCheck := preload("res://scripts/duel/pairs/open_grave_exit.gd")
var flank := false
var read_t := 0.0
var air_marks := []
var _last_cue := {}


func start() -> void:
	flank = spec.subject == "space"
	super()
	# WindWeight's deferred coat route can either launch the pressure
	# at once or leave a site by the real attacker's feet.
	down = flank


func cue(id: String, at: Vector3) -> void:
	# A row or a ring opens on one beat.
	if age - float(_last_cue.get(id, -1.0)) < 0.049:
		return
	_last_cue[id] = age
	super(id, at)


func release_look() -> Dictionary:
	return {"chunks":[Pennant.DEEP, Pennant.TEAL], "sparks":[Pennant.CREAM, Pennant.LIME], "light":Pennant.TEAL, "n":13}


func after_pressure(_f: Fighter, _way: Vector3, _low: bool) -> void: pass


func pressure(f: Fighter, from: Vector3, d: Vector3, k: float, _radial := Vector3.ZERO) -> bool:
	if not ready_for(f) or struck.has(f.get_instance_id()) or (_coat_target != 0 and f.get_instance_id() != _coat_target):
		return false
	var at := skin_at(f, from)
	if not sees(from, at):
		return false
	var p: VoxelPart
	if f is Creature:
		p = brushes(f, at, 0.9)
	else:
		var trace := SpellPhysics.beam_contact(from, at, source)
		if trace.get("fighter") == f:
			p = trace.part
			at = trace.at
		elif trace.is_empty() and from.distance_to(at) < 0.61:
			p = brushes(f, from, 0.74)
		else:
			return false
	if not is_instance_valid(p) or p.severed or p.missing:
		return false
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var incoming := from.direction_to(at) if flank else axis
	if warded(f, incoming if not incoming.is_zero_approx() else axis, at, "air"):
		return false
	var low := Brace.low(f)
	if low:
		k *= 0.52
		note("braced", f)
	var amount := budget * float(cfg.hit_k) * k
	var h := blow(f, p, at, axis, amount * (0.51 if p == f.head else 1.0), "air")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.52, 1.0))
	var dv := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.54, 1.0)
	if flank:
		dv *= Tuning.f("combo.payload_share") * Tuning.f("spell.payload_push_blast")
	dv = minf(minf(Tuning.f("combo.max_push"), float(home.room.limits().dv_mps)), dv)
	if low or Knockback.guarded(f):
		dv *= 0.21
	pay_off(f, axis, dv / maxf(Tuning.f("knockback.gain_hit"), 0.1), Pennant.pay(), "air")
	note("pressure", f.get_instance_id())
	note("contact", p)
	note("direction", axis)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	impacts.append({"at":at, "dir":axis, "born":age})
	after_pressure(f, axis, low)
	return true


func wall() -> void:
	super()
	var walls := []
	for c: Variant in home.casts:
		if is_instance_valid(c) and not c.retired and c.source == source and c.spec.form == "wall" and "air_marks" in c:
			walls.append(c)
	while walls.size() > Tuning.i("duel.max_walls"):
		walls.pop_front().retire()


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
		note("closed", at)
	for g: Dictionary in gates.duplicate():
		var p: Vector3 = g.get("exit", g.at + UP * 0.77)
		if at.distance_to(p) <= r + float(g.get("rim", 0.6)):
			gates.erase(g)
			note("closed", p)
			cue("bubble_pop", p)


func work(dt: float) -> void:
	if not retired and not home.live():
		retire()
		return
	air_marks = air_marks.filter(func(q): return age < float(q.last))
	super(dt)


func busy() -> bool:
	return not air_marks.is_empty() or super()


func retire() -> void:
	air_marks.clear()
	super()


func paint(out: Array) -> void:
	Pennant.paint(self, out)


func glows() -> Array:
	if not gates.is_empty():
		var g: Dictionary = gates[0]
		return [{"at":g.get("exit", g.at + UP * 0.62), "c":Pennant.LIME if flank else Pennant.TEAL, "e":1.16, "r":1.84}]
	return super()
