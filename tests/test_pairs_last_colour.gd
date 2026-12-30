extends "res://tests/drop_draw_kit.gd"
const ID := "last_colour"
const ORDER := "gravity+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_generated_roster_filters_stock_and_arm() -> void:
	drop_audit(ORDER)


func test_fixed_mark_and_real_before_contact_reveal() -> void:
	await drop_match(ID,ORDER,"water","land")


func test_step_clear_before_the_truthful_rim() -> void:
	await drop_match(ID,ORDER,"water","step")


func test_rewind_during_the_hidden_phase() -> void:
	await drop_match(ID,ORDER,"water","time")


func test_lifting_the_mark_does_not_buy_a_new_roll() -> void:
	await drop_match(ID,ORDER,"water","lift")


func test_blood_payload_collects_one_true_arm_debt() -> void:
	var m := await duel({"seed":drop_seed(ORDER,"blood")})
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var amount := float(Grammar.extras(c.spec).get("blood_price",0.0))
		t.check(c.ticket.blood and amount>0.0 and c.ev.wound_bleed>0.0,"the real donor paid for blood")
		drop_paid(c,ORDER)
		t.check(c.plays.size()==1 and c.actor.ev.wound_bleed==c.ev.wound_bleed,"one cut shared with the native pool")
	await Kit.close(self,m)


func test_air_gate_and_space_well_keep_their_live_reaction_window() -> void:
	for school: String in ["air","space"]:
		var m := await duel({"seed":drop_seed(ORDER,school)})
		await lane(m,6.4,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(c.plays.size()==1 and c.warnings().size()==1,school+" one native warning"):
				drop_paid(c,ORDER)
				var line: Array = c.actor.get("gates" if school=="air" else "wells")
				if t.check(line.size()==1,"the native actor owns the mark"):
					var q: Dictionary = line.front()
					t.eq(q.at,c.warnings()[0].at,"the real fixed site")
					t.check(not q.open and not notes.has("true_colour") and hits.is_empty(),"no early school or hit")
					if t.check(await until(HZ,func():return notes.has("true_colour")),"truthful delayed colour"):
						t.check(notes.true_colour==school and notes.warning_left>0.02 and not q.open and hits.is_empty(),"time remains before opening")
						c.felt("time",q.at+Vector3.FORWARD*8.0,0.41,1.0,c.ev.tip)
						t.check(not notes.has("rewound"),"a distant rewind leaves the drop alone")
						c.felt("time",q.at+Vector3.UP*0.14,0.41,1.0,c.ev.tip)
						await Kit.steps(self,HZ*2)
						t.check(notes.has("rewound") and hits.is_empty(),"the late warning can still be answered")
		await Kit.close(self,m)
