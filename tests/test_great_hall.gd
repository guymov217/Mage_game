extends "res://tests/duel_a_kit.gd"
const Hall := preload("res://scripts/ordan/maps/great_hall.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")


func _hall() -> Courtyard:
	var c := Hall.new()
	add_child(c)
	c.build_seed = 2708
	c.build(true)
	return c


func _ray(c: Courtyard, a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,VoxelPart.LAYER_WORLD)
	return c.get_world_3d().direct_space_state.intersect_ray(query)


## Recreate the unsupported, slow recovery beside the high back wall.
## Deliberately use the same altitude over the oak and in the open lane.
func test_unsupported_ward_rise_leaves_gallery_and_spell_flights_alone() -> void:
	var c := _hall() as Hall
	c.spawn_duelists([LookData.default_look(),Hall.rector_look()])
	c.play()
	await frames(3)
	await get_tree().physics_frame
	var f: Fighter = c.wizards[1].f
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var edge := Hall.HALF_Z - 0.5 * f.torso_y
	var overdue := Tuning.f("knockback.flight_s") + dt
	f.fall(0.0,true)
	f.on_ground = false
	f.air_time = overdue
	f.teleport(Vector3(0.5,Hall.GALLERY_Y,edge),true)
	t.check(not c._free_rise(f,dt),"oak under the wizard still supports a rise")
	f.teleport(Vector3(8.0,Hall.GALLERY_Y,0.0),true)
	t.check(not c._free_rise(f,dt),"open air in the middle is not the ward")
	f.teleport(Vector3(8.0,Hall.GALLERY_Y,edge),true)
	var at := f.torso.global_position
	f.air_time = dt
	t.check(not c._free_rise(f,dt),"a fresh fall is left alone")
	f.air_time = overdue
	var fid := f.get_instance_id()
	c.knock.flights[fid] = {"f":f}
	t.check(not c._free_rise(f,dt),"a tracked throw is still in flight")
	c.knock.flights.erase(fid)
	for id: String in ["floating","hung"]:
		RuneTrap._status[fid] = {id:RuneTrap.clock()+1.0}
		t.check(not c._free_rise(f,dt),"a rune still holds him %s"%id)
	RuneTrap._status.erase(fid)
	t.check(c._free_rise(f,dt),"the expired, unsupported rise waits for separation")
	t.eq(f.torso.global_position,at,"no teleport")
	t.check(f.down_timer > dt and f.state == "down","no rise motor against the wall")
	f.down_timer = 0.0
	t.check(not c._free_rise(f,dt),"cannot repeatedly extend the same fall")
	f.down_timer = Tuning.f("knockback.rise_wait_s")
	await frames(5)
	t.check(Knockback.com_velocity(f).z < 0.0,"the push is into the hall")
	await frames(120)
	t.check(f.torso.global_position.y < Hall.GALLERY_Y,"the body descends into the lane")
	done(c)
	await frames(3)


func test_exam_rebuild_routes_and_gallery() -> void:
	var c := _hall()
	await frames(3)
	var layout := Arenas.layout(c)
	t.eq(c.spawns.size(),2,"two seats only")
	t.eq(c.spawns[0].position,Vector3(-6,0,0),"student")
	t.eq(c.spawns[1].position,Vector3(6,0,0),"Rector")
	t.eq(c.columns.size(),6,"three mirrored pairs")
	for p: Breakable in c.columns:
		t.check(p.topples and p.solid_rubble,"standard falling marble shafts")
	for z: float in [0.0,-3.0,3.0,-5.25,5.25,-8.0,8.0]:
		t.check(_ray(c,Vector3(-8,1.7,z),Vector3(8,1.7,z)).is_empty(),"open route %s"%z)
	t.check(c.structure.graph.validate().is_empty(),"every tile and gallery supported")
	for side: float in [-1.0,1.0]:
		var centre := Vector3(0.5,0,8.37*side)
		var hit := _ray(c,centre+Vector3.UP*5.0,centre)
		var oak := hit.get("collider") as Breakable
		if t.check(oak != null and oak.model == Hall.BOARD and oak.kind == "wood","solid oak deck"):
			t.check(absf(hit.position.y-Hall.GALLERY_Y)<0.005,"walkable top")
			var pair: PackedInt32Array = c.structure.graph.rests_on[oak.node]
			if t.check(pair.size()==2,"bridges two joists"):
				(c.structure.blocks[pair[0]] as Breakable).away()
				t.eq(c.structure.state[oak.node],Structure.SLEEP,"remaining beam holds")
				(c.structure.blocks[pair[1]] as Breakable).away()
				t.eq(c.structure.state[oak.node],Structure.CREAK,"loss of both starts collapse")
	done(c)
	await frames(3)
	c = _hall()
	t.eq(Arenas.layout(c),layout,"next round restores identical architecture")
	c.spawn_duelists([LookData.default_look(),Hall.rector_look()])
	c.play()
	var bot := DuelBot.attach(c,c.wizards[1],2,c.build_seed)
	t.check(bot.wizard == c.wizards[1] and bot.wizard.look.face == "old_fine","Rector takes second seat")
	t.check(c.caster != null and bot.caster != c.casting,"independent wizard inputs")
	done(c)
	await frames(3)
