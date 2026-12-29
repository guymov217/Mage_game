extends "res://tests/dark_floor_kit.gd"
const ID := "wind_chaff"
const ORDER := "air+illusion"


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


func test_a_real_shove_and_a_whole_volley_use_one_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	var start := f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",start)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var struck: Dictionary = c.struck
		if t.check(await until(HZ,func():return notes.has("silent") and not hits.is_empty()),"the gust reached a real body"):
			t.eq(c.streamers.size(),Tuning.i("combo.air_illusion.fakes"),"the full silent screen was released")
			t.check(c.thrown.is_empty() and struck.size()==1 and hits[0].part.fighter==f,"no phantom entered the projectile queue")
			var d: Vector3 = notes.driven
			await Kit.steps(self,HZ/2)
			t.check((f.torso.global_position-start).dot(d)>0.19 and hits.size()==1,"the one paid gust moved him")
			await Kit.steps(self,2*HZ)
			t.check(hits.size()==1 and (not is_instance_valid(c) or c.streamers.is_empty()),"no second contact from a fading drawing")
	await Kit.close(self,m)


func test_chaff_uses_the_previous_real_cast_and_ignores_other_hands() -> void:
	# Both the previous Water cast and the Air cast must be in the book.
	var m := await duel()
	await lane(m,6.66,5.0)
	var f := m.wizard(1).f
	var previous := await cast_pair(m,BOOK["false_floor"],"bolt",foot_of(f)+Vector3.BACK*2.11)
	if windy_paid(previous,"false_floor","bolt"):
		await Kit.steps(self,HZ)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			t.check(c.previous=="water" and c.tint==Color(Grammar.school("water").color),"the actual last school colours the volley")
			await Kit.steps(self,4)
			t.check(not c.streamers.is_empty() and c.thrown.is_empty(),"the silent copies have no solid projectiles")
	await Kit.close(self,m)


func test_light_dispels_the_screen_but_the_gust_still_lands() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(12,func():return not c.streamers.is_empty()),"chaff in motion"):
			pairs_of(m).touch("light","bolt",c.streamers[0].at)
			t.check(notes.has("dispersed") and c.streamers.is_empty() and not c.fronts.is_empty(),"only the visual cover disappeared")
			t.check(await until(HZ,func():return hits.size()==1 and notes.get("pressure")==f.get_instance_id()),"one real pressure front still arrived")
	await Kit.close(self,m)


func test_earth_stops_the_pressure_before_it_reaches_skin() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"paid front"):
		var q: Dictionary = c.fronts[0]
		var notes: Dictionary = c.told
		await Kit.steps(self,3)
		pairs_of(m).touch("earth","bolt",q.from+q.dir*q.head)
		t.check(notes.has("blocked") and c.fronts.is_empty(),"the physical air is gone")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the silent images cannot hurt by themselves")
	await Kit.close(self,m)
