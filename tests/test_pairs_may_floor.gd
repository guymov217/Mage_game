extends "res://tests/root_floor_kit.gd"
const ID := "may_floor"
const ORDER := "nature+illusion"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _plant_bed(m: DuelMatch, approach := false) -> Node:
	var target: Vector3 = m.wizard(1).f.torso.global_position
	if approach:
		# Hit bare ground for the approach, so the initial Bolt cannot
		# knock the visitor down or grant immunity just before the grip.
		target = foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.38)
	var c := await cast_pair(m,BOOK[ID],"bolt",target)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if t.check(await until(HZ,func():return notes.has("bloom")),"the real line completed on soil"):
		return c
	return null


func test_still_flowers_hide_exactly_one_coil() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var c := await _plant_bed(m)
	if is_instance_valid(c):
		var a: Vector3 = c.garden.root
		var flowers: Array = c.garden.points
		t.check(flowers.size()>5 and flowers.count(a)==1 and not c.garden.shown,"one root among silent pictures")
		var art := []
		c.paint(art)
		t.check(art.size()>=7*flowers.size(),"voxel flowers, stems and leaves")
		await Kit.steps(self,4)
		t.check(c.garden.root.is_equal_approx(a) and not c.garden.shown,"no moving trap")
	await Kit.close(self,m)


func test_light_exposes_the_real_stem_without_moving_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.11,5.0)
	var c := await _plant_bed(m)
	if is_instance_valid(c):
		var a: Vector3 = c.garden.root
		var decoy: Vector3 = c.garden.points.front()+Vector3.UP*0.15
		c.lit_segment(decoy,decoy,0.14,null)
		t.check(c.garden.shown and c.told.revealed==a and c.garden.root==a,"Light reveals the one seeded point")
	await Kit.close(self,m)


func test_burning_a_petal_removes_the_coil() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var c := await _plant_bed(m)
	if is_instance_valid(c):
		var flower: Vector3 = c.garden.points.back()+Vector3.UP*0.11
		c.flame(flower,0.21)
		t.check(c.garden.is_empty() and c.told.has("burnt") and not c.told.has("ankle"),"no grip remains under burnt flowers")
	await Kit.close(self,m)


func _enter_coil(c: Node, f: Fighter, point: Vector3) -> void:
	var marks: Dictionary = c.told
	var ready: float = c.garden.ready
	var poised := await until(HZ, func(): return is_instance_valid(c) and c.age >= ready)
	print("COIL_APPROACH root=", point, " ready=", ready, " poised=", poised, " visitor=", foot_of(f), " guard=", Knockback.guarded(f), " state=", f.state, " marks=", marks.keys())
	if not t.check(poised and is_instance_valid(c) and not c.garden.is_empty() and c.garden.root == point and c.flat_gap(f, point) > float(c.cfg.coil_m), "the same paid coil is live before entry"):
		return
	t.check(not marks.has("thorn") and not marks.has("ankle") and not marks.has("resisted") and f.state == "stand" and not Knockback.guarded(f), "an unguarded entrant, untouched by the planting blow")
	_arc_stance(f, point)


func test_a_step_into_the_seeded_spot_can_catch_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.02,5.0)
	var f := m.wizard(1).f
	var c := await _plant_bed(m,true)
	if is_instance_valid(c):
		var point: Vector3 = c.garden.root
		var marks: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		await _enter_coil(c, f, point)
		if t.check(await until(HZ,func():return marks.has("ankle")),"step on the real coil after arming"):
			t.check(c.garden.is_empty() and is_instance_valid(c.chain) and c.chain.f==f,"bed spent on one ankle")
			t.check(c.chain.span<=float(c.cfg.hold_s) and hits.is_empty(),"no damage tick or long lock")
			c.blade(point+Vector3.LEFT,point+Vector3.RIGHT,0.22)
			t.check(c.chain.done,"a blade frees the foot")
	await Kit.close(self,m)


func test_a_far_foe_is_not_pulled_back_into_the_carpet() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var f := m.wizard(1).f
	var c := await _plant_bed(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		f.teleport(c.garden.root+Vector3.BACK*2.49,true)
		await Kit.steps(self,HZ)
		t.check(not marks.has("ankle") and not marks.has("resisted"),"the trap did not chase its victim")
	await Kit.close(self,m)


func test_line_can_be_severed_before_it_grows_flowers() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.17,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.races.is_empty(),"root still travelling"):
		var q: Dictionary = c.races.front()
		var marks: Dictionary = c.told
		if t.check(await until(HZ/5,func():return q.road.size()>2),"a cuttable segment"):
			var at: Vector3 = q.road[1]+Vector3.UP*0.057
			c.blade(at+Vector3.LEFT,at+Vector3.RIGHT,0.14)
			await Kit.steps(self,HZ)
			t.check(marks.has("cut") and not marks.has("pressure") and not marks.has("bloom"),"neither thrust nor flower after a cut")
	await Kit.close(self,m)


func test_a_live_root_is_protected_from_fire_and_blades_behind_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.02,5.0)
	var f := m.wizard(1).f
	var c := await _plant_bed(m,true)
	if is_instance_valid(c):
		var point: Vector3 = c.garden.root
		var marks: Dictionary = c.told
		await _enter_coil(c, f, point)
		if t.check(await until(HZ,func():return marks.has("ankle")),"the paid root grips a real ankle"):
			var coil: Vector3 = c.chain.anchor+UP*0.11
			var screen := StaticBody3D.new()
			screen.collision_layer = VoxelPart.LAYER_WORLD
			var slab := BoxShape3D.new()
			slab.size = Vector3(1.33,1.09,0.08)
			var shape := CollisionShape3D.new()
			shape.shape = slab
			screen.add_child(shape)
			m.court.add_child(screen)
			screen.global_position = coil+Vector3.BACK*0.59
			await Kit.steps(self,1)
			var far := coil+Vector3.BACK*0.89
			c.blade(far+Vector3.LEFT,far+Vector3.RIGHT,0.62)
			t.check(not c.chain.done,"steel cannot sever through stone")
			c.flame(far,0.58)
			t.check(not c.chain.done and not c.chain.burning,"fire cannot burn through stone")
			c.flame(coil,0.09)
			t.check(c.chain.burning,"direct fire starts the burn")
			c.blade(coil,coil,0.06)
			t.check(c.chain.done,"a point contact on the near side frees the ankle")
	await Kit.close(self,m)
