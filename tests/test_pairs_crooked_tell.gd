extends "res://tests/mirror_draw_kit.gd"
const ID := "crooked_tell"
const ORDER := "chaos+illusion"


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


func test_all_body_cards_are_playable_and_the_tell_always_lies() -> void:
	audit_palette(ORDER)
	t.check("animation" not in MirrorPool.pool(Pairs.table(),"bolt",true,false),"no stockless prop")


func test_a_real_missile_reveals_only_on_a_landed_body() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane")})
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_mirror(c,ORDER)
		var notes: Dictionary = c.told
		t.check(notes.mask!="arcane" and not c.revealed and is_equal_approx(notes.confidence,1.0),"certain but false")
		t.check(await until(HZ,func():return notes.has("true_color")),"real contact reveals")
		t.check(notes.true_color=="arcane" and hits.size()==1,"one native hit with original receipt")
	await Kit.close(self,m)


func test_nova_observers_do_not_all_get_the_same_lie() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane",true,"nova")})
	await lane(m,2.14,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var choices := {}
		for seat in 8:
			var school: String = c._nova_ink(seat)
			t.check(school!=c.card_id,"never show the rolled body")
			choices[school] = true
		t.eq(choices.size(),8,"different false tell per observer")
	await Kit.close(self,m)


func test_light_replaces_the_lie_without_changing_the_paid_card() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane")})
	await lane(m,7.07,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var child: Node = c.actor
		c.lit_segment(c.ev.tip,c.ev.tip,0.22,c.source)
		t.check(c.hint=="arcane" and is_equal_approx(c.told.confidence,0.6) and child==c.actor,"Light does not reroll")
		paid_mirror(c,ORDER)
	await Kit.close(self,m)


func test_time_rewinds_the_actual_carrier() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane")})
	await lane(m,7.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"physical carrier"):
		var marks: Dictionary = c.told
		c.felt("time",c.thrown[0].pos,0.32,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		t.check(marks.has("rewound") and hits.is_empty(),"a rewound shot cannot land")
	await Kit.close(self,m)


func test_blood_roll_has_a_real_forearm_payment() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"blood")})
	await lane(m,6.18,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_mirror(c,ORDER)
		t.check(c.card_id=="blood" and c.ev.open_cut>0.0 and c.ev.blood_debt>0.0,"rolled Poppet cannot make a free body")
	await Kit.close(self,m)
