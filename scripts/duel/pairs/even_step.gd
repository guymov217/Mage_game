extends "res://scripts/duel/pairs/wind_lane.gd"
## THE DRAWER. The gust does not push men one by one: Force has drawn a line on the floor, and everything loose this side of it,
## men, chairs and rubble, goes back upright at one speed as one row and stops dead with its toes on that line. The line lights
## up a quarter of a second before anything moves. What is too heavy, or stands fast, is what the row runs into.
## Only the feet stop. What stood on the tables flies on over the line, and then the row goes over, one after another like
## dominoes, the man last of all: he has just long enough to see it coming, and to step off the line (or to dash).
## A `row` is one such drawer: a ruled axis (or a circle about a centre), the comb that sweeps along it and the line it stops at.
const Rule := preload("res://scripts/duel/pairs/even_step_art.gd")
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const SOLE := &"even_sole"
var rows := []
var _laced := false
var _unbound := false
var _crossed := {}                   # wall: what it has set back
var _broom := {}                     # beam: the row it walks


func release_look() -> Dictionary:
	return {"chunks": Rule.GREY, "sparks": Rule.RIM, "n": 11, "light": Rule.RIM[1]}


func trace_look() -> Dictionary:
	return {"kind": "plaster", "colors": Rule.GREY, "fill": 0.1, "size": 0.06, "top": 0.83,
		"climb_s": 0.14, "burn_s": 0.18, "linger_s": 0.7}


## How far a row goes back, metres: the design's own at power 1, by the root of the power.
func stride_m() -> float:
	return Tuning.f("combo.air_arcane.shove_m") * Tuning.f("combo.payload_share") * clampf(sqrt(spec.power), 0.75, 1.25)


# ------------------------------------------------------------------------------------------------ the eight endings

## A gust that only shows: the row does the pushing.
func _breeze(a: Vector3, d: Vector3, far: float, half: float, is_ring := false) -> void:
	wind(a, d, far, 1.41 if is_ring else 0.0, half, float(cfg.spread_s), 0.0, is_ring)
	cue("snow_wind", a)


func bolt() -> void:
	var far := float(cfg.far_m)
	_breeze(ev.tip, ev.aim_dir, far, float(cfg.half_deg))
	var q := _row(flat_aim(), feet_point(), {"half": deg_to_rad(float(cfg.half_deg)), "far": far})
	var s := _first(q)
	if s == INF:
		s = clampf((ev.lock_point - (q.from as Vector3)).dot(q.axis), 2.0, far)
	_open(q, s - float(cfg.gather_m), s + stride_m(), s)


func burst() -> void:
	var far := float(cfg.fan_m)
	_breeze(ev.tip, ev.aim_dir, far, float(cfg.fan_deg))
	var q := _row(flat_aim(), feet_point(), {"half": deg_to_rad(float(cfg.fan_deg)), "far": far, "round": true})
	var s := _first(q)
	if s == INF:
		s = clampf(ev.tip.distance_to(ev.lock_point), 1.5, far)
	_open(q, 0.3, minf(s + stride_m() * float(cfg.fan_k), far + 1.2), s)


func beam_wide() -> float:
	return float(cfg.rail_m)


func wall() -> void:
	lasting = true
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.wall_k))
	cue("hand_close", ev.lock_point)


func nova() -> void:
	var at := feet_point()
	_breeze(Vector3(at.x, at.y + 0.6, at.z), flat_aim(), float(cfg.ring_goal_m), 0.0, true)
	_open(_row(flat_aim(), at, {"round": true, "half": PI, "far": float(cfg.ring_m)}), 0.2, float(cfg.ring_goal_m), 1.6)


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


# ------------------------------------------------------------------------------------------------ a row

func _row(axis: Vector3, from: Vector3, more := {}) -> Dictionary:
	var q := {"axis": axis, "from": from, "half": 0.0, "band": 0.0, "round": false, "far": 99.0, "mps": float(cfg.step_mps), "men": {}, "loads": [],
		"lumps": [], "seen": {}, "comb": 0.0, "start": 0.0, "goal": 0.0, "at": age, "born": age, "shut": -1.0, "ink": [], "tips": []}
	q.merge(more, true)
	return q


## How far along the row a point stands, and which way it goes there.
func _along(q: Dictionary, p: Vector3) -> float:
	var off := (p - (q.from as Vector3)).slide(UP)
	return off.length() if q.round else off.dot(q.axis)


func _way(q: Dictionary, p: Vector3) -> Vector3:
	if not q.round:
		return q.axis
	var off := (p - (q.from as Vector3)).slide(UP)
	return off.normalized() if off.length() > 0.05 else q.axis


func _inside(q: Dictionary, p: Vector3) -> bool:
	var off: Vector3 = p - q.from
	if off.y < -0.9 or off.y > 2.6:
		return false
	off = off.slide(UP)
	var s := off.dot(q.axis)
	if float(q.band) > 0.0:
		return absf((off - (q.axis as Vector3) * s).length()) <= float(q.band)
	if off.length() < 0.05:
		return true
	return off.length() <= float(q.far) + 1.2 and absf(off.angle_to(q.axis)) <= float(q.half) + 0.001


## The nearest thing a row in front of him would take: a foe before a chair.
func _first(q: Dictionary) -> float:
	var best := INF
	for f: Fighter in others():
		if valid_foe(f) and _inside(q, f.torso.global_position) and _along(q, f.torso.global_position) <= float(q.far) and sees(ev.tip, skin_at(f, ev.tip)):
			best = minf(best, _along(q, f.torso.global_position))
	if best < INF:
		return best
	for b: Breakable in Room.near(self, q.from, float(q.far), float(cfg.load_kg)):
		if _inside(q, Room.middle(b)):
			best = minf(best, _along(q, Room.middle(b)))
	return best


## The line is ruled now; the row leaves `line_s` later at the earliest, or when the gust gets there.
func _open(q: Dictionary, start: float, goal: float, reach_m: float, wait := true) -> Dictionary:
	q.start = maxf(0.0, start) if q.round else start
	q.goal = goal
	q.comb = q.start
	q.at = age + (maxf(float(cfg.line_s), reach_m / float(cfg.wind_mps)) if wait else 0.0)
	q.ink = Rule.ink(self, q)
	rows.append(q)
	note("ruled", goal)
	return q


func _full(q: Dictionary) -> bool:
	return q.men.size() + q.loads.size() >= int(cfg.row_n)


func _gather(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if q.seen.has(id) or _full(q) or not valid_foe(f):
			continue
		var at := skin_at(f, q.from + UP) if f is Creature else f.torso.global_position
		var s := _along(q, at)
		if s < float(q.start) or s > float(q.comb) + 0.12 or s > float(q.goal) - 0.1 or not _inside(q, at) or not sees((q.from as Vector3) + UP, at):
			continue
		q.seen[id] = true
		var d := _way(q, at)
		var p := brushes(f, at, 1.19) if f is Creature else f.torso
		if p == null:
			continue
		if DuelWard.covers(f, d) and not blocked.has(id):
			warded(f, d, at, spec.subject)
			_enrol(q, f, d, 0.5)       # (his pane is pushed too: half as far)
			continue
		contact(f, p, at, d, 1.0, q)
	if not q.has("swept"):
		q.swept = true
		var mid: Vector3 = q.from + q.axis * (0.0 if q.round else (float(q.start) + float(q.goal)) * 0.5)
		var wide := float(q.goal) + 0.5 if q.round else maxf(float(q.goal) - float(q.start), float(q.band) * 2.0) + float(q.goal) * tan(float(q.half))
		q.things = Room.near(self, mid, wide, float(cfg.load_kg)).filter(func(b): return _inside(q, Room.middle(b)))
		q.crumbs = Room.lumps(self, mid, wide, int(cfg.lump_n) * 3).filter(func(o): return _inside(q, Room.lump_at(o)))
	for b: Variant in q.things.duplicate():
		if _full(q):
			break
		if not Room.loose(self, b, float(cfg.load_kg)):
			q.things.erase(b)
			continue
		var s := _along(q, Room.middle(b))
		if s < float(q.start) or s > float(q.goal) - 0.1:
			q.things.erase(b)
		elif s <= float(q.comb) + 0.12:
			q.things.erase(b)
			var l := Room.take(self, b)
			var d := _way(q, l.mid())
			q.loads.append({"l": l, "axis": d, "half": _half(l, d), "goal": q.goal, "stop": false})
			_rank(q)
			note("furniture", b)
			cue("wood_groan", l.mid())
	for o: Variant in q.crumbs.duplicate():
		var at := Room.lump_at(o)
		if not at.is_finite() or q.lumps.size() >= int(cfg.lump_n) or _along(q, at) > float(q.goal) - 0.1:
			q.crumbs.erase(o)
		elif _along(q, at) <= float(q.comb) + 0.12:
			q.crumbs.erase(o)
			q.lumps.append(o)


static func _half(l: RefCounted, d: Vector3) -> float:
	var size: Vector3 = l.box.size * 0.5
	var b: Basis = l.b.global_basis
	return absf(b.x.dot(d)) * size.x + absf(b.y.dot(d)) * size.y + absf(b.z.dot(d)) * size.z


static func _broad(l: RefCounted, d: Vector3) -> float:
	return _half(l, d.cross(UP).normalized())


## Everyone's place at the line. Toes on it, side by side; who has no room beside another stands behind him, touching.
func _rank(q: Dictionary) -> void:
	var all := []
	for m: Dictionary in q.men.values():
		if is_instance_valid(m.f) and is_instance_valid(m.f.torso):
			var at: Vector3 = m.f.torso.global_position
			all.append([m, _along(q, at), at, 0.0, 0.24])
	for e: Dictionary in q.loads:
		if e.l.alive():
			all.append([e, _along(q, e.l.mid()), e.l.mid(), e.half, _broad(e.l, e.axis)])
	all.sort_custom(func(a, b): return a[1] > b[1])
	for i in all.size():
		var m: Dictionary = all[i][0]
		var goal := lerpf(float(all[i][1]), float(q.goal), float(m.get("k", 1.0))) - float(all[i][3])
		for j in i:
			var o: Dictionary = all[j][0]
			var side: Vector3 = (all[i][2] - all[j][2] as Vector3).slide(UP)
			var across := (side - (m.axis as Vector3) * side.dot(m.axis)).length()
			if across < float(all[i][4]) + float(all[j][4]):
				var depth := maxf(float(all[j][3]), 0.24 if o.has("f") else 0.0) + maxf(float(all[i][3]), 0.24 if m.has("f") else 0.0)
				goal = minf(goal, float(o.goal) - depth)
		m.goal = goal


## A man joins the row he was struck in: his feet slide, he stays as he stands.
func _enrol(q: Dictionary, f: Fighter, d: Vector3, k := 1.0) -> void:
	var id := f.get_instance_id()
	if Step.anchored(self, f) or (f is Creature and (f as Creature).reactor().lying()):
		note("anchored", id)
		return
	if f.has_meta(Step.CLAIM) and is_instance_id_valid(int(f.get_meta(Step.CLAIM))) and int(f.get_meta(Step.CLAIM)) != get_instance_id():
		note("occupied", id)
		return
	if k >= 1.0 and not RuneTrap.claim_control(f, float(cfg.hold_s)):
		note("steady", id)
		return
	f.set_meta(Step.CLAIM, get_instance_id())
	q.men[id] = {"f": f, "axis": d, "k": k, "goal": q.goal, "from": f.torso.global_position, "s0": _along(q, f.torso.global_position), "t": age, "peak": 0.0}
	_rank(q)
	note("stride", id)


## The gust has landed on him: he belongs to the row it came with, or (a beam, a wall, a rune, a sleeve) gets a line of his own.
func begin(f: Fighter, d: Vector3, q: Dictionary) -> void:
	var at := f.torso.global_position
	if _unbound:
		if not Step.anchored(self, f):
			Knockback.push_only(f, Knockback.body_mass(f) * 0.78, d, at, "air")
		note("plain")
		return
	if q.has("goal"):
		_enrol(q, f, d)
		return
	var axis := d.slide(UP).normalized()
	var floor_ := Vector3(at.x, f.ground_level, at.z)
	var made := {}
	match spec.form:
		"beam":
			if _broom.is_empty():
				var a := feet_point()
				var s := (at - a).dot(axis)
				made = _open(_row(axis, a, {"band": float(cfg.rail_m), "mps": float(cfg.walk_mps)}), s - 0.4, s + float(cfg.walk_mps) * float(cfg.walk_s), s, false)
				made.held = true
				_broom = made
			else:
				made = _broom
		"wall":
			made = _open(_row(axis, floor_, {"band": 0.75}), -0.4, float(cfg.back_m), 0.0, false)
		"rune":
			made = _open(_row(axis, floor_, {"band": float(cfg.rune_side_m)}), -float(cfg.rune_side_m), float(cfg.rune_go_m), 0.0, false)
		_:
			made = _open(_row(axis, floor_, {"band": float(cfg.sleeve_side_m)}), -0.7, float(cfg.back_m), 0.0, false)
	made.seen[f.get_instance_id()] = true
	_enrol(made, f, axis)


func follow_on(f: Fighter, d: Vector3) -> void:
	if not _broom.is_empty() and not _broom.men.has(f.get_instance_id()) and not record.has(f.get_instance_id()):
		_broom.seen[f.get_instance_id()] = true
		_enrol(_broom, f, d.slide(UP).normalized())


## What stands in his way over the next `look` metres that does not go along with him: {at, n} or {}.
func _barrier(q: Dictionary, f: Fighter, d: Vector3, look: float) -> Dictionary:
	var off: Array[RID] = []
	for e: Dictionary in q.loads:
		if e.l.alive():
			off.append(e.l.b.get_rid())
	var a := f.torso.global_position
	var space := get_world_3d().direct_space_state
	var side := d.cross(UP).normalized() * 0.17
	for from: Vector3 in [Vector3(a.x, f.ground_level + 0.38, a.z), a, a + side, a - side]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from - d * 0.1, from + d * look, VoxelPart.LAYER_WORLD, off))
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.6:
			return {"at": hit.position, "n": hit.normal}
	return {}


func _let(q: Dictionary, id: int, reason: String) -> void:
	var m: Dictionary = q.men[id]
	q.men.erase(id)
	var ok := is_instance_valid(m.f)
	if ok and int(m.f.get_meta(Step.CLAIM, 0)) == get_instance_id():
		m.f.remove_meta(Step.CLAIM)
	record[id] = {"want": float(m.goal) - float(m.s0), "error": float(m.goal) - _along(q, m.f.torso.global_position) if ok and is_instance_valid(m.f.torso) else 0.0,
		"peak": m.peak, "reason": reason, "axis": m.axis, "start": m.from}
	note(reason, id)


func _men(q: Dictionary, dt: float) -> void:
	for id: int in q.men.keys():
		var m: Dictionary = q.men[id]
		var f: Fighter = m.f if is_instance_valid(m.f) else null
		if f == null or not valid_foe(f):
			_let(q, id, "lost")
			continue
		if Step.anchored(self, f):
			_let(q, id, "anchored")
			continue
		var at := f.torso.global_position
		var d := _way(q, at) if q.round else m.axis as Vector3
		var left := float(m.goal) - _along(q, at)
		var v := f.torso.linear_velocity.slide(UP)
		var top := Push.speed(self, f, float(q.mps)) * (float(cfg.ward_k) if float(m.k) < 1.0 else 1.0)
		if left <= float(cfg.settle_m) + maxf(0.0, v.dot(d)) * dt or age - float(m.t) > float(cfg.most_s):
			Step._carry(f, d, -v, Vector3.ZERO, dt)
			# The stop: his feet are nailed to the line and all the rest of him wants to go on.
			if not f is Creature and f.state == "stand":
				f.reel(d * 0.05, 0.42, 0.0, d.cross(UP) * -float(cfg.nod_rad), 0.46, 0.22)
				if float(m.k) >= 1.0:
					q.tips.append({"f": f, "axis": d, "at": age + float(cfg.last_s) if q.has("held") else INF, "s": _along(q, at), "side": _beside(q, at)})
			_let(q, id, "arrived" if left <= 0.2 else "spent")
			_dust(at, d, 5)
			continue
		var rate := minf(top, sqrt(2.0 * float(cfg.brake_mps2) * maxf(left, 0.0)))
		var wall_ := _barrier(q, f, d, 0.3 + rate * dt * 3.0)
		if not wall_.is_empty():
			_let(q, id, "barrier")
			land(f, true)
			if float(m.k) < 1.0:
				# (His Ward took half of it: he is set back against the thing and leans on it, on his feet.)
				Step._carry(f, d, -v, Vector3.ZERO, dt)
				if not f is Creature and f.state == "stand":
					f.reel(Vector3.ZERO, 0.42, 0.0, d.cross(UP) * float(cfg.nod_rad) * 0.5, 0.42, 0.2)
			elif v.dot(d) > float(cfg.crash_mps):
				Push.launch(self, f, d * maxf(rate, v.dot(d)) + UP * 0.5, -1.0, float(cfg.crash_lie_s))     # (from here he is a thrown man: he meets it with what he has)
			continue
		m.peak = maxf(float(m.peak), rate)
		var sway := v - d * v.dot(d)
		var want := d * rate + (sway if q.has("held") else Vector3.ZERO)
		Step._carry(f, d, (want - v).limit_length(float(cfg.accel_mps2) * dt), d * rate, dt)
		if (Engine.get_physics_frames() + id) % 9 == 0:
			_dust(at, d, 1)


## Where along the line he stands: metres beside its middle, or the way round a ring.
func _beside(q: Dictionary, p: Vector3) -> float:
	var off := (p - (q.from as Vector3)).slide(UP)
	return (q.axis as Vector3).signed_angle_to(off, UP) * float(q.goal) if q.round else off.dot(UP.cross(q.axis))


## The row stands on its line and goes over: the things first, from the far end toward him; the men last.
func _order(q: Dictionary) -> void:
	var things: Array = q.tips.filter(func(e): return e.has("l"))
	var men: Array = q.tips.filter(func(e): return e.has("f"))
	men.sort_custom(func(a, b): return a.side > b.side if not is_equal_approx(a.side, b.side) else a.f.slot < b.f.slot)
	var to: float = men[0].side if not men.is_empty() else 0.0
	things.sort_custom(func(a, b): return absf(a.side - to) > absf(b.side - to) if not is_equal_approx(absf(a.side - to), absf(b.side - to)) else a.l.b.pid < b.l.b.pid)
	var step := minf(float(cfg.domino_s), float(cfg.dominoes_s) / maxf(1.0, things.size() + men.size()))
	var t := age + float(cfg.stand_s)
	for e: Dictionary in things:
		e.at = t
		t += step
	t += float(cfg.last_s) if not things.is_empty() else 0.0
	for e: Dictionary in men:
		if e.at == INF:
			e.at = t
			t += step


func _topple(q: Dictionary, dt: float) -> void:
	var off: Array[RID] = []
	for e: Dictionary in q.tips:
		if e.has("l") and e.l.alive():
			off.append(e.l.b.get_rid())
	for e: Dictionary in q.tips.duplicate():
		if age < float(e.at):
			continue
		if e.has("f"):
			q.tips.erase(e)
			_fell(q, e)
			continue
		var l: RefCounted = e.l
		if not e.has("went"):
			e.went = true
			note("toppled", l.b)
			cue("wood_groan", l.mid())
			for m: Dictionary in q.tips:
				if m.has("f") and is_instance_valid(m.f):
					l.men[m.f.get_instance_id()] = true      # (who stands beside it in the row is not under it)
		l.skip = off
		var end: String = l.tipping(dt)
		if end != "":
			q.tips.erase(e)
			if end == "broken":
				cue("impact_wood", l.met_at if l.met_at.is_finite() else (q.from as Vector3) + (q.axis as Vector3) * float(q.goal))


## His turn: nailed by the feet, the rest of him keeps what he had. He goes over backward in one piece, like a plank.
func _fell(q: Dictionary, e: Dictionary) -> void:
	var f: Fighter = e.f if is_instance_valid(e.f) else null
	if f == null or not valid_foe(f) or f is Creature or f.state != "stand" or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	if Knockback.guarded(f) or Step.anchored(self, f) or is_instance_valid(f.grabbed_by):
		note("steady", id)
		return
	if absf(_along(q, f.torso.global_position) - float(e.s)) > float(cfg.off_m) or absf(_beside(q, f.torso.global_position) - float(e.side)) > float(cfg.off_m):
		note("stepped_off", id)
		return
	var d: Vector3 = e.axis
	if not Push.launch(self, f, d * float(cfg.plank_mps) + UP * 0.4, float(Tuning.arr("knockback.down_s")[0])):
		return
	var mid := Knockback.com_velocity(f).dot(d)
	var high := f.torso.global_position.y - f.ground_level
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(p.mass * d * mid * ((p.global_position.y - f.ground_level) / maxf(high, 0.3) - 1.0))
	note("fell", id)
	cue("impact_air_body", f.torso.global_position)


func _dust(at: Vector3, d: Vector3, n: int) -> void:
	var foot := ground(at)
	if foot.is_finite():
		for i in n:
			var k := bits.size() + cast_id
			fling(foot + UP * 0.05 + d.cross(UP) * (rnd(i, k) - 0.5) * 0.5, (d * (0.5 + rnd(i, k + 1)) + UP * (0.5 + 0.9 * rnd(i, k + 2))) * 0.9,
				0.035 + 0.05 * rnd(i, k + 3), Rule.DUST[i % Rule.DUST.size()], 0.0, 0.5 + 0.5 * rnd(i, k + 4))


func _things(q: Dictionary, dt: float) -> void:
	var off: Array[RID] = []
	for e: Dictionary in q.loads:
		if e.l.alive():
			off.append(e.l.b.get_rid())
	for e: Dictionary in q.loads.duplicate():
		var l: RefCounted = e.l
		var at: Vector3 = l.mid() if l.alive() else Vector3.ZERO
		var left := float(e.goal) - _along(q, at)
		if not l.alive() or left <= float(cfg.settle_m) or (q.shut >= 0.0 and age > float(q.shut) + 0.3):
			q.loads.erase(e)
			if l.alive() and l.tip_over(e.axis, float(q.mps)):
				q.tips.append({"l": l, "axis": e.axis, "at": INF, "side": _beside(q, at)})
				if Room.spill(l.b, (e.axis as Vector3) * float(q.mps), int(cfg.spill_n)) > 0:
					cue("impact_ice", at)
			else:
				l.settle()
			if l.alive():
				note("set", l.b)
				_dust(at, e.axis, 6)
			continue
		l.skip = off
		l.vel = e.axis * minf(float(q.mps), sqrt(2.0 * float(cfg.brake_mps2) * left))
		var end: String = l.step(dt)
		if end in ["wall", "broken", "gone"]:
			q.loads.erase(e)
			note("crash", at)
			cue("impact_wood", at)
		elif (Engine.get_physics_frames() + int(l.b.pid)) % 7 == 0:
			_dust(at, e.axis, 2)
	for o: Variant in q.lumps.duplicate():
		var at := Room.lump_at(o)
		if not at.is_finite():
			q.lumps.erase(o)
			continue
		var left := float(q.goal) - _along(q, at)
		if left <= 0.06 or q.shut >= 0.0:
			Room.shove(o, Vector3.ZERO)
			q.lumps.erase(o)
		else:
			Room.shove(o, _way(q, at) * minf(float(q.mps), sqrt(2.0 * float(cfg.brake_mps2) * left)))


## Something a chair was slid against: a blow by its weight and speed, credited to the caster.
func thing_strikes(l: RefCounted, f: Fighter, p: VoxelPart, at: Vector3, v: float) -> void:
	if valid_foe(f) and not DuelWard.covers(f, l.vel.normalized()):
		strike(f, p, at, l.vel.normalized(), minf(budget, l.kg * v * 0.5), spec.subject)
		note("bumped", f)


func _drive(dt: float) -> void:
	for q: Dictionary in rows.duplicate():
		if age < float(q.at):
			continue
		if q.shut < 0.0:
			if q.has("held") and held < 0.0:
				q.goal = minf(float(q.goal), float(q.comb) + float(cfg.slam_m))     # (let go: the drawer is slammed, the line is where that ends)
				q.mps = float(cfg.step_mps)
				q.erase("held")
				q.ink = Rule.ink(self, q)
				_rank(q)
			q.comb = minf(float(q.goal), float(q.comb) + float(q.mps) * dt)
			_gather(q)
		_things(q, dt)
		_men(q, dt)
		_topple(q, dt)
		if q.shut < 0.0 and float(q.comb) >= float(q.goal) - 0.01 and q.men.is_empty() and q.loads.is_empty():
			q.shut = age
			_order(q)
			note("shut", q.goal)
			cue("hand_close" if q.seen.is_empty() else "impact_floor", (q.from as Vector3) + (q.axis as Vector3) * float(q.goal))
			for e: Array in q.ink:
				if rnd(int((e[0] as Vector3).x * 31.0), cast_id) < 0.5:
					_dust(e[0], q.axis, 1)
		elif q.shut >= 0.0 and q.tips.is_empty() and age > float(q.shut) + float(cfg.line_stays_s):
			rows.erase(q)


func _drop_rows() -> void:
	for q: Dictionary in rows:
		for id: int in q.men.keys():
			_let(q, id, "unruled")
		for e: Dictionary in q.loads:
			e.l.settle()
		for e: Dictionary in q.tips:
			if e.has("l"):
				if e.l.alive() and float(e.l.tip.lean) > 0.3:
					e.l.smash(e.l.mid(), e.axis, 2.6)      # (too far over to stand up again)
				else:
					e.l.settle()
	rows.clear()
	_broom = {}


# ------------------------------------------------------------------------------------------------ what waits

func step_wind(dt: float) -> void:
	_drive(dt)
	if mouth.is_finite() and age >= float(cfg.launch_s):
		var a := mouth
		_breeze(a + UP * 0.8, flat_aim(), float(cfg.rise_m), 0.0, true)
		_open(_row(flat_aim(), a, {"round": true, "half": PI, "far": float(cfg.rise_m) - 0.3}), 0.0, float(cfg.rise_m), 0.0, false)
		note("chimed", a)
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
	_turn_back()


## Loose things that come through the wall are set back like men: they leave it the way they came.
func _turn_back() -> void:
	if Engine.get_physics_frames() % 6 != 0:
		return
	var mid: Vector3 = posts[posts.size() >> 1]
	var d := flat_aim()
	for o: Variant in Room.lumps(self, mid, posts[0].distance_to(posts[-1]) * 0.5 + 0.3, 30):
		var id: int = o.get_instance_id()
		var v: Vector3 = o.vel if o is SolidPieces.Piece else o.linear_velocity
		if _crossed.has(id) or absf((Room.lump_at(o) - mid).dot(d)) > 0.3 or absf(v.dot(d)) < 1.0:
			continue
		_crossed[id] = true
		Room.shove(o, d * -signf(v.dot(d)) * 4.6)
		note("turned", o)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school not in ["earth", "space"]:
		return
	var met := false
	for q: Dictionary in rows:
		for e: Array in q.ink:
			met = met or (e[0] as Vector3).distance_to(at) <= r + 0.5
		var s := _along(q, at)
		met = met or (_inside(q, at) and s <= float(q.goal) + r)
	for q: Dictionary in fronts:
		met = met or near_wind(q, at, r)
	if not steady.is_empty():
		met = met or near_wind(steady, at, r)
	if school == "earth":
		if met:
			_drop_rows()
			fronts.clear()
		if shut_wind(at, r, true) or met:
			note("blocked", at)
			cue("brand_clang", at)
		return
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
		_drop_rows()
		for q: Dictionary in fronts:
			q.k = 1.0              # (the rule is gone and the wind is left: an ordinary gust)
		note("unbound", at)
		cue("orb_seat", at)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in rows:
		if q.shut < 0.0 and _inside(q, at + UP) and _along(q, at) < float(q.goal):
			return at
	return super(at)


func linger() -> bool:
	return not rows.is_empty()


func retire() -> void:
	super()
	_drop_rows()


func _exit_tree() -> void:
	_drop_rows()
	super()


func paint(out: Array) -> void: Rule.paint(out, self)
func glows() -> Array: return Rule.glow(self)
