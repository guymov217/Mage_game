extends "res://tests/prop_draw_kit.gd"
const ID := "spinning_prop"
const ORDER := "chaos+animation"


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
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	prop_draw_seed(m,ORDER,"fire")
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


func test_a_false_hint_still_launches_the_paid_actor_and_keeps_one_clock_per_body() -> void:
	var m := await duel()
	await lane(m,8.11,5.0)
	prop_draw_seed(m,ORDER,"fire","bolt",0,true)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		prop_draw_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint!="fire" and c.settled=="fire+animation","the tip lied but the actual body did not")
		t.check(is_equal_approx(c.hand.budget+c.actor.budget,c.budget),"one impulse ceiling for opening and later turns")
		if t.check(await until(HZ*2,func():return notes.has("turning") and not hits.is_empty()),"paid body and a real moving stool"):
			var before: int = notes.turning
			var q: Dictionary = c.hand.clocks[before]
			t.check(q.b.get_meta(&"raised_by",0)==c.source.get_instance_id() and _slots(m,0)==1,"the real controller owns this clock")
			t.check(await until(HZ*3,func():return notes.has("forecast") and not notes.has("shifted")),"warning precedes settlement")
			var next: String = q.next
			t.check(await until(HZ,func():return notes.has("shifted")),"real timer rotates the school")
			t.check(notes.shifted==next and next!="fire" and q.b.get_instance_id()==before and _slots(m,0)==1,"same body, price and slot through a real change")
			t.check(await until(HZ*2,func():return notes.get("turn_hit","")==next),"the new school reached a body")
	await Kit.close(self,m)


func test_seizure_keeps_the_prop_but_ends_its_private_lottery() -> void:
	var m := await duel()
	await lane(m,9.31,5.0)
	prop_draw_seed(m,ORDER,"fire")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("turning")),"one changing prop"):
			var b: Node3D = c.hand.clocks[notes.turning].b
			m.court.solid.spawn({"mat":"stone_pebble","cast":914766,"school":"necromancy","form":"bolt","caster":f,
				"pos":b.global_position+Vector3.UP*0.79,"vel":Vector3.DOWN*27.1,"mass_kg":0.31,"size_m":0.092,"g":0.0,"draw":false})
			if t.check(await until(HZ/2,func():return notes.has("seized")),"direct contact took the stool"):
				t.check(b.pilot==f and _slots(m,1)==1 and c.hand.clocks.is_empty(),"the paid pilot cannot roll against their captor")
				await Kit.steps(self,HZ*3)
				t.check(not notes.has("shifted"),"no late shift after seizure")
	await Kit.close(self,m)


func test_rewind_removes_the_visible_hull_without_delayed_turns() -> void:
	var m := await duel()
	await lane(m,7.09,5.0)
	prop_draw_seed(m,ORDER,"fire")
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("turning")),"live clock"):
			var b: Node3D = c.hand.clocks[notes.turning].b
			pairs_of(m).touch("time","bolt",b.global_position)
			await Kit.steps(self,HZ*3)
			t.check(notes.has("rewound") and not notes.has("shifted") and _slots(m,0)==0,"no remaining pressure or hidden slot")
	await Kit.close(self,m)


func test_no_blood_without_payment_or_hidden_summons_and_no_cross_order_stock() -> void:
	var rows := Pairs.table().duplicate(true)
	var narrow := Draw.pool(rows,"bolt",true,5,true,false,false)
	t.check("fire" in narrow and "blood" not in narrow and "beasts" not in narrow and "telekinesis" not in narrow,"one chair cannot recruit extra creatures or use a borrowed arm")
	t.check("beasts" in Draw.pool(rows,"bolt",true,13,true) and "earth" not in narrow,"double slot and statue preflights differ")
	t.check(Draw.pool(rows,"bolt",true,1,true).is_empty() and Draw.pool(rows,"bolt",true,63,false).is_empty(),"both wood and a summon seat are required")
	rows["fire+animation"].forms.erase("bolt")
	t.check("fire" not in Draw.pool(rows,"bolt",true,63,true),"missing form is excluded before a roll")


func test_an_intercepted_body_cannot_purchase_a_spare_clock() -> void:
	var m := await duel()
	await lane(m,8.11,5.0)
	prop_draw_seed(m,ORDER,"fire")
	var f := m.wizard(1).f
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,_p: VoxelPart,res: Dictionary):
		if target==f and h.has_meta(&"ord_shift_cast"):
			result.append({"h":h,"res":res}))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(is_instance_valid(c.actor),"a real paid body"):
		var notes: Dictionary = c.told
		var before := f.untouchable
		var guard := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f==f and row.ev.get_meta(&"ord_shift_cast",-1)==c.cast_id:
					evidence["h"] = row.ev
					f.untouchable = true
					return
		c.actor.body_affected.connect(guard,CONNECT_ONE_SHOT)
		var reached := await until(HZ*2,func():return not result.is_empty())
		f.untouchable = before
		if t.check(reached,"one submitted physical contact"):
			t.check(result[0].h==evidence.get("h") and result[0].res.get("blocked",false),"the actual first hit was rejected")
		await Kit.steps(self,HZ/2)
		t.check(not notes.has("spare"),"a blocked bead cannot acquire a second object")
	await Kit.close(self,m)


func test_a_blood_opening_uses_the_original_wound_and_a_nonblood_rotation() -> void:
	var m := await duel()
	await lane(m,6.34,5.0)
	prop_draw_seed(m,ORDER,"blood")
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		prop_draw_paid(c,ORDER)
		var amount := float(Grammar.extras(c.spec).get("blood_price",0.0))
		t.check(c.ticket.blood and amount>0.0 and c.ev.wound_bleed>0.0 and not c.ev.has_meta(&"paid_from_bowl"),"blood taken from this caster only")
		t.check(c.plays.size()==1 and c.actor.spec.subject=="blood" and c.actor.ev.wound_bleed==c.ev.wound_bleed and c.actor.ev.stroke==c.ev.stroke,"native actor reuses one release")
		t.check("blood" not in Draw.pool(Pairs.table(),"bolt",true,int(c.ticket.stock),true,false,false),"all unpaid re-rolls must be blood-free")
	await Kit.close(self,m)
