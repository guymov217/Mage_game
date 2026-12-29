extends RefCounted
## One displacement account per target. Velocity feedback drives the whole
## moving body. A wall, a root, a fall or a new Ward can end the step early.
const CLAIM := &"air_stride"
const UP := Vector3.UP


static func anchored(c: Node, f: Fighter) -> bool:
	if f.has_meta(&"ord_brace_gap") and not f is Creature and f.stone_n<=0:
		return float(c.home.room.yields(f))<=0.0
	if float(c.home.room.yields(f)) <= 0.0 or RuneTrap._roots.has(f.get_instance_id()):
		return true
	if is_instance_valid(f.grabbed_by) or f.holding != null or (f.stone_n > 0 and f.torso.freeze):
		return true
	for g: Node in c.get_tree().get_nodes_in_group(&"pair_grips"):
		if g.get("f") == f and not g.get("done"):
			return true
	if f is Creature:
		return (f as Creature).reactor().gripped()
	return false


static func speed(c: Node) -> float:
	return minf(Tuning.f("combo.max_push"), float(c.home.room.limits().dv_mps))


static func add(c: Node, f: Fighter, way: Vector3, metres: float, mps: float) -> void:
	var id := f.get_instance_id()
	if c.tracks.has(id) or c.record.has(id) or metres <= 0.0:
		return
	var axis := way.slide(UP).normalized()
	if axis.is_zero_approx() or anchored(c, f) or Knockback.guarded(f):
		c.note("anchored", id)
		return
	if f.has_meta(CLAIM) and is_instance_id_valid(int(f.get_meta(CLAIM))):
		c.note("occupied", id)
		return
	var resistance := clampf(float(c.home.room.yields(f)), 0.0, 1.0)
	var cap := minf(speed(c), mps) * resistance
	if cap <= 0.0:
		return
	var want := metres * resistance
	f.set_meta(CLAIM, c.get_instance_id())
	c.tracks[id] = {"f": f, "axis": axis, "start": f.torso.global_position, "want": want, "max": cap,
		"until": c.age + want / cap + float(c.cfg.drift_s), "peak": 0.0, "stop": false, "error": want}
	c.note("stride", id)


static func _carry(f: Fighter, d: Vector3, change: Vector3, command: Vector3, dt: float) -> void:
	if f is Creature:
		var rx := (f as Creature).reactor()
		rx.reel_t = maxf(rx.reel_t, 2.0 * dt)
	elif f.on_ground and f.state == "stand":
		f.reel_v = command
		f.reel_s = dt
		f.reel_t = dt * 2.0
		for foot: Variant in f.feet.values():
			if foot != null and not foot.swing:
				foot.anchor += d * command.dot(d) * dt
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(change * p.mass)


static func _clear(c: Node, id: int) -> void:
	var v: Dictionary = c.tracks[id]
	if is_instance_valid(v.f) and int(v.f.get_meta(CLAIM, 0)) == c.get_instance_id():
		v.f.remove_meta(CLAIM)
	c.tracks.erase(id)


static func release(c: Node) -> void:
	for id: int in c.tracks.keys():
		_clear(c, id)


static func finish(c: Node, id: int, reason: String, allow_drop := false) -> void:
	var q: Dictionary = c.tracks[id]
	c.record[id] = {"want": q.want, "error": q.error, "peak": q.peak, "reason": reason, "axis": q.axis, "start": q.start}
	_clear(c, id)
	c.note(reason, id)
	if allow_drop and is_instance_valid(q.f) and q.f.alive:
		c.land(q.f, reason == "barrier")


static func drive(c: Node, dt: float) -> void:
	for id: int in c.tracks.keys():
		var q: Dictionary = c.tracks[id]
		if not is_instance_valid(q.f) or not c.valid_foe(q.f):
			_clear(c, id)
			continue
		var f: Fighter = q.f
		var top := f.torso.global_position
		var d: Vector3 = q.axis
		var left := float(q.want) - (top - (q.start as Vector3)).dot(d)
		q.error = left
		if anchored(c, f) or Knockback.guarded(f) or (f is Creature and (f as Creature).reactor().lying()):
			finish(c, id, "anchored")
			continue
		if DuelWard.covers(f, d):
			finish(c, id, "braced")
			continue
		var v := f.torso.linear_velocity.slide(UP)
		var look := float(c.cfg.margin_m) + float(q.max) * dt
		var wall: Dictionary = c.thing_ahead(f, d, look)
		var blocked: bool = not wall.is_empty() or not c.sees(top, top + d * look)
		var done: bool = left <= float(c.cfg.settle_m) or c.age >= float(q.until)
		if done or blocked:
			# Remove only momentum along the paid push. Never brake a jump.
			var stop := d * minf(0.0, -v.dot(d))
			_carry(f, d, stop.limit_length(float(q.max)), Vector3.ZERO, dt)
			var end := "barrier" if blocked else ("arrived" if left <= float(c.cfg.settle_m) else "spent")
			finish(c, id, end, true)
			continue
		var rate := minf(float(q.max), sqrt(2.0 * float(c.cfg.brake_mps2) * left))
		var target := d * rate
		var change := (target - v).limit_length(float(c.cfg.accel_mps2) * dt)
		q.peak = maxf(float(q.peak), rate)
		_carry(f, d, change, target, dt)
