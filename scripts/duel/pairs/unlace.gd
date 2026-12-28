extends "res://scripts/duel/pairs/arc_edge.gd"
## The impulse remains an Arcane one. Its carried edge is spent on clothes,
## never on another stage of a deep cut.
const Line := preload("res://scripts/duel/pairs/unlace_line.gd")
var traced := {}
var _post_fired := false
var volley := {}


func _prepare(h: HitEvent) -> void:
	super(h)
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	if h.kind == "cut":
		h.set_meta(&"unlace", true)
		var first := float(Tuning.arr("blades.cut_depth_cm")[0]) * 0.01
		h.set_meta(&"depth_k", minf(first / (0.30 * _scale), by_size("depth") * Tuning.f("combo.payload_share")))
	else:
		h.set_meta(&"depth_k", 0.072)


func bearing(_f: Fighter, _p: VoxelPart, d: Vector3) -> Vector3:
	var rise := UP.slide(d)
	return rise.normalized() if rise.length_squared() > 0.01 else _flat_edge(d)


func landed_edge(f: Fighter, p: VoxelPart, h: HitEvent, _res: Dictionary) -> void:
	if not h.has_meta(&"unlace"):
		return
	var id := f.get_instance_id()
	# A stationary beam cannot strip the same fastening twice. Moving the
	# aim to a new part can follow that part's seam within the paid budget.
	var slots: Dictionary = traced.get(id, {})
	if slots.has(p.part_name) or (not slots.is_empty() and spec.form != "beam"):
		return
	slots[p.part_name] = true
	traced[id] = slots
	Line.cross_line(self, f, p, h)


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, 1.0)
	cue("orb_seat", ev.tip)


func burst() -> void:
	# A short press across a fan of bearings. Every visible foe inside
	# gets its own line, rather than a choice of three flying blades.
	var a := ev.tip
	var d := ev.aim_dir
	volley = {"from": a, "dir": d, "born": age}
	cue("release_blades", a)
	for f: Fighter in others():
		if not _valid(f):
			continue
		for at: Vector3 in meets_at(f, a, d, float(cfg.burst_m)) + [f.torso.global_position]:
			var off := at - a
			if off.length() > float(cfg.burst_m) or off.normalized().dot(d) < cos(deg_to_rad(float(cfg.burst_deg))) or not sees(a, at):
				continue
			var p := brushes(f, at, 0.92) if f is Creature else f.torso
			if p != null:
				_slice(f, p, at, off.normalized(), 1.0)
				break


func raise() -> void:
	hunt = spot_ahead()
	if not hunt.is_finite():
		return
	var goal := hunt
	var near_m := float(cfg.vent_m)
	for f: Fighter in others():
		if not _valid(f):
			continue
		var foot := ground(f.torso.global_position)
		if foot.is_finite() and foot.distance_to(hunt) < near_m and sees(hunt + UP * 0.27, foot + UP * 0.27):
			near_m = foot.distance_to(hunt)
			goal = foot
	hunt = goal
	lasting = true
	cue("orb_seat", hunt)


func _hunt() -> void:
	if not _post_fired:
		_post_fired = true
		cue("release_blades", hunt)
		note("post", hunt)
	for f: Fighter in others():
		if not _valid(f) or struck.has(f.get_instance_id()):
			continue
		var q := Geometry3D.get_closest_point_to_segment(f.torso.global_position, hunt, hunt + UP * float(cfg.wall_high_m))
		var p := brushes(f, q, float(cfg.post_r)) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var point := p.to_global(p.to_local(q).clamp(-p.half_ext, p.half_ext))
		if q.distance_to(point) <= float(cfg.post_r) and sees(q, point):
			var d := (p.global_position - q).slide(UP).normalized()
			_slice(f, p, point, d if not d.is_zero_approx() else flat_aim(), 1.0)


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if is_instance_valid(b) and b.kind == "stone":
		note("stone", at)
		cue("brand_clang", at)
	# The Arcane body strikes cover. It never sticks as a Razor in wood.
	if is_instance_valid(b) and not b.broken and not swept and not _props.has(b):
		_props[b] = true
		b.struck(at, budget * k, way)


func work(dt: float) -> void:
	if age >= float(cfg.fan_s):
		volley.clear()
	super(dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "space" and alter(at, r, true):
		note("swallowed", at)
	elif school in ["earth", "ice"] and alter(at, r, false):
		note("sheathed", at)


func hazard(at: Vector3) -> Vector3:
	if hunt.is_finite() and near_flat(at, hunt, float(cfg.post_r)):
		return hunt
	return super(at)


func paint(out: Array) -> void:
	super(out)
	if not volley.is_empty():
		CutArt.fan(out, volley, float(cfg.burst_deg), float(cfg.burst_m), float(cfg.fan_s), age)
