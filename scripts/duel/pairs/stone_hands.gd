extends "res://scripts/duel/pairs/stored_hour.gd"
## The hour is slow. The violet hands work at the court's ordinary rate.
## Motion is staged on the ammunition itself, never on a body or a drawing.

const Palm := preload("res://scripts/duel/pairs/hand.gd")
var _sides := 0
var _fingers := []


func _parry() -> void:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		return
	var at := source.torso.global_position
	for p: SolidPieces.Piece in court.solid.pieces:
		if not Cargo.catchable(self, p) or not _allowed(p.caster) or at.distance_to(p.pos) > radius():
			continue
		var axis := p.vel.normalized()
		var gap := at - p.pos
		if gap.dot(axis) <= 0.0 or gap.slide(axis).length() > p.radius + 0.54 or not sees(at, p.pos):
			continue
		var q := _pocket(at, at)
		if q.is_empty():
			return
		q.single = p.caster.get_instance_id()
		q.dir = -axis
		coat = 0.0
		Cargo.collect(self, q)
		note("shed")
		note("parry", p.id)
		cue("hand_close", p.pos)
		return


func work(dt: float) -> void:
	if not retired and not _void and coat > 0.0:
		_parry()
	super(dt)


func _target(q: Dictionary, at: Vector3) -> Vector3:
	var best := INF
	var mark := Vector3.INF
	for f in q.users.values():
		if not is_instance_valid(f) or not _allowed(f):
			continue
		if int(q.single) != 0 and f.get_instance_id() != int(q.single):
			continue
		var point := skin_at(f, at)
		if not inside(q, point, 0.09) or not sees(at, point):
			continue
		var gap := at.distance_to(point)
		if gap < best:
			best = gap
			mark = point
	return mark


func _pose(q: Dictionary, e: Dictionary, elapsed: float) -> Vector3:
	if not e.has("side"):
		e.side = _sides
		_sides += 1
	var stage := clampf(elapsed / float(cfg.hand_s), 0.0, 1.0)
	var phi := int(e.side) * 2.4 + stage * 1.32
	var radial := Vector3.FORWARD.rotated(UP, phi)
	var aim := closest(q, e.origin)
	var reach := minf(1.08, float(q.r) * 0.68)
	if spec.form == "raise":
		aim.y = maxf(0.85, aim.y)
	if spec.form == "rune":
		aim.y += 0.31
	var point := aim + (radial + UP * (0.14 + sin(phi) * 0.23)) * reach
	if not inside(q, point):
		point = (e.origin as Vector3).lerp(aim, 0.37) + UP * 0.13
	var to := (e.origin as Vector3).lerp(point, smoothstep(0.0, 1.0, stage))
	return to if inside(q, to, 0.05) else e.where


func _throw_back(q: Dictionary, e: Dictionary) -> void:
	var d := -(e.v as Vector3).normalized()
	if is_instance_valid(e.sender) and _allowed(e.sender):
		var point := skin_at(e.sender, e.where)
		if sees(e.where, point) and point.distance_to(e.where) > 0.1:
			d = (e.where as Vector3).direction_to(point)
	q.stock.erase(e)
	Cargo.send(self, e, d, 1.0)
	cue("hand_out", e.where)
	_fingers.append({"at": e.where, "dir": d, "t": age})


func _pitch(q: Dictionary, e: Dictionary, point: Vector3) -> void:
	var d := (e.where as Vector3).direction_to(point)
	if d.is_zero_approx():
		d = flat_aim()
	q.stock.erase(e)
	parcels.append({"item": e, "where": e.where, "dir": d, "zone": q.id, "single": q.single,
		"left": minf(6.92, point.distance_to(e.where) + 0.68), "t": age})
	_fingers.append({"at": e.where, "dir": d, "t": age})
	cue("hand_out", e.where)
	note("pitched", e.body.get_instance_id())


func handle_load(q: Dictionary, _dt: float) -> void:
	for e: Dictionary in q.stock.duplicate():
		if not Cargo.live(self, e):
			q.stock.erase(e)
			continue
		var lag := age - float(e.born)
		var point := _pose(q, e, lag)
		if not Cargo.move(self, e, point):
			q.stock.erase(e)
			Cargo.drop(self, e, e.v)
			note("occluded", e.where)
			continue
		if lag < float(cfg.hand_s) + float(e.side % 4) * 0.051:
			continue
		if e.shot:
			_throw_back(q, e)
			continue
		var target := _target(q, e.where)
		if target.is_finite():
			_pitch(q, e, target)


func _lower(q: Dictionary) -> void:
	parcels.erase(q)
	Cargo.drop(self, q.item, Vector3.DOWN * 0.93)


func travel(dt: float) -> void:
	_fingers = _fingers.filter(func(k): return age - float(k.t) < float(cfg.scatter_s))
	for q: Dictionary in parcels.duplicate():
		var a: Vector3 = q.where
		var step_ := minf(float(q.left), float(cfg.shard_mps) * dt)
		var b: Vector3 = a + q.dir * step_
		if not Cargo.live(self, q.item) or not sees(a, b) or _void:
			_lower(q)
			continue
		var stopped := false
		for hit: Dictionary in Cargo.crossed(self, a, b, float(cfg.stone_m)):
			if int(q.single) != 0 and hit.fighter.get_instance_id() != int(q.single):
				continue
			if payload_hit(hit.fighter, hit.part, hit.at, q.dir, float(q.item.mass)):
				note("pelted", q.item.body.get_instance_id())
				_fingers.append({"at": hit.at, "dir": q.dir, "t": age})
				cue("hand_close", hit.at)
			stopped = true
			break
		if stopped or not Cargo.move(self, q.item, b):
			_lower(q)
			continue
		q.where = b
		q.left -= step_
		if float(q.left) <= 0.001:
			_lower(q)


func discharge(q: Dictionary, _k: float) -> void:
	for item: Dictionary in parcels.duplicate():
		if int(item.zone) == int(q.id):
			_lower(item)
	note("silent", q.id)


func arcane(at: Vector3, r: float) -> void:
	if _void or retired:
		return
	var breaks := coat > 0.0 and source.torso.global_position.distance_to(at) < r + 0.26
	for q: Dictionary in pockets:
		if inside(q, at, r):
			breaks = true
	for shot: Dictionary in parcels:
		if at.distance_to(shot.where) < r + 0.18:
			breaks = true
	if not breaks:
		return
	_void = true
	for q: Dictionary in pockets:
		Cargo.free_all(self, q)
	reset_payload()
	note("hand_broken", at)
	cue("hand_open", at)


func reset_payload() -> void:
	for item: Dictionary in parcels.duplicate():
		_lower(item)
	_fingers.clear()


func active() -> bool:
	return super() or not _fingers.is_empty()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in pockets:
		for e: Dictionary in q.stock:
			var d := (q.a as Vector3).direction_to(e.where)
			if d.is_zero_approx():
				d = flat_aim()
			Palm.far_cubes(out, Palm.facing(e.where + d * 0.18, -d), 0.29, 0.82, 1.0, int(e.get("side", 0)) % 2 == 1)
	for f: Dictionary in _fingers:
		var fade := clampf((age - float(f.t)) / float(cfg.scatter_s), 0.0, 1.0)
		Palm.far_cubes(out, Palm.facing(f.at - f.dir * 0.11, f.dir), 0.38 - 0.25 * fade, 0.13)
