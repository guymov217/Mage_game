extends "res://tests/dark_floor_kit.gd"
const ID := "green_hour"
const ORDER := "time+life"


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


func test_time_slows_the_enemy_and_wets_a_real_greave_without_a_second_grip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("coated")),"Time hit a real ankle"):
			var q: Dictionary = c.tendrils[f.get_instance_id()]
			t.check(c.clockwork.speed(f)<1.0 and is_instance_valid(Matter.current) and float(Matter.current.read(q.p).wet)>0.0,"actual slow and wet state")
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==1 and not notes.has("gripped") and not notes.has("sprouted"),"no seed replay and no second control")
	await Kit.close(self,m)


func test_external_bleed_slow_and_two_full_speed_stitches_on_a_real_teammate() -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	f.torso.bleed = 4.3
	f.by_name.shinL.bleed = 3.3
	f.by_name.shinR.bleed = 2.6
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("stitched")),"the real friendly projectile arrived"):
			t.check(c.sheltered_bleed(f)<1.0 and c.clockwork.speed(f)<1.0 and not notes.has("coated"),"friend gets the movement cost as well")
			t.check(await until(HZ,func():return notes.has("midpoint")),"the second cut closed inside the bubble")
			t.check(hits.is_empty() and notes.stitched!=notes.midpoint and preload("res://scripts/duel/pairs/life_suture.gd").wounds(f).size()==1,"neither free wounds nor a third stitch")
	await Kit.close(self,m)


func test_fire_stops_the_stitch_without_popping_the_slow_zone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.96,5.0)
	var f := m.wizard(0).f
	f.torso.bleed = 3.74
	f.by_name.shinL.bleed = 2.85
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("stitched")),"initial stitch"):
			pairs_of(m).touch("fire","burn",f.torso.global_position)
			t.check(notes.has("burnt") and is_equal_approx(c.sheltered_bleed(f),1.0) and c.clockwork.speed(f)<1.0,"only the green layer dispersed")
			await Kit.steps(self,HZ)
			t.check(not notes.has("midpoint") and f.by_name.shinL.bleed>0.0,"the next cut stayed open")
	await Kit.close(self,m)


func test_popping_the_shelter_releases_the_owner_and_cancels_the_midpoint() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.91,5.0)
	var f := m.wizard(0).f
	f.torso.bleed = 3.94
	f.by_name.shinL.bleed = 3.22
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.18)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("stitched") and f.has_meta(&"hour_grip")),"the healing field is real"):
			pairs_of(m).touch("chaos","blunt",f.torso.global_position)
			t.check(notes.has("popped") and not f.has_meta(&"hour_grip"),"the clock released on the same step")
			await Kit.steps(self,HZ)
			t.check(not notes.has("midpoint") and f.by_name.shinL.bleed>0.0,"no late healing after Chaos")
	await Kit.close(self,m)
