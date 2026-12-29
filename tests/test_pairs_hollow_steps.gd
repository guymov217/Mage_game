extends "res://tests/root_floor_kit.gd"
const ID := "hollow_steps"
const ORDER := "illusion+levitation"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _float(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var before := f.torso.gravity_scale
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(c.thrown.size()==1 and marks.silent_count==3,"four visible lanes with one projectile")
		if t.check(await until(HZ,func():return marks.has("floated")),"a single lift starts"):
			var q: Dictionary = c.riders[0]
			t.eq(q.ledges.size(),Tuning.i("combo.illusion_levitation.ledges"),"three intangible treads in open air")
			t.check(not is_instance_valid(c.platform),"no physical shelf from a Bolt")
			if task=="gravity":
				c.felt("gravity",f.torso.global_position,0.34,1.0,c.ev.tip)
				t.check(c.riders.is_empty() and marks.has("dropped"),"gravity removes only the real float")
			elif task=="light":
				c.lit_segment(f.torso.global_position,f.torso.global_position+UP,0.1,f)
				t.check(c.opened and c.riders.size()==1,"light clears the images without a second control")
			elif task=="retire":
				c.retire()
				t.check(c.riders.is_empty(),"release the vertical controller")
			else:
				await Kit.steps(self,HZ/3)
				t.check(f.torso.global_position.y>q.start.y+0.05,"actual upward travel")
			await Kit.steps(self,HZ*2)
			t.check(f.torso.gravity_scale==before and hits.size()==1,"no persistent gravity edit or extra strike")
	await Kit.close(self,m)


func test_false_steps_have_no_solid_bodies() -> void:
	await _float("lift")


func test_gravity_releases_the_rider() -> void:
	await _float("gravity")


func test_light_removes_only_the_fake_steps() -> void:
	await _float("light")


func test_retire_during_a_float() -> void:
	await _float("retire")


func test_raise_places_only_one_real_platform() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.74,5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.52)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		if t.check(await until(HZ,func():return is_instance_valid(c.platform)),"one free centre"):
			var slab: StaticBody3D = c.platform
			t.check(slab.collision_layer==VoxelPart.LAYER_WORLD and slab.get_child_count()==1,"one physical tread")
			t.check(not c.sees(c.spot+UP*0.48,c.spot-UP*0.4),"the centre blocks a ray")
			c.retire()
			await Kit.steps(self,2)
			t.check(not is_instance_valid(slab),"clean the collider on exit")
	await Kit.close(self,m)


func test_a_burst_has_one_live_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		t.check(c.thrown.size()==1 and c.pictures.size()==3,"one live body and three ghosts")
		await Kit.steps(self,HZ)
		t.eq(hits.size(),1,"the copies pass through")
	await Kit.close(self,m)


func test_light_on_the_far_side_of_new_cover_leaves_the_ledge_hidden() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("floated")) and not c.riders.is_empty() and not c.riders[0].ledges.is_empty(),"a paid lift with a visible step"):
			var at: Vector3 = c.riders[0].ledges[0].at
			var roof := StaticBody3D.new()
			roof.collision_layer = VoxelPart.LAYER_WORLD
			var slab := BoxShape3D.new()
			slab.size = Vector3(0.91,0.08,0.91)
			var block := CollisionShape3D.new()
			block.shape = slab
			roof.add_child(block)
			m.court.add_child(roof)
			roof.global_position = at+UP*0.31
			await Kit.steps(self,1)
			var above := at+UP*0.56
			c.felt("light",above,0.19,0.0,above)
			t.check(not c.opened and not marks.has("revealed"),"the screen blocked the reveal")
			c.felt("light",at,0.19,0.0,at)
			t.check(c.opened and marks.has("revealed"),"direct light reached the false step")
	await Kit.close(self,m)
