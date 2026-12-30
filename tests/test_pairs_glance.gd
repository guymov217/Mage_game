extends "res://tests/dark_floor_kit.gd"
const ID := "glance"
const ORDER := "light+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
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
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_tarnish_opens_only_after_the_original_bank_and_reverses_cleanly() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.skin.plates.is_empty(),"light touched a real piece"):
		var q: Dictionary = c.skin.plates.front()
		t.check(c.told.has("bank") and q.spent and not q.cold,"one immediate bank")
		t.check(c.find_path(c,q.at+q.n,q.at-q.n,false).is_empty(),"no second bank off thin silver")
		await Kit.steps(self,HZ+4)
		if t.check(is_instance_valid(c) and c.skin.plates.has(q),"the same piece survived"):
			var lid: Dictionary = c.find_path(c,q.at+q.n,q.at-q.n,true)
			t.check(q.cold and not lid.is_empty() and not lid.bank,"black absorbs a flash")
			var ray: Dictionary = c.find_path(c,q.at-q.n,q.at+q.n,false)
			if t.check(not ray.is_empty(),"also stops an incoming ray"):
				c.consume_path(c,ray)
			t.check(hits.size()==1 and c.told.has("swallowed"),"absorption never deals another hit")
			c.unmake(q.at+q.n*0.18,0.37)
			t.check(not c.skin.plates.has(q),"Alchemy removed only that patch")
	await Kit.close(self,m)


func test_paid_angled_bank_hits_a_real_opponent_and_is_bounded() -> void:
	var m := await duel()
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var aim := f.torso.global_position+Vector3.BACK*1.74
	var c := await cast_pair(m,BOOK[ID],"wall",aim+Vector3.BACK*1.61)
	if windy_paid(c,ID,"wall"):
		var axis: Vector3 = c.ev.tip.direction_to(aim)
		var exit := aim.direction_to(f.torso.global_position)
		var normal := (exit-axis).normalized()
		c.focus({"n":normal,"at":aim},aim,axis,1.0)
		var notes: Dictionary = c.told
		t.check(axis.bounce(normal).dot(exit)>0.999 and notes.get("bank_hit")==f,"mirror law steers to the exposed side")
		var cap: float = c.budget*Tuning.f("combo.glance.rebound_power")
		c.focus({"n":normal,"at":aim},aim,axis,1.0)
		await Kit.steps(self,7)
		t.check(hits.size()==1 and hits.front().h.momentum()<=cap+0.002,"one paid rebound hit and no recursive chain")
	await Kit.close(self,m)


func test_raised_prism_reflects_once_then_becomes_a_two_sided_sink() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,7.21,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f)-Vector3(1.6,0,0.8))
	if windy_paid(c,ID,"raise") and t.check(not c.skin.plates.is_empty(),"floating silver facet"):
		var q: Dictionary = c.skin.plates[0]
		var lens: Dictionary = c.find_path(c,q.at+q.n,q.at-q.n)
		if t.check(not lens.is_empty() and lens.bank,"first incoming ray"):
			c.consume_path(c,lens)
			var reverse: Dictionary = c.find_path(c,q.at-q.n,q.at+q.n)
			t.check(q.cold and not reverse.is_empty() and not reverse.bank,"later beam dies at the black facet")
			t.check(c.find_path(c,q.at+q.n,q.at+q.n*0.4).is_empty(),"short segments are not extended")
	await Kit.close(self,m)


func test_retired_patches_never_continue_intercepting_optics() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.52,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var q: Dictionary = c.tip_patch
		t.check(q.cold and c.is_in_group(&"ord_dark_wells"),"wand tip enters real optical lookup")
		var a: Vector3 = q.at+q.n
		var b: Vector3 = q.at-q.n
		t.check(not c.find_path(c,a,b,true).is_empty(),"the wand faces the flash")
		c.retire()
		t.check(not c.is_in_group(&"ord_dark_wells") and c.find_path(c,a,b).is_empty(),"no invisible remnant")
	await Kit.close(self,m)


func test_bolt_banks_off_a_real_slab_until_a_second_wall_cuts_the_return() -> void:
	for cover: bool in [false,true]:
		var m := await duel()
		await lane(m,6.5,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position+Vector3.FORWARD*1.95
		var hits := gravity_hits(m,f,ORDER)
		var ci := m.court.caster
		var pen: Caster = m.casters[0]
		aim_at(m,f.torso.global_position)
		await draw_until(m.court,pen,BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
		if t.check(ci.charged(),"the player drew a live bolt"):
			await Kit.steps(self,5)
			aim_at(m,aim)
			var axis := m.wizard(0).tip().direction_to(aim)
			var n := (aim.direction_to(f.torso.global_position)-axis).normalized()
			var box := BoxShape3D.new()
			box.size = Vector3(1.14,1.76,0.16)
			var slab := Breakable.make(m.court,"ac_low_wall","stone",aim-n*0.08,0.0,box,Vector3.ZERO,[],{},false,1.0)
			slab.global_basis = Basis.looking_at(-n,UP)
			if cover:
				var cut := BoxShape3D.new()
				cut.size = Vector3(1.1,1.99,0.15)
				Breakable.make(m.court,"ac_low_wall","stone",aim.lerp(f.torso.global_position,0.49),0.0,cut,Vector3.ZERO,[],{},false,1.0)
			await Kit.steps(self,3)
			aim_at(m,aim)
			await tap(m.court,ci.wand_hand())
			await Kit.steps(self,4)
			var c: Node = pairs_of(m).last
			if windy_paid(c,ID,"bolt") and t.check(c.ev==pen.last_event and c.skin.plates.size()==1,"one paid automatic reflection"):
				var q: Dictionary = c.skin.plates.front()
				t.check(q.anchor==slab and q.spent and c.told.has("bank"),"only the actual angled slab was polished")
				if cover:
					t.check(not c.told.has("bank_hit") and hits.is_empty(),"a second wall protects its far side")
				else:
					t.check(c.told.get("bank_hit")==f and hits.size()==1 and hits[0].h.momentum()<=c.budget*Tuning.f("combo.glance.rebound_power")+0.002,"one bounded bank reaches the exposed torso")
		await Kit.close(self,m)
