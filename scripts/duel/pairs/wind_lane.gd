extends "res://scripts/duel/pairs/pair_forms.gd"
## A measured cone and a jet both have a travelling leading edge. A cone
## widens by angle. A jet, including its cloud channel, never widens.
const Step := preload("res://scripts/duel/pairs/wind_step.gd")
var tracks := {}
var record := {}
var fronts := []
var posts := []
var mouth := Vector3.INF
var answer := {}
var steady := {}
var _next := 0.0
var _serial := 0


func valid_foe(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and f != source and home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f)


func reach(a: Vector3, d: Vector3, length: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(a, a + d * length, MASK)
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return length if hit.is_empty() else maxf(0.0, a.distance_to(hit.position) - 0.03)


func wind(a: Vector3, d: Vector3, far: float, radius: float, half: float, span: float, k := 1.0, ring := false) -> Dictionary:
	if d.is_zero_approx():
		d = flat_aim()
	d = d.normalized()
	_serial += 1
	var end := far if ring or half > 0.0 else reach(a, d, far)
	var q := {"from": a, "dir": d, "half": deg_to_rad(half), "r": radius, "far": end, "span": span,
		"k": k, "age": 0.0, "head": 0.0, "tail": 0.0, "ring": ring, "serial": _serial, "seen": {}, "next": 0.0}
	fronts.append(q)
	note("front", _serial)
	return q


func contains(q: Dictionary, point: Vector3) -> bool:
	var off: Vector3 = point - q.from
	if q.ring:
		if absf(off.y) > float(q.r):
			return false
		var flat := off.slide(UP).length()
		return flat <= float(q.head) and flat >= float(q.tail)
	var d: Vector3 = q.dir
	var projection := off.dot(d)
	if projection < float(q.tail) or projection > float(q.head):
		return false
	var width := projection * tan(float(q.half)) if float(q.half) > 0.0 else float(q.r)
	return off.slide(d).length_squared() <= width * width


func _meet(q: Dictionary) -> void:
	if float(q.k) <= 0.0:
		return
	for f: Fighter in others():
		if not valid_foe(f) or q.seen.has(f.get_instance_id()):
			continue
		var points := meets_at(f, q.from, q.dir, float(q.far))
		if f is Creature:
			points.append(f.torso.global_position)
		for point: Vector3 in points:
			if not contains(q, point) or not sees(q.from, point):
				continue
			var p := brushes(f, point, 1.19) if f is Creature else f.torso
			if p == null:
				continue
			var d: Vector3 = q.dir
			if q.ring or float(q.half) > 0.0:
				d = (point - (q.from as Vector3)).slide(UP).normalized()
			q.seen[f.get_instance_id()] = true
			contact(f, p, point, d, float(q.k), q)
			break


func contact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, context := {}) -> bool:
	if k <= 0.0 or not valid_foe(f) or not is_instance_valid(p) or p.missing or p.severed:
		return false
	if d.is_zero_approx():
		d = flat_aim()
	var id := f.get_instance_id()
	var fresh := not struck.has(id)
	if not fresh and spec.form != "beam":
		return false
	if warded(f, d, at, spec.subject):
		return false
	var h := blow(f, p, at, d, budget * k, spec.subject, "blunt")
	if h == null:
		if not fresh:
			follow_on(f, d)
		return false
	eats(h, float(cfg.bruise_m) * sqrt(k))
	if fresh:
		# The mass-normalised drive, not a second generic impulse, pays
		# the motion. A rooted victim keeps the body contact and signal.
		begin(f, d, context)
		pay_off(f, d, 0.0, trace_look(), spec.subject)
		cue("impact_air_body", at)
		note("pressure", id)
	else:
		follow_on(f, d)
	return true


func trace_look() -> Dictionary: return {}
func begin(_f: Fighter, _d: Vector3, _q: Dictionary) -> void: pass
func follow_on(_f: Fighter, _d: Vector3) -> void: pass
func land(_f: Fighter, _barrier: bool) -> void: pass
func beam_wide() -> float: return 0.0
func lane_effect(_w: Dictionary, _dt: float) -> void: pass
func step_wind(_dt: float) -> void: pass
func unlace() -> void: pass
func linger() -> bool: return false


func beam() -> void:
	super()
	cue("snow_wind", ev.tip)


func _stream(dt: float) -> void:
	if held < 0.0:
		return
	var q := stream(dt)
	if q.is_empty():
		steady = {}
		return
	var d: Vector3 = q.dir
	var a: Vector3 = q.from
	var far := reach(a, d, float(cfg.beam_m))
	if steady.is_empty():
		steady = {"seen": {}, "r": beam_wide(), "ring": false, "half": 0.0, "tail": 0.0, "k": cfg.beam_share, "next": 0.0, "serial": 0}
	steady.from = a
	steady.dir = d
	steady.far = far
	steady.head = far
	if age >= _next:
		_next = age + float(cfg.beat_s)
		steady.seen.clear()
		_meet(steady)
	lane_effect(steady, dt)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("orb_seat", at)


func wake(f: Fighter) -> void:
	var a: Vector3 = trap.at
	var p := leg(f)
	if is_instance_valid(p) and sees(a + UP * 0.18, p.global_position):
		if contact(f, p, p.global_position, flat_aim(), 1.0):
			note("launched", f.get_instance_id())
	trap.clear()


func imbue() -> void:
	lasting = true
	set_coat(_shed)
	cue("hand_close", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	answer = coat_hit(h, p.global_position)
	note("shed")


func _answer() -> void:
	var reply := answer
	answer = {}
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if not valid_foe(f) or not coat_from(f, reply):
			continue
		var p := brushes(f, a, float(cfg.reach_m)) if f is Creature else f.torso
		if is_instance_valid(p):
			var aim := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext))
			if a.distance_to(aim) <= float(cfg.reach_m) and sees(a, aim):
				var d := (aim - a).slide(UP).normalized()
				if contact(f, p, aim, d, 1.0):
					note("returned", f.get_instance_id())
		break


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		answer = coat_grab(source.grabbed_by, source.torso.global_position)
		note("shed")
	if coat <= 0.0:
		unlace()
	if not answer.is_empty():
		_answer()
	if age >= spec.duration_s:
		posts.clear()
		mouth = Vector3.INF
	var f := sprung()
	if f != null:
		wake(f)
	_stream(dt)
	step_wind(dt)
	for q: Dictionary in fronts.duplicate():
		q.age += dt
		var where := float(q.age) * float(cfg.wind_mps)
		q.head = minf(float(q.far), where)
		q.tail = maxf(0.0, where - float(q.span) * float(cfg.wind_mps))
		if float(q.tail) >= float(q.far):
			fronts.erase(q)
		else:
			_meet(q)
			if float(q.k) > 0.0:
				lane_effect(q, dt)
	Step.drive(self, dt)


func near_wind(q: Dictionary, at: Vector3, r: float) -> bool:
	if q.ring:
		var offset: Vector3 = at - q.from
		return absf(offset.y) <= float(q.r) + r and offset.slide(UP).length() <= float(q.head) + r and offset.slide(UP).length() >= float(q.tail) - r
	var a: Vector3 = q.from + q.dir * q.tail
	var b: Vector3 = q.from + q.dir * q.head
	var p := Geometry3D.get_closest_point_to_segment(at, a, b)
	var width := (q.from as Vector3).distance_to(p) * tan(float(q.half)) if float(q.half) > 0.0 else float(q.r)
	return at.distance_to(p) <= width + r and sees(p, at)


func shut_wind(at: Vector3, r: float, field: bool) -> bool:
	var changed := false
	if field:
		for q: Dictionary in fronts.duplicate():
			if near_wind(q, at, r):
				fronts.erase(q)
				changed = true
		if not steady.is_empty() and near_wind(steady, at, r):
			held = -1.0
			steady = {}
			changed = true
		for p: Vector3 in posts.duplicate():
			var loc := Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.wall_h))
			if loc.distance_to(at) <= r:
				posts.erase(p)
				changed = true
		if mouth.is_finite() and at.distance_to(mouth) <= r + 0.33:
			mouth = Vector3.INF
			changed = true
		if not trap.is_empty() and at.distance_to(trap.at) <= r:
			trap.clear()
			changed = true
		if coat > 0.0 and source.torso.global_position.distance_to(at) <= r:
			coat = 0.0
			unlace()
			changed = true
	for id: int in tracks.keys():
		var f: Fighter = tracks[id].f if is_instance_valid(tracks[id].f) else null
		if f != null and flat_gap(f, at) <= r and absf(f.torso.global_position.y - at.y) < 1.7:
			Step.finish(self, id, "anchored")
			changed = true
	return changed


func busy() -> bool:
	return not retired and (not fronts.is_empty() or not posts.is_empty() or mouth.is_finite() or not tracks.is_empty() or not answer.is_empty() or linger())


func hazard(at: Vector3) -> Vector3:
	for p: Vector3 in posts:
		if near_flat(at, p, float(cfg.post_m)):
			return p
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for q: Dictionary in fronts:
		if contains(q, at + UP):
			return at
	return Vector3.INF


func retire() -> void:
	super()
	unlace()
	Step.release(self)
	posts.clear()
	fronts.clear()
	steady.clear()
	answer.clear()
	trap.clear()
	mouth = Vector3.INF
	coat = 0.0
	held = -1.0


func _exit_tree() -> void:
	unlace()
	Step.release(self)
	super()
