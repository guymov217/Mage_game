extends RefCounted
## A vertical grip. Drive real parts, never teleport/reset gravity or set a
## frozen flag. A lower lintel wins even if it only covers one shoulder.
const UP := Vector3.UP


static func room_above(c: Node, f: Fighter, reach: float) -> Dictionary:
	var y := f.torso.global_position.y
	var room := reach
	var roof := Vector3.INF
	var margin := float(c.cfg.headroom_m)
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var ext := part.half_ext
		var basis := part.global_basis
		var dy := absf(basis.x.y) * ext.x + absf(basis.y.y) * ext.y + absf(basis.z.y) * ext.z
		var a := part.global_position
		if a.y + dy < y - 0.15:
			continue
		var q := PhysicsRayQueryParameters3D.create(a, a + UP * (room + dy + margin), c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var clear := maxf(0.0, float(hit.position.y) - a.y - dy - margin)
			if clear <= room:
				room = clear
				roof = hit.position
	return {"space": room, "roof": roof}


static func take(c: Node, f: Fighter, own := false) -> void:
	if not own and (Knockback.guarded(f) or c.home.room.yields(f) <= 0.0):
		return
	var seconds := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share")
	if c.get_meta(&"rolled_receipt","")=="chaos+levitation":
		seconds *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(c,f)
		if seconds<=0.0:
			return
	if not own:
		seconds *= float(c.home.room.dazes(f))
		if not RuneTrap.claim_control(f, seconds):
			return
	var a := f.torso.global_position
	var reach := Tuning.f("telekinesis.reach") * (1.0 if own else float(c.home.room.yields(f)))
	var cap := room_above(c, f, reach)
	c.grips.append({"f": f, "own": own, "start": a, "at": a, "anchor": a, "top": a.y + float(cap.space),
		"roof": cap.roof, "reach": reach, "next": c.age + float(c.cfg.probe_s), "end": c.age + seconds, "pinned": false,
		"shins": RuneTrap.shins_of(f) if not own and not f is Creature else []})
	c.note("lifting", f)
	c.cue("hand_close", a)


static func step(c: Node, g: Dictionary, dt: float) -> bool:
	if not is_instance_valid(g.f) or not g.f.alive or c.age >= float(g.end):
		return false
	var f: Fighter = g.f
	if not is_instance_valid(f.torso) or (not g.own and not c.home.can_hit(f)):
		return false
	if not f is Creature and (f.state != "stand" or DuelDodge.passing(f)):
		return false
	var at := f.torso.global_position
	g.at = at
	var room := float(g.start.y) + float(g.reach) - at.y
	if c.age >= float(g.next):
		g.next = c.age + float(c.cfg.probe_s)
		var cap := room_above(c, f, maxf(0.0, room))
		g.top = minf(float(g.start.y) + float(g.reach), at.y + float(cap.space))
		g.roof = cap.roof
	var dy := float(g.top) - at.y
	if not g.pinned and dy < 0.2:
		g.pinned = true
		c.note("pinned", at)
		c.cue("hand_close", at)
		if g.roof.is_finite():
			c.note("ceiling", g.roof)
			c.splash(g.roof, -UP, 10, 1.34, 0.051, [Color("a69182"), Color("74647e")])
			if not g.own and not f is Creature:
				var axis: Vector3 = c.flat_aim().cross(UP)
				f.reel(Vector3.ZERO, 0.18, 0.0, axis * float(c.cfg.pin_tilt_rad), 0.43, 0.28)
	# A held beam can tow after reaching the roof. Clip the advance on
	# both the trunk and head, follow the next roof, never drag through stone.
	if g.pinned and c.spec.form == "beam" and not c.ray.is_empty():
		var target: Vector3 = c.ray.to
		var next := at.move_toward(Vector3(target.x, at.y, target.z), float(c.cfg.tow_mps) * dt)
		var probe := next + at.direction_to(next) * 0.35
		if c.sees(at, probe) and c.sees(at + UP * 0.51, probe + UP * 0.51):
			g.anchor = (g.anchor as Vector3).move_toward(Vector3(target.x, g.anchor.y, target.z), float(c.cfg.tow_mps) * dt)
	var horizontal := ((g.anchor as Vector3) - at).slide(UP) * 7.5
	var up := clampf(dy * 7.0, -1.5, Tuning.f("combo.tk_lev.rise_mps"))
	var desired := horizontal.limit_length(float(c.cfg.tow_mps)) + UP * up
	var gain := minf(1.0, dt * float(c.cfg.drive_hz))
	var strength := 1.0 if g.own else float(c.home.room.yields(f))
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		var dv := (desired - p.linear_velocity) * gain
		if g.pinned and p in g.shins:
			# Alternate the shins, leaving the torso on its vertical line.
			var kick := sin(float(c.age) * 14.0 + PI * int(g.shins.find(p)))
			dv += c.flat_aim() * kick * float(c.cfg.kick_mps) * gain
		var vertical := dv.y + f.gravity * p.gravity_scale * dt
		var planar := dv.slide(UP).limit_length(dt * float(c.cfg.grip_mps2))
		p.apply_central_impulse((planar + UP * vertical) * p.mass * strength)
	return true


## On an early counter the upward drive ends immediately. Stop only
## the remaining upward travel, preserving any existing downward fall.
static func let_go(g: Dictionary) -> void:
	if not is_instance_valid(g.f):
		return
	for p: VoxelPart in g.f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze and p.linear_velocity.y > 0.0:
			p.apply_central_impulse(-UP * p.linear_velocity.y * p.mass)


## A real ledge is only installed in empty space. Blocked materialisation
## leaves a short press on nearby targets, never a box inside their head.
static func platform(c: Node, at: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0 * float(c.cfg.step_half_m), float(c.cfg.plate_m), 2.0 * float(c.cfg.step_half_m))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform.origin = at
	q.collision_mask = c.MASK | VoxelPart.LAYER_BODY
	if not c.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return null
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var base := CollisionShape3D.new()
	base.shape = shape
	body.add_child(base)
	c.add_child(body)
	body.global_position = at
	return body
