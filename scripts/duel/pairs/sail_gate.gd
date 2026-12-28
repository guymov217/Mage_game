extends "res://scripts/duel/pairs/gate_wind.gd"
## Slingshot. Entry is behind the actual pressure contact. A torso has
## to move through it before it closes. Only that crossing spends a trip.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const Pass := preload("res://scripts/duel/pairs/sail_pass.gd")
const Fall := preload("res://scripts/duel/pairs/portal_transit.gd")
var wind: Gale
var trips := []
var trips_used := 0


func start() -> void:
	wind = Gale.new(self, float(cfg.wind_mps))
	super()


func bolt() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.reach_m), float(cfg.front_s))
	cue("hand_out", ev.tip)


func burst() -> void:
	wind.blow(source.torso.global_position, flat_aim(), float(cfg.fan_deg), float(cfg.burst_m), float(cfg.front_s))
	cue("hand_out", ev.tip)


func nova() -> void:
	wind.blow(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m), float(cfg.front_s))
	cue("hand_out", ev.tip)


func channel(ray: Dictionary) -> void:
	var reach: float = minf(float(cfg.beam_m), ray.from.distance_to(ray.to) + 0.67)
	wind.blow(ray.from, ray.dir, float(cfg.lane_deg), reach, float(cfg.front_s))


func site(at: Vector3, radius: float, kind: String) -> void:
	var delay := 0.0 if kind == "rune" else float(cfg.arm_s)
	gates.append({"at":at, "r":radius, "kind":kind, "born":age, "dir":flat_aim(),
		"due":age + delay, "until":age + delay + (float(cfg.gate_s) if kind == "wall" else 0.5)})
	cue("charge_hum_rise", at)


func imbue() -> void:
	super()
	# The wearer may back through this visible entry while the coat
	# is intact. A paying hit spends the coat before it can move him.
	var g := Pass.preview(self, source, -flat_aim(), true)
	if not g.is_empty():
		gates.append(g)
		note("escape", g.at)


func after_pressure(f: Fighter, way: Vector3, low: bool) -> void:
	if low or trips_used >= int(cfg.mouths_n) or (spec.form in ["bolt", "beam"] and trips_used > 0):
		return
	if spec.form == "imbue":
		gates.clear()
	var g := Pass.preview(self, f, way, false)
	if g.is_empty():
		note("unsafe", f.torso.global_position)
		return
	trips_used += 1
	gates.append(g)
	cue("charge_hum_rise", g.exit)
	note("goal", g.to)


func _front() -> void:
	for g: Dictionary in wind.gusts:
		var reaches := []
		for f: Fighter in others():
			if not ready_for(f) or struck.has(f.get_instance_id()):
				continue
			for at: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
				var sample := wind.at(g, at)
				if float(sample[0]) <= 0.0 or not sees(g.from, at):
					continue
				var way: Vector3 = sample[1] if g.ring else g.dir
				reaches.append({"f":f, "d":way, "k":lerpf(0.72, 1.0, clampf(float(sample[0]), 0.0, 1.0)), "gap":at.distance_squared_to(g.from)})
				break
		reaches.sort_custom(func(a, b): return a.gap < b.gap)
		for q: Dictionary in reaches:
			pressure(q.f, g.from, q.d, q.k)


func _site(g: Dictionary) -> void:
	if age < float(g.due):
		return
	var from: Vector3 = g.at + UP * 0.87
	for row_hit: Array in near(from, float(g.r)):
		var f: Fighter = row_hit[0]
		if not ready_for(f) or struck.has(f.get_instance_id()):
			continue
		var d: Vector3 = g.dir
		if g.kind == "raise" and flat_gap(f, g.at) > 0.23:
			d = (f.torso.global_position - from).slide(UP).normalized()
		if pressure(f, from, d, 0.9) and g.kind == "rune":
			gates.erase(g)
			break


func _admit(g: Dictionary) -> void:
	if not is_instance_valid(g.f) or not Pass.allowed(self, g.f, g.own) or (g.own and coat <= 0.0):
		gates.erase(g)
		return
	var f: Fighter = g.f
	var here := f.torso.global_position
	var dr: Vector3 = (here - (g.at as Vector3)).slide(UP)
	var along := dr.dot(g.dir)
	if dr.slide(g.dir).length() > float(g.rim) or along < -1.65 or along > 1.07:
		gates.erase(g)
		return
	var speed := f.torso.linear_velocity.dot(g.dir)
	if age < float(g.due) or along < 0.0 or speed < (0.31 if g.own else 0.04):
		return
	var base := ground(here)
	gates.erase(g)
	if not base.is_finite() or not sees(here, g.at + UP * 0.91):
		return
	# The live push after the hit, never a prescribed boost. All uses
	# of the original wound have drained before the delayed passage.
	var q := Pass.cross(self, g, base, speed)
	if q.is_empty():
		return
	if g.own:
		coat = 0.0
	trips.append(q)
	note("carried", q.carry_mps)
	air_marks.append({"a":here, "b":g.exit, "d":g.dir, "born":age, "last":age + 0.39})
	splash(g.exit, g.dir, 16, 3.1, 0.082, Pennant.CHIPS, 0.83)


func _land(q: Dictionary) -> void:
	var f: Fighter = q.f
	var at: Vector3 = q.foot
	note("skid", at)
	cue("impact_floor", at)
	air_marks.append({"a":at, "b":at + UP * 0.09, "d":q.dir, "born":age, "last":age + 0.46})
	splash(at + UP * 0.11, -q.dir + UP * 0.42, 17, 2.48, 0.063, Pennant.CHIPS, 0.82)
	# Preserve existing lateral motion only, with no second shove.
	if not f is Creature and f.state == "stand" and not Brace.low(f) and not Brace.braced(f, q.dir, 0.48):
		var v := f.torso.linear_velocity.slide(UP)
		var along := maxf(0.0, minf(float(q.carry_mps), v.dot(q.dir)))
		if along > 0.16:
			f.reel_v = q.dir * along
			f.reel_s = float(cfg.skid_s)
			f.reel_t = f.reel_s
	if q.own or not ready_for(f):
		return
	var p := brushes(f, skin_at(f, at), 0.92) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var h := blow(f, p, p.global_position, -UP, Fall.fall_J(self, q, float(cfg.fall_k)), "gravity")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.pit_m) * 0.43)
		note("landed", p)


func advance(dt: float) -> void:
	wind.step(dt)
	_front()
	var read := age >= read_t
	if read:
		read_t = age + float(cfg.read_s)
	for g: Dictionary in gates.duplicate():
		if age >= float(g.until):
			gates.erase(g)
		elif g.has("f"):
			_admit(g)
		elif read:
			_site(g)
	for q: Dictionary in trips.duplicate():
		var status := Fall.step(self, q, dt)
		if status != "":
			trips.erase(q)
			if status == "landed":
				_land(q)


func arcane(at: Vector3, r: float) -> void:
	super(at, r)
	for g: Dictionary in gates.duplicate():
		if g.has("f") and at.distance_to(g.at + UP * 0.92) <= r + float(g.rim):
			gates.erase(g)
			note("closed", g.at)
	for q: Dictionary in trips.duplicate():
		if at.distance_to(q.exit) <= r + 0.86:
			Fall.end(self, q)
			trips.erase(q)
			note("closed", q.exit)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g, at)[0]) > 0.0 and sees(g.from, at):
			wind.gusts.erase(g)
			note("blocked", at)


func interrupt(_at: Vector3, _r: float) -> void:
	for q: Dictionary in trips.duplicate():
		if is_instance_valid(q.f) and lifted.has(q.f.get_instance_id()):
			Fall.end(self, q)
			trips.erase(q)


func active() -> bool:
	return not trips.is_empty() or (wind != null and not wind.gusts.is_empty())


func retire() -> void:
	if retired:
		return
	for q: Dictionary in trips:
		Fall.end(self, q)
	trips.clear()
	if wind != null:
		wind.gusts.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()
