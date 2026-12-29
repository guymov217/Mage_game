extends "res://tests/freight_kit.gd"
const ID := "puddle_drinker"
const ORDER := "animation+water"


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
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _laden(m: DuelMatch,n: int) -> Dictionary:
	await lane(m,7.58,5.0)
	var a := foot_of(m.wizard(0).f)
	var f := m.wizard(1).f
	var z := foot_of(f)
	_bench(m,a+Vector3.BACK*1.09)
	var water := pairs_of(m).water_floor as Node
	var ponds := []
	for i: int in n:
		var at := a.lerp(z,0.28+i*0.22)
		ponds.append(water.lay(at,0.89,8.0,{"charge":2.36 if i==0 else 0.0,"chill":2.41 if i==1 else 0.0}))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	return {"c":c,"water":water,"ponds":ponds,"hits":hits}


func test_real_charged_and_chilled_pools_are_removed() -> void:
	var m := await lab_match(BOOK[ID])
	var run := await _laden(m,2)
	if windy_paid(run.c,ID,"bolt"):
		var marks: Dictionary = run.c.told
		if t.check(await until(HZ,func():return marks.get("drank",0)==2),"drank the wet lane"):
			t.check(not run.water.pools.has(run.ponds[0]) and not run.water.pools.has(run.ponds[1]),"the original gameplay zones disappeared")
			t.check(run.c.swallowed[0].charged and run.c.swallowed[1].cold,"both hazardous surfaces were present")
			t.check(marks.load_kg>0.0 and marks.load_kg<=Tuning.f("combo.drinker.max_load"),"bounded additional mass")
	await Kit.close(self,m)


func test_wetter_ground_increases_both_drive_and_pool() -> void:
	var measures := []
	for n: int in [0,3]:
		var m := await lab_match(BOOK[ID])
		var run := await _laden(m,n)
		if windy_paid(run.c,ID,"bolt"):
			var marks: Dictionary = run.c.told
			if t.check(await until(2*HZ,func():return marks.has("released") and not run.hits.is_empty()),"the charge released its load"):
				measures.append([marks.drive,marks.released.r])
				t.check(run.hits.size()==1 and marks.has("soaked"),"one wet payment")
		await Kit.close(self,m)
	if t.check(measures.size()==2,"both paid lanes delivered"):
		t.check(measures[1][0]>measures[0][0] and measures[1][1]>measures[0][1],"same body, greater shove and larger splash")


func test_cold_keeps_the_weight_but_prevents_a_wet_hit() -> void:
	var m := await lab_match(BOOK[ID])
	var run := await _laden(m,1)
	if windy_paid(run.c,ID,"bolt"):
		var marks: Dictionary = run.c.told
		if t.check(await until(HZ,func():return marks.has("drank")),"the body gathered water"):
			var p: SolidPieces.Piece = run.c.thrown[0]
			run.c.cold(p.pos,0.33)
			t.check(marks.get("frozen_load",0.0)>0.0,"a stored load became ice")
			if t.check(await until(HZ,func():return marks.has("dry_hit") and not run.hits.is_empty()),"a heavy solid impact"):
				t.check(not marks.has("soaked") and not marks.has("released") and run.hits[0].h.wet<=0.0,"the solid charge cannot rewet the victim")
	await Kit.close(self,m)


func test_necromancy_intercepts_the_charge() -> void:
	var m := await lab_match(BOOK[ID])
	var run := await _laden(m,1)
	if windy_paid(run.c,ID,"bolt"):
		var marks: Dictionary = run.c.told
		if t.check(await until(HZ,func():return marks.has("drank")),"paid charge reached a puddle"):
			var p: SolidPieces.Piece = run.c.thrown[0]
			pairs_of(m).touch("necromancy","bolt",p.pos)
			await Kit.steps(self,HZ)
			t.check(marks.has("seized") and not p.in_flight() and run.hits.is_empty(),"seizure ends the charge and the pending hit")
	await Kit.close(self,m)


func test_a_wide_pond_does_not_drain_a_nearer_off_lane_puddle() -> void:
	var m := await lab_match(BOOK[ID])
	var run := await _laden(m,0)
	if windy_paid(run.c,ID,"bolt"):
		var marks: Dictionary = run.c.told
		var point := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.56)
		var small: Dictionary = run.water.lay(point+Vector3.BACK*0.97,0.22,5.72)
		var wide: Dictionary = run.water.lay(point+Vector3.FORWARD*1.32,1.49,5.72)
		if t.check(not small.is_empty() and not wide.is_empty(),"two real wet patches"):
			t.check(await until(HZ,func():return marks.has("drank")),"the charge grazed a broad edge")
			t.check(run.water.pools.has(small) and not run.water.pools.has(wide),"the small patch outside the crossing survived")
	await Kit.close(self,m)
