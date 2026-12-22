extends Node
const Maps := preload("res://scripts/duel/duel_arenas.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Cloth := preload("res://tests/cloth_kit.gd")
const Springs := preload("res://scripts/ordan/maps/college_springs.gd")
const Art := preload("res://scripts/ordan/maps/spring_view.gd")
var t


func test_opposite_springs_preserve_spawns_and_layout_barrier() -> void:
	for layout in [["alchemy_lab", 2], ["greenhouse", 4], ["graveyard", 6], ["alchemy_lab", 8]]:
		var c := Maps.make(layout[0])
		c.group_size = layout[1]
		c.open_arena = layout[1] == 8
		c.build_seed = 515
		add_child(c)
		c.build(true)
		await Kit.steps(self, 2)
		var jets := c.get_node("RinseSprings") as Springs
		t.check(jets.pads.size() == layout[1] and c.water.is_in_group("water_source"), "real supplies")
		var fingerprint := Maps.layout(c)
		var unchanged: PackedFloat32Array = c.relics.capture()
		var wells: Array = c.relics.layout.pop_back()
		t.check(wells[0] == "springs" and fingerprint != Maps.layout(c), "reject a build without spring physics")
		c.relics.layout.append(wells)
		t.check(fingerprint == Maps.layout(c) and c.relics.capture() == unchanged, "same prop stream")
		var ray := PhysicsRayQueryParameters3D.new()
		ray.collision_mask = VoxelPart.LAYER_WORLD
		for spot: Vector3 in jets.pads:
			t.check(jets.pads.any(func(p): return p.distance_to(-spot) < 0.001), "opposite lane water")
			t.check(not c.safe_return(spot), "a fresh return never starts wet")
			ray.from = spot + Vector3.UP * 0.2
			ray.to = spot + Vector3.UP * jets.height
			t.check(c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "no obstacle over the spray")
		for p: Marker3D in c.spawns:
			t.check(jets.safe(p.position), "the opening pad stays dry")
			if layout[1] == 2:
				for spot: Vector3 in jets.pads:
					t.check(p.position.distance_to(spot) < 8 and absf(spot.z) > jets.radius, "near both players, outside the opening lane")
		var art := Art.new()
		c.add_child(art)
		art.dress(c, layout[0], jets.pads, jets.radius, jets.height)
		t.check(art.get_child_count() == 2 and art._jets.instance_count > 0, "two draw batches across all pads")
		c.queue_free()
		await Kit.steps(self, 2)
	for item in [["bell_market", false], ["greenhouse", true]]:
		var other := Maps.make(item[0])
		other.trial_room = item[1]
		add_child(other)
		other.build(true)
		t.check(not other.has_node("RinseSprings"), "no new footprint in the market or story trial")
		other.queue_free()
		await Kit.steps(self, 2)


func _walk(m: DuelMatch, target: Vector3) -> bool:
	var ci: CasterInput = m.inputs[0]
	var f := m.wizard(0).f
	for i in 4 * Engine.physics_ticks_per_second:
		var line := (target - f.torso.global_position).slide(Vector3.UP)
		if line.length() < 0.35:
			ci.move_axis = Vector2.ZERO
			return true
		var dir := line.normalized()
		ci.move_axis = Vector2(dir.dot(ci.cam.flat_right()), dir.dot(ci.cam.flat_forward()))
		await get_tree().physics_frame
	ci.move_axis = Vector2.ZERO
	return false


func test_walk_into_a_jet_to_douse_a_live_robe_and_conduct() -> void:
	var m := Kit.start(self, {"mode": "net", "dedicated": true, "arena": "alchemy_lab", "round_s": 40.0,
		"final_test_at_s": 35.0, "ranked": true, "evaluate_maps": true})
	var jets := m.court.get_node("RinseSprings") as Springs
	var pad := jets.pads[0]
	var f := m.wizard(0).f
	await Kit.steps(self, 60)
	m._fight()
	t.check(await _walk(m, Vector3(pad.x, 0.0, 0.0)), "approach through the clear lane")
	t.check(not SpellPhysics._conducts(f), "still dry off the marked mosaic")
	Cloth.strike(f, f.torso, m.wizard(1).f.torso.global_position, "burn", "fire", 0.0, 0.05)
	t.check(ClothLayer.burning(f), "the robe caught fire")
	t.check(await _walk(m, pad), "walk into the water")
	await Kit.steps(self, 12)
	t.check(not ClothLayer.burning(f) and ClothLayer.soak_k(f) > 0.0, "the real fire front is out and the robe darkens")
	t.check(m.court.matter.read(f.torso).wet > 0.5 and SpellPhysics._conducts(f), "real water conducts after rinsing")
	t.check(not SpellPhysics._conducts(m.wizard(1).f), "a remote opponent stays dry")
	await Kit.close(self, m)


func test_replica_paints_and_drains_the_robe_without_matter_or_terrain_penetration() -> void:
	var m := Kit.start(self, {"mode": "net", "replica": true, "arena": "greenhouse", "local_slot": 1})
	var jets := m.court.get_node("RinseSprings") as Springs
	var pad := jets.pads[0]
	var f := m.wizard(0).f
	Pose.new().freeze(m, 1)
	m._fight()
	var cap := FloorLayer.build(m.court, Rect2(pad.x - 0.4, pad.z - 0.4, 0.8, 0.8), 0.7, false)
	var initial := f.torso.global_position
	f.torso.global_position = pad + Vector3.UP * 1.2
	await Kit.steps(self, 5)
	t.check(ClothLayer.soak_k(f) == 0.0, "raised cover can block a jet")
	cap.queue_free()
	await Kit.steps(self, 5)
	var wet := ClothLayer.soak_k(f)
	t.check(wet > 0.0 and not SpellPhysics._conducts(f), "guest water is visible without authoring hits")
	f.torso.global_position = initial
	await Kit.steps(self, 105)
	t.check(ClothLayer.soak_k(f) < wet, "replica fabric dries after leaving the spray")
	await Kit.close(self, m)
