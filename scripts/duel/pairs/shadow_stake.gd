extends "res://scripts/duel/pairs/pair_forms.gd"
## Stake catches the projected silhouette. The body can approach,
## circle and turn freely. Only the outward component takes tension.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Sun := preload("res://scripts/duel/pairs/shadow_projection.gd")
const Art := preload("res://scripts/duel/pairs/shadow_stake_art.gd")
var lamps := []
var dark := []
var flares := []
var pins := []
var palms := []
var teeth := []
var post := Vector3.INF
var streak := {}
var jet := {}
var _answer := {}
var _next := 0.0
var _refresh := 0.0
var _grabbed := false
var _reach := 0.0
var _share := 0.0
var _hold := 0.0


func start() -> void:
	_reach = Tuning.f("telekinesis.reach")
	_share = Tuning.f("combo.payload_share") * clampf(spec.power, 0.62, 1.28)
	_hold = Tuning.f("combo.stake.hold_s")
	lamps = Sun.fixtures(court)
	_refresh = float(cfg.lamps_s)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Hand.DEEP, Art.INK], "sparks":[Hand.RIM, Art.GOLD], "light":Hand.MAIN, "n":12}


func busy() -> bool:
	return not pins.is_empty() or not palms.is_empty() or not teeth.is_empty() or post.is_finite() or not _answer.is_empty()


func bolt() -> void:
	var p := throw_body("telekinesis", budget, _land, Art.fist, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.set_meta(&"mark_motion", "levitation")
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_catch(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		_puff(hit.at)


func _puff(at: Vector3) -> void:
	note("puff", at)
	splash(at, UP, 12, 2.13, 0.076, [Art.INK, Hand.DEEP, Hand.MAIN], 0.43)


func _hand(at: Vector3, d: Vector3) -> void:
	palms.append({"at":at, "dir":d, "born":age})
	cue("hand_close", at)


func _floor(f: Fighter) -> Vector3:
	return ground(f.torso.global_position, 6.5)


func _catch(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, shade_ := {}) -> void:
	if not home.can_hit(f) or f == source or not is_instance_valid(p) or p.missing or p.severed:
		return
	if (not f is Creature and friend(f)) or DuelDodge.passing(f) or struck.has(f.get_instance_id()):
		return
	if way.is_zero_approx():
		way = flat_aim()
	if warded(f, way, at, "telekinesis"):
		return
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k))
	var h := blow(f, p, at, way, j, "telekinesis")
	if h == null:
		return
	# Do not invoke the ordinary TK grab on top of this control.
	h.set_meta(&"mark_motion", "levitation")
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m))
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	# The hand pins a standing shadow. The common hit gain otherwise
	# topples a healthy target before its shadow reaches the floor.
	var push := float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, d, push, Art.mark(), "levitation")
	var sh: Dictionary = shade_ if not shade_.is_empty() else Sun.sample(self, _floor(f), float(cfg.cast_height))
	if sh.is_empty():
		_puff(at)
		return
	var anchor: Vector3 = sh.foot.lerp(sh.tip, float(cfg.pin_k))
	_hand(anchor, d)
	var seconds := _hold * minf(1.0, 0.53 + _share * 0.68) * float(home.room.dazes(f))
	if seconds <= 0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f, seconds):
		return
	pins.append({"f":f, "at":anchor, "first":anchor, "born":age, "end":age + seconds, "sample":age + float(cfg.shade_s),
		"light":sh, "slack":sh.limit, "feet":sh.foot, "taut":false, "load":0.0})
	note("pinned", anchor)


func burst() -> void:
	_gather(true)


func nova() -> void:
	_gather(false)


func _gather(three: bool) -> void:
	var origin := source.torso.global_position
	var r := minf(_reach, float(cfg.burst_m if three else cfg.nova_m))
	var spots := 0
	var list := near(origin, r)
	list.sort_custom(func(a, b): return a[1] < b[1])
	for item: Array in list:
		var p: VoxelPart = item[2]
		var d := origin.direction_to(p.global_position)
		if three and d.slide(UP).dot(flat_aim()) < 0.32:
			continue
		_catch(item[0], p, p.global_position, d)
		spots += 1
		if three and spots == 3:
			break
	# Unclaimed fingers of Burst hammer a short-lived fan in the floor.
	if three:
		for i in range(spots, 3):
			var d := flat_aim().rotated(UP, [0.0, -0.52, 0.52][i])
			var foot := ground(origin + d * r * 0.76)
			if foot.is_finite() and sees(origin, foot + UP * 0.2):
				_hand(foot, d)
				teeth.append(foot)
	cue("hand_out", origin)


func wall() -> void:
	teeth = row(int(cfg.gate_n), float(cfg.gate_half))
	cue("hand_open", ev.tip)


func raise() -> void:
	post = spot_ahead()
	if post.is_finite():
		cue("hand_out", post)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("hand_open", ev.tip)


func _shed(h: HitEvent, _p: VoxelPart) -> void:
	coat = 0.0
	_answer = coat_hit(h, source.torso.global_position)
	note("shed")


func _reply() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_answer = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if _answer.is_empty():
		return
	var a: Vector3 = _answer.at
	for item: Array in near(a, _reach):
		var f: Fighter = item[0]
		if coat_from(f, _answer):
			var p: VoxelPart = item[2]
			_catch(f, p, p.global_position, a.direction_to(p.global_position))
			break
	_answer.clear()


func _beam(dt: float) -> void:
	jet = stream(dt)
	if not jet.is_empty() and not _grabbed and jet.hit.get("fighter") != null:
		_grabbed = true
		_catch(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)


func _sweep() -> void:
	if age < float(cfg.arm_s) and spec.form != "burst":
		return
	if post.is_finite():
		streak = Sun.sample(self, post, float(cfg.post_m))
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var foot := _floor(f)
		if not foot.is_finite():
			continue
		var sh := Sun.sample(self, foot, float(cfg.cast_height))
		var tip: Vector3 = sh.get("tip", foot)
		var contact := Vector3.INF
		for a: Vector3 in teeth:
			var nearest := Geometry3D.get_closest_point_to_segment(a, foot, tip) if foot != tip else foot
			if a.distance_to(nearest) < float(cfg.gate_m) or flat_gap(f, a) < float(cfg.gate_m):
				contact = a
				break
		if post.is_finite():
			# The crown rises through the nearby floor. Once up, only
			# the projected spine and its base keep catching shadows.
			var radius := float(cfg.root_m) if age < float(cfg.arm_s) + 0.34 else float(cfg.gate_m)
			if flat_gap(f, post) <= radius:
				contact = post
			elif not streak.is_empty() and (streak.tip as Vector3).distance_to(post) > 0.04:
				var points := Geometry3D.get_closest_points_between_segments(post, streak.tip, foot, tip if foot != tip else foot + UP * 0.01)
				if points[0].distance_to(points[1]) <= float(cfg.gate_m):
					contact = points[0]
		if not contact.is_finite():
			continue
		var origin := contact + UP * 0.52
		var p := brushes(f, origin, _reach + float(cfg.gate_m)) if f is Creature else leg(f)
		if is_instance_valid(p) and sees(origin, p.global_position):
			_catch(f, p, p.global_position, origin.direction_to(p.global_position), sh)
			if spec.form == "burst":
				teeth.erase(contact)


func _release(q: Dictionary, reason: String) -> void:
	pins.erase(q)
	note(reason, q.at)
	cue("hand_open", q.at)
	splash(q.at, UP, 9, 2.25, 0.064, [Hand.MAIN, Art.INK, Art.GOLD], 0.4)


func _read(q: Dictionary) -> bool:
	q.sample = age + float(cfg.shade_s)
	var fresh := Sun.sample(self, _floor(q.f), float(cfg.cast_height))
	if fresh.is_empty():
		_release(q, "dark")
		return false
	if Sun.swings(self, q.light, fresh):
		_release(q, "swung")
		return false
	q.slack = fresh.limit
	q.feet = fresh.foot
	return true


func _drag(q: Dictionary, dt: float) -> void:
	# Project the live pen onto the floor and slide only this post.
	var target := ground(jet.to + UP * 0.15, 5.0)
	if not target.is_finite():
		return
	var first: Vector3 = q.first
	var a: Vector3 = q.at
	target = first + (target - first).limit_length(float(cfg.drag_m))
	var next := ground(a.move_toward(target, float(cfg.drag_mps) * dt) + UP * 0.15, 0.64)
	if not next.is_finite() or absf(next.y - a.y) > 0.28 or not sees(a + UP * 0.18, next + UP * 0.18):
		return
	q.at = next
	if not told.has("dragged") and first.distance_to(next) >= 0.18:
		note("dragged", next)


func _tension(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f):
		_release(q, "gone")
		return
	var f: Fighter = q.f
	if age >= float(q.end) or not home.can_hit(f) or Knockback.guarded(f) or DuelDodge.passing(f) or f.torso.freeze:
		_release(q, "released")
		return
	if age >= float(q.sample) and not _read(q):
		return
	if not jet.is_empty():
		_drag(q, dt)
	var pos := f.torso.global_position
	var d: Vector3 = (pos - q.at).slide(UP)
	var extra := d.length() - float(q.slack)
	q.load = smoothstep(-0.23, 0.22, extra)
	if extra > float(cfg.tear_m) or not sees(pos, q.at + UP * 0.14):
		_release(q, "torn")
		return
	var away := d.normalized()
	var v := f.torso.linear_velocity.slide(UP)
	var radial := v.dot(away)
	if extra + maxf(0.0, radial) * dt <= float(cfg.slack_m):
		return
	var correction := minf(float(cfg.pull_mps), maxf(0.0, extra) * float(cfg.spring))
	# The solver retains tangential speed and never damps a step inward.
	if radial <= -correction:
		return
	if not carry(f, v - away * (radial + correction), float(cfg.accel_mps2), dt):
		_release(q, "torn")
	elif not q.taut:
		q.taut = true
		note("taut", q.at)
		cue("rune_carve", q.at)


func work(dt: float) -> void:
	if retired:
		return
	if age >= _refresh:
		_refresh = age + float(cfg.lamps_s)
		lamps = Sun.fixtures(court)
	dark = dark.filter(func(a): return age < a.end)
	flares = flares.filter(func(a): return age < a.end)
	palms = palms.filter(func(a): return age < float(a.born) + float(cfg.hand_s))
	if age >= spec.duration_s or (spec.form == "burst" and age > 0.43):
		teeth.clear()
		post = Vector3.INF
		streak.clear()
	if held >= 0.0:
		_beam(dt)
	if coat > 0.0 or not _answer.is_empty():
		_reply()
	if not trap.is_empty() and age >= _next:
		_next = age + float(cfg.probe_s)
		var f := sprung(true)
		if f != null:
			var p := leg(f)
			var sh := Sun.sample(self, _floor(f), float(cfg.cast_height))
			# A foot without a shadow leaves this trap waiting for light.
			if is_instance_valid(p) and not sh.is_empty() and sees(trap.at + UP * 0.14, p.global_position):
				_catch(f, p, p.global_position, UP, sh)
				trap.clear()
	if age >= _next and (not teeth.is_empty() or post.is_finite()):
		_next = age + float(cfg.probe_s)
		_sweep()
	for q: Dictionary in pins.duplicate():
		_tension(q, dt)


func lit_segment(a: Vector3, b: Vector3, r: float, skin: Fighter = null) -> void:
	# A needle often stops on the robe, short of the body's centre.
	# Reuse the incident ray's direction, never light through a wall.
	if retired or a.is_equal_approx(b):
		return
	for q: Dictionary in pins.duplicate():
		if not is_instance_valid(q.f) or not home.can_hit(q.f):
			continue
		var centre: Vector3 = q.f.torso.global_position
		var near_body := Geometry3D.get_closest_point_to_segment(centre, a, b)
		var near_pin := Geometry3D.get_closest_point_to_segment(q.at, a, b)
		if skin == q.f or (centre.distance_to(near_body) <= r + 0.38 and sees(near_body, centre)):
			felt("light", near_body, r + 0.31, 0.0, a)
		elif near_pin.distance_to(q.at) <= r + 0.16:
			felt("light", near_pin + UP * 0.13, r + 0.29, 0.0, a)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school not in ["light", "fire", "shadow"]:
		return
	if flares.size() >= 16:
		flares.pop_front()
	if dark.size() >= 16:
		dark.pop_front()
	if school == "shadow":
		dark.append({"at":at, "r":r + 0.55, "end":age + float(cfg.flash_s)})
	else:
		# A ray keeps its incident direction. Fire lights the ground
		# where it landed. A flash overhead also changes the silhouette.
		var lamp := from if school == "light" and from.is_finite() else at + UP * 0.17
		flares.append({"at":at, "light":lamp, "r":r + 0.85, "k":float(cfg.spell_lux), "end":age + float(cfg.flash_s)})
	for q: Dictionary in pins.duplicate():
		if is_instance_valid(q.f) and home.can_hit(q.f) and (near_flat(q.at, at, r + 0.36) or near_flat(q.feet, at, r + 0.85)):
			_read(q)


func arcane(at: Vector3, r: float) -> void:
	for q: Dictionary in pins.duplicate():
		if near_flat(q.at, at, r) or near_flat(q.feet, at, r):
			_release(q, "opened")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("opened", p.pos)
	teeth = teeth.filter(func(a): return not near_flat(a, at, r))
	if post.is_finite() and near_flat(post, at, r):
		post = Vector3.INF
		streak.clear()
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
	if coat > 0.0 and near_flat(source.torso.global_position, at, r):
		coat = 0.0


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for a: Vector3 in teeth:
		if near_flat(a, at, float(cfg.gate_m)):
			return a
	if post.is_finite():
		var point := post
		if not streak.is_empty() and post.distance_to(streak.tip) > 0.04:
			point = Geometry3D.get_closest_point_to_segment(at, post, streak.tip)
		if near_flat(point, at, float(cfg.gate_m)):
			return point
	return Vector3.INF


func retire() -> void:
	super()
	pins.clear()
	teeth.clear()
	palms.clear()
	jet.clear()
	_answer.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
	post = Vector3.INF
	streak.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)
