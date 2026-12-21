extends Node
## Exercise Jolt with both the trial and the actual scenic pass. The round
## outer lip must not be a hidden square. Broken flags expose shallow stone.
const Roof := preload("res://scripts/ordan/maps/observatory.gd")
const Life := preload("res://scripts/ordan/hub/academy_life.gd")
var t


func _open(drawn: bool) -> Roof:
	var room := Roof.new()
	add_child(room)
	room.build(not drawn)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return room


func _close(room: Roof) -> void:
	room.queue_free()
	await get_tree().process_frame
	Physique.forced = ""
	Breakable.quiet = false


func _ray(room: Roof, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from,to,VoxelPart.LAYER_WORLD)
	return room.get_world_3d().direct_space_state.intersect_ray(q)


func test_lane_clear_at_each_height_and_safe_cover_off_axis() -> void:
	var room := await _open(false)
	t.eq(String(room.name),"Observatory","trial identifier")
	t.check(room.trial_room and room.spawns.size() == 2,"two sight markers")
	var mage: Node3D = room.spawns[0]
	t.check(mage.position == Vector3.LEFT*6.0 and mage.basis.z.is_equal_approx(Vector3.RIGHT),"starts facing east")
	t.eq(room.spawns[1].position,Vector3.RIGHT*6.0,"twelve metre pairing")
	t.check(room.columns.size()==4 and room.low_walls.size()==4 and room.instruments.size()==2,"flanking cover")
	for z: float in [-4.2,-2.6,0.,2.6,4.2]:
		for y: float in [0.07,1.2,3.5,7.0]:
			var from := Vector3(-6,y,z)
			var to := Vector3(7,y,z)
			t.check(_ray(room,from,to).is_empty(),"unobstructed combat lane at "+str(from))
			t.check(_ray(room,mage.position+Vector3.UP*1.25,to).is_empty(),"sightline to "+str(to))
	for shard: Vector3 in [Vector3(-0.4,1.4,-1.65),Vector3(1.3,1.4,1.65)]:
		var near := false
		for n in get_tree().get_nodes_in_group("lights"):
			if n is OmniLight3D and n.visible and n.global_position.distance_to(shard) <= 6.0:
				near = true
		t.check(near,"Mirror Shard can glint in the brazier light")
	t.check(room.safe_return(Vector3.ZERO) and not room.safe_return(room.columns[0].position),"cover is real")
	t.check(not room.safe_return(Vector3(10,0,10)),"open corners are unsafe")
	await _close(room)


func test_roof_lip_has_no_hidden_floor_or_bottomless_craters() -> void:
	var room := await _open(false)
	var slab := _ray(room,Vector3(1,1,1),Vector3(1,-1,1))
	if t.check(slab.get("collider") is Breakable,"central slab is breakable"):
		(slab.collider as Breakable).away()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var core := _ray(room,Vector3(1,1,1),Vector3(1,-1,1))
		t.check(not core.is_empty() and is_equal_approx(core.position.y,-Tuning.f("floor.tile_t_m")),"shallow foundation remains")
	for i in 48:
		var direction := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+0.13)/48.)
		var rim := direction*(room.radius-0.20)
		var drop := direction*(room.radius+0.17)
		var hit := _ray(room,rim+Vector3.UP,rim-Vector3.UP)
		t.check(not hit.is_empty() and absf(hit.position.y) < 0.005,"walkable rim sector %d" % i)
		t.check(_ray(room,drop+Vector3.UP,drop-Vector3.UP*4.).is_empty(),"fall edge sector %d" % i)
	await _close(room)


func test_instruments_move_and_scenery_does_not_block_the_boss() -> void:
	var room := await _open(true)
	var view: Variant = room.terrace
	if t.check(view != null and view._wheels.size() >= 4,"three meridians and a lens"):
		var wheel: Node3D = view._wheels.back()[0]
		var start := wheel.basis
		view._process(0.5)
		t.check(not wheel.basis.is_equal_approx(start),"clockwork turns")
		t.check(view._fires.size() == room.columns.size(),"one visible flame per brazier")
		t.check(_ray(room,Vector3(-6,1,0),Vector3(4,7,0)).is_empty(),"no collision from decoration")
	await _close(room)


func test_tutor_route_is_open_and_graduation_lights_the_court() -> void:
	var hub := AcademyHub.new()
	add_child(hub)
	hub.build(false)
	var cam := Camera3D.new()
	hub.add_child(cam)
	cam.position = Vector3(0,1.7,0)
	cam.current = true
	var life := Life.new()
	hub.add_child(life)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	q.shape = sphere
	q.transform.origin = cam.position-Vector3.UP*0.58
	q.motion = Vector3(3.65,0,-9.55)
	q.collision_mask = VoxelPart.LAYER_WORLD
	var space := hub.get_world_3d().direct_space_state
	t.check(space.cast_motion(q)[0] > 0.999,"open walk to telescope from arrival")
	var ray := PhysicsRayQueryParameters3D.create(q.transform.origin+q.motion, Life.STARGAZER+Vector3.UP*1.33,VoxelPart.LAYER_WORLD)
	t.check(space.intersect_ray(ray).is_empty(),"clear line of sight to tutor")
	for stage in [0,1,2,3,2]:
		life.set_story_stage(stage)
		life._process(0.12)
		var idx: int = life._sky_club.keys()[0]
		var person: Node3D = life._people[idx][0]
		t.check(person.visible and person.position == Life.STARGAZER,"tutor available at stage %d"%stage)
		t.eq(life._planetarium.visible,stage==3,"the orrery only appears after chapter three")
		if stage == 3:
			t.check(life._planetarium.multimesh.visible_instance_count>100,"mechanism populated")
	hub.queue_free()
	await get_tree().process_frame
	Physique.forced = ""
	Breakable.quiet = false
