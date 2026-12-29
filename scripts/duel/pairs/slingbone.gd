extends "res://scripts/duel/pairs/bone_hurl.gd"
## Telekinesis then Necromancy. Real cold bones travel arms first.
## An empty palm still strikes once but gets no weight, pin or claws.
var _ward_at := Vector3.INF
var _held := {}
var _arc_broken := false


func _stock(at: Vector3) -> Dictionary:
	var bone := Hands.nearest(self, feet_point(), Tuning.f("telekinesis.reach"))
	if bone.is_empty() or not sees(ev.tip, bone.at + UP * 0.07):
		note("empty")
		return {}
	var e := assemble(bone, at - UP * 0.92, flat_aim(), true, Tuning.f("combo.payload_share"))
	if e.is_empty():
		note("no_room")
	return e


func _send(way: Vector3) -> void:
	var e := _stock(ev.tip)
	_shot(way, Art.flying if not e.is_empty() else Art.palm, e)
	cue("hand_out", ev.tip)


func bolt() -> void:
	_send(ev.aim_dir)


func burst() -> void:
	# First stock always feeds the centre line. Empty side lanes are
	# palms, even when an earlier cast has already filled both slots.
	for sign_: float in [0.0, -1.0, 1.0]:
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * sign_))


func beam() -> void:
	super()
	_held = _stock(ev.tip)
	cue("hand_close", ev.tip)


func wall() -> void:
	_open = true


func nova() -> void:
	_open = true


func raise() -> void:
	_open = true


func rune() -> void:
	_trap()
	if not trap.is_empty():
		_held = _stock(trap.at + UP * 2.32)


func imbue() -> void:
	set_coat(_shed)
	_held = _stock(source.torso.global_position)
	cue("bone_click", ev.tip)


func opening() -> void:
	match spec.form:
		"nova":
			_nearby(feet_point() + UP, float(cfg.nova_m), 3)
		"wall":
			_wall()
			for i in [floori(posts.size() / 2.0), 0, posts.size() - 1]:
				if i < 0 or i >= posts.size():
					continue
				var e := _stock(posts[i] + UP * 1.37)
				if e.is_empty():
					break
		"raise":
			var origin := source.torso.global_position
			# Raise is aimed on the floor. Project from the body to that mark,
			# so an offset wand tip cannot steer the palm sideways at close range.
			var offset := (ev.lock_point - origin).slide(UP)
			var centre := origin + offset.limit_length(Tuning.f("telekinesis.reach"))
			var facing := flat_aim() if offset.is_zero_approx() else offset.normalized()
			_ward_at = origin + facing * float(cfg.shield_m)
			if not sees(origin, centre) or not sees(origin, _ward_at):
				return
			_held = _stock(_ward_at)
			if not _held.is_empty():
				var w: Walker = _held.w
				w.collision_layer = VoxelPart.LAYER_WORLD
				w.collision_mask = MASK | VoxelPart.LAYER_BODY
				_held["front"] = facing
				w.face = facing
				note("shield")
			else:
				# No skeleton. The reaching palm lands only on the first body.
				_nearby(centre, float(cfg.raise_m), 1)


func _choose(at: Vector3) -> Dictionary:
	if spec.form == "nova":
		return _stock(ev.tip)
	if spec.form == "wall":
		for e: Dictionary in frames:
			if e.mode == "held" and e.w.global_position.distance_to(at) <= float(cfg.wall_m) + 1.12:
				return e
	if not _held.is_empty() and _held in frames and _held.mode == "held":
		return _held
	return {}


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, e: Dictionary) -> void:
	if not eligible(f) or struck.has(f.get_instance_id()):
		return
	if e.is_empty() and spec.form not in ["bolt", "burst"]:
		e = _choose(at)
	if spec.form == "wall" and not e.is_empty():
		_guard_wind(e, f)
		return
	_deliver(f, p, at, way, e)


func _deliver(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, e: Dictionary) -> void:
	var k := 1.0 if not e.is_empty() else Tuning.f("combo.min_body_impact")
	if not _pulse(f, p, at, way, float(cfg.hit_k) * k, "telekinesis", float(cfg.recoil_mps) * sqrt(k)):
		return
	if e.is_empty():
		note("palm", at)
		return
	var w: Walker = e.w
	w.collision_layer = 0
	w.collision_mask = 0
	w.global_position = f.torso.global_position - UP * 0.86
	e.piece = null
	var secs := Tuning.f("combo.tk_necro.pin_s") * float(home.room.dazes(f))
	if not _reserve(f, secs):
		_stand(e)
		return
	if f is Creature:
		f.stagger = maxf(f.stagger, secs)
	else:
		f.fall(secs)
		if f.state != "down":
			_stand(e)
			return
	e.mode = "pin"
	e["pinned_part"] = p
	e["pin_at"] = p.to_local(at)
	e.victim = f
	e.start = f.torso.global_position
	e.until = age + secs
	note("pin", f)
	cue("hand_close", at)


func pry_grip(f: Fighter) -> bool:
	for e: Dictionary in frames.duplicate():
		if e.mode == "pin" and e.victim == f and is_instance_valid(e.w):
			_release_fall(e)
			e.w.retire()
			return true
	return false


func _release_fall(e: Dictionary) -> void:
	if e.mode != "pin" or not is_instance_valid(e.victim):
		return
	var f: Fighter = e.victim
	if not f is Creature and f.state == "down" and f.down_timer <= float(e.until) - age + 0.061:
		f.down_timer = minf(f.down_timer, 0.065)
	e.victim = null
	note("released")


func dropped(e: Dictionary) -> void:
	_release_fall(e)
	if e == _held:
		_held = {}
	if e.piece != null and e.piece.in_flight():
		e.piece.state = SolidPieces.GONE


func _stand(e: Dictionary) -> void:
	_release_fall(e)
	var w: Walker = e.w
	e.mode = "walk"
	e.wind = 0.0
	e.target = null
	w.palm = Vector3.INF
	w.fist = 0.0
	w.curl = 0.0
	var from := w.global_position + UP * 0.91
	for i in 8:
		var at := ground(from + w.face.rotated(UP, TAU * i / 8.0) * float(cfg.turn_m))
		if at.is_finite() and sees(from, at + UP) and w.can_stand(self, at):
			w.global_position = at
			w.air = false
			w.collision_layer = VoxelPart.LAYER_WORLD
			w.collision_mask = MASK | VoxelPart.LAYER_BODY
			e.cool = age + float(cfg.telegraph_s)
			note("stood", at)
			return
	w.retire()


# A raised guard stays on its post. A wall post can only start a swing
# when its trigger has picked a nearby body. Neither can track a dodge.
func _guard_wind(e: Dictionary, f: Fighter) -> void:
	var w: Walker = e.w
	if w.growth < 1.0 or age < float(e.cool) or float(e.wind) > 0.0 or not eligible(f) or struck.has(f.get_instance_id()):
		return
	var aim := skin_at(f, w.global_position + UP)
	var axis := (aim - w.global_position).slide(UP)
	if axis.is_zero_approx() or flat_gap(f, w.global_position) > float(cfg.swing_m) or not w.clear_to(aim):
		return
	if spec.form == "raise" and axis.dot(e.front) <= 0.0:
		return
	w.face = axis.normalized()
	w.wind_hand(aim, float(cfg.swing_m), 1.0)
	e.target = f
	e.wind = age + float(cfg.telegraph_s)
	cue("bone_click", w.global_position + UP)


func _guard_step(e: Dictionary, dt: float) -> void:
	var w: Walker = e.w
	if float(e.wind) <= 0.0:
		w.recover_hand(dt)
		w.fist = move_toward(w.fist, 0.0, dt * 5.2)
		if spec.form != "raise" or age < float(e.cool) or _arc_broken:
			return
		var target: Fighter
		var closest := float(cfg.swing_m)
		for f: Fighter in others():
			if not eligible(f) or struck.has(f.get_instance_id()):
				continue
			var dist := flat_gap(f, w.global_position)
			var aim := skin_at(f, w.global_position + UP)
			if dist <= closest and (aim - w.global_position).dot(e.front) > 0.0 and w.clear_to(aim):
				target = f
				closest = dist
		if is_instance_valid(target):
			_guard_wind(e, target)
		else:
			e.cool = age + float(cfg.scan_s)
		return
	w.fist = 1.0 - clampf((float(e.wind) - age) / float(cfg.telegraph_s), 0.0, 1.0)
	var hit := w.swing_hand(w.fist)
	if hit.is_empty() and age < float(e.wind):
		return
	var receiver: Fighter = e.target if is_instance_valid(e.target) else null
	e.target = null
	e.wind = 0.0
	e.cool = age + float(cfg.telegraph_s)
	if hit.is_empty() or not eligible(receiver) or hit.part.fighter != receiver or struck.has(receiver.get_instance_id()):
		note("miss")
		return
	_deliver(receiver, hit.part, hit.at, hit.way, e)


func actor(e: Dictionary, dt: float) -> void:
	if e.mode == "held" and spec.form in ["raise", "wall"]:
		_guard_step(e, dt)
		return
	if e.mode != "walk":
		return
	var f := _walk(e, dt)
	if not is_instance_valid(f):
		return
	var w: Walker = e.w
	var grip: Dictionary = e.grip
	e.erase("grip")
	e.cool = age + float(cfg.claw_s)
	if _pulse(f, grip.part, grip.at, grip.way, float(cfg.claw_k), "necromancy", 1.19, true):
		e.swings += 1
		note("claw", f)
		if int(e.swings) >= 2:
			w.retire()


func tick(_dt: float) -> void:
	for e: Dictionary in frames.duplicate():
		var w: Walker = e.w
		match e.mode:
			"flight":
				if e.piece == null or not e.piece.in_flight():
					w.retire()
				else:
					w.global_position = e.piece.pos - UP * 0.92
			"pin":
				var f: Fighter = e.victim if is_instance_valid(e.victim) else null
				if not eligible(f) or age >= float(e.until) or f.torso.global_position.distance_to(e.start) > float(cfg.tear_m) \
						or (not f is Creature and f.state != "down"):
					_stand(e)
				else:
					var limb: VoxelPart = e.pinned_part if is_instance_valid(e.pinned_part) else null
					if limb == null or limb.missing or limb.severed:
						_stand(e)
						continue
					w.palm = limb.to_global(e.pin_at)
					w.global_position = f.torso.global_position - UP * 0.84
					w.curl = 1.0
			"held":
				match spec.form:
					"beam":
						if jet.is_empty():
							_stand(e)
						else:
							w.global_position = jet.to - UP * 0.86
							w.fist = 0.5 + 0.5 * sin(age * 7.0)
					"wall":
						if posts.is_empty():
							_stand(e)
					"imbue":
						if coat <= 0.0:
							w.retire()
						else:
							w.global_position = source.torso.global_position - UP * 0.82
					"rune":
						if trap.is_empty():
							w.retire()


func counter(school: String, at: Vector3, r: float) -> void:
	if school != "arcane":
		return
	for e: Dictionary in frames.duplicate():
		var w: Walker = e.w
		if e.mode != "walk" and w.gap(at) <= r + 0.28 and w.clear_to(at):
			_arc_broken = true
			note("dropped", at)
			w.retire()
