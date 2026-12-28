extends "res://scripts/duel/pairs/glacier_weight.gd"
## One vertical trace per footprint. An occupied mark spends the spike
## at the first exposed surface. Empty ground can keep a physical spike.
var locks := {}
var falls := []


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	var a := ground(jet.to - jet.dir * 0.12)
	if not a.is_finite():
		return
	_sampled = true
	var along := (a - feet_point()).slide(UP)
	for i in mini(3, maxi(1, floori(along.length() / 1.35))):
		var foot := ground(a - along.normalized() * 1.41 * i)
		if foot.is_finite() and sees(jet.from, foot + UP * 0.48):
			_point(foot, float(cfg.bolt_m), 0.87 - i * 0.066)


func _shoulder(f: Fighter, at: Vector3) -> VoxelPart:
	var best: VoxelPart
	var near_d := INF
	for side: String in ["L", "R"]:
		if not f.arm.has(side):
			continue
		var p: VoxelPart = f.arm[side].upper
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var d := p.global_position.distance_squared_to(at)
		if d < near_d:
			best = p
			near_d = d
	return best


func _needle(q: Dictionary, f: Fighter) -> Dictionary:
	var floor_at: Vector3 = q.at
	var high := floor_at + UP * float(cfg.drop_m)
	if f is Creature:
		var at := skin_at(f, high)
		var p := brushes(f, at, 0.57)
		if p == null or at.y > high.y or (at - floor_at).slide(UP).length() > float(q.r):
			return {}
		if not sees(Vector3(at.x, high.y, at.z), at) or not sees(floor_at + UP * 0.12, at):
			return {}
		return {"part":p, "at":at, "fighter":f}
	# The point at the centre takes priority. The wide cutting edge can
	# also catch the exposed upper arm on the near side. Both probes use
	# the first actual surface downwards, never a named part behind it.
	var axes := [floor_at]
	var nearest := _shoulder(f, high)
	if nearest != null:
		axes.append(nearest.global_position)
	axes.append(f.torso.global_position)
	for end: Vector3 in axes:
		if (end - floor_at).slide(UP).length() > float(q.r):
			continue
		var top := Vector3(end.x, high.y, end.z)
		var hit := SpellPhysics.beam_contact(top, Vector3(end.x, floor_at.y, end.z), source)
		if hit.is_empty() or hit.get("fighter") != f or hit.at.y < floor_at.y:
			continue
		if sees(floor_at + UP * 0.15, hit.at) and sees(top, hit.at):
			return hit
	return {}


func _open(q: Dictionary) -> void:
	if q.lifted:
		note("suspended", q.at)
		splash(q.at + UP * 2.61, UP, 14, 1.4, 0.088, Facet.COLD, 0.63, 0.73)
		return
	var floor_at: Vector3 = q.at
	var support := ground(floor_at)
	if not support.is_finite() or absf(floor_at.y - support.y) > 0.16 or not sees(floor_at + UP * 0.07, floor_at + UP * float(cfg.drop_m)):
		note("roof", floor_at)
		return
	var near_d := INF
	var best := {}
	for f: Fighter in others():
		if not eligible(f, q.single) or flat_gap(f, floor_at) > float(q.r) + 0.31:
			continue
		var probe := _needle(q, f)
		if probe.is_empty():
			continue
		var d: float = (probe.at - floor_at).slide(UP).length()
		if d < near_d or (is_equal_approx(d, near_d) and probe.at.y > best.at.y):
			near_d = d
			best = probe
	if not best.is_empty():
		var headroom: float = floor_at.y + float(cfg.drop_m) - best.at.y
		var k := clampf(sqrt(maxf(0.0, headroom) / float(cfg.drop_m)), 0.46, 1.0)
		if _impact(best.fighter, best.part, best.at, -UP, float(q.k) * k, true):
			falls.append({"at":best.at, "born":age})
			note("top", best.part)
	else:
		_plant(floor_at, spec.form == "raise", true)
	splash(floor_at + UP * 0.11, UP, 12, 2.1, 0.065, Facet.COLD, 0.64, 0.86)
	cue("ice_crack", floor_at)
	note("landed", floor_at)


func landed(f: Fighter, p: VoxelPart, _frozen: bool) -> void:
	var joint := p if f is Creature else _shoulder(f, p.global_position)
	if not is_instance_valid(joint) or joint.frozen_until > VoxelPart.clock():
		return
	var span := control(f, float(cfg.lock_s))
	if span <= 0.0:
		return
	var until := VoxelPart.clock() + span
	joint.frozen_until = until
	ClothLayer.frost(f, joint, joint.global_position, 0.94)
	locks[f.get_instance_id()] = {"f":f, "p":joint, "until":until, "born":age}
	note("shoulder", joint)


func _thaw(id: int, why: String) -> void:
	var s: Dictionary = locks[id]
	locks.erase(id)
	if not is_instance_valid(s.p):
		return
	var p: VoxelPart = s.p
	# Another cold spell may have written a longer lease in the meantime.
	if p.frozen_until == float(s.until):
		p.frozen_until = 0.0
	if why == "thawed" and p.is_inside_tree():
		splash(p.global_position, UP, 7, 1.37, 0.065, Facet.COLD, 0.31)
		cue("steam_hiss", p.global_position)
	note(why, p)


func after(dt: float) -> void:
	super(dt)
	falls = falls.filter(func(q): return age - float(q.born) < 0.23)
	for id: int in locks.keys():
		var s: Dictionary = locks[id]
		if not is_instance_valid(s.f) or not is_instance_valid(s.p) or not s.f.alive or s.p.severed or s.p.missing \
				or s.p.frozen_until != float(s.until) or VoxelPart.clock() >= float(s.until):
			_thaw(id, "released")


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for id: int in locks.keys():
		var p: VoxelPart = locks[id].p if is_instance_valid(locks[id].p) else null
		if is_instance_valid(p) and at.distance_to(p.global_position) <= r + p.half_ext.length() and sees(at, p.global_position):
			_thaw(id, "thawed")
	for q: Dictionary in marks.duplicate():
		var tip := Facet.tip(self, q)
		var close := Geometry3D.get_closest_point_to_segment(at, tip, tip + UP * 1.18)
		if at.distance_to(close) <= r + 0.19 and sees(at, close):
			marks.erase(q)
			note("melted", close)
			cue("steam_hiss", close)


func busy() -> bool:
	return super() or not locks.is_empty() or not falls.is_empty()


func ice_points() -> Array:
	var out := []
	for s: Dictionary in locks.values():
		if is_instance_valid(s.p):
			out.append(s.p.global_position)
	for q: Dictionary in marks:
		out.append(Facet.tip(self, q))
	return out


func retire() -> void:
	if not retired:
		super()
		for id: int in locks.keys():
			_thaw(id, "released")
		falls.clear()
