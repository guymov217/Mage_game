extends RefCounted
## Real loose cover with the same collision and accounting as broken
## scenery. Refuse occupied space. Never manufacture debris to fill a
## Cairn well, except for the original Wall or Raise stone.
const UP := Vector3.UP
const Chart := preload("res://scripts/duel/pairs/gravity_marks.gd")


static func impact(c: Node3D, q: Dictionary) -> void:
	var at: Vector3 = q.at
	c.home.scar.mark(at, minf(float(q.r), 0.91), "soil")
	var probe := PhysicsRayQueryParameters3D.create(at + UP * 0.11, at - UP * Tuning.f("floor.crater_depth_m"), VoxelPart.LAYER_WORLD)
	var surface := c.get_world_3d().direct_space_state.intersect_ray(probe)
	if surface.is_empty() or not surface.collider is Breakable:
		return
	var b := surface.collider as Breakable
	if b.broken or b.family != "tile" or c.substrates.has(b.get_instance_id()):
		return
	if not c.sky and c.spec.form == "bolt":
		# SolidPieces already charged the physical earth contact.
		return
	c.substrates[b.get_instance_id()] = true
	# Only the struck flagstone. Bedrock, map geometry and neighbours
	# are never cut by the simulated blast. Strong hits can open the tile.
	var j := minf(float(c.budget) * float(q.k), float(c.cfg.tile_cap))
	if j >= Breakable.J_MIN and is_instance_valid(HitQueue.current):
		HitQueue.current.push_prop(b, at, j, Vector3.DOWN)
		c.note("crater", at)


static func _mesh(p: Node, size: Vector3, at: Vector3, col: Color) -> void:
	var block := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.91
	mesh.material = mat
	block.mesh = mesh
	block.position = at
	p.add_child(block)


static func _visible(p: Node, size: Vector3, column: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var n := 5 if column else 2
	var unit := size.y / float(n)
	for i in n:
		var y := (float(i) + 0.5) * unit - size.y * 0.5
		var scale_ := 0.93 if i % 2 == 1 else 1.0
		var block := Vector3(size.x * scale_, unit, size.z * scale_)
		_mesh(p, block, UP * y, Chart.ORE[i % 2])
		if column or size.x > 0.58:
			var side := 1.0 if i % 2 else -1.0
			_mesh(p, Vector3(0.23 * size.x, unit * 0.52, 0.023), Vector3(side * size.x * 0.11, y, -block.z * 0.50), Chart.ORE[2])


static func deposit(c: Node3D, at: Vector3, size: Vector3, kg: float, v: Vector3, pillar := false) -> Breakable.Piece:
	if Debris._lying_n() >= mini(Tuning.i("duel.loose_pieces_cap"), Debris._cap()):
		c.note("full")
		return null
	var probe := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	probe.shape = box
	probe.collision_mask = c.MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	var axis: Vector3 = c.flat_aim()
	var orient := Basis(UP, atan2(axis.x, axis.z))
	var centre := Vector3.INF
	for j: int in [0, 1, -1, 2, -2, 3, -3]:
		var step := Vector3.ZERO if j == 0 else axis.rotated(UP, j * 0.93) * 0.86
		var a: Vector3 = c.ground(at + step)
		if not a.is_finite() or absf(a.y - at.y) > 0.19 or not c.sees(at + UP * 0.36, a + UP * 0.36):
			continue
		var spot := a + UP * (size.y * 0.5 + (0.025 if v.is_zero_approx() else 0.16))
		probe.transform = Transform3D(orient, spot)
		if not c.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
			continue
		var placed := false
		for b: Variant in c.rocks:
			if is_instance_valid(b) and not b.is_queued_for_deletion() and b.global_position.distance_to(spot) < (float(b.get_meta(&"crater_span", 0.2)) + size.x) * 0.51:
				placed = true
				break
		if not placed:
			centre = spot
			break
	if not centre.is_finite():
		c.note("crowded")
		return null
	var p := Breakable.Piece.new()
	p.mass = kg
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = c.MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_WEAPON
	p.continuous_cd = true
	p.linear_damp = 0.66
	p.angular_damp = 1.53
	p.freeze = v.is_zero_approx()
	var shape := CollisionShape3D.new()
	shape.shape = box
	p.add_child(shape)
	_visible(p, size, pillar)
	p.set_meta(&"kind", "stone")
	p.set_meta(&"litres", size.x * size.y * size.z * 1000.0)
	p.set_meta(&"crater_span", size.x)
	p.transform = c.court.global_transform.affine_inverse() * Transform3D(orient, centre)
	c.court.add_child(p)
	p.add_to_group(&"ammo")
	if p.freeze:
		p.set_physics_process(false)
	else:
		p.linear_velocity = v
		p.angular_velocity = UP * 2.07 + axis * 1.19
	Debris.count(p)
	c.rocks.append(p)
	c.note("rubble", p)
	return p


static func rock_from_form(c: Node3D, q: Dictionary) -> void:
	var high: bool = c.spec.form == "raise"
	var size := Vector3(0.65, 1.83, 0.65) if high else Vector3(0.91, 0.83, 0.55)
	var p := deposit(c, q.at, size, 12.1 if high else 9.0, Vector3.ZERO, high)
	if p != null:
		q["block"] = p
		c.note("built", p)


static func fault(c: Node3D, q: Dictionary, out: Array, inward: bool) -> void:
	var t := float(c.age) - float(q.t)
	var scale_ := clampf(1.0 - t / float(c.cfg.span_s), 0.0, 1.0)
	var arms := 7 if inward else 5
	for i in arms:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / arms)
		var edge := UP.cross(d)
		for j in 9:
			var u := j / 9.0
			var along := d * (0.16 + u * minf(1.61, float(q.radius)))
			var s: Vector3 = q.at + along + edge * (0.093 * sin(j * 2.21 + i))
			out.append(VoxelShape.cube(s + UP * 0.018, 0.106, Chart.RIFT if inward else Chart.ORE[0], 0.27))
			var a := fposmod(u + t * (1.38 if inward else -1.86), 1.0)
			if a <= 0.25 and scale_ >= 0.1:
				out.append(VoxelShape.cube(s + UP * (0.083 + sin(a * 12.56) * 0.152), 0.079, Chart.GEM if inward else Chart.SUN, scale_ * 1.84))
	if inward:
		for item: Dictionary in q.stock:
			for i in 4:
				var d := Vector3.RIGHT.rotated(UP, t * 6.8 + i * PI * 0.5)
				out.append(VoxelShape.cube(item.where + d * 0.16 + UP * 0.12, 0.045, Chart.GEM, 1.12))
	if q.has("block") and is_instance_valid(q.block):
		var block: Breakable.Piece = q.block
		var half := 0.87 if c.spec.form == "raise" else 0.39
		var side: Vector3 = c.flat_aim().cross(UP)
		for i in 19:
			var a := i / 18.0
			var at: Vector3 = block.global_position + UP * lerpf(-half, half, a) + side * sin(i * 0.53) * 0.14 - c.flat_aim() * 0.342
			out.append(VoxelShape.cube(at, 0.056, Chart.GEM if inward else Chart.SUN, scale_ * 1.61))
