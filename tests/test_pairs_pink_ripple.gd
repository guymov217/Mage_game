extends "res://tests/dark_floor_kit.gd"
const ID := "pink_ripple"
const ORDER := "gravity+psychic"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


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
		t.eq(offer.call(),"bolt","a frontal Ward leaves the sky open")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.ward = true
		t.eq(offer.call(),"beam","guarded stationary target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","guarded footfall")
		foe.ward = false
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"nova","same close choice through Ward")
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


const MindCheck := preload("res://scripts/duel/pairs/mind_motion.gd")


func _look_up(c: Node,f: Fighter,cam: MagisterCam) -> void:
	var to: Vector3 = c._high(c.marks[0])-f.head.global_position
	cam.yaw = atan2(to.x,to.z)
	cam.pitch = 1.2


func test_the_same_fixed_drop_respects_escape_roofs_and_levitation() -> void:
	await gravity_warning(ID,ORDER)


func test_looking_up_during_the_warning_only_reverses_voluntary_steps_after_contact() -> void:
	for watch: bool in [false,true]:
		var m := await duel()
		await lane(m,6.21,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"single warning"):
			var notes: Dictionary = c.told
			var cam: MagisterCam = m.inputs[1].cam
			if watch:
				_look_up(c,f,cam)
			else:
				cam.pitch = -0.72
			await Kit.steps(self,HZ/8)
			t.check(notes.has("watched")==watch and MindCheck.current(f)==null and hits.is_empty(),"an early look only records exposure")
			cam.pitch = -0.45
			t.check(await until(HZ,func():return not hits.is_empty()),"the mark dropped on the target")
			t.check(hits.size()==1 and hits[0].h.velocity.y<0 and notes.has("turned")==watch,"same overhead hit for both")
			var lease := MindCheck.current(f)
			t.check((lease!=null)==watch,"looking away for the whole warning avoids the reversal")
			if lease!=null:
				t.check(lease.drive(Vector3(1,2,3))==Vector3(-1,2,-3) and is_equal_approx(cam.pitch,-0.45),"movement only, no camera or jump reversal")
				t.check(await until(HZ*2,func():return MindCheck.current(f)==null),"movement returns")
		await Kit.close(self,m)


func test_light_clears_the_witness_before_or_after_the_drop() -> void:
	for early: bool in [true,false]:
		var m := await duel()
		await lane(m,6.2,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"paid bolt"):
			var notes: Dictionary = c.told
			_look_up(c,f,m.inputs[1].cam)
			t.check(await until(HZ/4,func():return notes.has("watched")),"the opening eye was seen")
			if early:
				var top: Vector3 = c._high(c.marks[0])
				c.lit_segment(top-UP*0.18,top+UP*0.18,0.17)
			t.check(await until(HZ,func():return not hits.is_empty()),"Light did not stop the mass")
			if not early and t.check(notes.has("turned"),"turn engaged"):
				var eye := f.head.global_position
				c.lit_segment(eye-UP*0.11,eye+UP*0.14,0.18,f)
			t.check(notes.has("dispelled" if early else "cleared") and MindCheck.current(f)==null,"optical contact clears the right stage")
		await Kit.close(self,m)


func test_clear_mind_on_a_witness_before_the_landing_spares_only_their_voluntary_step() -> void:
	var m := await duel()
	await lane(m,6.35,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"paid marker"):
		var notes: Dictionary = c.told
		_look_up(c,f,m.inputs[1].cam)
		t.check(await until(HZ/4,func():return notes.has("watched")),"witness recorded")
		f.set_meta(&"ord_clear_mind",true)
		t.check(await until(HZ,func():return not hits.is_empty()),"overhead mass still paid")
		t.check(not notes.has("turned") and MindCheck.current(f)==null,"clear mind prevents the turn after looking")
	await Kit.close(self,m)


func test_light_can_clear_the_queued_turn_without_erasing_its_paid_drop() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"real warning"):
		var notes: Dictionary = c.told
		_look_up(c,f,m.inputs[1].cam)
		var queued := []
		c.body_affected.connect(func(other: Fighter):
			if other==f and c.pending.size()==1:
				queued.append(c.pending.keys().front())
				var a := f.head.global_position
				c.lit_segment(a-UP*0.14,a+UP*0.13,0.17,f))
		t.check(await until(HZ,func():return not hits.is_empty()),"the real weight still landed")
		t.check(queued.size()==1 and hits.size()==1 and queued.front()==hits.front().h and notes.has("watched"),"the illuminated witness belonged to this impact")
		t.check(notes.has("cleared") and not notes.has("turned") and MindCheck.current(f)==null,"no late reversal following the flash")
	await Kit.close(self,m)
