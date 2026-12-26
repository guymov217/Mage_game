extends RefCounted
## Court banners are mesh surfaces hung on wall-stone riders. Leave the iron
## and the upper cloth on the rider. Only the severed hem flies away.
const Lane := preload("res://scripts/duel/pairs/scythe_lane.gd")
const Cord := preload("res://scripts/duel/pairs/cord.gd")
const UP := Vector3.UP
var hangings := []
var hems := []


func setup(home: Node, court: Courtyard) -> void:
	# One court scan for all eight forms, including wall stones that carry
	# the banners away when broken. Off-screen courts have no fabric meshes.
	if home.has_meta(&"scythe_silk"):
		hangings = home.get_meta(&"scythe_silk")
		return
	for mount: Node in court.find_children("Banner*", "Node3D", true, false):
		for mi: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
			_remember(mi)
	for child: Node in court.get_children():
		if child is MeshInstance3D and child.mesh is QuadMesh:
			_remember(child)
	home.set_meta(&"scythe_silk", hangings)


func _remember(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i)
		var silk: bool = m is ShaderMaterial and m.shader != null and m.shader.resource_path.ends_with("/great_hall_banner.gdshader")
		if m == null or (not silk and not m.resource_name.begins_with("cloth")):
			continue
		var raw := mi.mesh.surface_get_arrays(i)
		var v: PackedVector3Array = raw[Mesh.ARRAY_VERTEX]
		if v.is_empty():
			continue
		var bounds := AABB(v[0], Vector3.ZERO)
		for p in v:
			bounds = bounds.expand(p)
		hangings.append({"mi": mi, "surface": i, "bounds": bounds})


func cut(c: Node, lane: Lane) -> void:
	if is_instance_valid(c.duel) and is_instance_valid(c.court.relics):
		_signs(c, lane)
	for h: Dictionary in hangings.duplicate():
		if not is_instance_valid(h.mi):
			hangings.erase(h)
			continue
		var mi: MeshInstance3D = h.mi
		var bb: AABB = h.bounds
		var xf := mi.global_transform
		xf.origin = mi.to_global(bb.get_center())
		var at := lane.box(xf, (bb.size * 0.5).max(Vector3.ONE * 0.012))
		if not at.is_finite() or not c.sees(lane.eye, at):
			continue
		var y := mi.to_local(at).y
		if y <= bb.position.y + 0.015 or y >= bb.end.y - 0.015:
			continue
		_fall(c, mi, int(h.surface), y, lane.d)
		hangings.erase(h)
		c.note("hem", at)
		c.cue("vine_snap", at)
	for cast: Variant in c.home.casts:
		if not is_instance_valid(cast) or cast == c or cast.retired or cast.is_queued_for_deletion():
			continue
		for child: Node in cast.get_children():
			if child is Cord and child.alive():
				_strand(c, lane, child)
		var roots: Variant = cast.burning_roots()
		if roots != null:
			for i in roots.pos.size():
				if roots.state[i] == roots.GONE:
					continue
				var p: Vector3 = roots.pos[i]
				if lane.segment(p - UP * 0.04, p + UP * 0.04).is_finite() and c.sees(lane.eye, p):
					cast.blade(p, p, 0.08)
					c.note("vine", p)
	# Only Ice Tethers can be severed by Blades. Earth is too hard and Air
	# lacks a physical link (SchoolTether._cut).
	var tether := c.court.get_node_or_null("SchoolTether") as Node
	if tether == null or tether.state != "tied" or tether.spec.subject != "ice":
		return
	var rope: TetherFx = tether.fx.nf
	if not is_instance_valid(rope):
		return
	var a: Vector3 = tether.a.at()
	for i in 6:
		var b := rope.point_at((i + 1) / 6.0)
		var hit := lane.segment(a, b)
		if hit.is_finite() and c.sees(lane.eye, hit):
			tether._end("cut", (i + a.distance_to(hit) / maxf(0.001, a.distance_to(b))) / 6.0)
			c.note("cord", hit)
			return
		a = b


## An end of the wing can reach a rope the physical core misses. Use the
## fixture's own drop rules, including its check for occupied landing space.
func _signs(c: Node, lane: Lane) -> void:
	for board: Variant in c.court.relics.signs:
		if board.state != board.HUNG and board.state != board.SWAY:
			continue
		for rope: CollisionShape3D in board._ropes:
			if rope.disabled:
				continue
			var v: Vector3 = rope.global_basis.y * (rope.shape as BoxShape3D).size.y * 0.5
			var at := lane.segment(rope.global_position - v, rope.global_position + v)
			if not at.is_finite():
				continue
			var q := PhysicsRayQueryParameters3D.create(lane.eye, at, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
			q.exclude = [board.body.get_rid()]
			if not c.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
			if c.court.relics.contact(board.body, "blades", c.source.slot):
				c.note("dropped_sign", at)
			break


func _strand(c: Node, lane: Lane, rope: Cord) -> void:
	for i in range(1, rope.pos.size()):
		var at := lane.segment(rope.pos[i - 1], rope.pos[i])
		if at.is_finite() and c.sees(lane.eye, at):
			rope.part(i, false)
			c.note("cord", at)
			c.cue("vine_snap", at)
			return


func _fall(c: Node, mi: MeshInstance3D, index: int, y: float, dir: Vector3) -> void:
	var top := ArrayMesh.new()
	var hem := ArrayMesh.new()
	var old := mi.mesh
	var paint := mi.get_active_material(index)
	for i in old.get_surface_count():
		var a := old.surface_get_arrays(i)
		if i == index:
			var lower := a.duplicate(true)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var w: PackedVector3Array = lower[Mesh.ARRAY_VERTEX]
			for j in v.size():
				v[j].y = maxf(v[j].y, y)
				w[j].y = minf(w[j].y, y)
			a[Mesh.ARRAY_VERTEX] = v
			lower[Mesh.ARRAY_VERTEX] = w
			hem.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lower)
			hem.surface_set_material(0, paint)
		top.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		top.surface_set_material(i, old.surface_get_material(i))
	mi.mesh = top
	var flap := MeshInstance3D.new()
	flap.mesh = hem
	c.add_child(flap)
	flap.global_transform = mi.global_transform
	var centre := hem.get_aabb().get_center()
	var start := mi.to_global(centre)
	var ground: Vector3 = c.ground(start, 12.0)
	var floor_y := ground.y if ground.is_finite() else 0.0
	hems.append({"flap": flap, "age": 0.0, "start": start, "base": mi.global_basis, "local": centre,
		"floor": floor_y + 0.055, "drift": -mi.global_basis.z * signf(dir.dot(mi.global_basis.z))})


func step(dt: float) -> void:
	for h: Dictionary in hems.duplicate():
		h.age = float(h.age) + dt
		var t := float(h.age)
		if t > 2.45:
			h.flap.queue_free()
			hems.erase(h)
			continue
		var p: Vector3 = h.start + h.drift * minf(0.84, t * 0.94)
		p.y = maxf(float(h.floor), p.y - 4.9 * t * t)
		var turn := smoothstep(0.0, 0.69, t)
		var basis: Basis = h.base * Basis(Vector3.RIGHT, turn * PI * 0.5)
		basis = basis.scaled(Vector3.ONE * clampf((2.46 - t) * 4.0, 0.01, 1.0))
		h.flap.global_transform = Transform3D(basis, p - basis * h.local)
