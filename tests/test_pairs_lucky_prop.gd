extends "res://tests/prop_draw_kit.gd"
const ID := "lucky_prop"
const ORDER := "animation+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await prop_draw_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	prop_draw_seed(m,ORDER,"arcane")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await prop_rival(ID,ORDER)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	prop_draw_audit(ORDER)


func test_roll_prefers_the_tagged_visible_book_then_delivers_that_school() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	var here := foot_of(m.wizard(0).f)
	var book := _bench(m,here+Vector3.FORWARD*1.96)
	book.set_meta(&"school","arcane")
	var expected := book.get_instance_id()
	await Kit.steps(self,3)
	prop_draw_seed(m,ORDER,"arcane")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		prop_draw_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(notes.get("selected",0)==expected and notes.get("carrier",0)==expected and c.choice=="arcane","the committed prop is the matching one")
		t.check(not is_instance_valid(book) or book.broken,"the model cannot be spent twice")
		t.check(await until(HZ*2,func():return not hits.is_empty() and notes.has("pressure")),"a native ram reaches the opponent")
	await Kit.close(self,m)


func test_a_tagged_prop_on_loan_cannot_be_recruited() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var here := foot_of(m.wizard(0).f)
	var book := _bench(m,here+Vector3.FORWARD*1.41)
	book.set_meta(&"school","arcane")
	book.set_meta(&"ord_loose_measure",m)
	await Kit.steps(self,3)
	prop_draw_seed(m,ORDER,"arcane")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("lifted") and c.told.get("selected",0)!=book.get_instance_id() and not book.broken,"available stock wins over an occupied marked object")
		book.remove_meta(&"ord_loose_measure")
	await Kit.close(self,m)


func test_time_fixes_the_result_and_necromancy_takes_the_real_flight() -> void:
	var m := await duel()
	await lane(m,10.16,5.0)
	prop_draw_seed(m,ORDER,"arcane")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and not c.thrown.is_empty()),"a physical prop"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("time","bolt",p.pos)
			t.check(notes.get("fixed","")=="arcane" and p.in_flight(),"one fixed contact")
			pairs_of(m).touch("necromancy","bolt",p.pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and hits.is_empty() and not p.in_flight(),"a captured tool cannot hit for its old owner")
	await Kit.close(self,m)


func test_stone_summon_limits_and_unsupported_orders_are_filtered_before_payment() -> void:
	var rows := Pairs.table().duplicate(true)
	rows.erase("animation+water")
	var deck := Draw.pool(rows,"bolt",false,1,false)
	t.check("arcane" in deck and "earth" not in deck and "water" not in deck,"absence of stone and of a real order matter")
	t.check("telekinesis" not in deck and "beasts" not in deck and "gravity" not in deck,"a full roster skips charging summons")
	t.check("earth" in Draw.pool(rows,"bolt",false,2,true),"a stone is eligible for the real Keystone")
	t.check(Draw.pool(rows,"bolt",false,0,true).is_empty(),"an empty court cannot buy a result")
