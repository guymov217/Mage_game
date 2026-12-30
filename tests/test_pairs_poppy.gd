extends "res://tests/dark_floor_kit.gd"
const ID := "poppy"
const ORDER := "life+psychic"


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
		t.eq(offer.call(),"burst","close rush")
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func test_looking_away_still_slows_both_the_plain_turn_and_the_real_drawing_hand() -> void:
	var m := await duel()
	await lane(m,5.79,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	_watch(m,m.wizard(0).f.torso.global_position,false)
	var d := Vector2(17,0)
	var a := ci.cam.yaw
	ci.look(d)
	var normal := angle_difference(a,ci.cam.yaw)
	ci.look(-d)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drowsy")),"pollen reached an averted face"):
			var scale_k := Tuning.f("combo.poppy.slow_mult")
			var yaw := ci.cam.yaw
			ci.look(d)
			t.check(absf(normal)>0.0001 and is_equal_approx(angle_difference(yaw,ci.cam.yaw),normal*scale_k),"same direction, smaller turn")
			ci.begin(ci.wand_hand())
			if t.check(ci.drawing,"a real stroke still begins"):
				var pen := ci.pen
				ci.look(d)
				t.check((ci.pen-pen).is_equal_approx(d*scale_k),"the wand slows with the same direction")
				ci.cancel()
			pairs_of(m).touch("light","bolt",f.head.global_position)
			t.check(notes.has("cleared") and not f.has_meta(&"ord_poppy"),"Light clears the mind effect")
			await Kit.steps(self,HZ/3)
			t.check(not f.has_meta(&"ord_poppy") and not RuneTrap.claim_control(f,0.1),"no second dose while standing in the cloud")
	await Kit.close(self,m)


func test_a_real_head_leaving_the_volume_before_the_breath_avoids_the_slow() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("cloud")),"the pod burst at the old head height"):
			var at: Vector3 = notes.cloud
			var foot: Vector3 = c.ground(at)
			f.teleport(foot+Vector3.FORWARD*2.41,true)
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and not notes.has("drowsy") and not f.has_meta(&"ord_poppy"),"the old cloud does not chase a sidestep")
	await Kit.close(self,m)


func test_air_and_fire_both_counter_the_pollen_before_inhalation() -> void:
	for school: String in ["air","fire"]:
		var m := await duel()
		await lane(m,6.03,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("cloud")),"real airborne pollen"):
				pairs_of(m).touch(school,"bolt",notes.cloud)
				await Kit.steps(self,HZ/2)
				t.check(notes.has("scattered" if school=="air" else "burnt") and not notes.has("drowsy"),"the displaced pollen never took the breath")
		await Kit.close(self,m)


func test_a_clear_mind_crown_keeps_the_real_impact_but_never_loses_aim() -> void:
	var m := await duel()
	await lane(m,5.75,5.0)
	var f := m.wizard(1).f
	f.set_meta(&"ord_clear_mind",self)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("drowsy"),"Life made contact but the crown protected the mind")
		t.check(not f.has_meta(&"ord_poppy") and RuneTrap.claim_control(f,0.1),"no hidden control")
	f.remove_meta(&"ord_clear_mind")
	await Kit.close(self,m)


func _clear_the_crossing(remove: bool) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,8.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"raise",Vector3(0,0,5))
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"raise") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not c.flowers.is_empty()),"one exposed raised plant"):
			var plant: Dictionary = c.flowers[0]
			var at: Vector3 = plant.foot
			t.check(at.is_finite() and not notes.has("pressure"),"no previous contact")
			if remove:
				c.gust(plant.at,0.18)
				t.check(notes.has("scattered") and c.flowers.is_empty(),"the physical counter reached the flower")
			f.teleport(at,true)
			await Kit.steps(self,HZ/3)
			t.check(notes.has("pressure")!=remove,"a cleared field cannot grow a new attack on a late entrant")
			t.eq(hits.size(),0 if remove else 1,"one crossing at the same position")
	await Kit.close(self,m)


func test_clear_a_plant_before_a_late_entry() -> void:
	await _clear_the_crossing(false)
	await _clear_the_crossing(true)
