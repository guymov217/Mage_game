extends "res://tests/root_floor_kit.gd"
const ID := "static_drift"
const ORDER := "lightning+levitation"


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


func _float(case_: String) -> void:
	var m: DuelMatch = await lab_match(BOOK[ID]) if case_=="rod" else await duel()
	if case_=="rod":
		await lane(m,5.0,2.6)
	else:
		await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	me.set_armor_pieces([])
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var form := "raise" if case_=="rod" else "bolt"
	var y := f.torso.global_position.y
	var at := f.torso.global_position
	if case_=="rod":
		at.y = 0.0
		at -= Vector3(1.0,0,0.5)
	var c := await cast_pair(m,BOOK[ID],form,at)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("floating")),"a real arc starts weightlessness"):
			if case_ in ["earth","gravity"]:
				c.felt(case_,f.torso.global_position,0.47,1.0,c.ev.tip)
				t.check(notes.get("released")==case_ and c.drifters.is_empty(),"the opponent removes the pull without a second control")
			elif case_=="rod":
				t.check(await until(HZ,func():return notes.has("iron")) and notes.has("post") and notes.iron==notes.post+Vector3.UP*1.05,"the paid post is a grounded destination")
				t.check(await until(HZ,func():return notes.has("jolt")),"touching the actual rod has a second cost")
			else:
				t.check(await until(HZ,func():return f.torso.global_position.y>y+0.15),"a free body actually lifts off the ground")
				t.check(not notes.has("jolt"),"no extra shock in the open lane")
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==(2 if case_=="rod" else 1),"one entry and at most one contact jolt")
			if is_instance_valid(c):
				t.check(c.drifters.is_empty(),"the body is released on time")
	await Kit.close(self,m)


func test_no_iron_leaves_only_a_float() -> void:
	await _float("clear")


func test_the_raised_post_is_a_real_destination() -> void:
	await _float("rod")


func test_gravity_recovers_the_body() -> void:
	await _float("gravity")


func test_earth_takes_the_charge() -> void:
	await _float("earth")


func test_a_nearby_plated_caster_can_be_the_conductor() -> void:
	var m := await duel()
	await lane(m,3.14,2.6)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	me.set_armor_pieces(["lorica"])
	await Kit.steps(self,9)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("iron")),"visible worn plate supplies the pull"):
			t.check(not c.drifters.is_empty() and is_instance_valid(c.drifters[0].plate) and c.drifters[0].plate.fighter==me,"the caster owns this plate")
			t.check((notes.iron as Vector3).distance_to(me.torso.global_position)<0.84,"the conductor is on the caster")
			me.set_armor_pieces([])
			await Kit.steps(self,3)
			if is_instance_valid(c) and not c.drifters.is_empty():
				t.check(not c.drifters[0].at.is_finite(),"removed plate never pulls")
	await Kit.close(self,m)


func test_only_the_aggressor_gets_the_imbued_return() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
