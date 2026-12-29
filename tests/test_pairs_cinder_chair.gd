extends "res://tests/figure_kit.gd"
const ID := "cinder_chair"
const ORDER := "fire+animation"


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


func test_charring_loses_mass_and_raises_the_running_speed() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.51,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var q := await wake_target(m,ID,false,7.3)
	if not q.is_empty():
		var body: Node = q.w
		var start: float = body.kg
		if t.check(await until(HZ,func():return int(q.notes.get("charred",0))>=2),"fuel consumed in the moving chair"):
			t.check(body.kg<start and body.hp<body.scale_hp,"the chair is lighter and easier to break")
			t.check(body.pace>1.0 and is_equal_approx(body.pace,minf(Tuning.f("combo.fire_animation.max_speed_mult"),start/body.kg)),"actual capped inverse mass speed")
			if t.check(await until(3*HZ,func():return not hits.is_empty()),"burning carrier strikes"):
				t.check(hits[0].h.get_meta(&"origin_piece",0)==q.uid and hits[0].h.mass_kg<start and q.notes.lit.fighter==f,"the lighter chair sets its real victim alight")
	await Kit.close(self,m)


func test_dousing_keeps_the_same_slow_body_alive() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.42,5.0)
	var q := await wake_target(m,ID,false,7.1)
	if not q.is_empty():
		var body: Node = q.w
		var start: float = body.kg
		pairs_of(m).touch("water","bolt",body.global_position)
		await Kit.steps(self,HZ/2)
		t.check(is_instance_valid(body) and not body.dead and body.soaked and body.pace<1.0,"still moving, now soaked")
		t.check(is_equal_approx(body.kg,start) and body.origin_id==q.uid and count_woken(m,0)==1,"same physical stock stops burning")
	await Kit.close(self,m)


func test_necromancy_unmakes_the_burning_prop() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.53,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var q := await wake_target(m,ID,false,6.47)
	if not q.is_empty():
		pairs_of(m).touch("necromancy","bolt",q.w.global_position)
		t.check(q.notes.get("unmade")==q.uid and count_woken(m,0)==0,"the actual live chair and slot are gone")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty(),"no attack after unmaking")
	await Kit.close(self,m)


func test_water_turns_the_incoming_ball_before_ignition() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.48,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"live fireball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("water","bolt",p.pos)
		t.check(c.told.get("deflected")==p.id and before.angle_to(p.vel)>0.42,"the incoming fireball turns")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no invisible burn behind the diverted body")
	await Kit.close(self,m)
