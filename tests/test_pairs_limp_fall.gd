extends "res://tests/root_floor_kit.gd"
const ID := "limp_fall"
const ORDER := "lightning+space"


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


func _drop_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mouth") and not hits.is_empty()),"entry arc opens the route"):
			var at: Vector3 = notes.mouth
			t.check(hits.size()==1 and hits[0].h.school=="lightning" and hits[0].h.charge_e>0.0,"charge opens a single real wound")
			if case_=="space":
				c.arcane(at+Vector3.UP*Tuning.f("space.drop_height_m"),0.52)
			elif case_=="earth":
				c.felt("earth",at,0.58,1.0,c.ev.tip)
			elif case_=="step":
				f.teleport(at+Vector3.LEFT*1.87,true)
			if case_ in ["space","earth","step"]:
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("passed"),"an early counter stops only the fall")
				t.check(notes.has({"space":"sealed","earth":"grounded","step":"escaped"}[case_]),"the actual counter was recorded")
			elif t.check(await until(HZ,func():return notes.has("limp")),"the already charged body went through"):
				t.check(f.has_meta(&"floor_door_cast") and f.torso.global_position.y-at.y>2.12,"actual body over its old position")
				if case_=="late":
					c.felt("earth",at,0.65,1.0,c.ev.tip)
				if case_=="clear":
					c.retire()
					t.check(not f.has_meta(&"floor_door_cast") and not notes.has("landing"),"retirement releases the body immediately")
				elif t.check(await until(2*HZ,func():return notes.has("landing") and hits.size()==2),"exactly one mass-driven landing"):
					t.check(hits[1].h.velocity.y<0.0 and hits[1].h.school=="space","the second wound is an actual falling impact")
					if case_=="late":
						t.check(notes.has("earthed") and not notes.has("crumpled") and not notes.has("earth_jolt"),"grounding while airborne softens the landing")
					else:
						t.check(notes.has("crumpled"),"a charged fall spends its single recovery")
			t.check(not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"),"no stale passage")
	await Kit.close(self,m)


func test_limp_body_then_landing() -> void:
	await _drop_case("drop")


func test_earth_at_the_feet_before_crossing() -> void:
	await _drop_case("earth")


func test_arcane_at_the_upper_mouth() -> void:
	await _drop_case("space")


func test_stepping_out_keeps_only_the_burn() -> void:
	await _drop_case("step")


func test_earth_while_airborne_softens_impact() -> void:
	await _drop_case("late")


func test_end_the_spell_in_flight() -> void:
	await _drop_case("clear")


func test_the_returning_charge_keeps_the_actual_attacker() -> void:
	await windy_beast(ID,true)
	await windy_beast(ID,false)
