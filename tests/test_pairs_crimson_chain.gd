extends "res://tests/conductor_kit.gd"
const ID := "crimson_chain"
const ORDER := "lightning+blood"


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


func _circuit(case_: String) -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var first := m.wizard(2).f
	var other := m.wizard(3).f
	var friend := m.wizard(1).f
	var one := gravity_hits(m,first,ORDER)
	var two := gravity_hits(m,other,ORDER)
	var team := gravity_hits(m,friend,ORDER)
	var debt: float = m.casters[0].pool.blood_debt_total
	if case_=="seal":
		for p: VoxelPart in first.parts:
			if is_instance_valid(p):
				p.set_meta(&"char_until",VoxelPart.clock()+9.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",first.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(is_equal_approx(m.casters[0].pool.blood_debt_total,debt),"blood as payload is not a second casting debt")
		if case_=="seal":
			Matter.current.wet_part(other.torso,0.92)
			await Kit.steps(self,HZ/2)
			t.check(one.size()==1 and two.is_empty() and not notes.has("cut"),"a sealed entry carries no further charge")
		elif t.check(await until(HZ,func():return notes.has("wet_part")),"the actual burn split a dry entry"):
			var p: VoxelPart = notes.wet_part
			t.check(one.size()==1 and p.fighter==first and p.bleed>0.0 and float(Matter.current.read(p).wet)>0.05,"the struck tissue is wet and open")
			if case_!="dry":
				Matter.current.wet_part(other.torso,0.92)
			Matter.current.wet_part(friend.torso,1.0)
			if case_ in ["life","earth"]:
				c.felt(case_,p.global_position,0.32,1.0,c.ev.tip)
			elif case_=="close":
				p.bleed = 0.0
				p.artery = 0.0
			await Kit.steps(self,HZ/2)
			t.check(team.is_empty() and one.size()==1,"no friendly or repeated impact")
			if case_=="both":
				if t.check(two.size()==1 and notes.has("linked"),"a later conductor takes one real link"):
					var h: HitEvent = two[0].h
					t.check(h.get_meta(&"current_link",false) and h.momentum()<one[0].h.momentum(),"the real link uses the smaller share")
			else:
				t.check(two.is_empty() and not notes.has("linked"),"an absent conductor or broken link prevents the second hit")
				if case_ in ["life","close"]:
					t.check(p.bleed<=0.001 and notes.has("closed"),"closing the wound turns off the relay")
	await Kit.close(self,m)


func test_a_wet_second_body_follows_a_real_dry_entry() -> void:
	await _circuit("both")


func test_no_reverse_free_jump_to_a_dry_target() -> void:
	await _circuit("dry")


func test_life_cleanses_before_the_second_hop() -> void:
	await _circuit("life")


func test_earth_grounds_the_branch() -> void:
	await _circuit("earth")


func test_an_existing_hot_seal_stops_the_relay() -> void:
	await _circuit("seal")


func test_a_naturally_closed_wound_stops_the_relay() -> void:
	await _circuit("close")
