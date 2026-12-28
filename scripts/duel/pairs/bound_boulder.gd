extends "res://scripts/duel/pairs/mass_stone.gd"
## The white shell spends itself on impact. The stone is a real, unowned
## rubble body. It blocks both views and both teams can reclaim it.
var laid := []
var rocks := []
var train := {}
var roll_done := false
var stage := -1.0
var last_piece := 0.0


func start() -> void:
	lasting = true
	super()


func _ok(p: Variant) -> bool:
	return is_instance_valid(p) and p.is_inside_tree() and not p.is_queued_for_deletion() and p.collision_layer != 0


func _drop(at: Vector3, size: Vector3, lift := 0.0, stack := false) -> bool:
	if not at.is_finite() or Debris._lying_n() >= Debris._cap():
		return false
	var pose := at + UP * (size.y * 0.5 + 0.042 + lift)
	var shape := BoxShape3D.new()
	shape.size = size
	var check := PhysicsShapeQueryParameters3D.new()
	check.collision_mask = MASK | VoxelPart.LAYER_BODY
	check.shape = shape
	var axis := flat_aim()
	var spin := atan2(axis.x, axis.z) if stack else 0.0
	var basis_at := Basis(UP, spin)
	check.transform = Transform3D(basis_at, pose)
	if not get_world_3d().direct_space_state.intersect_shape(check, 1).is_empty():
		return false
	# Other stones released during this same physics step have not
	# necessarily appeared in a query yet.
	for old: Dictionary in rocks:
		if _ok(old.piece):
			var d := (basis_at.inverse() * (pose - (old.piece as Breakable.Piece).global_position)).abs()
			var gap: Vector3 = (size + old.size) * 0.5
			if d.x < gap.x and d.y < gap.y and d.z < gap.z:
				return false
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.mass = Tuning.f("combo.arcane_earth.boulder_mass")
	p.linear_damp = 0.65
	p.angular_damp = 1.65
	p.continuous_cd = true
	p.physics_material_override = PhysicsMaterial.new()
	p.physics_material_override.friction = 0.94
	p.physics_material_override.bounce = 0.015
	p.freeze = stack or not Debris.room()
	p.set_meta(&"bound_rock", cast_id)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	p.add_child(cs)
	p.transform = court.global_transform.affine_inverse() * Transform3D(basis_at, pose)
	court.add_child(p)
	p.add_to_group(&"ammo")
	if p.freeze:
		p.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		var mesh := VoxelShape.new()
		p.add_child(mesh)
		mesh.set_cubes(Art.whole_rock(size))
	Debris.count(p)
	var q := {"piece":p, "size":size, "at":pose + UP * (size.y * 0.5), "born":age, "stack":stack}
	rocks.append(q)
	last_piece = age
	note("whole", p)
	cue("rock_roll", pose)
	return true


func _clear_drop(at: Vector3, d: Vector3, tall := false) -> void:
	var side := d.slide(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim()
	var size := Vector3.ONE * float(cfg.rock_m)
	if tall:
		size.y = float(cfg.sentinel_m)
	var first := at + UP * 0.26
	for offset: Vector3 in [Vector3.ZERO, -side, -side.cross(UP), side.cross(UP), side]:
		var a := first + offset * (size.x + 0.16)
		if not sees(first, a):
			continue
		var home_at := ground(a)
		if home_at.is_finite() and absf(home_at.y - at.y) < 0.55 and _drop(home_at, size):
			return
	note("full")


func after(f: Fighter, _at: Vector3, d: Vector3) -> void:
	if spec.form in ["wall", "nova", "raise", "beam"]:
		return
	var foot := ground(f.torso.global_position)
	if foot.is_finite():
		_clear_drop(foot, d)


func surface(hit: Dictionary, _k: float) -> void:
	var at: Vector3 = hit.at
	var n: Vector3 = hit.normal
	var foot := ground(at + n * 0.085)
	pulse(at, -n, "case")
	if foot.is_finite():
		_clear_drop(foot, hit.dir)


func burst() -> void:
	for turn in [0, -1, 1]:
		launch_stone(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * float(turn)), 0.77)
	cue("hand_out", ev.tip)


func nova() -> void:
	sweep(float(cfg.nova_m), false)
	for at: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m), feet_point(), 0.38):
		_drop(at, Vector3.ONE * float(cfg.rock_m), 0.32)


func build(at: Vector3, post: bool) -> void:
	if post:
		_clear_drop(at, flat_aim(), true)
		return
	var size := Vector3.ONE * float(cfg.rock_m) * 0.87
	var side := flat_aim().cross(UP)
	var n := int(cfg.wall_n)
	for i in n:
		var offset := lerpf(-float(cfg.wall_half_m), float(cfg.wall_half_m), float(i) / maxi(1, n - 1))
		var spot := at + side * offset
		for j in 6:
			var foot := ground(spot - flat_aim() * j * 0.24 + UP * 0.08)
			if not foot.is_finite() or absf(at.y - foot.y) > 0.17 or not sees(spot + UP * 0.55, foot + UP * 0.55):
				break
			if _drop(foot, size, 0.0, true):
				_drop(foot, size, size.y + 0.064, true)
				break
	stage = age + float(cfg.stack_s)
	if not rocks.is_empty():
		note("stack")
		cue("chunk_rise", at)


func _stack_edge() -> void:
	# A late arrival can meet the bound face until the hoops let go.
	# Once loose, the heap is ordinary rubble with no second spell hit.
	for q: Dictionary in rocks:
		if not q.stack or not _ok(q.piece):
			continue
		var rock: Breakable.Piece = q.piece
		var half: Vector3 = q.size * 0.5
		for f: Fighter in others():
			if not supports(f):
				continue
			var p := brushes(f, rock.global_position, half.length() + 0.13)
			if p == null:
				continue
			var face := rock.to_global(rock.to_local(p.global_position).clamp(-half, half))
			var a := p.to_global(p.to_local(face).clamp(-p.half_ext, p.half_ext))
			if a.distance_to(face) > 0.14:
				continue
			var ray := PhysicsRayQueryParameters3D.create(face, p.global_position, MASK, [rock.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				receive(f, p, a, rock.global_position.direction_to(a))


func _split() -> void:
	stage = -1.0
	var n := 0
	for q: Dictionary in rocks:
		if not q.stack:
			continue
		q.stack = false
		q.born = age
		if not _ok(q.piece) or q.piece.has_meta(MixObjects.BUSY) or not Debris.room():
			continue
		var p: Breakable.Piece = q.piece
		p.freeze = false
		p.age = 0.0
		p.still = 0.0
		p.set_physics_process(true)
		p.sleeping = false
		p.linear_velocity = flat_aim() * (-1.17 if n % 2 == 0 else 1.17)
		p.angular_velocity = flat_aim().cross(UP) * (0.31 if n % 2 == 0 else -0.71)
		n += 1
		if is_instance_valid(Debris.current) and not Debris.current.live.has(p):
			Debris.current.live.append(p)
	if n > 0:
		note("loosened")


func _rest() -> void:
	if not train.is_empty():
		_clear_drop(train.foot, train.dir)
		train = {}
	roll_done = true
	jet = {}
	held = -1.0


func spray(dt: float) -> void:
	if roll_done:
		return
	jet = stream(dt)
	if jet.is_empty():
		_rest()
		return
	if train.is_empty():
		var a := feet_point()
		train = {"foot":a, "dir":flat_aim(), "dist":0.0, "r":float(cfg.rock_m) * 0.5}
		cue("rock_roll", a)
	var foot: Vector3 = train.foot
	var d: Vector3 = train.dir
	var desired := (jet.dir as Vector3).slide(UP).normalized()
	if not desired.is_zero_approx():
		d = d.rotated(UP, clampf(d.signed_angle_to(desired, UP), -dt * 2.2, dt * 2.2))
	var radius := float(train.r)
	var step_m := dt * float(cfg.roll_mps)
	# Short sweeps along real ground. Pause at risers, ledges and cover.
	var steps := maxi(1, ceili(step_m / (radius * 0.47)))
	var sphere := SphereShape3D.new()
	sphere.radius = radius * 0.93
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.collision_mask = MASK
	fit.shape = sphere
	for j in steps:
		var next_foot := ground(foot + d * step_m / steps + UP * 0.06)
		if not next_foot.is_finite() or absf(next_foot.y - foot.y) > radius * 0.47 or float(train.dist) >= float(cfg.beam_m):
			_rest()
			return
		var centre := next_foot + UP * radius
		fit.transform = Transform3D(Basis.IDENTITY, centre)
		if not get_world_3d().direct_space_state.intersect_shape(fit, 1).is_empty():
			_rest()
			return
		for s in [-0.69, 0.0, 0.69]:
			var edge := centre + d.cross(UP) * radius * float(s)
			if not sees(foot + UP * radius, edge + d * radius):
				_rest()
				return
		train.dir = d
		train.dist += foot.distance_to(next_foot)
		foot = next_foot
		train.foot = foot
		jet.to = centre
		for f: Fighter in others():
			if not supports(f):
				continue
			var p := brushes(f, centre, radius + 0.09)
			if p == null or not sees(centre, p.global_position):
				continue
			var touch := p.to_global(p.to_local(centre).clamp(-p.half_ext, p.half_ext))
			if punch(f, p, touch, d):
				note("rolled")
			_rest()
			return


func gust(at: Vector3, r: float) -> void:
	super(at, r)
	if not train.is_empty() and near_flat(train.foot, at, r):
		train.dir = (train.dir as Vector3).rotated(UP, deg_to_rad(float(cfg.air_deg)))
		note("deflected")


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "space":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			note("swallowed")
	if stop_at(at, r) or (not train.is_empty() and near_flat(train.foot, at, r)):
		train = {}
		held = -1.0
		roll_done = true
		note("swallowed")
	if stage > 0.0:
		for q: Dictionary in rocks:
			if _ok(q.piece) and near_flat(q.piece.global_position, at, r):
				_split()
				break


func take_cleaver_back(q: Dictionary) -> bool:
	if not laid.has(q) or not _ok(q.piece) or q.piece.has_meta(MixObjects.BUSY):
		return false
	var p: Breakable.Piece = q.piece
	laid.erase(q)
	rocks.erase(q)
	p.collision_layer = 0
	p.queue_free()
	note("reclaimed", q.at)
	return true


func _remove() -> void:
	for q: Dictionary in rocks:
		if _ok(q.piece) and not q.piece.has_meta(MixObjects.BUSY):
			q.piece.collision_layer = 0
			q.piece.queue_free()
	rocks.clear()
	laid.clear()


func work(dt: float) -> void:
	super(dt)
	if stage > 0.0 and age >= stage:
		_split()
	elif stage > 0.0 and age >= scan_at:
		scan_at = age + float(cfg.scan_s)
		_stack_edge()
	if retired or age > last_piece + float(cfg.shelf_s):
		_remove()
		return
	for q: Dictionary in rocks.duplicate():
		if not _ok(q.piece) or q.piece.has_meta(MixObjects.BUSY):
			rocks.erase(q)
			laid.erase(q)
			continue
		var p: Breakable.Piece = q.piece
		if not q.stack:
			var box := p.global_transform * AABB(q.size * -0.5, q.size)
			q.at = p.global_position + UP * (box.size.y * 0.5)
			if p.freeze or p.sleeping or p.linear_velocity.length() < 0.25:
				if not laid.has(q):
					laid.append(q)
			else:
				laid.erase(q)


func busy() -> bool:
	return super() or not train.is_empty() or not rocks.is_empty()


func retire() -> void:
	super()
	train = {}
	_remove()


func _exit_tree() -> void:
	if is_instance_valid(court) and not court.is_queued_for_deletion():
		_remove()
	super()


func paint(out: Array) -> void:
	super(out)
	Art.bindings(self, out)
