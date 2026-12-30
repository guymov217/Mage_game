extends "res://tests/root_floor_kit.gd"
const ID := "snap_well"
const ORDER := "arcane+gravity"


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


func _hook(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.72,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("well")),"the real blow owns a fixed well"):
			var at: Vector3 = notes.well
			var foot := Vector3(at.x,0.0,at.z)
			f.teleport(foot+Vector3.BACK*1.53,true)
			await Kit.steps(self,HZ/5)
			t.check(not notes.has("snap"),"the purple curl gives a warning")
			match case_:
				"space","levitation":
					c.felt(case_,at,0.49,1.0,c.ev.tip)
				"range":
					f.teleport(foot+Vector3.FORWARD*5.71,true)
				"control":
					t.check(RuneTrap.claim_control(f,1.27),"the earlier control is reserved")
				"cancel":
					c.retire()
			if case_=="turn":
				if t.check(await until(HZ,func():return notes.has("snap")),"a displaced body is pulled toward the well"):
					t.check(notes.snap.z< -0.76,"radial response to a sideways step")
					t.check(foot_of(f).distance_to(foot)>0.84,"no forced reset to the old position")
					await Kit.steps(self,4)
					t.check(f.torso.linear_velocity.z< -0.12,"the actual torso moves")
			await Kit.steps(self,2*HZ)
			if case_!="turn":
				t.check(not notes.has("snap"),"the counter removed the return")
			t.eq(hits.size(),1,"no second injury from the well")
			t.check(not f.has_meta(&"ord_snap_well"),"the last pull lets go")
	await Kit.close(self,m)


func test_lane_change_turns_the_return_vector() -> void:
	await _hook("turn")


func test_space_removes_the_anchor() -> void:
	await _hook("space")


func test_levitation_frees_the_victim() -> void:
	await _hook("levitation")


func test_running_out_of_range_beats_the_clock() -> void:
	await _hook("range")


func test_control_cannot_be_reclaimed() -> void:
	await _hook("control")


func test_retirement_stops_the_vortex() -> void:
	await _hook("cancel")
