extends "res://scripts/duel/pairs/pair_forms.gd"
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Art := preload("res://scripts/duel/pairs/sling_art.gd")
var poles := []
var arcs := []
var _pending := false
var _counter := {}
var _next := 0.0
var _beats := {}


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD, Art.INK], "sparks":[Art.WHITE, Art.GOLD], "light":Art.INK, "n":14}


func bolt() -> void:
	_pending = true
	cue("prism_ray", ev.tip)


func burst() -> void:
	_pending = true
	cue("prism_split", ev.tip)


func nova() -> void:
	_pending = true
	cue("charge_hum_rise", feet_point())


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not poles.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() / 2])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		poles.append(base)
		lasting = true
		_next = float(cfg.arm_s)
		cue("fuse_light", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("fuse_light", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_counter = {"at":part.global_position, "slot":h.caster_id}
	note("shed")


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in poles:
		if at.distance_to(foot) <= (float(cfg.rod_m) if spec.form == "raise" else 1.6):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not arcs.is_empty():
		return [{"at":arcs.back().b, "c":Art.GOLD, "e":2.15, "r":2.45}]
	if not poles.is_empty():
		return [{"at":poles[poles.size() / 2] + UP, "c":Art.INK, "e":1.75, "r":2.8}]
	return []


var swings := []
var flights := []
var trails := []
var turn := 1.0


func start() -> void:
	if ev.stroke != null and ev.result != null and not ev.result.glyphs.is_empty():
		turn = curve(ev.stroke.points, ev.result.glyphs.back().bbox)
	super()


## The finishing flick often goes the opposite way. Use the last broad
## horizontal sweep inside the recognised second glyph, before its exit.
static func curve(points: PackedVector2Array, box: Rect2) -> float:
	if points.is_empty() or box.size.x < 1.0:
		return 1.0
	var bounds := box.grow(1.2)
	var far := -1
	for i in range(points.size() - 1, -1, -1):
		if bounds.has_point(points[i]):
			far = i
			break
	if far >= 0:
		for i in range(far - 1, -1, -1):
			if not bounds.has_point(points[i]):
				break
			var dx := points[far].x - points[i].x
			if absf(dx) > box.size.x * 0.31:
				return signf(dx)
	return 1.0


func busy() -> bool:
	return _pending or not _counter.is_empty() or not swings.is_empty() or not flights.is_empty() or not trails.is_empty() or not arcs.is_empty() or not poles.is_empty()


func _wall_side(f: Fighter, fallback: Vector3) -> Vector3:
	var best := float(cfg.wall_m)
	var end := fallback
	var at := f.torso.global_position
	for i in 16:
		var dir := fallback.rotated(UP, TAU * i / 16.0)
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + dir * best, MASK))
		if not wall.is_empty() and absf((wall.normal as Vector3).y) < 0.5:
			best = at.distance_to(wall.position)
			end = dir
	return end


func _axis(f: Fighter, a: Vector3) -> Vector3:
	var radial := a.direction_to(f.torso.global_position).slide(UP).normalized()
	if radial.is_zero_approx():
		radial = flat_aim()
	var side := flat_aim().cross(UP) * turn
	match spec.form:
		"wall":
			var v := f.torso.linear_velocity.slide(UP)
			return -v.normalized() if v.length() > 0.48 else flat_aim()
		"nova", "imbue":
			return radial
		"raise", "beam":
			return radial.cross(UP) * turn
		"rune":
			return _wall_side(f, side)
	return side


func _grip(f: Fighter, dir: Vector3) -> bool:
	var p := leg(f)
	if not is_instance_valid(p) or p.missing or p.severed or Knockback.guarded(f):
		return false
	var short := spec.form == "burst"
	var span := float(cfg.limp_s) * (0.72 if short else 1.0) * float(home.room.dazes(f))
	var release := float(cfg.release_s) if not f is Creature else 0.0
	if span < 0.035 or (not f is Creature and f.state != "stand") or not RuneTrap.claim_control(f, span + release):
		return false
	if f is Creature:
		f.stagger = maxf(f.stagger, span)
	else:
		f.fall(span + release)
		if f.state != "down":
			return false
	var angle := deg_to_rad(Tuning.f("combo.lt_tk.swing_deg")) * turn * (0.61 if short else 1.0)
	var speed := minf(float(home.room.limits().dv_mps), float(cfg.drive_mps) * clampf(spec.power, 0.81, 1.13))
	var grip := {"p":p, "f":f, "born":age, "span":span, "dir":dir, "angle":angle,
		"speed":speed * (0.81 if short else 1.0), "trail":[p.global_position], "last":age}
	swings.append(grip)
	cue("hand_close", p.global_position)
	note("swing", dir)
	note("turns", int(told.get("turns", 0)) + 1)
	return true


func _loose(q: Dictionary, cut := false) -> void:
	swings.erase(q)
	trails.append({"path":q.trail, "born":age})
	if not is_instance_valid(q.f) or not home.can_hit(q.f):
		return
	var f: Fighter = q.f
	var p := f.torso
	if cut:
		note("cut", f)
		cue("hand_open", p.global_position)
		return
	note("released", p.linear_velocity)
	cue("hand_open", p.global_position)
	if not f is Creature:
		flights.append({"f":f, "last":p.global_position, "v":p.linear_velocity, "born":age})


## A bounded target velocity rotates through the selected angle, with a
## separate ankle/chest couple. Physics owns the joints and every contact.
func _steer(q: Dictionary, dt: float) -> void:
	var f := q.f as Fighter
	var ankle := q.p as VoxelPart
	if not home.can_hit(f) or not is_instance_valid(ankle) or ankle.severed or ankle.missing or DuelDodge.passing(f):
		_loose(q, true)
		return
	var u := clampf((age - q.born) / q.span, 0.0, 1.0)
	if u >= 1.0 or (not f is Creature and f.state != "down"):
		_loose(q)
		return
	if age - q.last >= 0.021:
		q.trail.append(ankle.global_position)
		q.last = age
	var dir: Vector3 = q.dir.rotated(UP, q.angle * (1.0 - u))
	var speed := float(q.speed)
	var share_k := clampf(float(home.room.yields(f)), 0.0, 1.0)
	var desired := (dir * speed + UP * (1.0 - u) * float(cfg.lift_mps)).limit_length(speed) * share_k
	var now := Knockback.com_velocity(f)
	var dv := (desired - now).limit_length(dt * float(cfg.accel_mps2) * share_k)
	var mid := Knockback.com(f)
	var omega := (UP * turn + UP.cross(dir) * 0.78) * float(cfg.spin_rad_s)
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.freeze or part.severed or part.missing:
			continue
		var spin := omega.cross(part.global_position - mid).limit_length(1.7)
		var extra := (spin - (part.linear_velocity - now)).limit_length(4.6 * dt) * share_k
		part.apply_central_impulse((dv + extra) * part.mass)
	if not ankle.freeze and ankle != f.torso:
		var pull := (dir + UP * 1.14).normalized() * dt * float(cfg.ankle_mps2) * ankle.mass * share_k
		ankle.apply_central_impulse(pull)
		f.torso.apply_central_impulse(-pull)


## A fall doesn't guarantee a crash. Require a nearby surface across
## the torso's former trajectory AND a loss of velocity into that face.
func _land(q: Dictionary) -> void:
	var f := q.f as Fighter
	if not home.can_hit(f) or age - q.born > float(cfg.watch_s) or f.state != "down":
		flights.erase(q)
		return
	var p := f.torso
	var v: Vector3 = q.v
	var old: Vector3 = q.last
	var now := p.global_position
	q.v = p.linear_velocity
	q.last = now
	if v.length() < float(cfg.crash_mps):
		return
	var reach := minf(0.36, p.half_ext.length())
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(old, now + v.normalized() * reach, MASK))
	if hit.is_empty():
		return
	var n: Vector3 = hit.normal
	var speed := -v.dot(n)
	if speed < float(cfg.crash_mps) or (p.linear_velocity - v).dot(n) < speed * 0.29:
		return
	flights.erase(q)
	var k := clampf(speed / 4.6, 0.0, 1.0)
	var h := blow(f, p, p.global_position, n, budget * float(cfg.impact_k) * k, "gravity")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * k)
	cue("impact_floor", hit.position)
	splash(hit.position, n, 16, 3.5, 0.083, [Art.INK, Art.GOLD, Art.WHITE], 0.66)
	note("crash", speed)


func _land_arc(h: Dictionary, first: Vector3) -> void:
	arcs.append({"a":h.a, "b":h.at, "born":age})
	if h.f == null:
		if h.kind in ["metal","pool","ground","wall"]:
			home.touch("lightning", "burn", h.at, 0.0, h.a, self, source.slot)
		return
	var f: Fighter = h.f
	var p: VoxelPart = h.part
	if not is_instance_valid(p) or p.missing or p.severed or DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var count := int(_beats.get(id, 0))
	var beats := int(cfg.beam_beats) if spec.form == "beam" else 1
	if count >= beats:
		return
	var incoming: Vector3 = h.a.direction_to(h.at)
	var k := float(h.k)
	var hit := blow(f, p, h.at, incoming, budget * float(cfg.entry_k) * k / beats, "lightning", "burn", float(cfg.heat) * k / beats)
	if hit == null:
		return
	hit.set_meta(&"bone_safe", true)
	hit.set_meta(&"school_trial", true)
	hit.charge_e = float(cfg.charge) * k / beats
	if count == 0:
		eats(hit, float(cfg.pit_m) * sqrt(k))
	_beats[id] = count + 1
	var axis := _axis(f, h.a)
	var swing := count == 0 and not first.is_finite() and _grip(f, axis)
	var speed := float(cfg.recoil_mps)
	if first.is_finite():
		axis = f.torso.global_position.direction_to(first).slide(UP).normalized()
		speed *= k
		note("link", axis)
	elif not swing and count == 0:
		axis = f.torso.global_position.direction_to(h.a).slide(UP).normalized()
		speed *= Tuning.f("combo.payload_share")
		note("tug", axis)
	elif count > 0:
		speed /= beats
	if axis.is_zero_approx():
		axis = flat_aim()
	pay_off(f, axis + UP * 0.1, speed, {"kind":"smoulder", "top":0.54, "climb_s":0.31, "burn_s":0.46, "linger_s":0.69}, "lightning")
	note("beats", count + 1)


func _launch(a: Vector3, dir: Vector3) -> void:
	var first := Vector3.INF
	for h: Dictionary in Arc.shoot(self, a, dir, float(cfg.beam_m)):
		_land_arc(h, first)
		if not first.is_finite() and h.f != null:
			first = h.f.torso.global_position


func _to(a: Vector3, f: Fighter, part: VoxelPart) -> void:
	var b := part.global_position
	if a.distance_to(b) < 0.35:
		a = b - flat_aim() * 0.51
	_land_arc(Arc.segment(self, a, b, {}, {"f":f}, true), Vector3.INF)


func _wave() -> void:
	var all := spec.form == "nova"
	var at := source.torso.global_position if all else ev.tip
	var r := float(cfg.nova_m) if all else float(cfg.burst_m)
	var left := 3
	for item: Array in near(at, r):
		var d: Vector3 = at.direction_to(item[2].global_position).slide(UP)
		if not all and flat_aim().angle_to(d) > deg_to_rad(float(cfg.fan_deg)):
			continue
		_to(at, item[0], item[2])
		left -= 1
		if left <= 0 and not all:
			break


func _gate() -> void:
	var rod := spec.form == "raise"
	var reach := float(cfg.rod_m) if rod else float(cfg.gate_m)
	for foot: Vector3 in poles:
		var top := foot + UP * (float(cfg.rod_height_m) if rod else 1.77)
		for item: Array in near(foot + UP * 0.81, reach):
			var f: Fighter = item[0]
			if not _beats.has(f.get_instance_id()) and sees(top, item[2].global_position):
				_to(top, f, item[2])


func work(dt: float) -> void:
	arcs = arcs.filter(func(q): return age - q.born < float(cfg.flash_s))
	trails = trails.filter(func(q): return age - q.born < float(cfg.trail_s))
	if retired or not home.live():
		swings.clear()
		flights.clear()
		poles.clear()
		_counter.clear()
		_pending = false
		held = -1.0
		return
	if _pending:
		_pending = false
		if spec.form == "bolt":
			_launch(ev.tip, ev.aim_dir)
		else:
			_wave()
	if held >= 0.0:
		var ray := stream(dt)
		if not ray.is_empty() and age >= _next:
			_next = age + float(cfg.beam_step_s)
			_launch(ray.from, ray.dir)
	if not _counter.is_empty():
		for item: Array in near(_counter.at, float(cfg.grab_m)):
			var f: Fighter = item[0]
			if f is Creature or f.slot == _counter.slot:
				_to(_counter.at, f, item[2])
				break
		_counter.clear()
	if age >= spec.duration_s:
		poles.clear()
	if not poles.is_empty() and age >= _next:
		_next = age + float(cfg.gate_step_s)
		_gate()
	var victim := sprung(true)
	if victim != null:
		var foot: Vector3 = trap.at
		trap.clear()
		_to(foot + UP * 0.085, victim, victim.torso)
	for q: Dictionary in swings.duplicate():
		_steer(q, dt)
	for q: Dictionary in flights.duplicate():
		_land(q)


func arcane(at: Vector3, r: float) -> void:
	for q: Dictionary in swings.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.global_position) <= r + 0.29:
			_loose(q, true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "earth":
		return
	poles = poles.filter(func(p): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.rod_height_m))) > r + 0.18)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
