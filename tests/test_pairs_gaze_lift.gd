extends "res://tests/root_floor_kit.gd"
const ID := "gaze_lift"
const ORDER := "psychic+levitation"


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


func _held(case_: String) -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var y := f.torso.global_position.y
	var gravity := f.torso.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("lifted") and f.torso.global_position.y>y+0.16),"a real visible ascent"):
			if case_=="turn":
				aim_at(m,f.torso.global_position+Vector3.RIGHT*7.0,1)
				await Kit.steps(self,3)
				t.check(notes.has("released"),"breaking eye contact ends the lift immediately")
			elif case_=="timer":
				t.check(await until(2*HZ,func():return notes.has("released")),"a fixed maximum time in the air")
			else:
				c.felt(case_,f.torso.global_position,0.65,1.0,c.ev.tip)
				t.check(notes.has("released") and c.ropes.is_empty(),"counter ends the connection")
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==1 and is_equal_approx(f.torso.gravity_scale,gravity),"no synthetic landing hit and no gravity override")
			t.check(f.torso.global_position.y<y+0.29,"the body returns to the arena")
	await Kit.close(self,m)


func test_turning_breaks_the_gaze() -> void:
	await _held("turn")


func test_gravity_breaks_the_gaze() -> void:
	await _held("gravity")


func test_light_cuts_the_lift() -> void:
	await _held("light")


func test_a_fixed_end_even_while_they_keep_looking() -> void:
	await _held("timer")


func test_a_friend_anchors_the_caster_without_being_hurt() -> void:
	# As in the field sweep, use the court that actually permits Imbue.
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m,5.11,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	for body: Fighter in [me,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var y := me.torso.global_position.y
	# Submit one body hook at the original sample ticks. Require the native paid coat.
	var ci := m.court.caster
	var caster: Caster = m.casters[0]
	caster.pool.mana = Tuning.f("mana.max")
	aim_at(m,f.torso.global_position)
	var stroke := pair_stroke(m,BOOK[ID],"imbue",0.16)
	var prior := caster.events.size()
	await draw_wall_grid([ci],[stroke])
	if not t.check(_grid_receipt(ci,stroke,BOOK[ID],0,prior,"imbue"),"paid Gaze Lift Imbue on the first live body hook"):
		await Kit.close(self,m)
		return
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"imbue") and t.check(c.ev==caster.last_event,"the live coat owns this release"):
		aim_at(m,f.head.global_position)
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("friend") and me.torso.global_position.y>y+0.18),"the caster floats while watching a teammate")
		aim_at(m,me.torso.global_position+Vector3.LEFT*7.1)
		await Kit.steps(self,3)
		t.check(c.bond.is_empty() and hits.is_empty(),"looking away ends friendly support without injury")
	await Kit.close(self,m)


func test_only_the_aggressor_triggers_the_offensive_coat() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
