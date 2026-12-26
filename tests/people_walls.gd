extends Node
## Every person of the academy, all along the way they go, against what is built: the solid walls (physics) and all that is drawn.
const R := 0.24
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# (without a renderer every instance of a MultiMesh reads back as a cube at its node: run it with a screen, xvfb is enough)
	assert(DisplayServer.get_name() != "headless")
	get_viewport().disable_3d = true
	if OS.get_environment("STAGE") != "":
		Save.set_value("first_lesson_done", true)
		const Course := preload("res://scripts/ordan/hub/academy_course.gd")
		for i in Course.BOOK.size():
			Save.set_value(Course.BOOK[i], Course.pages(i))
	var s := AcademySession.start(self, false, "hub")
	var hub: AcademyHub = s.scene
	var life: Node3D = hub.get_node("evening_classes")
	for i in 40:
		await get_tree().physics_frame
	# all that is drawn and is not one of them, as triangles on a layer of its own
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 20
	body.collision_mask = 0
	add_child(body)
	var n := 0
	var kinds := {}
	for node in hub.find_children("*", "GeometryInstance3D", true, false):
		if life.is_ancestor_of(node) or not node.is_visible_in_tree():
			continue
		var list := []
		if node is MeshInstance3D and node.mesh != null:
			list = [[node.mesh, node.global_transform]]
		elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
			var mm: MultiMesh = node.multimesh
			var c := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
			for i in c:
				list.append([mm.mesh, node.global_transform * mm.get_instance_transform(i)])
		kinds[node.get_class()] = int(kinds.get(node.get_class(), 0)) + list.size()
		for e in list:
			var m: Mesh = e[0]
			var cs := CollisionShape3D.new()
			if m is BoxMesh:
				var b := BoxShape3D.new()
				b.size = (m as BoxMesh).size * (e[1] as Transform3D).basis.get_scale().abs()
				if b.size.x < 0.02 and b.size.y < 0.02:
					continue
				cs.shape = b
				cs.transform = (e[1] as Transform3D).orthonormalized()
			else:
				var f := m.get_faces()
				if f.is_empty() or f.size() > 1500000:
					print("SKIP ", node.get_path(), " ", f.size())
					continue
				for i in f.size():
					f[i] = (e[1] as Transform3D) * f[i]
				var c := ConcavePolygonShape3D.new()
				c.backface_collision = true
				c.set_faces(f)
				cs.shape = c
			cs.set_meta("of", node)
			if n % 200 == 0:
				body = StaticBody3D.new()
				body.collision_layer = 1 << 20
				body.collision_mask = 0
				add_child(body)
			body.add_child(cs)
			n += 1
	print("BUILT ", n, " ", kinds)
	for i in 3:
		await get_tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = R
	cap.height = 1.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	var worst := {}
	life.set_process(false)
	# SCAN=x0,y0,x1,y1  a map of what is free for a person there (plan), a quarter of a metre a cell.
	if OS.get_environment("SCAN") != "":
		var a := OS.get_environment("SCAN").split_floats(",")
		q.collision_mask = VoxelPart.LAYER_WORLD | 1 << 20
		var y := a[3]
		while y >= a[1]:
			var line := "%7.2f " % y
			var x := a[0]
			while x <= a[2]:
				q.transform = Transform3D(Basis(), HubKit.at(x, y, 0.98))
				line += "." if space.intersect_shape(q, 1).is_empty() else "#"
				x += 0.25
			print("SCAN ", line)
			y -= 0.25
		# and what stands in the first column that is blocked, from the floor up
		var mid := (a[0] + a[2]) * 0.5
		var row := (a[1] + a[3]) * 0.5
		for h in 9:
			var from := HubKit.at(a[0], row, 0.1 + 0.2 * h)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, HubKit.at(a[2], row, 0.1 + 0.2 * h), VoxelPart.LAYER_WORLD | 1 << 20))
			print("SCAN height %.1f: %s" % [0.1 + 0.2 * h, "free" if hit.is_empty() else "%s at %s" % [_what(hit), hit.position]])
	for step in 1500:
		life._process(0.1)
		for i in life._people.size():
			var p: Node3D = life._people[i][0]
			q.transform = Transform3D(Basis(), p.global_position + Vector3.UP * 0.98)
			for layer: int in [VoxelPart.LAYER_WORLD, 1 << 20]:
				q.collision_mask = layer
				for h in space.intersect_shape(q, 4):
					var who: String = "SOLID " + str(h.collider.name) if layer != 1 << 20 else "DRAWN " + str(h.collider.get_child(h.shape).get_meta("of").name)
					var k := "%d %s" % [i, who]
					if not worst.has(k):
						worst[k] = [0, AABB(p.global_position, Vector3.ZERO)]
					worst[k][0] += 1
					worst[k][1] = (worst[k][1] as AABB).expand(p.global_position)
		if step % 300 == 0:
			await get_tree().physics_frame
	for k in worst:
		print("HIT ", k, " ", worst[k])
	print("people ", life._people.size(), " desk ", life._desk_start)
	get_tree().quit()


func _what(hit: Dictionary) -> String:
	var c := (hit.collider as Node).get_child(hit.shape) if hit.shape < (hit.collider as Node).get_child_count() else null
	if c is CollisionShape3D and c.has_meta("of"):
		var of: Node3D = c.get_meta("of")
		return "%s/%s centre %s size %s" % [of.get_parent().name, of.name, (c as Node3D).global_position.snappedf(0.01), c.shape.size if c.shape is BoxShape3D else "mesh"]
	return "SOLID " + str(hit.collider.name)
