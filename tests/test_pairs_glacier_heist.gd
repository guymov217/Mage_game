extends "res://tests/freight_kit.gd"
const ID := "glacier_heist"
const ORDER := "animation+ice"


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
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await _moving(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.12)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_ice_before_a_closer_bench_and_a_real_joint_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	var origin := foot_of(m.wizard(0).f)
	var bench := _bench(m,origin+Vector3.BACK*0.87)
	var block := _rime_block(m,origin+Vector3.FORWARD*1.71)
	var id := block.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(marks.get("stolen")==id and is_instance_valid(bench) and not bench.broken,"ice first even when a bench is nearer")
		if t.check(await until(2*HZ,func():return marks.has("locked") and marks.has("slick") and not hits.is_empty()),"locked limb and an actual icy surface"):
			t.check(marks.locked.fighter==f and c.frozen(f).parts.has(marks.locked),"the nearest joint is in real rime")
			t.check(hits.size()==1 and hits[0].h.momentum()<=c.budget,"one paid contact")
	await Kit.close(self,m)


func test_a_real_wood_fallback_charges_in_a_straight_line() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	var bench := _bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.14)
	var who := bench.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(not marks.has("stolen") and c.prop.id==who,"one reachable stock piece")
		if t.check(await until(HZ,func():return is_instance_valid(c) and c.thrown.size()==1),"charge launched"):
			var p: SolidPieces.Piece = c.thrown[0]
			t.check(marks.aim.dot(p.vel.normalized())>0.99,"the paid heading")
			t.check(await until(HZ,func():return marks.has("pressure") and marks.has("slick")),"wood also carries the ice")
	await Kit.close(self,m)


func test_without_a_body_the_charge_fizzles() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(marks.has("no_prop") and not marks.has("slick") and hits.is_empty(),"no hidden charge without stock")
	await Kit.close(self,m)


func test_seizing_the_block_cancels_the_pending_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.78,5.0)
	var f := m.wizard(1).f
	_rime_block(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.23)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and c.thrown.size()==1),"a moving block"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("necromancy","bolt",p.pos)
		t.check(marks.has("seized") and not p.in_flight(),"seized one charge")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("locked"),"no later freeze")
	await Kit.close(self,m)


func test_two_real_passes_of_a_raised_block_share_one_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var a := foot_of(m.wizard(0).f)
	_rime_block(m,a+Vector3.BACK*1.23)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",a.lerp(foot_of(f),0.61))
	if windy_paid(c,ID,"raise"):
		var marks: Dictionary = c.told
		var budget_: float = c.budget
		if t.check(await until(HZ*4,func():return marks.has("repeat") and hits.size()>=2),"a second charge reached the same fighter"):
			var total := 0.0
			for hit: Dictionary in hits:
				total += hit.h.momentum()
			t.check(marks.repeat==f.get_instance_id() and marks.charges>=2 and total>0.0 and total<=budget_+0.001,"the paid pressure budget survived the next pass")
	await Kit.close(self,m)
