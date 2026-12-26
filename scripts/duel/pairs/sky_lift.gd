extends RefCounted
## A hot-air lift balances weight one physics step at a time. Nothing is
## attached to the victim, and no gravity property needs to be reset.
const UP := Vector3.UP


static func fire_area(f: Fighter, cfg: Dictionary) -> float:
	var area := 0.0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		for s: Dictionary in p.spots:
			if s.kind == "fire" and float(s.t) > 0.0:
				area += float(cfg.spot_k)
	if not f is Creature and ClothLayer.on():
		for surf: ClothSurface in ClothLayer.surfaces_of(f):
			if not surf.live() or surf.p.missing or surf.p.severed:
				continue
			for fr: Dictionary in surf.fronts:
				if float(fr.t_left) > 0.0:
					area += float(cfg.front_k)
	return minf(1.0, area)


static func start(c: Node, f: Fighter) -> void:
	if Knockback.guarded(f) or c.home.room.yields(f) <= 0.0:
		return
	var seconds := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share") * float(c.home.room.dazes(f))
	if not RuneTrap.claim_control(f, seconds):
		return
	c.lifts.append({"f": f, "start": f.torso.global_position, "at": f.torso.global_position, "ends": c.age + seconds,
		"next": c.age + float(c.cfg.check_s), "heat": 0.0, "wet": false, "roof": false})
	c.note("lifted", f)


static func _beam_above(c: Node, state: Dictionary, f: Fighter) -> float:
	var top := f.head if is_instance_valid(f.head) and not f.head.severed and not f.head.missing else f.torso
	var a := top.global_position
	var height := top.half_ext.y + float(c.cfg.roof_m)
	var q := PhysicsRayQueryParameters3D.create(a, a + UP * height, c.MASK)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return INF
	var wood := SolidPieces.breakable_of(hit.collider)
	if not state.roof and wood != null and wood.kind == "wood" and not wood.broken and is_instance_valid(Matter.current):
		Matter.current.contact_prop(wood, hit.position, "fire", null, float(c.cfg.heat))
		state.roof = true
		c.note("roof", hit.position)
		c.splash(hit.position, -UP, 10, 2.25, 0.068, [Color("ff9c3b"), Color("655369")], 0.59)
	return maxf(0.0, a.distance_to(hit.position) - top.half_ext.y - 0.065)


static func advance(c: Node, s: Dictionary, dt: float) -> bool:
	if not is_instance_valid(s.f) or not c.home.can_hit(s.f) or c.age >= float(s.ends):
		return false
	var f: Fighter = s.f
	if (not f is Creature and f.state != "stand") or c.home.room.yields(f) <= 0.0:
		return false
	s.at = f.torso.global_position
	var remaining := Tuning.f("levitation.max_drift_m") - (float(s.at.y) - float(s.start.y))
	if remaining <= 0.0:
		c.note("limit", s.at)
		return false
	if c.age >= float(s.next):
		s.next = c.age + float(c.cfg.check_s)
		var heat := fire_area(f, c.cfg)
		if heat > 0.0:
			heat += float(c.cfg.scale_per_beat) * maxi(0, int(c.beats.get(f.get_instance_id(), 1)) - 1)
		s.heat = 0.0 if s.wet else minf(1.0, heat)
		if s.heat > 0.0:
			s.clearance = _beam_above(c, s, f)
			c.note("updraft", maxf(float(s.heat), float(c.told.get("updraft", 0.0))))
	var target := float(c.cfg.flow_mps) * float(s.heat) * float(c.home.room.yields(f))
	var clearance := minf(remaining, float(s.get("clearance", INF)))
	_drive(f, minf(target, clearance * 4.0), dt, true)
	return true


static func _drive(f: Fighter, wanted: float, dt: float, hanging: bool) -> void:
	var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
	if hanging and not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		if not hanging and p.linear_velocity.y >= wanted:
			continue
		var lift := (wanted - p.linear_velocity.y) * rate + f.gravity * p.gravity_scale * dt
		p.apply_central_impulse(UP * lift * p.mass)


static func brake(c: Node, dt: float) -> void:
	var f: Fighter = c.source
	if not f.in_air() or f.torso.linear_velocity.y > -float(c.cfg.brake_mps):
		return
	_drive(f, -float(c.cfg.brake_mps), dt, false)
	if not c.told.has("braked"):
		c.note("braked")


static func debris(c: Node, foot: Vector3) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = float(c.cfg.column_m) * 0.58
	tube.height = float(c.cfg.high_m)
	q.shape = tube
	q.transform.origin = foot + UP * (tube.height * 0.5)
	q.collision_mask = c.MASK
	var seen := {}
	for hit: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var b := hit.collider as RigidBody3D
		if b == null or b is VoxelPart or b.freeze or b.mass > float(c.cfg.mass_kg) or seen.has(b):
			continue
		seen[b] = true
		var dv := clampf(float(c.cfg.flow_mps) - b.linear_velocity.y, 0.0, 1.4)
		var skip: Array[RID] = [b.get_rid()]
		var sight := PhysicsRayQueryParameters3D.create(foot + UP * 0.13, b.global_position, c.MASK, skip)
		if dv > 0.0 and c.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			b.sleeping = false
			b.apply_central_impulse(UP * b.mass * dv)
			c.note("debris", b.global_position)
