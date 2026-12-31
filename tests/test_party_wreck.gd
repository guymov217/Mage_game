extends "res://tests/party_furniture_kit.gd"
## What is left of the social rooms' furniture when more than one piece goes at a time: every bit of it comes down and lies
## on something, whatever the budget of moving bodies (Debris), and it lies still.
const Furnish := preload("res://scripts/ordan/maps/party_furnish.gd")
const BLOW := 57.0   # N s: a man thrown hard


static func _whole(m: DuelMatch, model := "") -> Array:
	return Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group(Furniture.GROUP) and not b.broken and (model == "" or b.model == model))


## Every solid of the wreck: [name, body it is in, shapes, lowest point]. A heap is told apart into its pieces.
static func _wreck(m: DuelMatch) -> Array:
	var out := []
	for p in Breakable.pieces:
		if not is_instance_valid(p) or not (p as Node).is_inside_tree() or not m.court.is_ancestor_of(p):
			continue
		var lots := []
		if p.has_meta("heap_n"):
			for rec: Dictionary in p.get_meta("members"):
				lots.append([rec.shapes, rec.get("on", []), rec.get("kind", "")])
		else:
			lots.append([p.find_children("*", "CollisionShape3D", false, false), (p.get_meta(&"stood_on", [[]]) as Array)[0], p.get_meta("kind", "")])
		for lot: Array in lots:
			var shapes: Array = lot[0]
			var low := INF
			for cs: CollisionShape3D in shapes:
				for v: Vector3 in cs.shape.get_debug_mesh().get_faces():
					low = minf(low, (cs.global_transform * v).y)
			out.append({"in": p, "shapes": shapes, "low": low, "on": lot[1], "kind": lot[2]})
	return out


## Those of them with no chain of touch down to the court itself.
static func _hanging(m: DuelMatch) -> Array:
	var all := _wreck(m)
	var of := {}
	for i in all.size():
		for cs: CollisionShape3D in all[i].shapes:
			of[cs] = i
	var held := {}
	var near := {}
	var space := m.court.get_world_3d().direct_space_state
	for i in all.size():
		near[i] = []
		for cs: CollisionShape3D in all[i].shapes:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cs.shape
			q.transform = cs.global_transform.translated(Vector3.DOWN * 0.04)
			q.margin = 0.01
			q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
			for r: Dictionary in space.intersect_shape(q, 64):
				var other := r.collider as CollisionObject3D
				if other in Breakable.pieces:
					var j: int = of.get(other.shape_owner_get_owner(other.shape_find_owner(r.shape)), -1)
					if j >= 0 and j != i:
						near[i].append(j)
				else:
					held[i] = true
	var queue := held.keys()
	while not queue.is_empty():
		var j: int = queue.pop_back()
		for i in all.size():
			if not held.has(i) and j in near[i]:
				held[i] = true
				queue.append(i)
	var out := []
	for i in all.size():
		if not held.has(i):
			var under := (all[i].on as Array).map(func(id: int) -> String: return "%s ground %s" % [Debris._body(id), Debris._ground(Debris._body(id))])
			out.append("%s %s %.2f m up%s, it lay on %s" % [all[i].in.name, all[i].kind, all[i].low, "" if all[i].in is StaticBody3D or all[i].in.freeze else " (moving)", under])
	return out


static func _blow(b: Breakable) -> void:
	b.struck(b.to_global(Vector3(0, 0.9, 0.42)), BLOW, -b.global_basis.z)
	if not b.broken:
		b.struck(b.to_global(Vector3(0, 0.9, 0.42)), BLOW * 2.0, -b.global_basis.z)


func _lies(m: DuelMatch, what: String, s := 6.0) -> void:
	await Kit.steps(self, int(s * 120.0))
	var up := _hanging(m)
	print("   %s: %d pieces, live %d (peak %d), hanging %s" % [what, _wreck(m).size(), Debris.current.live.size(), Debris.current.live_peak, up])
	t.eq(up, [], what + ": all of it lies on something")


func test_two_at_once_all_come_down() -> void:
	for row: Array in [["courtyard", 2, ["party_tea", "party_study"], 0.1], ["courtyard", 2, ["party_study", "party_study"], 0.5],
			["bell_market", 4, ["party_stall", "party_stall"], 0.5], ["greenhouse", 4, ["party_pots", "party_pots"], 0.4]]:
		var m := await _room({"arena": row[0], "players": row[1]})
		for model: String in row[2]:
			_blow(_whole(m, model)[0])
			await Kit.steps(self, int(float(row[3]) * 120.0))
		var name_ := "%s %s %.1f s apart" % [row[0], row[2], row[3]]
		await _lies(m, name_)
		if row[0] == "courtyard":
			await _lies(m, name_ + ", in heaps", 5.0)
		await Kit.close(self, m)


## Three men through three pieces in one breath, one of them thrown for real: he lies in it, and nothing lies on him for good.
func test_a_man_in_the_wreck_of_three() -> void:
	var m := await _room({"arena": "bell_market", "players": 4})
	var all := _whole(m)
	var stand: Vector3 = all[0].position * 0.72
	var way: Vector3 = (all[0].position - stand).normalized()
	get_tree().create_timer(1.1, false, true).timeout.connect(func() -> void:
		_blow(all[1])
		_blow(all[2]))
	var all_at: Vector3 = all[0].position
	var jump := [0.0]   # how far up anything goes again once it has all come down
	var low := {}
	var broke := [-1]
	all[0].broke.connect(func(_b) -> void: broke[0] = Engine.get_physics_frames())
	var watch := func() -> void:
		if broke[0] < 0 or Engine.get_physics_frames() - broke[0] < 200:
			return
		for p in Breakable.pieces:
			if is_instance_valid(p) and p is RigidBody3D and not p.freeze and p.global_position.distance_to(all_at) < 2.5:
				var id: int = p.get_instance_id()
				low[id] = minf(low.get(id, INF), p.global_position.y)
				jump[0] = maxf(jump[0], p.global_position.y - low[id])
	get_tree().physics_frame.connect(watch)
	var row := await _throw(m, all[0], stand, atan2(way.x, way.z), -way)
	t.check(all.filter(func(b): return is_instance_valid(b) and not b.broken).size() == 1, "three of the four are gone")
	t.check(row.stood > 0, "he climbs out")
	await _lies(m, "a crowd")
	get_tree().physics_frame.disconnect(watch)
	print("   up again at most ", snappedf(jump[0], 0.01), " m")
	t.check(float(jump[0]) < 0.5, "it bursts once: nothing leaps up again as he climbs out: %.2f m" % jump[0])
	await Kit.close(self, m)


## What came to rest on a table comes down with the table.
func test_what_lay_on_it_falls_after_it() -> void:
	var m := await _room()
	var tea: Breakable = _whole(m, "party_tea")[0]
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	p.mass = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(0.2, 0.12, 0.2)
	p.add_child(cs)
	m.court.add_child(p)
	p.global_position = tea.to_global(Vector3(0, 1.1, 0.3))
	Debris.count(p)
	await Kit.steps(self, 260)
	t.check(p.freeze and p.global_position.y > 0.9, "a stray board lies on the table: %.2f" % p.global_position.y)
	_blow(tea)
	await Kit.steps(self, 240)
	t.check(p.global_position.y < 0.6, "and is on the floor with it: %.2f" % p.global_position.y)
	await _lies(m, "table and board", 2.0)
	await Kit.close(self, m)
