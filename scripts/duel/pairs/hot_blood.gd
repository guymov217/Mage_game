extends "res://scripts/duel/pairs/seed_bed.gd"
## One payment and one impact per body. The child decides what enters
## the wound, how long it acts and whether it can be cooled.
var line := []
var flashes := []
var counters := []
var cross_at := 0.0


func supports(f: Fighter) -> bool:
	return eligible(f) and not Suture.friendly(self, f) and not struck.has(f.get_instance_id())


func point(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, look: Dictionary) -> HitEvent:
	if not supports(f) or not is_instance_valid(p) or p.missing or p.severed:
		return null
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return null
	var wet := spec.subject == "blood"
	var h := blow(f, p, at, way, budget * float(cfg.hit_k), spec.subject, "cut" if wet else "blunt")
	if h == null:
		return null
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if wet:
		h.set_meta(&"depth_k", by_size("depth"))
		h.wet = float(Grammar.element("blood").wet)
	else:
		eats(h, float(cfg.pit_m))
	var flat := way.slide(UP).normalized()
	var speed := float(cfg.push_mps) * clampf(spec.power, 0.68, 1.21) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, look, spec.subject)
	return h


func receive(_f: Fighter, _p: VoxelPart, _at: Vector3, _d: Vector3) -> void:
	pass


func sweep(radius: float, cone: bool) -> void:
	var centre := feet_point() + UP * 0.85
	for item: Array in near(centre, radius):
		var p: VoxelPart = item[2]
		var d := (p.global_position - centre).slide(UP).normalized()
		if cone and d.dot(flat_aim()) < cos(deg_to_rad(float(cfg.half_deg))):
			continue
		receive(item[0], p, p.global_position, d)
	flashes.append({"at":centre, "dir":flat_aim(), "cone":cone, "r":radius, "born":age})


func wall() -> void:
	lasting = true
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		line.append({"at":at, "r":float(cfg.gate_m), "post":false})
	cross_at = float(cfg.arm_s)


func raise() -> void:
	lasting = true
	var foot := spot_ahead()
	if foot.is_finite():
		line.append({"at":foot, "r":float(cfg.raise_m), "post":true})
		cross_at = float(cfg.arm_s)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func _cross() -> void:
	if not trap.is_empty():
		var f := intruder()
		if f != null:
			var p := leg(f)
			receive(f, p, p.global_position, flat_aim())
			flashes.append({"at":trap.at + UP * 0.19, "dir":flat_aim(), "cone":false, "r":float(trap.r), "born":age})
			trap = {}
	if line.is_empty() or age < cross_at:
		return
	cross_at = age + float(cfg.scan_s)
	for q: Dictionary in line.duplicate():
		if home.soaked(q.at):
			line.erase(q)
			continue
		var a: Vector3 = q.at + UP * 0.91
		for found: Array in near(a, float(q.r)):
			var f: Fighter = found[0]
			if not supports(f):
				continue
			var p: VoxelPart = found[2]
			var d := a.direction_to(p.global_position).slide(UP).normalized() if q.post else flat_aim()
			receive(f, p, p.global_position, d)
			if q.post:
				flashes.append({"at":a, "dir":d, "cone":true, "r":float(q.r), "born":age})


func worn(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(source):
		return
	var at := p.global_position if is_instance_valid(p) else source.torso.global_position
	counters.append(coat_hit(h, at))
	note("shed", p)


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		var holder := source.grabbed_by as Fighter
		if supports(holder):
			counters.append(coat_grab(holder, source.torso.global_position))
			note("shed")
	for reply: Dictionary in counters:
		var a: Vector3 = reply.at
		for item: Array in near(a, float(cfg.reply_m)):
			var f: Fighter = item[0]
			if coat_from(f, reply) and supports(f):
				var p: VoxelPart = item[2]
				receive(f, p, p.global_position, a.direction_to(p.global_position))
				break
	counters.clear()


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f):
		receive(f, jet.hit.part, jet.to, jet.dir)


func wet_field(at: Vector3, r: float) -> void:
	line = line.filter(func(q): return not near_flat(q.at, at, r))
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0
		counters.clear()


func work(dt: float) -> void:
	flashes = flashes.filter(func(q): return (age - float(q.born)) < 0.44)
	if retired:
		return
	if age > minf(float(cfg.post_s), spec.duration_s):
		line.clear()
	if held >= 0.0:
		spray(dt)
	if coat > 0.0 or not counters.is_empty():
		_answer()
	if not line.is_empty() or not trap.is_empty():
		_cross()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in line:
		if near_flat(q.at, at, float(q.r)):
			return q.at
	return Vector3.INF


func retire() -> void:
	super()
	counters.clear()
	line.clear()


func busy() -> bool:
	return not (line.is_empty() and flashes.is_empty() and counters.is_empty())
