extends "res://tests/root_floor_kit.gd"
const ID := "feather_clock"
const ORDER := "time+levitation"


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


func _light_case(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var before := f.torso.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("feather") and not hits.is_empty()),"pressure into reduced weight"):
			t.check(f.has_meta(&"feather_cast") and not m.wizard(0).f.has_meta(&"feather_cast"),"only the true rival")
			match task:
				"leave":
					f.teleport(foot_of(f)+Vector3.RIGHT*3.52,true)
					await Kit.steps(self,4)
					t.check(c.clockwork.speed(f)==1.0 and f.has_meta(&"feather_cast"),"light outside the time pocket")
					await Kit.steps(self,HZ)
					t.check(not f.has_meta(&"feather_cast"),"short tail expires")
				"heavy":
					c.felt("gravity",f.torso.global_position,0.37,1.0,c.ev.tip)
					await Kit.steps(self,4)
					t.check(not f.has_meta(&"feather_cast") and c.clockwork.speed(f)<1.0,"grounded with the clock still running")
				"pop":
					c.felt("chaos",f.torso.global_position,0.37,1.0,c.ev.tip)
					t.check(notes.has("popped") and not f.has_meta(&"feather_cast"),"clock and weight released together")
				"retire":
					c.retire()
					t.check(not f.has_meta(&"feather_cast") and not c.is_in_group(&"feather_fields"),"unregister the owner and flight hook")
				_:
					t.eq(c.fall_rate(f.torso.global_position),1.0,"bolt does not create an invisible wall")
			await Kit.steps(self,2*HZ)
			t.check(f.torso.gravity_scale==before and hits.size()==1,"ordinary gravity was never edited, no replay")
	await Kit.close(self,m)


func test_lingers_after_exit() -> void:
	await _light_case("leave")


func test_gravity_only_cancels_the_payload() -> void:
	await _light_case("heavy")


func test_chaos_pops_both() -> void:
	await _light_case("pop")


func test_retire_restores_every_owner() -> void:
	await _light_case("retire")


func test_bolt_uses_body_only() -> void:
	await _light_case("body")


func test_a_beam_flattens_the_flight_corridor_only() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		if t.check(await until(HZ,func():return c.pockets.size()>0),"an actual time lane"):
			var mid: Vector3 = c.pockets[0].a
			t.eq(c.fall_rate(mid),Tuning.f("combo.time_levitation.gravity_mult"),"shot weight reduced in the field")
			t.eq(c.fall_rate(mid+UP*6.0),1.0,"normal weight above")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
