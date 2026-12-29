extends "res://tests/dark_floor_kit.gd"
const ID := "tremor"
const ORDER := "earth+sound"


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
	await moving_aperture(ID,ORDER)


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
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_one_impact_and_one_short_ground_fall() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.76,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var marks: Dictionary = c.told
		t.check(marks.has("quake") and not marks.has("pressure"),"a real delay before the crest arrives")
		if t.check(await until(HZ,func():return marks.has("stumbled")),"the ground wave reached a standing wizard"):
			t.check(f.state=="down" and not RuneTrap.claim_control(f,0.12),"one actual fall protected by immunity")
			t.check(await until(3*HZ,func():return f.state!="down"),"a brief fall")
			t.check(hits.size()==1 and not RuneTrap.has_status(f,"silenced"),"one physical hit and no silence")
	await Kit.close(self,m)


func test_air_interrupts_the_moving_edge_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.35,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.waves.size()==1,"one incoming shock"):
		var q: Dictionary = c.waves[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",q.a+q.d*q.now+UP*0.12)
		t.check(c.waves.is_empty() and marks.has("scattered"),"a local gust broke the shock")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure") and not marks.has("stumbled"),"no invisible fall")
	await Kit.close(self,m)


func test_a_rampart_rings_once_when_struck() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.06,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f).lerp(foot_of(m.wizard(0).f),0.51)
	var c := await cast_pair(m,BOOK[ID],"wall",at)
	if windy_paid(c,ID,"wall") and t.check(is_instance_valid(c.slab),"a solid stone panel"):
		var slab: Breakable = c.slab
		var marks: Dictionary = c.told
		t.check(not marks.has("quake"),"a still wall is silent")
		slab.struck(c.face_at+UP*0.68,9.27,c.flat_aim())
		if t.check(await until(HZ,func():return marks.has("struck_wall") and marks.has("quake")),"the wall's own impact triggered a quake"):
			await Kit.steps(self,HZ/2)
			if is_instance_valid(slab) and not slab.broken:
				slab.struck(c.face_at+UP*0.74,9.27,c.flat_aim())
				await Kit.steps(self,3)
				t.check(c.rung and c.waves.is_empty(),"no quake farming on the same wall")
	await Kit.close(self,m)


func test_air_bends_the_real_rock_before_its_landing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.61,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a real boulder"):
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(old.angle_to(p.vel)>0.76 and is_equal_approx(p.mass_kg,float(Grammar.element("earth").mass)),"full mass, bent flight")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure"),"no payment at the old aim point")
	await Kit.close(self,m)


func test_a_gust_left_at_the_origin_cannot_catch_a_distant_crest() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.92,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.waves.size()==1,"a paid moving ring"):
		var q: Dictionary = c.waves[0]
		if t.check(await until(HZ,func():return q.now>2.41),"the dust has already moved away"):
			c.gust(q.a+UP*0.12,0.27)
			t.check(c.waves.size()==1,"a gust in the empty centre has no effect")
			c.gust(q.a+q.d*q.now+UP*0.12,0.27)
			t.check(c.waves.is_empty(),"hitting the actual edge disperses it")
	await Kit.close(self,m)
