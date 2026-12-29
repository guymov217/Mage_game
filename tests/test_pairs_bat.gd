extends "res://tests/dark_floor_kit.gd"
const ID := "bat"
const ORDER := "sound+beasts"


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
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _start_mark(ci: CasterInput) -> void:
	ci.press(ci.wand_hand())
	for d: Vector2 in [Vector2(28,-9),Vector2(19,16),Vector2(19,31)]:
		ci.look(d)
		await frames(1)
	t.check(ci.drawing and ci.stroke!=null and ci.stroke.size()>1,"real unfinished stroke")


func test_a_still_caster_draws_a_real_bat_by_the_tell_alone() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,6.35,5.0)
	var rival: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	var mid := foot_of(f).lerp(foot_of(m.wizard(0).f),0.5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",mid)
	if windy_paid(c,ID,"raise") and t.check(c.birds.size()==1,"one physical guardian"):
		var marks: Dictionary = c.told
		var body = c.birds[0]
		var budget: float = c.budget
		var original: Vector3 = body.global_position
		await Kit.steps(self,HZ+4)
		t.check(body.mode=="roost" and not marks.has("heard") and not marks.has("pressure"),"a stationary rival outside the front stays silent")
		await _start_mark(rival)
		t.check(await until(HZ/4,func():return marks.get("tracking","")=="tell"),"the actual drawing reached its ear")
		rival.cancel("button")
		if t.check(await until(HZ,func():return marks.has("bat_bite")),"the bat flew to the last heard point"):
			await Kit.steps(self,7)
			t.check(marks.heard==f.get_instance_id() and marks.bat_bite==marks.heard and original.distance_to(f.torso.global_position)>1.1,"it bit its sound source")
			# The pursuing guardian opens its sound front before beak range.
			if t.check(hits.size()==2,"one sound front and one cut, saw %d hits %s" % [hits.size(),marks.keys()]):
				var front: HitEvent = hits[0].h
				var beak: HitEvent = hits[1].h
				t.check(front.kind=="blunt" and front.school=="sound" and front.momentum()>0.0,
						"the pulse landed first on the heard rival")
				t.check(beak!=front and beak.kind=="cut" and beak.momentum()>0.0 and hits[1].part==marks.get("beak")
						and marks.get("pressure")==f.get_instance_id(),"one paid cut from this bat")
				t.check(front.momentum()+beak.momentum()<=budget+0.001,"the pressure and bite share a single budget")
	await Kit.close(self,m)


func test_a_quiet_move_breaks_pursuit_without_a_visual_lock() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,7.6,5.0)
	var f := m.wizard(1).f
	var rival: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(0).f).lerp(foot_of(f),0.43))
	if windy_paid(c,ID,"raise") and t.check(c.birds.size()==1,"one ear"):
		var body = c.birds[0]
		var marks: Dictionary = c.told
		await _start_mark(rival)
		if t.check(await until(HZ/4,func():return marks.has("heard")),"heard once"):
			rival.cancel("button")
			var at: Vector3 = body.destination
			f.teleport(foot_of(f)+Vector3.FORWARD*2.7,true)
			await Kit.steps(self,10)
			t.check(body.destination.is_equal_approx(at),"the new position did not move the recorded point")
			t.check(await until(HZ+6,func():return marks.has("quiet")),"one second without fresh sounds")
			t.check(body.mode=="roost" and not marks.has("bat_bite"),"no tracking by sight")
	await Kit.close(self,m)


func test_air_breaks_a_travelling_front_and_no_passenger_survives_it() -> void:
	var m := await duel()
	await lane(m,7.52,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.front.is_empty(),"an actual front in flight"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.front.at)
		await Kit.steps(self,HZ)
		t.check(marks.has("dispersed") and not marks.has("roost") and hits.is_empty(),"air dispersed the original front")
	await Kit.close(self,m)


func test_psychic_drives_the_body_off_without_summon_leakage() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.51,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.5))
	if windy_paid(c,ID,"raise") and t.check(c.birds.size()==1,"one guardian"):
		var body = c.birds[0]
		var who: int = body.get_instance_id()
		var marks: Dictionary = c.told
		t.check(body.has_meta(&"raised_by") and body.collision_layer!=0,"leased and hittable")
		pairs_of(m).touch("psychic","bolt",body.global_position)
		t.check(marks.get("scared",0)==who and c.birds.is_empty() and not body.has_meta(&"raised_by") and body.collision_layer==0,"release exactly this slot and shape immediately")
	await Kit.close(self,m)


func test_psychic_can_scare_the_perched_bat_before_a_deferred_flight() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.61,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("psychic","bolt",c._shoulder()+UP*9.0)
		t.check(c.coat>0.0,"a distant scare misses the perch")
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT*9.0
		h.mass_kg = 1.0
		HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,77,Vector3.LEFT)
		m.court.hits.drain()
		t.check(marks.has("shed") and not c.reply.is_empty() and c.birds.is_empty(),"a real shoulder response is queued")
		pairs_of(m).touch("psychic","bolt",c._shoulder())
		t.check(marks.has("unperched") and c.reply.is_empty() and c.coat<=0.0,"the local scare removed that reply")
		await Kit.steps(self,HZ)
		t.check(not marks.has("birds") and not marks.has("returned"),"no delayed lease or hit survived the counter")
	await Kit.close(self,m)
