extends "res://scripts/duel/pairs/wind_bones.gd"
## Air + Necromancy. First the moving gust, then the closing arms.
## A catch requires actual downwind travel to a real summoned body.
const Art := preload("res://scripts/duel/pairs/backstop_art.gd")
const Body := preload("res://scripts/duel/pairs/measure_body.gd")
const CLOSE_S := 0.12
var wind: Gale
var grasp: Grip
var marked: Fighter
var departure := Vector3.INF
var axis := Vector3.ZERO
var _candidates := []
var _attempted := false
var _free_arm := false
var _offered := false
var _missed := false
var _centre := Vector3.INF
var _closing: Fighter
var _reached := -1.0
var _grip_local := Vector3.ZERO
var _reset_at := 0.0


func start() -> void:
	wind = Gale.new(self, float(cfg.wind_mps))
	wind.on_body = _gust_hit
	super()


func release_look() -> Dictionary:
	return {"chunks": Rib.WIND, "sparks": [Rib.EMERALD, Hands.IVORY], "light": Rib.EMERALD, "n": 13}


func busy() -> bool:
	return super() or not wind.gusts.is_empty() or is_instance_valid(grasp) or _centre.is_finite()


func bolt() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.fan_deg), float(cfg.range_m), float(cfg.blow_s))
	cue("snow_wind", ev.tip)


func burst() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.burst_deg), float(cfg.burst_m), float(cfg.blow_s), 0.93)
	cue("snow_wind", ev.tip)


func nova() -> void:
	wind.blow(source.torso.global_position, flat_aim(), 180.0, float(cfg.ring_m), float(cfg.blow_s), 0.91)
	cue("snow_wind", source.torso.global_position)


func raise() -> void:
	_centre = spot_ahead()
	if _centre.is_finite():
		lasting = true
		cue("bone_click", _centre)


func _raise_up() -> void:
	var foot := _centre
	_centre = Vector3.INF
	_attempted = true
	var a := feet_point()
	var found := Hands.nearest(self, foot, float(cfg.bone_m))
	if found.is_empty():
		found = _swept(a + UP, foot + UP, deg_to_rad(float(cfg.fan_deg)))
	var side := flat_aim().cross(UP)
	_free_arm = assemble(found, a + side * 1.05, flat_aim(), Tuning.f("combo.payload_share"))
	# The initial updraft is at the planted mark. The catcher stays
	# beside the wizard and can intercept a future approach from there.
	wind.blow(foot + UP * 0.87, flat_aim(), 180.0, float(cfg.raise_m), float(cfg.blow_s))
	cue("snow_wind", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("hand_open", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(part):
		return
	coat = 0.0
	note("shed", part)
	var d := (-h.velocity).slide(UP).normalized()
	var at := part.global_position
	wind.blow(at, flat_aim() if d.is_zero_approx() else d, 58.0, float(cfg.coat_m), float(cfg.blow_s), 0.8)
	cue("snow_wind", at)


## The moving air also skims the floor beneath it. Take only a cold,
## exposed loose piece in the lane. Recheck it before the actual spend.
func _swept(a: Vector3, b: Vector3, angle: float) -> Dictionary:
	var flat := (b - a).slide(UP)
	var length := flat.length()
	if length < 0.1:
		return Hands.nearest(self, b, float(cfg.stream_m) + 0.6)
	var axis_ := flat / length
	var width := tan(minf(angle, 0.85))
	var stops := maxi(2, ceili(length / 1.16))
	for i in range(stops, -1, -1):
		var d := length * i / stops
		var centre := ground(a + axis_ * d)
		if not centre.is_finite():
			continue
		var r := minf(2.5, float(cfg.stream_m) + d * width)
		var found := Hands.nearest(self, centre + UP * 0.19, r)
		if found.is_empty():
			continue
		var distance: Vector3 = (found.at - a).slide(UP)
		var along := distance.dot(axis_)
		if along < -0.16 or along > length + 0.39 or distance.slide(axis_).length() > float(cfg.stream_m) + width * maxf(0.0, along):
			continue
		if sees(a, found.at + UP * 0.09):
			return found
	return {}


func _gust_hit(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if not eligible(f) or struck.has(f.get_instance_id()) or _candidates.any(func(q): return q.f == f):
		return
	var from: Vector3 = g.from
	_candidates.append({"f": f, "a": from, "dir": way, "k": k, "half": g.half, "d": from.distance_to(f.torso.global_position)})


func _drive(f: Fighter, from: Vector3, direction: Vector3, k: float, angle: float) -> void:
	if not eligible(f) or struck.has(f.get_instance_id()):
		return
	var dir := direction.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var part := brushes(f, from, 99.0) if f is Creature else f.torso
	if not is_instance_valid(part) or not sees(from, part.global_position):
		return
	var j := pressure(f, part, part.global_position, dir, k, float(cfg.push_mps))
	if j <= 0.0 or _attempted:
		return
	_attempted = true
	var start := f.torso.global_position
	var behind := Tuning.f("combo.air_necro.behind_m")
	if f is Creature:
		behind += minf(0.72, f.torso.half_ext.length() * 0.44)
	var end := start + dir * behind
	if not sees(start, end):
		note("blocked")
		return
	var found := _swept(from, start, angle)
	if assemble(found, end, -dir, Tuning.f("combo.payload_share")):
		departure = start
		marked = f
		axis = dir
		note("downwind", walker.global_position)


func _gates() -> void:
	if not trap.is_empty():
		var victim := sprung(true)
		if is_instance_valid(victim):
			var at: Vector3 = trap.at + UP * 0.59
			if sees(at, skin_at(victim, at)):
				var way := (victim.torso.global_position - at).slide(UP).normalized()
				if way.is_zero_approx():
					way = flat_aim()
				trap.clear()
				pulse(at, way, 1.58, false)
				_drive(victim, at, way, 1.0, deg_to_rad(48.0))
	if age < float(cfg.arm_s):
		return
	for foot: Vector3 in posts:
		var at := foot + UP * 0.95
		for item: Array in near(at, float(cfg.gate_m)):
			var f: Fighter = item[0]
			if eligible(f) and not struck.has(f.get_instance_id()):
				var from := at - flat_aim() * 0.61
				pulse(at, flat_aim(), 1.96, false)
				_drive(f, from, flat_aim(), 0.91, deg_to_rad(44.0))


func _within_arms(f: Fighter) -> bool:
	if not eligible(f) or not Body.hostile(self, f) or Pivot.low(f) or not walker.clear_to(f.torso.global_position):
		return false
	var gap := flat_gap(f, walker.global_position)
	if gap > float(cfg.catch_m) or absf(f.torso.global_position.y - walker.global_position.y - 1.04) > 0.75:
		return false
	return _free_arm or (f.torso.global_position - departure).dot(axis) >= float(cfg.carry_m)


func _reach(f: Fighter) -> void:
	if not _within_arms(f):
		return
	var at := skin_at(f, walker.global_position + UP)
	var facing := (at - walker.global_position).slide(UP).normalized()
	if not facing.is_zero_approx():
		walker.face = facing
	_closing = f
	_reached = age
	walker.wind_hand(at, float(cfg.catch_m), 1.0)
	note("reaching", f)


func _catch(f: Fighter, touch: Dictionary) -> void:
	var part: VoxelPart = touch.get("part")
	if not is_instance_valid(part) or not _within_arms(f) or part.fighter != f or part.severed or part.missing:
		return
	if warded(f, touch.way, touch.at, spec.subject):
		return
	if not _free_arm:
		note("travel_m", (f.torso.global_position - departure).dot(axis))
	var span := Tuning.f("combo.air_necro.hold_s") * float(home.room.dazes(f))
	var anchor: Vector3 = touch.at
	grasp = hold(f, anchor, span, {"limbs":[part], "colors":[Rib.EMERALD, Hands.IVORY, Hands.JOINT],
		"strands":1, "turns":1.2, "width_m":0.037, "bulk":1.06, "emit":0.18})
	if is_instance_valid(grasp):
		_offered = true
		marked = f
		_grip_local = part.to_local(anchor)
		walker.palm = anchor
		var look := (anchor - walker.global_position).slide(UP)
		if not look.is_zero_approx():
			walker.face = look.normalized()
		cue("hand_close", touch.at)
		note("grip_at", touch.at)
		note("caught", f)


func act(dt: float) -> void:
	if _offered:
		if not is_instance_valid(grasp) or grasp.done:
			note("released")
			walker.retire()
		else:
			var limb := grasp.limbs[0] as VoxelPart
			if not eligible(marked) or not is_instance_valid(limb) or limb.severed or limb.missing or limb.fighter != marked:
				walker.retire()
				return
			walker.palm = limb.to_global(_grip_local)
			walker.curl = move_toward(walker.curl, 1.0, dt * 7.6)
			if flat_gap(marked, walker.global_position) > float(cfg.drift_m) or not walker.clear_to(walker.palm):
				walker.retire()
		return
	if _reached < 0.0:
		walker.recover_hand(dt)
	if _missed:
		walker.curl = move_toward(walker.curl, 0.0, dt * 4.1)
		return
	if not _free_arm and age - walker.born > float(cfg.reach_s):
		_missed = true
		_reached = -1.0
		_closing = null
		walker.curl = 1.0
		note("empty_arms")
		cue("hand_close", walker.global_position + UP)
		return
	if _reached >= 0.0:
		var progress := clampf((age - _reached) / CLOSE_S, 0.0, 1.0)
		var touch := walker.swing_hand(progress)
		if touch.is_empty() and progress < 1.0:
			return
		_reached = -1.0
		if is_instance_valid(_closing):
			_catch(_closing, touch)
		_closing = null
		if not _offered:
			_reset_at = age + CLOSE_S
			note("miss")
		return
	if age < _reset_at:
		return
	if _free_arm:
		for f: Fighter in others():
			_reach(f)
			if _reached >= 0.0:
				return
	else:
		_reach(marked)


func dismiss(body: Walker) -> void:
	if is_instance_valid(grasp):
		grasp.release("broken")
		grasp = null
		note("released")
	super(body)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g, at)[0]) > 0.0 and sees(g.from, at):
			wind.gusts.erase(g)
			note("stopped", at)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if _centre.is_finite() and age >= float(cfg.rise_s):
		_raise_up()
	_gates()
	jet = stream(dt)
	if not jet.is_empty() and age >= next_breath:
		next_breath = age + float(cfg.beat_s)
		wind.blow(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.beam_m), 0.16)
	wind.step(dt)
	_candidates.sort_custom(func(a, b): return float(a.d) < float(b.d))
	for item: Dictionary in _candidates:
		_drive(item.f, item.a, item.dir, float(item.k), float(item.half))
	_candidates.clear()


func retire() -> void:
	super()
	_centre = Vector3.INF
	wind.gusts.clear()


func _exit_tree() -> void:
	if is_instance_valid(grasp):
		grasp.release("gone")
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
