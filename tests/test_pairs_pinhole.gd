extends "res://tests/root_floor_kit.gd"
const ID := "pinhole"
const ORDER := "light+arcane"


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


func _board(m: DuelMatch,kind: String,thickness: float,place: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(thickness,2.86,2.08)
	return Breakable.make(m.court,"ac_column",kind,Vector3(place,0.0,5.0),0.0,shape,Vector3.UP*1.43,[],{},false,1.0)


func _pierce(case_: String) -> void:
	var m := await duel()
	await lane(m,6.71,5.0)
	var f := m.wizard(1).f
	var screen := _board(m,"stone" if case_=="stone" else "wood",0.81 if case_=="thick" else 0.14,1.97)
	if case_=="plug":
		_board(m,"stone",0.19,2.41)
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var a: Vector3 = c.ev.tip
		var axis: Vector3 = c.ev.aim_dir
		await Kit.steps(self,8)
		if case_ in ["stone","thick"]:
			t.check(hits.is_empty() and not notes.has("bored") and screen.whole_shape.shape is BoxShape3D,"thick or hard cover still blocks the ray")
		else:
			t.check(notes.has("bored") and screen.whole_shape.shape is ConcavePolygonShape3D and not screen.broken,"a real gap in an intact body")
			if case_=="plug":
				t.check(hits.is_empty() and not notes.has("through"),"a second object in the line still stops the ray")
			else:
				t.check(hits.size()==1 and notes.has("through"),"the actual wound is beyond the opening")
				if is_instance_valid(c):
					c.retire()
				var center := a+axis*((1.97-a.x)/axis.x)
				var side := Vector3.FORWARD*0.33
				var empty := PhysicsRayQueryParameters3D.create(center-axis*0.47,center+axis*0.47,VoxelPart.LAYER_WORLD)
				var full := PhysicsRayQueryParameters3D.create(center-axis*0.47+side,center+axis*0.47+side,VoxelPart.LAYER_WORLD)
				var world := m.court.get_world_3d().direct_space_state
				t.check(world.intersect_ray(empty).is_empty(),"a new unrelated ray fits the opening after retirement")
				t.check(world.intersect_ray(full).get("collider")==screen,"the same board remains beside the hole")
	await Kit.close(self,m)


func test_open_a_firing_slot_in_a_real_board() -> void:
	await _pierce("thin")


func test_steel_or_stone_is_not_a_free_pass() -> void:
	await _pierce("stone")


func test_a_bolt_cannot_bore_deep_timber_in_one_contact() -> void:
	await _pierce("thick")


func test_separate_cover_behind_the_board_still_blocks_the_ray() -> void:
	await _pierce("plug")


func test_a_grazing_angle_does_not_make_a_giant_slot() -> void:
	var m := await duel()
	await lane(m,5.9,5.0)
	var screen := _board(m,"wood",0.17,1.4)
	var kit := preload("res://scripts/duel/pairs/thin_bore.gd")
	var dir := Vector3(0.18,0.0,-0.982).normalized()
	var entry := screen.whole_shape.global_position-Vector3.RIGHT*0.085
	t.check(not kit.cut(screen,entry,dir,0.064) and screen.whole_shape.shape is BoxShape3D,"through-depth measured along actual incidence")
	await Kit.close(self,m)


func test_the_imbued_ray_cannot_reach_a_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_compound_board_does_not_report_a_false_firing_slot() -> void:
	var m := await duel()
	await lane(m,6.71,5.0)
	var f := m.wizard(1).f
	var screen := _board(m,"wood",0.14,1.97)
	var liner := CollisionShape3D.new()
	var plate := BoxShape3D.new()
	plate.size = Vector3(0.04,2.86,2.08)
	liner.shape = plate
	liner.position = screen.whole_shape.position+Vector3.RIGHT*0.10
	screen.add_child(liner)
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,8)
		t.check(screen.get_shape_owners().size()==2 and notes.has("stopped"),"the strike reached the two-layer board")
		t.check(not notes.has("bored") and screen.whole_shape.shape is BoxShape3D and not screen.whole_shape.has_meta(&"ord_pinhole"),"no false hole in the panel")
		t.check(not notes.has("through") and hits.is_empty(),"no contact behind intact layers")
	await Kit.close(self,m)
