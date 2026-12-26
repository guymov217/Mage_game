extends "res://scripts/duel/pairs/pair_forms.gd"
const Art := preload("res://scripts/duel/pairs/deadweight_art.gd")
var poles := []
var slabs := []
var _pending := false
var _counter := {}
var _next := 0.0
var _paid_hits := {}
var _caught := {}


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD, Art.INK], "sparks":[Art.WHITE, Art.GOLD], "light":Art.INK, "n":14}


func bolt() -> void:
	_pending = true
	cue("charge_hum_rise", ev.tip)


func burst() -> void:
	_pending = true
	cue("chunk_rise", ev.tip)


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
	cue("rock_roll", ev.tip)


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
	for q: Dictionary in slabs:
		if not q.heavy:
			return [{"at":q.at + UP * 0.1, "c":Art.INK, "e":1.94, "r":2.41}]
	if not poles.is_empty():
		return [{"at":poles[poles.size() / 2] + UP, "c":Art.INK, "e":1.75, "r":2.8}]
	return []


func busy() -> bool:
	return _pending or not _counter.is_empty() or not _caught.is_empty() or not slabs.is_empty() or not poles.is_empty()


func _stone(at: Vector3, dir: Vector3, reach: float, role: String, radius := 0.0) -> Dictionary:
	if not at.is_finite() or court.solid.live().size() + get_tree().get_nodes_in_group(&"floating_stones").size() >= Tuning.i("duel.loose_pieces_cap"):
		return {}
	var b := RigidBody3D.new()
	var hitbox := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	var r := float(cfg.rock_m) if radius <= 0.0 else radius
	shape.radius = r
	hitbox.shape = shape
	b.add_child(hitbox)
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = MASK | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_WEAPON
	b.contact_monitor = true
	b.max_contacts_reported = 5
	b.continuous_cd = true
	b.can_sleep = false
	b.mass = Tuning.f("combo.deadweight.mass")
	b.gravity_scale = 0.0
	b.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	b.linear_damp = 0.0
	b.set_meta(&"floating_stone", true)
	b.set_meta(&"kind", "stone")
	add_child(b)
	b.add_to_group(&"floating_stones")
	b.global_position = at
	# The actual flesh contacts below use the rotated voxel parts. Leave
	# the terrain, loose matter and projectile collisions to the world.
	for f: Fighter in others() + [source]:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p):
				b.add_collision_exception_with(p)
		for w: Weapon in f.weapons.values():
			if is_instance_valid(w):
				b.add_collision_exception_with(w)
	var speed := float(cfg.drift_mps)
	if role == "beam":
		speed = float(cfg.beam_mps)
	var velocity := dir.normalized() * speed if reach > 0.01 else Vector3.ZERO
	b.linear_velocity = velocity
	var q := {"at":at, "body":b, "origin":at, "born":age, "r":r, "role":role, "vel":velocity,
		"way":dir, "reach":reach, "heavy":false, "land":false, "touch":false, "parked":false,
		"ends":age + Tuning.f("levitation.hang_s") + reach / speed, "dead":INF,
		"drift":false, "nudged":false, "owner":false, "until":0.0}
	b.body_entered.connect(_meet.bind(q))
	slabs.append(q)
	if reach <= 0.01:
		_park(q)
	note("orb", at)
	return q


func _meet(ob: Node, q: Dictionary) -> void:
	if retired or q.land or not is_instance_valid(ob) or ob is VoxelPart:
		return
	if not q.heavy:
		q.touch = true
	if ob is StaticBody3D or ob is AnimatableBody3D:
		q.land = true


func _park(q: Dictionary) -> void:
	q.vel = Vector3.ZERO
	q.body.linear_velocity = Vector3.ZERO
	q.parked = true
	q.ends = age + Tuning.f("levitation.hang_s")
	if q.role == "rune":
		q.ends = maxf(q.ends, spec.duration_s)
	note("parked", q.at)


func _drop(q: Dictionary, why: String, vel := Vector3.ZERO) -> void:
	if q.heavy or not is_instance_valid(q.body):
		return
	q.heavy = true
	q.parked = false
	q.body.gravity_scale = 1.0
	q.body.linear_velocity = vel
	q.body.angular_velocity = Vector3(1.36, 0.52, -0.48)
	q.vel = vel
	q.dead = age + float(cfg.dead_s)
	if q.role == "rune":
		trap.clear()
	splash(q.at, UP, 7, 1.55, 0.061, [Art.INK, Art.WHITE], 1.14)
	note("dropped", why)
	cue("stone_burst", q.at)


func _finish(q: Dictionary, land: bool) -> void:
	slabs.erase(q)
	if is_instance_valid(q.body):
		q.body.queue_free()
	if land:
		var at: Vector3 = q.at - UP * float(q.r) * 0.83
		cue("impact_floor", at)
		splash(at, UP, 17, 3.1, 0.111, Art.STONE)
		home.scar.mark(at, float(q.r) * 1.4, "soil")
		note("thud", at)


func _hit(q: Dictionary, f: Fighter, p: VoxelPart, fall: bool) -> bool:
	if not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and f != source and friend(f)):
		return false
	var key := "%d:%d" % [f.get_instance_id(), int(fall)]
	if _paid_hits.has(key):
		return false
	var at: Vector3 = p.to_global(p.to_local(q.at).clamp(-p.half_ext, p.half_ext))
	var dir: Vector3 = q.vel.normalized()
	if dir.is_zero_approx():
		dir = Vector3.DOWN if fall else q.at.direction_to(p.global_position)
	if dir.is_zero_approx():
		dir = flat_aim()
	if f != source and warded(f, dir, at, "earth"):
		_finish(q, false)
		return true
	var speed := maxf((q.vel as Vector3).length(), 1.08)
	var cap := budget * float(cfg.fall_k if fall else cfg.hit_k)
	var value := clampf(Tuning.f("combo.deadweight.mass") * speed, Tuning.f("combo.min_body_impact"), cap)
	var h := blow(f, p, at, dir, value, "earth")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * (1.0 if fall else 0.84))
	_paid_hits[key] = true
	var away := dir.slide(UP).normalized()
	if away.is_zero_approx():
		away = q.at.direction_to(f.torso.global_position).slide(UP).normalized()
	if away.is_zero_approx():
		away = flat_aim()
	var k := clampf(speed / float(cfg.drift_mps), 0.77, 1.25)
	pay_off(f, (away + UP * 0.14).normalized(), float(cfg.recoil_mps) * k, Art.print_of(), "earth")
	note("crush" if fall else "touch", f)
	if not fall:
		_drop(q, "body", away * (1.31 if q.role == "nova" else 0.0))
	else:
		_finish(q, true)
	return true


func _skin(q: Dictionary) -> bool:
	var fall := bool(q.heavy)
	if fall and q.vel.y > -0.77 and q.role != "return":
		return false
	for f: Fighter in others() + [source]:
		if f == source and (not q.owner or q.role == "return"):
			continue
		var p := brushes(f, q.at, float(q.r) + 0.036)
		if p == null:
			continue
		if _hit(q, f, p, fall):
			return true
	return false


func _stalk(q: Dictionary) -> void:
	var best := float(cfg.rod_m) + 1.2
	var goal := Vector3.INF
	for f: Fighter in others():
		var mark: Vector3 = f.torso.global_position
		mark.y = q.at.y
		var d: float = mark.distance_to(q.at)
		if d >= best:
			continue
		var start: Vector3 = q.at + q.at.direction_to(mark) * (q.r + 0.046)
		if d < q.r or sees(start, mark):
			goal = mark
			best = d
	if not goal.is_finite():
		q.vel = Vector3.ZERO
	elif best <= float(q.r) * 0.73:
		_drop(q, "overhead")
	else:
		q.vel = q.at.direction_to(goal) * float(cfg.orbit_mps)


func _update(q: Dictionary, _dt: float) -> void:
	if not is_instance_valid(q.body):
		_finish(q, false)
		return
	var b: RigidBody3D = q.body
	q.at = b.global_position
	if not q.owner and is_instance_valid(source) and brushes(source, q.at, float(q.r) + 0.18) == null:
		q.owner = true
	if q.touch:
		_drop(q, "debris")
	if q.land or age > q.dead:
		_finish(q, bool(q.land))
		return
	if q.heavy:
		q.vel = b.linear_velocity
		_skin(q)
		return
	if age > q.ends:
		_drop(q, "expired")
		return
	if q.role == "rune" and not q.nudged:
		var victim := sprung()
		if victim != null:
			_drop(q, "step")
			return
	if q.role == "beam" and not q.nudged:
		if held < 0.0:
			_drop(q, "released")
			return
		var point: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		if point.distance_to(q.at) > q.r + 0.12:
			q.vel = q.at.direction_to(point) * float(cfg.beam_mps)
	if q.role == "raise" and not q.nudged:
		_stalk(q)
	if q.heavy or _skin(q):
		return
	if (q.role != "raise" or q.nudged) and not q.parked and q.origin.distance_to(q.at) >= q.reach:
		_park(q)
	b.linear_velocity = q.vel
	b.angular_velocity = Vector3(0.41, 0.59, 0.18)
	if q.parked:
		b.linear_velocity += UP * sin((age - q.born) * 5.0) * 0.094


func _cast() -> void:
	var dir := flat_aim()
	var right := dir.cross(UP)
	var centre := source.torso.global_position
	match spec.form:
		"bolt":
			_stone(ev.tip, ev.aim_dir, clampf(ev.tip.distance_to(ev.lock_point), 1.15, cfg.range_m), "bolt")
		"burst":
			for i in range(-1, 2):
				var a := centre + dir * (0.96 if i != 0 else 0.69) + right * i * 1.09 + UP * (0.25 if i != 0 else 0.036)
				_stone(a, dir, float(cfg.fan_range_m) - 1.0, "burst")
		"nova":
			for i in int(cfg.nova_n):
				var way := dir.rotated(UP, TAU * i / int(cfg.nova_n))
				_stone(centre + way * 1.18, way, float(cfg.nova_m) - 1.18, "nova", 0.43)


func _catch_rock() -> void:
	var at := ev.caster.tip()
	for p: SolidPieces.Piece in court.solid.live():
		if p.school == "earth" and p.caster != source and p.in_flight() and p.pos.distance_to(at) < float(cfg.catch_m) and p.vel.dot(p.pos - at) < 0.0:
			p.state = SolidPieces.GONE
			coat = 0.0
			_caught = {"at":at, "send":age + float(cfg.hold_s)}
			cue("hand_close", at)
			note("shed")
			note("caught", at)
			return


func _return_rock() -> void:
	if not is_instance_valid(source) or not source.alive:
		_caught.clear()
		_counter.clear()
		return
	if not _caught.is_empty():
		_caught.at = ev.caster.tip()
		if age < float(_caught.send):
			return
		var d := Vector3(sin(ev.caster.face_yaw), 0, cos(ev.caster.face_yaw))
		var q := _stone(_caught.at + d * 0.28, d, 0.0, "return", 0.31)
		if not q.is_empty():
			_drop(q, "thrown", (d + UP * 0.18) * float(cfg.throw_mps))
		_caught.clear()
		cue("hand_open", ev.caster.tip())
	if not _counter.is_empty():
		for item: Array in near(_counter.at, float(cfg.grab_m)):
			var f: Fighter = item[0]
			if f is Creature or f.slot == _counter.slot:
				var dir: Vector3 = _counter.at.direction_to(item[2].global_position)
				var q := _stone(_counter.at + dir * 0.39, dir, 0.0, "return", 0.29)
				if not q.is_empty():
					_drop(q, "broken", dir * float(cfg.throw_mps))
				break
		_counter.clear()


func work(dt: float) -> void:
	if retired or not home.live():
		for q: Dictionary in slabs.duplicate():
			_finish(q, false)
		_counter.clear()
		_caught.clear()
		_pending = false
		poles.clear()
		held = -1.0
		return
	if _pending:
		_pending = false
		_cast()
	if not poles.is_empty() and age >= _next:
		for base: Vector3 in poles:
			var h := float(cfg.ambush_m) if spec.form == "raise" else float(cfg.height_m)
			_stone(base + UP * h, flat_aim(), 0.0, spec.form)
		poles.clear()
	if not trap.is_empty() and not told.has("orb"):
		_stone(trap.at + UP * float(cfg.ambush_m), flat_aim(), 0.0, "rune")
	if held >= 0.0:
		var beam_ray := stream(dt)
		if not beam_ray.is_empty() and not told.has("orb"):
			_stone(beam_ray.from, beam_ray.dir, float(cfg.beam_m), "beam")
	if coat > 0.0:
		_catch_rock()
	if not _counter.is_empty() or not _caught.is_empty():
		_return_rock()
	for q: Dictionary in slabs.duplicate():
		_update(q, dt)


func gust(at: Vector3, r: float) -> void:
	for q: Dictionary in slabs:
		if q.heavy or at.distance_to(q.at) > r + float(q.r):
			continue
		var dir := at.direction_to(q.at).slide(UP).normalized()
		if dir.is_zero_approx():
			dir = flat_aim()
		q.origin = q.at
		q.vel = dir * float(cfg.nudge_mps)
		q.nudged = true
		q.parked = false
		q.reach = Tuning.f("levitation.max_drift_m")
		q.ends = age + Tuning.f("levitation.hang_s")
		note("nudged", q.at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "air":
		return
	for q: Dictionary in slabs:
		if q.heavy or at.distance_to(q.at) > r + float(q.r):
			continue
		if school == "gravity" or at.distance_to(q.at) <= float(q.r) + minf(r, 0.19):
			_drop(q, school)
