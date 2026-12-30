extends "res://tests/root_floor_kit.gd"
const ID := "spotlight_exit"
const ORDER := "light+space"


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


func _fixture(m: DuelMatch, at: Vector3, power: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "ReadingLantern"
	light.light_energy = power
	m.court.add_child(light)
	light.global_position = at
	return light


func _prism(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var center := foot_of(f)
	var end := center+Vector3.LEFT*3.12
	var lamp := _fixture(m,end+Vector3.UP*1.66,12.0)
	_fixture(m,center+Vector3.LEFT*1.81+Vector3.UP*1.45,6.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("chosen") and not hits.is_empty()),"needle paid before the door"):
			var at: Vector3 = notes.chosen
			t.check((at-end).slide(Vector3.UP).length()<0.16 and hits.size()==1 and hits[0].h.school=="light","brightest clear fixture beats a closer dim lamp")
			if case_=="arcane":
				c.arcane(at+Vector3.UP*c.waiting[0].h,0.42)
			elif case_=="shadow":
				c.shade(lamp.global_position,0.55)
			elif case_=="snuff":
				lamp.visible = false
			elif case_=="outside":
				var at_lamp := lamp.global_position
				lamp.reparent(m.court.get_parent())
				lamp.global_position = at_lamp
				t.check(lamp.is_visible_in_tree() and not m.court.is_ancestor_of(lamp),"the same bright lamp left this yard")
			elif case_=="step":
				# Leave the actual announced mouth, not the stance before the draw.
				var entry: Vector3 = c.waiting[0].at
				f.teleport(entry+Vector3.LEFT*1.95,true)
				t.check(c.flat_gap(f,entry)>float(c.cfg.mouth_m),"clear of the announced mouth before transfer")
			elif case_=="retire":
				c.retire()
			if case_=="travel":
				if t.check(await until(HZ,func():return notes.has("passed")),"single legal trip"):
					t.check((f.torso.global_position-at).slide(Vector3.UP).length()<0.42 and f.has_meta(&"paired_light_reveal"),"the real luminous enemy exits at the chosen lamp")
					t.check(await until(2*HZ,func():return notes.has("landing") and hits.size()==2),"one real fall wound")
					t.check(hits[1].h.school=="space" and hits[1].h.velocity.y<0.0,"downward damage draws from the same budget")
			else:
				await Kit.steps(self,HZ)
				t.check(not notes.has("passed") and hits.size()==1,"counter keeps the original needle and cancels the fall")
				if case_!="retire":
					t.check(notes.has({"arcane":"sealed","shadow":"snuffed","snuff":"snuffed","outside":"snuffed","step":"escaped"}[case_]),"the expected counter was observed")
			await Kit.steps(self,HZ)
			t.check(not f.has_meta(&"paired_light_reveal") and not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"),"all owners released")
	if case_=="outside" and is_instance_valid(lamp):
		lamp.queue_free()
	await Kit.close(self,m)


func test_brightest_visible_fixture_receives_the_body() -> void:
	await _prism("travel")


func test_arcane_closes_the_announced_exit() -> void:
	await _prism("arcane")


func test_shadow_over_the_lamp_ends_transfer() -> void:
	await _prism("shadow")


func test_doused_lamp_cannot_be_retargeted() -> void:
	await _prism("snuff")


func test_step_past_the_opening() -> void:
	await _prism("step")


func test_retire_does_not_complete_a_trip() -> void:
	await _prism("retire")


func test_a_lamp_moved_to_another_yard_cannot_receive_the_victim() -> void:
	await _prism("outside")
