extends "res://scripts/duel/pairs/wind_lane.gd"
const Rule := preload("res://scripts/duel/pairs/even_step_art.gd")
const SOLE := &"even_sole"
var _laced := false
var _unbound := false


func release_look() -> Dictionary:
	return {"chunks": Rule.SEA, "sparks": Rule.RIM, "n": 11, "light": Rule.RIM[1]}


func trace_look() -> Dictionary:
	return {"kind": "plaster", "colors": Rule.SEA, "fill": 0.14, "size": 0.066, "top": 0.83,
		"climb_s": 0.14, "burn_s": 0.18, "linger_s": 0.96}


func bolt() -> void:
	wind(ev.tip, ev.aim_dir, float(cfg.far_m), 0.0, float(cfg.half_deg), float(cfg.spread_s))
	cue("snow_wind", ev.tip)


func burst() -> void:
	wind(ev.tip, ev.aim_dir, float(cfg.fan_m), 0.0, float(cfg.fan_deg), float(cfg.spread_s))
	cue("snow_wind", ev.tip)


func beam_wide() -> float:
	return float(cfg.rail_m)


func wall() -> void:
	lasting = true
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.wall_k))
	cue("hand_close", ev.lock_point)


func nova() -> void:
	var from := source.torso.global_position - UP * 0.18
	# A very low casting pose can put the waist offset under the floor.
	# Keep the gust above the actual stance surface. Cover still blocks it.
	from.y = maxf(from.y, minf(source.ground_level + 0.16, source.torso.global_position.y + 0.13))
	wind(from, flat_aim(), minf(float(cfg.ring_m), float(cfg.ring_goal_m) - 0.25), 1.41, 0.0, float(cfg.spread_s), 1.0, true)
	cue("snow_wind", from)


func raise() -> void:
	mouth = spot_ahead()
	lasting = mouth.is_finite()
	if lasting:
		cue("orb_seat", mouth)


func imbue() -> void:
	super()
	_laced = true
	var soles: Dictionary = source.get_meta(SOLE, {})
	soles[get_instance_id()] = true
	source.set_meta(SOLE, soles)
	note("grounded")


func unlace() -> void:
	if not _laced:
		return
	_laced = false
	if is_instance_valid(source) and source.has_meta(SOLE):
		var soles: Dictionary = source.get_meta(SOLE)
		soles.erase(get_instance_id())
		if soles.is_empty():
			source.remove_meta(SOLE)


func stride_m() -> float:
	return Tuning.f("combo.air_arcane.shove_m") * Tuning.f("combo.payload_share")


func begin(f: Fighter, d: Vector3, q: Dictionary) -> void:
	var gap := stride_m()
	var at := f.torso.global_position
	if _unbound:
		if not Step.anchored(self, f):
			Knockback.push_only(f, Knockback.body_mass(f) * 0.78, d, at, "air")
		note("plain")
		return
	if spec.form in ["nova", "raise"] and q.get("ring", false):
		var a: Vector3 = q.from
		gap = clampf(float(cfg.ring_goal_m) - (at - a).slide(UP).length(), 0.0, gap)
	elif spec.form == "beam":
		var axis := d.slide(UP).normalized()
		var a: Vector3 = q.from
		var x := (at - a).dot(axis)
		if not q.has("plane"):
			var furthest := x
			for actor: Fighter in others():
				if valid_foe(actor) and contains(q, actor.torso.global_position) and sees(a, actor.torso.global_position):
					furthest = maxf(furthest, (actor.torso.global_position - a).dot(axis))
			q.plane = furthest + gap
		gap = clampf(float(q.plane) - x, 0.0, gap + float(cfg.rail_m))
	Step.add(self, f, d, gap, float(cfg.step_mps))


func step_wind(_dt: float) -> void:
	if mouth.is_finite() and age >= float(cfg.launch_s):
		var a := mouth + UP * 0.8
		wind(a, flat_aim(), float(cfg.rise_m), 1.45, 0.0, float(cfg.spread_s), 1.0, true)
		cue("snow_wind", a)
		note("chimed", mouth)
		mouth = Vector3.INF
	if posts.is_empty() or age < float(cfg.arm_s):
		return
	for f: Fighter in others():
		if not valid_foe(f) or struck.has(f.get_instance_id()):
			continue
		for a: Vector3 in posts:
			if flat_gap(f, a) > float(cfg.post_m):
				continue
			var origin := a + UP * float(cfg.wall_h) * 0.51
			var p := brushes(f, origin, float(cfg.post_m)) if f is Creature else f.torso
			if is_instance_valid(p) and absf(p.global_position.y - origin.y) < 1.12 and sees(origin, p.global_position):
				var d := flat_aim()
				if d.dot(p.global_position - origin) < 0.0:
					d = -d
				if contact(f, p, p.global_position, d, 1.0):
					note("crossed", a)
				break


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "earth" and shut_wind(at, r, true):
		note("blocked", at)
		cue("brand_clang", at)
	elif school == "space":
		var met := false
		for q: Dictionary in fronts:
			met = met or near_wind(q, at, r)
		if not steady.is_empty():
			met = met or near_wind(steady, at, r)
		for p: Vector3 in posts:
			met = met or Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.wall_h)).distance_to(at) <= r
		if coat > 0.0 and source.torso.global_position.distance_to(at) <= r:
			coat = 0.0
			unlace()
			met = true
		if mouth.is_finite() and mouth.distance_to(at) <= r:
			met = true
		if not trap.is_empty() and trap.at.distance_to(at) <= r:
			met = true
		if shut_wind(at, r, false) or met:
			_unbound = true
			note("unbound", at)
			cue("orb_seat", at)


func paint(out: Array) -> void: Rule.paint(out, self)
func glows() -> Array: return Rule.glow(self)
