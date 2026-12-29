extends "res://scripts/duel/pairs/door_cast.gd"
const CreatureSurfaceTrace := preload("res://scripts/creatures/creature_trace.gd")
const Edge := preload("res://scripts/duel/pairs/weight_edge.gd")
var _fan := 0.0
var _history := {}


func release_look() -> Dictionary:
	return Edge.look()


func exit_vector(at: Vector3) -> Vector3:
	if spec.form == "rune":
		return UP * float(cfg.drop_m)
	var across := flat_aim() if spec.form != "nova" else (at - feet_point()).slide(UP).normalized()
	var y := float(cfg.low_m) if spec.form == "raise" else float(cfg.height_m)
	return across.rotated(UP, _fan) * float(cfg.offset_m) + UP * y


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	var n := marks.size()
	super(at, r, k, wait, single)
	if marks.size() <= n:
		return
	var q: Dictionary = marks.back()
	q["heel"] = spec.form == "rune"
	if q.heel:
		q.exit = q.at + UP * 0.082
		q.dir = UP
	q["twist"] = _fan


func burst() -> void:
	var at := ground(feet_point() + flat_aim() * float(cfg.blast_m))
	if not at.is_finite() or not sees(ev.tip, at + UP * 0.44):
		return
	for s: int in [0, -1, 1]:
		_fan = float(s) * 0.64
		_point(at, float(cfg.burst_m), 0.68)
	_fan = 0.0


func unfold(q: Dictionary) -> void:
	q["end"] = age + (float(cfg.post_s) if spec.form in ["wall", "raise"] else 0.282)
	q["spent"] = false
	q["from"] = q.exit
	q["to"] = q.at + UP * (0.62 if q.heel else 1.17)
	cue("stone_whistle", q.exit)
	note("whistle", q.exit)


func _cap(f: Fighter, p: VoxelPart) -> int:
	if f.sever_rules.is_empty():
		return Tuning.i("chip.vox_min")
	var axis: int = p._root_axis()[0] if p.def.get("ca") != null else 1
	var layers := maxi(1, p.grid[axis])
	var fraction := float(f.sever_rules.get("stage_lost_share", 0.0))
	var room := maxi(0, ceili(fraction * float(p.fx.size()) / layers) - 1)
	if p.fracture >= 1 or p.hanging:
		room = maxi(room, p.fx.size() - p.alive_count + Tuning.i("chip.vox_min"))
	return room


## A creature can enclose the mouth in its locomotion box while the
## drawn blade is still out in the air. Find real ink in the existing
## forward wedge. An occupied start is not an exposed entry face.
func _blade_skin(q: Dictionary, a: Creature) -> Dictionary:
	var mouth: Vector3 = q.exit
	var axis: Vector3 = q.dir
	var span := float(cfg.offset_m)
	var projected := clampf((a.torso.global_position - mouth).dot(axis), 0.61, span)
	var upper := 2.38 - (mouth.y - (q.at as Vector3).y)
	var edge := minf(float(cfg.edge_m), float(q.gate.r))
	var side := axis.cross(UP)
	var targets := [q.at + UP * 1.17, mouth + axis * projected + UP * upper,
		mouth + axis * span + UP * upper, mouth + axis * 0.61 + UP * upper]
	for lip: Vector3 in [Vector3.ZERO, UP * edge, side * edge, -side * edge, -UP * edge]:
		var start := mouth + lip
		for target: Vector3 in targets:
			var hit := CreatureSurfaceTrace.actor(a, start, target - start, 0.0)
			if hit.is_empty():
				continue
			if float(hit.fraction) <= CreatureSurfaceTrace.EPS:
				break
			var at: Vector3 = hit.position
			if mouth.direction_to(at).dot(axis) < 0.41 or absf(at.y - q.at.y) > 2.38:
				continue
			if not sees(mouth, start) or not sees(start, at):
				return {}
			hit["start"] = start
			return hit
	return {}


func _cut(q: Dictionary, f: Fighter) -> void:
	var id := f.get_instance_id()
	if struck.has(id) or not eligible(f, q.single) or flat_gap(f, q.at) > float(q.r) or q.seen.has(id):
		return
	var from: Vector3 = q.exit
	var p := brushes(f, from, float(cfg.offset_m) + float(q.r) + 0.97) if f is Creature else (leg(f) if q.heel else f.torso)
	if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze:
		return
	var aim := p.global_position
	if f is Creature:
		aim = skin_at(f, from)
	elif q.heel:
		aim = p.to_global(Vector3.DOWN * p.half_ext.y * 0.74)
	var edge_start := from
	if f is Creature and not q.heel and from.direction_to(aim).dot(q.dir) < 0.41:
		var contact := _blade_skin(q, f)
		if contact.is_empty():
			return
		aim = contact.position
		edge_start = contact.start
		p = contact.collider
		if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze:
			return
	if absf(aim.y - q.at.y) > 2.38 or from.distance_to(aim) > float(cfg.range_m) or not sees(from, aim):
		return
	var d := from.direction_to(aim)
	if not q.heel and (d.dot(q.dir) < 0.41 or Mouth.guarded(self, f, q.gate, aim, "blades")):
		return
	q.seen[id] = true
	if p.stone or p.frozen_until > VoxelPart.clock() or SpellHits.turned_by_ice(p, "cut", "blades"):
		note("stopped", p)
		cue("brand_clang", aim)
		return
	if q.heel:
		d = UP
	var k := float(q.k) * Tuning.f("combo.payload_share")
	var h := blow(f, p, aim, d, budget * k, "blades", "cut")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", minf(by_size("depth"), float(cfg.bruised_k) if p == f.head or p == f.torso else 1.0))
	if not f is Creature:
		h.set_meta(&"drop_limit", _cap(f, p))
	var side := d.cross(UP).normalized() if absf(d.y) < 0.95 else flat_aim().cross(UP)
	SpellHits.set_edge(h, side.rotated(d, PI / 6.0 + float(q.twist)) * float(cfg.edge_m))
	SpellHits.set_cast(h, _history)
	var flat := d.slide(UP).normalized() if not q.heel else -flat_aim()
	var recoil := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.71, 1.0)
	pay_off(f, flat, recoil / maxf(0.1, Tuning.f("knockback.gain_hit")), Edge.print_of(), "blades")
	q.from = edge_start
	q.to = h.point
	note("back_cut", p)
	note("pressure", id)
	if spec.form == "imbue":
		note("returned", id)
	splash(h.point, side, 7, 1.44, 0.042, Edge.PALE, 0.95)
	cue("impact_blades_body", h.point)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if age - float(q.t) < float(cfg.stab_s):
		return
	if q.spent and (not read or spec.form not in ["wall", "raise"]):
		return
	q.spent = true
	for f: Fighter in others():
		_cut(q, f)


func _break(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in marks.duplicate():
		if Geometry3D.get_closest_point_to_segment(at, q.exit, q.at + UP * 1.02).distance_to(at) <= r + 0.25:
			marks.erase(q)
			note("shattered", at)
	for q: Dictionary in fields.duplicate():
		if Geometry3D.get_closest_point_to_segment(at, q.exit, q.to).distance_to(at) <= r + 0.25:
			finish(q)
			note("shattered", at)
	if told.has("shattered"):
		cue("brand_clang", at)


func cold(at: Vector3, r: float) -> void:
	_break(at, r)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "earth":
		_break(at, r)


func details(out: Array) -> void:
	if not trap.is_empty():
		for i in 3:
			var a := flat_aim().rotated(UP, TAU * i / 3.0)
			var at: Vector3 = trap.at + a * 0.44 + UP * 0.089
			Edge.edge(out, at, -a, a.cross(UP), 0.13, age)
	if coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for sign_: int in [-1, 1]:
			var a := flat_aim().rotated(UP, sign_ * 1.48 + sin(age * 3.4) * 0.24)
			Edge.edge(out, source.torso.global_position + a * 0.51, a, UP.rotated(a, age * 5.27), 0.23, age)
	for q: Dictionary in fields:
		var t := age - float(q.t)
		var d: Vector3 = q.dir
		var edge: Vector3 = d.cross(UP).normalized() if not q.heel else q.axis.cross(UP)
		var u := minf(1.0, t / float(cfg.stab_s))
		var tip: Vector3 = q.from.lerp(q.to, u)
		var tangent := edge.rotated(d, PI / 6.0 + float(q.twist) + sin(t * 19.0) * 0.36)
		Lip.lip(out, q.exit, d, 0.47, -t, 1.0)
		if spec.form == "raise":
			for j in 15:
				out.append(VoxelShape.cube(q.at + UP * (j * 0.103 + 0.063), 0.13, Edge.GILT, 0.77))
		if q.spent and not q.seen.is_empty() and spec.form not in ["wall", "raise"]:
			for i in 19:
				var a := tip + tangent * (i - 9) * 0.033
				out.append(VoxelShape.cube(a, 0.048, Color("bd303c") if i % 4 else Edge.PEARL, 1.13))
		else:
			Edge.edge(out, tip, d, tangent, 0.53, age + u * 0.08)
