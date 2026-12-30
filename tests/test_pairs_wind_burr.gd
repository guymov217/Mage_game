extends "res://tests/dark_floor_kit.gd"
const ID := "wind_burr"
const ORDER := "levitation+nature"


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
		t.eq(offer.call(),"rune","ground crossing")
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


func test_a_paid_burr_pricks_and_holds_the_exact_limb_only_once() -> void:
	var m := await duel()
	await lane(m,5.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("caught")),"a real limb caught"):
			var q: Dictionary = c.hooks[f.get_instance_id()]
			var until_: float = RuneTrap._cc_until[f.get_instance_id()]
			await Kit.steps(self,5)
			t.check(hits.size()==1 and hits[0].part==q.part and q.part==notes.caught and hits[0].h.kind=="cut","scratches at actual contact")
			t.check(f.slow_timer>0.0 and q.knot.limbs==[q.part] and q.ball.mode=="park","one anchored part and an actual movement penalty")
			pairs_of(m).touch("fire","blunt",q.ball.at)
			t.check(q.knot.done and notes.has("scorched") and notes.has("burnt") and c.gates.is_empty(),"fire ends the hazard and frees that limb")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and RuneTrap._cc_until[f.get_instance_id()]==until_,"no recapture or extra immunity")
	await Kit.close(self,m)


func test_an_opponents_gust_returns_the_burr_into_its_own_shooter() -> void:
	var m := await duel()
	await lane(m,7.19,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,me,ORDER)
	var untouched := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"a single seed"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return me.torso.global_position.distance_to(q.at)>2.8),"past its owner's safe launch"):
			var a: Vector3 = q.at
			var d := me.torso.global_position.direction_to(a)
			pairs_of(m).touch("air","blunt",a,0.0,a+d*0.89,null,1)
			if t.check(notes.has("blown") and q.mode=="park" and q.has("velocity"),"incoming force transferred"):
				t.check((q.velocity as Vector3).dot(d)<-3.1,"reversed actual velocity")
				t.check(await until(HZ,func():return notes.has("backfire_burr")),"the thrower physically intercepted the returned burr")
				await Kit.steps(self,6)
				t.check(a.distance_to(q.at)>1.4 and hits.size()==1 and untouched.is_empty() and me.slow_timer>0.0,"one wound on the original owner, none on the defender")
	await Kit.close(self,m)


func test_three_flying_burrs_merge_then_gravity_drops_the_single_tangle() -> void:
	var m := await duel()
	await lane(m,7.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst") and t.check(c.gates.size()==3,"three independent moving seeds"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tangled") and c.gates.size()==1),"the three meet and tangle"):
			var q: Dictionary = c.gates[0]
			t.check(q.r>Tuning.f("combo.thorn_ball.size_m"),"the knot has the wider physical reach")
			var y: float = q.at.y
			pairs_of(m).touch("gravity","blunt",q.at)
			t.check(q.mode=="fall" and notes.has("dropped"),"gravity cancels the floating hazard")
			await Kit.steps(self,HZ)
			t.check(q.at.y<y-0.19 and hits.is_empty(),"no stray wound during the drop")
	await Kit.close(self,m)


func test_immune_target_is_scratched_but_cannot_be_snared_again() -> void:
	var m := await duel()
	await lane(m,5.15,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,3.18),"another effect already owns control")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("pressure")),"paid burr touches the opponent")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and not notes.has("caught"),"still one cut, no extra hold")
	await Kit.close(self,m)
