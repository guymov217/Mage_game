extends RefCounted
## Kinematic only for the bounded gathering pass. Every growth and advance
## probes the real shape. At rest the original Piece is normal shared rubble.
const Loose := preload("res://scripts/duel/pairs/loose_measure.gd")
const Art := preload("res://scripts/duel/pairs/seam_stone_art.gd")
const UP := Vector3.UP
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const MASK := WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE


static func shell(r: float, high: bool) -> Shape3D:
	if not high:
		var s := SphereShape3D.new()
		s.radius = r
		return s
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = 4.0*r
	return cap


static func centre(q: Dictionary, r: float) -> Vector3:
	return q.base + UP*(r*(2.0 if q.high else 1.0)+0.018)


static func fits(c: Node3D, q: Dictionary, r: float, except: Array[RID]) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = MASK
	probe.shape = shell(r,q.high)
	probe.transform.origin = centre(q,r)
	probe.exclude = except
	if not c.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
		return false
	for other: Dictionary in c.rolling:
		if not is_same(other,q) and valid(other) and q.base.distance_to(other.base) < r+float(other.r)+0.022:
			return false
	return true


static func valid(q: Dictionary) -> bool:
	return is_instance_valid(q.p) and q.p.is_inside_tree() and not q.p.is_queued_for_deletion() and q.p in Breakable.pieces and q.p.get_meta(Loose.TAG,0)==q.owner


static func start(c: Node3D, at: Vector3, d: Vector3, k: float, speed: float, high: bool) -> Dictionary:
	if not at.is_finite() or Debris._lying_n()>=Debris._cap() or not Debris.room():
		return {}
	var r := float(c.cfg.core_m)*k
	var q := {"base":at,"d":d,"r":r,"speed":speed,"high":high,"owner":c.get_instance_id(),"views":[],
		"taken":0,"spin":0.0,"distance":0.0,"born":c.age,"due":c.age,"end":c.age + (float(c.cfg.roll_s) if speed>0.0 else float(c.cfg.zone_s))}
	if not fits(c,q,r,[]):
		return {}
	var body := Breakable.Piece.new()
	body.mass = float(c.cfg.grain_kg)*k
	body.collision_layer = Breakable.LAYER_RUBBLE
	body.collision_mask = MASK | VoxelPart.LAYER_WEAPON
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	body.set_meta(Loose.TAG,q.owner)
	body.set_meta(&"kind","stone")
	body.set_meta(&"moraine",c.cast_id)
	var shape := CollisionShape3D.new()
	shape.shape = shell(r,high)
	body.add_child(shape)
	body.transform = c.court.global_transform.affine_inverse() * Transform3D(Basis.IDENTITY,centre(q,r))
	c.court.add_child(body)
	body.set_physics_process(false)
	Debris.count(body)
	if DisplayServer.get_name() != "headless":
		for i in (3 if high else 1):
			var view := MeshInstance3D.new()
			view.mesh = Art.boulder()
			body.add_child(view)
			q.views.append(view)
	q["p"] = body
	q["cs"] = shape
	resize(q,r)
	return q


static func resize(q: Dictionary, r: float) -> void:
	q.r = r
	q.cs.shape = shell(r,q.high)
	q.p.global_position = centre(q,r)
	q.p.set_meta(&"litres",float(q.p.mass)/2.5)
	for i in q.views.size():
		var v: MeshInstance3D = q.views[i]
		v.scale = Vector3.ONE*r
		v.position = UP*(i-1)*r if q.high else Vector3.ZERO


static func candidates(c: Node3D, at: Vector3, reach: float, body: Node = null) -> Array:
	var out := []
	for item: Variant in Breakable.pieces:
		if not is_instance_valid(item) or not item is Breakable.Piece or item==body or item.has_meta(&"moraine") or not item.is_inside_tree() or item.is_queued_for_deletion():
			continue
		var p := item as Breakable.Piece
		if p.global_position.distance_to(at)>reach or not Loose.available(c,p) or p.mass>6.35 or not p.is_in_group(&"ammo") or not p.freeze:
			continue
		if String(p.get_meta(&"kind","")) not in ["stone","marble","earth"] or absf(p.global_position.y-at.y)>0.78:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,p.global_position,WORLD)
		var omit: Array[RID] = [p.get_rid()]
		if is_instance_valid(body):
			omit.append(body.get_rid())
		ray.exclude = omit
		if c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			out.append(p)
	out.sort_custom(func(a,b): return at.distance_squared_to(a.global_position)<at.distance_squared_to(b.global_position))
	return out


static func consume(c: Node3D, grain: Breakable.Piece, to: Vector3) -> void:
	grain.remove_from_group(&"ammo")
	grain.collision_layer = 0
	grain.collision_mask = 0
	Breakable.pieces.erase(grain)
	Debris.forget(grain)
	c.streaks.append({"from":grain.global_position,"to":to,"born":c.age})
	grain.queue_free()


static func feed(c: Node3D, q: Dictionary) -> void:
	if int(q.taken)>=int(c.cfg.grain_n) or c.age<float(q.due):
		return
	q.due = c.age + 0.046
	var radius := float(q.r)
	var reach := radius + float(c.cfg.pick_m)
	if q.high:
		reach += 0.89
	elif c.spec.form=="wall":
		reach += 0.29
	var body: Breakable.Piece = q.p
	for grain: Breakable.Piece in candidates(c,q.base+UP*0.22,reach,body):
		var k := radius/float(c.cfg.core_m)
		var scale_k := minf(Tuning.f("size.max_scale"),k+minf(0.25,0.16*sqrt(grain.mass)))
		var r := scale_k*float(c.cfg.core_m)
		if r<=radius+0.001 or grain.mass + body.mass > float(c.cfg.max_kg):
			continue
		if not fits(c,q,r,[body.get_rid(),grain.get_rid()]):
			c.note("tight",body.get_instance_id())
			continue
		var kg := body.mass
		body.mass += grain.mass
		q.speed *= kg/body.mass
		consume(c,grain,body.global_position)
		resize(q,r)
		q.taken += 1
		c.note("gathered",q.taken)
		c.note("heavy",body.mass)
		break


static func advance(c: Node3D, q: Dictionary, dt: float) -> bool:
	if not valid(q) or c.age>=float(q.end):
		return false
	if not grounded(q):
		return false
	feed(c,q)
	if float(q.speed)<=0.0:
		return true
	var p: Breakable.Piece = q.p
	var step := minf(float(c.cfg.step_m),dt*float(q.speed))
	var next: Vector3 = q.base + q.d*step
	var ray := PhysicsRayQueryParameters3D.create(next+UP*0.163,next-UP*0.21,VoxelPart.LAYER_WORLD)
	ray.exclude = [p.get_rid()]
	var space := p.get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.78 or absf(float(hit.position.y)-float(q.base.y))>0.112:
		return false
	var target: Vector3 = hit.position
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = q.cs.shape
	check.transform.origin = p.global_position
	check.motion = target - (q.base as Vector3)
	check.exclude = [p.get_rid()]
	check.collision_mask = MASK
	var result := space.cast_motion(check)
	if result.is_empty() or result[0] < 0.999:
		c.note("stopped",p.global_position)
		return false
	q.base = target
	q.distance += step
	q.spin += step/float(q.r)
	q.speed = maxf(0.0,float(q.speed)-dt*1.92)
	p.global_position = centre(q,q.r)
	if not q.views.is_empty():
		var view: MeshInstance3D = q.views[0]
		view.basis = Basis(UP.cross(q.d).normalized(),q.spin).scaled(Vector3.ONE*float(q.r))
	return true


static func grounded(q: Dictionary) -> bool:
	var p: Breakable.Piece = q.p
	var ray := PhysicsRayQueryParameters3D.create(q.base + UP * 0.072, q.base - UP * 0.074, WORLD)
	ray.exclude = [p.get_rid()]
	var floor_hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	return not floor_hit.is_empty() and (floor_hit.normal as Vector3).y > 0.5


static func settle(q: Dictionary, temporary: bool) -> void:
	if not valid(q):
		return
	var p: Breakable.Piece = q.p
	p.remove_meta(Loose.TAG)
	if temporary:
		p.collision_layer = 0
		Breakable.pieces.erase(p)
		Debris.forget(p)
		p.queue_free()
		return
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	if not grounded(q):
		# The source floor was broken during the gathering pass. The
		# shell follows normal debris physics until it reaches a floor.
		p.freeze = false
		p.sleeping = false
		p.set_physics_process(true)
		if is_instance_valid(Debris.current) and not Debris.current.live.has(p):
			Debris.current.live.append(p)
			Debris.current._enforce_live()
	p.add_to_group(&"ammo")
