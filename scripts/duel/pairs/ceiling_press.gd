extends "res://scripts/duel/pairs/pair_forms.gd"
## The violet hand carries one body straight up, presses against real
## stone, then opens. The ordinary fall decides the landing.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Lift := preload("res://scripts/duel/pairs/press_lift.gd")
const Art := preload("res://scripts/duel/pairs/press_art.gd")
var grips := []
var posts := []
var weights := []
var loose := []
var ray := {}
var ledge: StaticBody3D
var base := Vector3.INF
var _next := 0.0
var _beam_spent := false
var _dropped := false
var _falls := []


func busy() -> bool:
	return not grips.is_empty() or not posts.is_empty() or not weights.is_empty() or not loose.is_empty() or base.is_finite() or not _falls.is_empty()


func release_look() -> Dictionary:
	return {"chunks": [Hand.DEEP, Hand.MAIN], "sparks": [Hand.RIM, Art.PEARL], "light": Hand.MAIN, "n": 15}


func bolt() -> void:
	var p := throw_body("telekinesis", budget, _impact, Art.fist, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		# This spell owns the vertical grip. A normal telekinetic throw
		# would seize the same target before the hand can start lifting.
		p.set_meta(&"mark_motion", "levitation")
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("hand_out", ev.tip)


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_press(hit.fighter, hit.part, hit.at, hit.dir, not p.has_meta(&"falling_palm"))
	else:
		splash(hit.at, hit.normal, 9, 1.9, 0.046, [Hand.MAIN, Hand.RIM], 0.83)


func _press(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, lift := true) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or f == source or DuelDodge.passing(f):
		return
	if not f is Creature and friend(f):
		return
	var id := f.get_instance_id()
	if lift and struck.has(id):
		return
	if d.is_zero_approx():
		d = flat_aim()
	if warded(f, d, at, "telekinesis"):
		return
	var first := not struck.has(id)
	var J := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.body_k if lift else cfg.object_k))
	var h := blow(f, p, at, d, J, "telekinesis")
	if h == null:
		return
	h.set_meta(&"mark_motion", "levitation")
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.chip_m) * (1.0 if first else 0.48))
	if first:
		var way := d.slide(UP).normalized()
		pay_off(f, way if not way.is_zero_approx() else flat_aim(), float(cfg.recoil_mps),
			{"kind": "plaster", "colors": [Hand.MAIN, Hand.RIM], "size": 0.043, "fill": 0.055,
			"climb_s": 0.11, "burn_s": 0.19, "linger_s": 0.32, "emit": 1.18, "top": 0.68}, "levitation")
	if lift:
		var count := grips.size()
		Lift.take(self, f)
		if grips.size() > count:
			note("seized", p.part_name)
	else:
		note("fell_on", p.part_name)


func burst() -> void: _gather(true)
func nova() -> void: _gather(false)


func _inside(at: Vector3, cone: bool) -> bool:
	var from := source.torso.global_position
	var d := (at - from).slide(UP)
	if d.length() > float(cfg.burst_m if cone else cfg.nova_m):
		return false
	return not cone or flat_aim().angle_to(d) <= deg_to_rad(float(cfg.fan_deg))


func _gather(cone: bool) -> void:
	var from := source.torso.global_position
	var mark := from + flat_aim() * float(cfg.matter_m)
	var nearest := INF
	cue("hand_open", from)
	for item: Array in near(from, float(cfg.burst_m if cone else cfg.nova_m)):
		var f: Fighter = item[0]
		var p: VoxelPart = item[2]
		var pos := p.global_position
		if not _inside(pos, cone):
			continue
		if float(item[1]) < nearest:
			nearest = float(item[1])
			mark = pos
		# A bare arena still permits the hand to grip a part. No prop
		# has to be deleted or created for the initial thump.
		_press(f, p, pos, from.direction_to(pos))
	# Loose pieces keep their own mass, world collision and identity.
	for b: Variant in Breakable.pieces:
		if not is_instance_valid(b) or not b is Breakable.Piece or b.freeze or b.is_queued_for_deletion() or not b.is_inside_tree():
			continue
		var body := b as Breakable.Piece
		if body.mass > float(cfg.weight_kg) or body.has_meta(&"cover") or not body.is_in_group("ammo") or body.get_world_3d() != get_world_3d():
			continue
		var at := body.global_position
		if not _inside(at, cone):
			continue
		var skip: Array[RID] = [body.get_rid()]
		var q := PhysicsRayQueryParameters3D.create(from, at, MASK, skip)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			loose.append({"body": body, "from": at})
			if cone and loose.size() == 3:
				break
	for p: SolidPieces.Piece in court.solid.live():
		if cone and loose.size() >= 3:
			break
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.mass_kg > float(cfg.weight_kg):
			continue
		if p.has_meta(&"water_globe") or p.has_meta(&"catcher_hold") or not _inside(p.pos, cone) or not sees(from, p.pos):
			continue
		p.state = SolidPieces.LOOSE
		p.ground = false
		p.g = SolidPieces.rf("fly.gravity")
		p.g_after = 0.0
		loose.append({"piece": p, "from": p.pos})
	note("gathered", loose.size())
	# Empty slots become visible force palms. They drop down their
	# original columns, never following the victim's subsequent movement.
	if cone:
		var side := flat_aim().cross(UP)
		for i in range(3 - loose.size()):
			var a := mark + side * float([0.0, -0.84, 0.84][i])
			var top := a + UP * Tuning.f("telekinesis.reach")
			var q := PhysicsRayQueryParameters3D.create(a, top, MASK)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				top = hit.position - UP * 0.23
			if top.y > a.y + 0.22:
				weights.append({"a": a, "top": top, "at": a})


func _hoist(dt: float) -> void:
	if _dropped:
		return
	var release := age >= float(cfg.drop_s)
	for w: Dictionary in weights:
		w.at = (w.at as Vector3).move_toward(w.top, dt * float(cfg.object_mps))
		if release:
			var p := throw_body("telekinesis", budget * float(cfg.object_k), _impact, Art.weight, w.at, -UP, float(cfg.fall_mps))
			if p != null:
				p.set_meta(&"falling_palm", true)
				p.set_meta(&"mark_motion", "levitation")
				p.hits = p.bounces + 1
				p.can_sever = false
				p.g = SolidPieces.rf("fly.gravity")
				p.g_after = 0.0
	for item: Dictionary in loose:
		var target: float = item.from.y + Tuning.f("telekinesis.reach")
		if item.has("body"):
			if not is_instance_valid(item.body) or item.body.freeze:
				continue
			var b: RigidBody3D = item.body
			var vy := -0.4 if release else clampf((target - b.global_position.y) * 6.0, 0.0, float(cfg.object_mps))
			b.sleeping = false
			b.apply_central_impulse((UP * vy - b.linear_velocity) * b.mass)
		else:
			var p: SolidPieces.Piece = item.piece
			if p.state != SolidPieces.LOOSE or p.has_meta(&"water_globe"):
				continue
			p.ground = false
			p.vel = -UP * 0.4 if release else UP * clampf((target - p.pos.y) * 6.0, 0.0, float(cfg.object_mps))
	if release:
		_dropped = true
		weights.clear()
		loose.clear()
		cue("hand_open", feet_point())
		note("released_objects")


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	lasting = not posts.is_empty()
	if lasting:
		cue("hand_open", posts[posts.size() >> 1])


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func raise() -> void:
	base = spot_ahead()
	if base.is_finite():
		lasting = true
		ledge = Lift.platform(self, base + UP * float(cfg.step_m))
		if ledge != null:
			note("ledge", ledge.global_position)
		cue("hand_out", base)


func imbue() -> void:
	set_coat(_end_coat)
	Lift.take(self, source, true)


func _end_coat(_h: HitEvent, _p: VoxelPart) -> void:
	coat = 0.0
	for g: Dictionary in grips:
		Lift.let_go(g)
	grips.clear()
	note("shed")


func _beam_step(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or _beam_spent:
		return
	if ray.hit.get("fighter") != null:
		_beam_spent = true
		_press(ray.hit.fighter, ray.hit.part, ray.to, ray.dir)


func _clear_lid() -> void:
	if is_instance_valid(ledge):
		ledge.queue_free()
		ledge = null
	base = Vector3.INF


func work(dt: float) -> void:
	if retired or age > spec.duration_s:
		posts.clear()
		_clear_lid()
	if retired:
		grips.clear()
		weights.clear()
		loose.clear()
		_falls.clear()
		coat = 0.0
		held = -1.0
		return
	if not weights.is_empty() or not loose.is_empty():
		_hoist(dt)
	_beam_step(dt)
	var f := sprung(true)
	if f != null:
		var p := leg(f)
		if p != null and sees(trap.at + UP * 0.12, p.global_position):
			_press(f, p, p.global_position, UP)
			trap.clear()
	if age >= _next:
		_next = age + float(cfg.probe_s)
		for foot: Vector3 in posts + ([base] if base.is_finite() else []):
			var a := foot + UP * 0.71
			for item: Array in near(a, float(cfg.lid_m if base.is_finite() else cfg.gate_m)):
				var p: VoxelPart = item[2]
				_press(item[0], p, p.global_position, a.direction_to(p.global_position))
	for g: Dictionary in grips.duplicate():
		if not Lift.step(self, g, dt):
			grips.erase(g)
			if g.own:
				coat = 0.0
			_falls.append({"f": g.f, "end": age + 1.45})
			note("released", g.at)
	for drop: Dictionary in _falls.duplicate():
		if age > float(drop.end) or not is_instance_valid(drop.f) or not drop.f.alive:
			_falls.erase(drop)
		elif not drop.f.in_air():
			cue("rock_knock", drop.f.torso.global_position)
			_falls.erase(drop)


func _let_go(at: Vector3, r: float, reason: String) -> void:
	var changed := false
	for g: Dictionary in grips.duplicate():
		if is_instance_valid(g.f) and brushes(g.f, at, r) != null:
			Lift.let_go(g)
			grips.erase(g)
			if g.own:
				coat = 0.0
			changed = true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			changed = true
	var n := posts.size() + weights.size() + loose.size()
	posts = posts.filter(func(foot): return not near_flat(foot, at, r) or absf(float(foot.y) - at.y) > r + 1.8)
	weights = weights.filter(func(w): return w.at.distance_to(at) > r)
	for item: Dictionary in loose.duplicate():
		if item.has("piece"):
			var stone: SolidPieces.Piece = item.piece
			if stone.pos.distance_to(at) > r + stone.radius:
				continue
			if stone.state == SolidPieces.LOOSE:
				stone.vel.y = minf(0.0, stone.vel.y)
		elif is_instance_valid(item.body):
			var body: RigidBody3D = item.body
			if body.global_position.distance_to(at) > r:
				continue
			if not body.freeze:
				body.apply_central_impulse(-UP * maxf(0.0, body.linear_velocity.y) * body.mass)
		loose.erase(item)
	if base.is_finite() and near_flat(base, at, r + float(cfg.step_half_m)):
		_clear_lid()
		changed = true
	if not trap.is_empty() and near_flat(trap.at, at, r + float(trap.r)):
		trap.clear()
		changed = true
	if changed or n != posts.size() + weights.size() + loose.size():
		cue("hand_open", at)
		note(reason, at)


func arcane(at: Vector3, r: float) -> void: _let_go(at, r, "opened")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "gravity":
		_let_go(at, r, "weight")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if base.is_finite() and near_flat(base, at, float(cfg.lid_m)):
		return base
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.gate_m)):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
