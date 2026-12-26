extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Lightning. Charge belongs to a real impact, never to the
## aura. The loose basalt left behind is a sink for either side's arcs.
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Art := preload("res://scripts/duel/pairs/ground_stake_art.gd")
var posts := []
var arcs := []
var jet := {}
var _next := 0.0
var _spark_at := 0.0
var _reply := false


func start() -> void:
	GroundArc.new().bind(self)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.STONE, "sparks": [Art.GOLD, Art.WHITE], "light": Art.GOLD, "n": 15}


func busy() -> bool:
	return not posts.is_empty() or not arcs.is_empty() or _reply


func bolt() -> void:
	var p := throw_body("earth", budget, _arrive, Art.flight, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("rock_roll", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var seed: Vector3 = hit.at + hit.normal * 0.16
	var f: Fighter = hit.get("fighter")
	if f != null:
		if not _hit(f, hit.part, hit.at, hit.dir):
			return
		seed = f.torso.global_position if not f is Creature else seed
	var foot := ground(seed)
	if foot.is_finite() and sees(seed, foot + UP * 0.11):
		_plant(foot, 0.96)
	splash(hit.at, UP, 12, 2.34, 0.066, Art.STONE)


func _hit(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if not home.can_hit(f) or f == source or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return false
	if not is_instance_valid(p) or p.severed or p.missing or struck.has(f.get_instance_id()):
		return false
	dir = flat_aim() if dir.is_zero_approx() else dir.normalized()
	if spec.form in ["bolt", "burst", "beam"] and warded(f, dir, at, "earth"):
		return false
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "earth")
	if h == null:
		return false
	var k := clampf(sqrt(spec.power), 0.65, 1.0)
	h.charge_e = float(cfg.shock) * k
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.scar_m) * k)
	var away := dir.slide(UP).normalized()
	var span := float(Tuning.value("lab.pulse").limp_s) * Tuning.f("combo.payload_share") * float(home.room.dazes(f))
	if span > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, span):
		f.stagger = maxf(f.stagger, span)
		note("jolted", f)
	pay_off(f, flat_aim() if away.is_zero_approx() else away, float(cfg.recoil_mps) * k / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.print_of(), "earth")
	_arc(h.point, f.torso.global_position + UP * 0.31)
	note("impact", h.point)
	return true


func _reach(f: Fighter, at: Vector3, r: float) -> void:
	if flat_gap(f, at) > r or (f.in_air() and spec.form in ["rune", "wall"]) or absf(f.torso.global_position.y - at.y) > 2.8:
		return
	var point := skin_at(f, at)
	var p := brushes(f, at, r + 1.34) if f is Creature else leg(f)
	if is_instance_valid(p) and sees(at, point) and sees(at, p.global_position):
		_hit(f, p, point if f is Creature else p.global_position, (point - at).slide(UP))


func _star(count: int, r: float, height: float) -> void:
	var foot := feet_point()
	for at: Vector3 in ring(count, r):
		_plant(at, height)
	# One outward, finite front of freshly thrown stones. Once these
	# settle there is no periodic damage for standing beside a stake.
	for f: Fighter in others():
		_reach(f, foot + UP * 0.29, float(cfg.reach_m))


func burst() -> void:
	_star(3, 1.26, 0.74)


func nova() -> void:
	_star(int(cfg.cap), minf(spec.radius_m, 2.64), 0.99)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for foot: Vector3 in row(5, spec.radius_m):
		if sees(mid + UP * 0.22, foot + UP * 0.22):
			_plant(foot, 1.36 if posts.size() % 2 == 0 else 1.05)


func raise() -> void:
	_plant(spot_ahead(), 2.31)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, minf(spec.radius_m, float(cfg.rune_m)))
		_plant(at, 0.13)
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = true
	note("shed", p)


func _plant(at: Vector3, height: float) -> void:
	if not at.is_finite() or posts.size() >= int(cfg.cap) or not sees(at + UP * 0.075, at + UP * height):
		return
	for post: Dictionary in posts:
		if post.foot.distance_to(at) < 0.52:
			return
	var b := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	var base := BoxShape3D.new()
	base.size = Vector3(0.43, 0.19, 0.43)
	shape.shape = base
	b.add_child(shape)
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = MASK
	b.mass = float(cfg.stake_kg)
	b.continuous_cd = true
	b.angular_damp = 3.6
	b.linear_damp = 1.3
	b.set_meta(&"kind", "stone")
	add_child(b)
	b.global_position = at + UP * 0.112
	b.add_to_group(&"ammo")
	var reach := float(cfg.wide_m if spec.form == "raise" else cfg.radius_m)
	posts.append({"body": b, "foot": at, "at": at + UP * height, "h": height, "r": reach, "body_m": float(cfg.body_m),
		"born": age, "until": age + float(cfg.duration_s), "live": true})
	if not told.has("planted"):
		cue("rock_knock", at)
	note("planted", posts.size())


func _release(e: Dictionary, why: String) -> void:
	posts.erase(e)
	var b: RigidBody3D = e.body if is_instance_valid(e.body) else null
	if b != null and not b.has_meta(&"mixed_throw"):
		if b.is_in_group(&"ammo"):
			b.remove_from_group(&"ammo")
		b.queue_free()
	if spec.form == "rune":
		trap.clear()
	if why != "":
		note(why, e.foot)


func _move(e: Dictionary) -> void:
	if not is_instance_valid(e.body) or e.body.is_queued_for_deletion():
		_release(e, "gone")
		return
	var b: RigidBody3D = e.body
	if b.has_meta(&"mixed_throw"):
		e.live = false
		return
	if age >= float(e.until) or b.global_position.y < -5.0:
		_release(e, "")
		return
	var foot := b.global_position - UP * 0.095
	e.at = foot + UP * float(e.h)
	e.foot = foot
	e.live = b.linear_velocity.length_squared() < 0.69 and ground(foot + UP * 0.063, 0.26).is_finite()
	if not trap.is_empty():
		trap.at = foot


func electrodes() -> Array:
	if retired or (not trap.is_empty() and age < float(trap.arm)):
		return []
	var out := []
	for e: Dictionary in posts:
		if e.live and is_instance_valid(e.body) and not e.body.has_meta(&"mixed_throw"):
			out.append(e)
	return out


func _arc(a: Vector3, b: Vector3) -> void:
	if arcs.size() < 9:
		arcs.append({"a": a, "b": b, "born": age})


func ground_link(e: Dictionary, from: Vector3, at: Vector3) -> void:
	if age < _spark_at:
		return
	_spark_at = age + float(cfg.flash_s)
	_arc(from, at)
	_arc(at, e.at)
	_arc(e.at, e.foot)
	cue("rock_knock", e.foot)
	note("grounded", int(told.get("grounded", 0)) + 1)


func strikes_stone(p: SolidPieces.Piece) -> bool:
	return p.kind == "blunt" or p.school in ["air", "telekinesis"]


func _knock(e: Dictionary, d: Vector3, impulse: float) -> void:
	if impulse >= float(cfg.break_J):
		splash(e.at, UP, 16, 2.76, 0.064, Art.STONE)
		cue("stone_burst", e.foot)
		_release(e, "shattered")
	elif is_instance_valid(e.body):
		var way := d.slide(UP).normalized()
		if way.is_zero_approx():
			way = flat_aim()
		e.body.apply_central_impulse((way + UP * 0.34) * float(cfg.stake_kg) * clampf(impulse, float(cfg.move_J), 3.87))
		e.live = false
		note("moved", e.at)


func struck_stone(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not posts.has(cut.e):
		return false
	_knock(cut.e, p.vel, p.mass_kg * p.vel.length() if p.school != "air" else float(cfg.move_J) * 2.2)
	p.pos = cut.at
	p.state = SolidPieces.GONE
	return true


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"deflected_rock") and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			p.set_meta(&"deflected_rock", true)
			note("deflected", p.pos)
	for e: Dictionary in electrodes():
		var closest := Geometry3D.get_closest_point_to_segment(at, e.foot, e.at)
		if at.distance_to(closest) < r + float(cfg.body_m) and sees(at, closest):
			_knock(e, e.at - at, float(cfg.move_J) * 2.2)


func _scan() -> void:
	var stepper := sprung()
	if stepper != null:
		var at: Vector3 = trap.at + UP * 0.13
		_reach(stepper, at, float(trap.r))
		if struck.has(stepper.get_instance_id()):
			trap.clear()
			for e: Dictionary in posts:
				e.h = 0.92
	if spec.form not in ["wall", "raise"]:
		return
	# Basalt can ground a bolt immediately. The warning travels to the
	# crown before the wall can discharge into a nearby runner.
	if spec.form == "wall" and age < float(cfg.wall_arm_s):
		return
	for e: Dictionary in electrodes():
		if e.get("spent", false):
			continue
		for f: Fighter in others():
			if struck.has(f.get_instance_id()):
				continue
			_reach(f, e.foot + UP * 0.26, float(cfg.raise_m if spec.form == "raise" else cfg.wall_m))
			if struck.has(f.get_instance_id()):
				e.spent = true
				break


func work(dt: float) -> void:
	if retired:
		return
	for s: Dictionary in posts.duplicate():
		_move(s)
	if _reply:
		_reply = false
		if home.can_hit(source):
			_plant(feet_point(), 0.99)
	jet = stream(dt)
	if age >= _next:
		if not jet.is_empty():
			_next = age + float(cfg.beam_s)
			if not jet.hit.is_empty():
				var f: Fighter = jet.hit.get("fighter")
				if f == null or struck.has(f.get_instance_id()) or _hit(f, jet.hit.part, jet.to, jet.dir):
					var seed: Vector3 = jet.to - jet.dir * 0.12
					var foot := ground(seed)
					if foot.is_finite() and sees(seed, foot + UP * 0.08):
						_plant(foot, 0.85)
		else:
			_next = age + 0.064
			_scan()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	arcs = arcs.filter(func(s): return age - float(s.born) < float(cfg.after_s))


func hazard(at: Vector3) -> Vector3:
	if spec.form not in ["rune", "wall", "raise"]:
		return Vector3.INF
	for e: Dictionary in electrodes():
		if not e.get("spent", false) and near_flat(e.foot, at, float(cfg.raise_m if spec.form == "raise" else cfg.wall_m)):
			return e.foot
	return Vector3.INF


func retire() -> void:
	super()
	held = -1.0
	trap.clear()
	jet.clear()
	coat = 0.0
	_reply = false
	arcs.clear()
	for e: Dictionary in posts.duplicate():
		_release(e, "")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if arcs.is_empty():
		return []
	return [{"at": arcs.back().b, "c": Art.GOLD, "r": 2.3, "e": 1.48}]
