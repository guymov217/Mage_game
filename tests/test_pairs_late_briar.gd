extends "res://tests/root_floor_kit.gd"
const ID := "late_briar"
const ORDER := "illusion+nature"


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


func _crack(m: DuelMatch) -> Node:
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var marks: Dictionary = c.told
	if t.check(await until(HZ,func():return marks.has("crack")),"grounded after the real strike"):
		return c
	return null


func test_false_roots_rise_early_and_never_hold() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _crack(m)
	if is_instance_valid(c):
		t.check(c.shoots.size()==3 and c.cracks.size()==1 and c.knots.is_empty(),"three early pictures and one waiting crack")
		var art := []
		c.picture(art,0.0)
		t.check(art.size()>32 and hits.size()==1,"actual voxel silhouettes without extra hits")
		await Kit.steps(self,HZ/6)
		t.check(not c.told.has("ankle") and hits.size()==1,"still time to move")
	await Kit.close(self,m)


func test_standing_still_meets_one_late_grip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.02,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _crack(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ankle")),"held by the real root"):
			t.check(notes.has("locked") and c.cracks.is_empty() and c.knots.size()==1 and hits.size()==1,"one grip, no second hit")
			t.check(c.knots[0].span<=float(c.cfg.hold_s),"short shared claim")
			var knot: Node = c.knots[0]
			c.flame(knot.anchor+Vector3.UP*0.08,0.18)
			t.check(knot.burning and knot.left<=float(c.cfg.grip_burn_s),"Fire cuts short an active grip")
	await Kit.close(self,m)


func test_after_the_crack_locks_a_last_step_escapes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var c := await _crack(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("locked")),"visible commitment before the spring"):
			var at: Vector3 = notes.locked
			f.teleport(at+Vector3.BACK*1.58,true)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("clear") and not notes.has("ankle"),"no retarget after the warning")
	await Kit.close(self,m)


func test_the_moving_crack_has_a_speed_limit_and_a_leash() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var c := await _crack(m)
	if is_instance_valid(c):
		var q: Dictionary = c.cracks[f.get_instance_id()]
		var at: Vector3 = q.at
		f.teleport(at+Vector3.BACK*1.17,true)
		await Kit.steps(self,5)
		var travel := at.distance_to(q.at)
		t.check(travel>0.01 and travel<=float(c.cfg.chase_mps)*6.0/HZ+0.08,"the crack moves on soil instead of teleporting")
		f.teleport(at+Vector3.BACK*3.21,true)
		var pos: Vector3 = q.at
		await Kit.steps(self,5)
		t.check(pos.distance_to(q.at)<0.16,"a distant foot is not chased")
	await Kit.close(self,m)


func test_fire_removes_the_real_tip_before_the_eruption() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var c := await _crack(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		c.flame(notes.crack+Vector3.UP*0.08,0.29)
		await Kit.steps(self,HZ)
		t.check(notes.has("burnt") and not notes.has("ankle") and not notes.has("locked"),"no hidden grip after burning")
	await Kit.close(self,m)


func test_light_drops_only_the_three_early_pictures() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.04,5.0)
	var c := await _crack(m)
	if is_instance_valid(c) and t.check(not c.shoots.is_empty(),"a visible false root"):
		var pt: Vector3 = c.shoots.front().at+Vector3.UP*0.25
		c.lit_segment(pt,pt,0.13,null)
		t.check(c.shoots.is_empty() and not c.cracks.is_empty(),"light leaves the moving warning")
		c.retire()
		t.check(c.cracks.is_empty() and c.knots.is_empty(),"no late eruption after teardown")
	await Kit.close(self,m)
