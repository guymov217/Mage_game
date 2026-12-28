extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Shadow. The impulse is a short Gale. Each curl keeps its
## launch width as it slows from the pressure front to walking speed.
## The same banks drive collision, sight, bot avoidance and the painting.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const Art := preload("res://scripts/duel/pairs/rolling_smoke_art.gd")
const Veil := preload("res://scripts/duel/pairs/rolling_veil.gd")
var wind: Gale
var banks := []
var claims := {}
var eyes := {}
var jet := {}
var _reply := {}
var _last_foot := Vector3.INF
var _drift := 0.0
var _life := 0.0
var _next_scan := 0.0
var _next_breath := 0.0
var _next_sound := 0.0
var _muted := -1.0
var _index := 0


func start() -> void:
	_drift = Tuning.f("combo.air_shadow.drift_mps")
	_life = Tuning.f("combo.air_shadow.drift_s")
	lasting = true
	wind = Gale.new(self, float(cfg.front_mps))
	wind.on_body = _front
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.INK, "sparks": [Art.AIR, Art.LIP], "light": Art.LIP, "n": 13}


func _flat(v: Vector3) -> Vector3:
	var flat := v.slide(UP)
	return flat.normalized() if flat.length_squared() > 0.0001 else flat_aim()


func _launch(at: Vector3, way: Vector3, half: float, reach: float) -> void:
	var gust := wind.blow(at, way, half, reach, float(cfg.blow_s))
	gust.aimed = true
	if not told.has("front"):
		note("front", at)
		cue("snow_wind", at)


func _roll(base: Vector3, dir: Vector3, half: float, reach := 0.0, delay := 0.0, life := -1.0) -> void:
	if not base.is_finite() or age < _muted:
		return
	if banks.size() >= int(cfg.bank_cap):
		banks.pop_front()
	_index += 1
	var release := age + delay
	var cruise := release + reach / float(cfg.front_mps)
	banks.append({"at": base, "dir": _flat(dir), "half": half, "born": age, "release": release,
		"launch": reach, "ends": cruise + (_life if life < 0.0 else life), "lock": -1.0, "phase": _index,
		"turned": false, "gone": false, "lit": false, "track": 0.0})
	if _index == 1:
		note("rolling", base)


func bolt() -> void:
	var dist := float(cfg.bolt_m)
	# A lifted wand can send the light, visible pressure over a high
	# perch. Its heavy smoke still drops and rolls on the same floor.
	var loft := smoothstep(0.035, 0.2, ev.aim_dir.y)
	_launch(ev.tip, ev.aim_dir, float(cfg.bolt_deg), lerpf(dist, float(cfg.loft_m), loft))
	_roll(feet_point(), flat_aim(), float(cfg.bolt_w), dist)


func burst() -> void:
	_launch(source.torso.global_position, flat_aim(), 180.0, float(cfg.burst_m))
	_roll(feet_point(), flat_aim(), float(cfg.whirl_w), 0.0, float(cfg.whirl_s))


func beam() -> void:
	super()
	_next_breath = age


func _breathe(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _next_breath or age < _muted:
		return
	_next_breath = age + float(cfg.beam_skip_s)
	var from: Vector3 = jet.from
	var dist := minf(float(cfg.beam_m), from.distance_to(jet.to))
	_launch(from, jet.dir, float(cfg.beam_deg), dist)
	_roll(feet_point(), jet.dir, float(cfg.beam_w), dist, 0.0, float(cfg.train_s))


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for at: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half)):
		if sees(mid + UP * 0.47, at + UP * 0.47):
			_roll(at, flat_aim(), float(cfg.wall_w), 0.0, float(cfg.arm_s))
	cue("snow_wind", mid)


func nova() -> void:
	var centre := feet_point()
	var n := int(cfg.nova_n)
	_launch(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		_roll(centre, d, float(cfg.nova_w), float(cfg.nova_m), 0.0, float(cfg.nova_life))


func raise() -> void:
	# A soot chimney tips forward into a high, advancing breaker.
	var base := spot_ahead()
	if base.is_finite():
		_roll(base, flat_aim(), float(cfg.raise_w), 0.0, float(cfg.raise_s))
		cue("snow_wind", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func _spring() -> void:
	var f := sprung(true)
	if f == null:
		return
	var base: Vector3 = trap.at
	var way := f.torso.linear_velocity.slide(UP)
	if way.length() < 0.45:
		way = f.torso.global_position - base
	var d := _flat(way)
	_launch(base + UP * 0.78, d, 180.0, float(cfg.rune_m) + 0.46)
	_roll(base, d, float(cfg.rune_w))
	trap.clear()


func imbue() -> void:
	set_coat(_shed)
	_last_foot = feet_point()
	cue("snow_wind", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_reply = {"at": part.global_position, "dir": _flat(-h.velocity)}
	note("shed")


func _trail() -> void:
	if not _reply.is_empty():
		var base := ground(_reply.at)
		_launch(_reply.at, _reply.dir, 44.0, float(cfg.coat_reply_m))
		_roll(base, _reply.dir, float(cfg.bolt_w))
		_reply.clear()
	if coat <= 0.0:
		return
	var at := feet_point()
	var step := (at - _last_foot).slide(UP)
	if step.length() < float(cfg.coat_move_m):
		return
	# Never bridge a warp, a wall or a drop.
	if step.length() <= float(cfg.coat_move_m) * 2.0 and sees(_last_foot + UP * 0.72, at + UP * 0.72):
		_roll(_last_foot, -step, float(cfg.coat_w), 0.0, 0.0, float(cfg.coat_s))
		note("trail", _last_foot)
	_last_foot = at


func _front(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return
	# Match Gale's contact on a large creature rather than its centre.
	for at: Vector3 in meets_at(f, g.from, g.dir, g.far):
		if float(wind.at(g, at)[0]) > 0.0 and sees(g.from, at):
			_hit(f, at, _flat(way), k)
			return


func _hit(f: Fighter, at: Vector3, d: Vector3, k: float) -> void:
	if f == source or not home.can_hit(f) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return
	if (not f is Creature and friend(f)) or warded(f, d, at, "air"):
		return
	var part := brushes(f, at, 0.3) if f is Creature else f.torso
	if not is_instance_valid(part) or part.missing or part.severed:
		return
	var h := blow(f, part, at, d, budget * k * float(cfg.hit_k), "air")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var speed := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.74, 1.06)
	pay_off(f, d + UP * 0.06, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.dust(), "air")
	splash(at, d, 9, 2.68, 0.079, [Art.AIR, Art.LIP, Art.INK[2]], 0.36)
	note("pressure", at)

func height(e: Dictionary) -> float:
	var h := float(cfg.height_m)
	if spec.form == "raise":
		h = lerpf(float(cfg.raise_h), h, smoothstep(0.0, float(cfg.raise_s), age - float(e.release)))
	var open := 1.0 if spec.form == "burst" else smoothstep(0.0, maxf(float(e.release) - float(e.born), 0.11), age - float(e.born))
	var down := smoothstep(0.0, float(cfg.fade_s), float(e.ends) - age)
	return h * (0.38 + 0.62 * open) * down


func radius(e: Dictionary) -> float:
	return float(cfg.radius_m) * (1.62 if spec.form == "burst" and age < float(e.release) else 1.0)


func _inside(e: Dictionary, at: Vector3, margin := 0.0) -> bool:
	if e.gone or age >= e.ends or (age < e.release and spec.form != "burst"):
		return false
	var delta: Vector3 = at - e.at
	if delta.y < -0.1 - margin or delta.y > height(e) + margin:
		return false
	var d: Vector3 = e.dir
	var along := delta.dot(d) / (radius(e) + margin)
	var across := delta.dot(d.cross(UP)) / (float(e.half) + margin)
	return along * along + across * across <= 1.0


func _break(e: Dictionary, reason: String) -> void:
	if e.gone:
		return
	e.gone = true
	e.lit = reason == "lit"
	e.ends = minf(float(e.ends), age + float(cfg.fade_s))
	if not told.has(reason):
		note(reason, e.at)
		cue("snow_glint" if e.lit else "steam_hiss", e.at)
	splash(e.at + UP * 0.77, UP - e.dir * 0.43, 5, 1.78, 0.064, [Art.AIR, Art.LIP], 0.48)


func _advance(e: Dictionary, dt: float) -> void:
	if e.gone or age < e.release:
		return
	var active := minf(dt, age - float(e.release))
	if get_tree().has_group(&"pair_hour_fields"):
		var pace := 1.0
		for hour: Node in get_tree().get_nodes_in_group(&"pair_hour_fields"):
			if hour.solid == court.solid:
				pace = minf(pace, float(hour.rate(e.at + UP * 0.88)))
		active *= pace
	var rush := minf(float(e.launch), active * float(cfg.front_mps))
	e.launch = maxf(0.0, float(e.launch) - rush)
	var travel := rush + _drift * maxf(0.0, active - rush / float(cfg.front_mps))
	var d: Vector3 = e.dir
	var x: Vector3 = e.at
	var ahead := x + d * travel
	var top := x + UP * 0.86
	# Stop against the actual earth, including thin barricades. Short
	# steps are followed, a cliff or a wall shreds the leading edge.
	# A thermal may have lifted the actual smoke off the floor.
	# Keep its drift and expiry without snapping it back each step.
	var foot := ahead if e.get("lofted", false) else ground(ahead + UP * float(cfg.max_rise_m), float(cfg.max_rise_m) + float(cfg.max_drop_m))
	if not foot.is_finite() or foot.y - x.y > float(cfg.max_rise_m) or x.y - foot.y > float(cfg.max_drop_m) \
			or not sees(top, foot + UP * 0.86 + d * radius(e) * 0.68):
		_break(e, "broken")
		return
	e.at = foot
	e.track = float(e.track) + travel
	if rush > 0.0 and float(e.launch) <= 0.0:
		note("released", foot)


func _cross(f: Fighter) -> void:
	var id := f.get_instance_id()
	if blocked.has(id) or DuelDodge.passing(f) or (f != source and not f is Creature and friend(f)):
		_lift(id)
		return
	for e: Dictionary in banks:
		if e.gone or (f == source and not e.turned):
			continue
		var origin: Vector3 = e.at + UP * 0.87
		var pts := meets_at(f, origin, e.dir, radius(e))
		for point: Vector3 in pts:
			if not _inside(e, point, 0.13 if f is Creature else 0.0) or not sees(origin, point):
				continue
			if f != source and not struck.has(id):
				_hit(f, point, e.dir, float(cfg.brush_k))
			if not blocked.has(id):
				_dim(f)
			return
	_lift(id)


func _dim(f: Fighter) -> void:
	var id := f.get_instance_id()
	if claims.has(id):
		return
	# One chance even if the viewer leaves and runs back through another
	# fold of this same wall. A failed or immune claim cannot be retried.
	claims[id] = age
	var span := float(cfg.blind_s) * float(home.room.dazes(f))
	if span <= 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, span):
		return
	var face := {"f": f, "born": age, "end": age + span, "view": null}
	if f is Creature:
		f.stagger = maxf(f.stagger, minf(span, float(cfg.beast_s)))
	elif home.room.mine(f) and DisplayServer.get_name() != "headless":
		var view := Veil.new()
		view.setup(f.slot, is_instance_valid(court.hud) and court.hud.reduce_motion)
		add_child(view)
		face.view = view
	eyes[id] = face
	note("veiled", f)


func _lift(id: int) -> void:
	if not eyes.has(id):
		return
	var face: Dictionary = eyes[id]
	if is_instance_valid(face.view):
		face.view.queue_free()
	eyes.erase(id)
	note("clear")


func _look() -> void:
	for id: int in eyes.keys():
		var face: Dictionary = eyes[id]
		if age >= face.end or not home.can_hit(face.f):
			_lift(id)
		elif is_instance_valid(face.view):
			face.view.level(minf(1.0, minf((age - float(face.born)) / 0.11, (float(face.end) - age) / 0.16)))


func obscures(a: Vector3, b: Vector3) -> bool:
	# Only occupants disappear. Empty smoke crossing the line between
	# two people outside it does not steal either of their drawings.
	for e: Dictionary in banks:
		var mid: Vector3 = e.at + UP * 0.88
		if _inside(e, b) and sees(mid, b):
			return true
		if _inside(e, a) and sees(mid, a):
			for face: Dictionary in eyes.values():
				if home.can_hit(face.f) and a.distance_to(face.f.torso.global_position) < 1.0:
					return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(author) or author == viewer:
		return false
	if not is_instance_valid(viewer.f) or not is_instance_valid(author.f) or not is_instance_valid(viewer.f.torso) or not is_instance_valid(author.f.torso):
		return false
	if blocked.has(viewer.f.get_instance_id()):
		return false
	return obscures(viewer.f.torso.global_position, author.f.torso.global_position)


func hazard(at: Vector3) -> Vector3:
	for e: Dictionary in banks:
		if _inside(e, at, 0.2):
			var d: Vector3 = e.dir
			var side := d.cross(UP)
			# The bot moves away from this point, perpendicular to travel.
			return at - side * (1.0 if (at - e.at).dot(side) >= 0.0 else -1.0)
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return Vector3.INF


func _counter(at: Vector3, reach: float, from: Vector3, light: bool) -> void:
	var changed := false
	for e: Dictionary in banks:
		var mid: Vector3 = e.at + UP * 0.78
		if e.gone or at.distance_to(mid) > reach + maxf(float(e.half), radius(e)) or not sees(at + UP * 0.06, mid):
			continue
		if light:
			_break(e, "lit")
			changed = true
			continue
		if age < float(e.lock):
			continue
		var d: Vector3 = e.dir
		var push := (at - from if from.is_finite() else mid - at).slide(UP).normalized()
		if push.is_zero_approx():
			push = -d
		e.lock = age + float(cfg.gust_lock_s)
		e.launch = 0.0
		e.release = minf(float(e.release), age)
		e.dir = push
		if push.dot(d) < -0.5:
			e.turned = true
			e.ends = minf(float(e.ends), age + float(cfg.reverse_s))
			note("reversed", push)
		else:
			# A crosswind opens a lane immediately, with visible tatters
			# continuing to shear away on the new heading.
			e.ends = minf(float(e.ends), age + float(cfg.fray_s))
			e.half = float(e.half) * 0.48
			note("sheared", push)
		changed = true
	if changed:
		_next_scan = age
	if light:
		if changed:
			_muted = age + float(cfg.flash_s)
		for id: int in eyes.keys():
			var f: Fighter = eyes[id].f
			if not home.can_hit(f) or at.distance_to(f.torso.global_position) <= reach + 0.9:
				_lift(id)
		if not trap.is_empty() and at.distance_to(trap.at) <= reach:
			trap.clear()
			note("lit")
		if coat > 0.0 and at.distance_to(source.torso.global_position) <= reach + 0.52:
			coat = 0.0
			note("lit")


func lit_segment(a: Vector3, b: Vector3, r: float, _skin: Fighter = null) -> void:
	# Optical rays report a clipped segment, unlike a thrown flash.
	if retired or a.is_equal_approx(b):
		return
	for e: Dictionary in banks:
		var mid: Vector3 = e.at + UP * (height(e) * 0.5)
		var at := Geometry3D.get_closest_point_to_segment(mid, a, b)
		if _inside(e, at, r) and sees(mid, at):
			_counter(at, r, a, true)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "light" or school == "air":
		_counter(at, r, from, school == "light")


func gust(at: Vector3, r: float) -> void:
	# Area wind has no projectile heading. The per-bank lock also
	# prevents the direct and area callbacks reversing it twice.
	_counter(at, r, Vector3.INF, false)


func work(dt: float) -> void:
	if retired:
		return
	if held >= 0.0:
		_breathe(dt)
	if not trap.is_empty():
		_spring()
	if coat > 0.0 or not _reply.is_empty():
		_trail()
	wind.step(dt)
	for e: Dictionary in banks.duplicate():
		if age >= e.ends:
			banks.erase(e)
		else:
			_advance(e, dt)
	if age >= _next_scan and (not banks.is_empty() or not eyes.is_empty()):
		_next_scan = age + float(cfg.scan_s)
		for f: Fighter in others():
			_cross(f)
		if home.can_hit(source):
			_cross(source)
	if not eyes.is_empty():
		_look()
	if age >= _next_sound and not banks.is_empty():
		_next_sound = age + float(cfg.sound_s)
		var lead: Dictionary = banks[banks.size() / 2]
		if not lead.gone:
			cue("steam_hiss", lead.at + UP)


func busy() -> bool:
	return not banks.is_empty() or not wind.gusts.is_empty() or not eyes.is_empty() or not _reply.is_empty()


func retire() -> void:
	super()
	for id: int in eyes.keys():
		_lift(id)
	banks.clear()
	wind.gusts.clear()
	jet.clear()
	_reply.clear()
	trap.clear()
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	Art.paint(self, out)
