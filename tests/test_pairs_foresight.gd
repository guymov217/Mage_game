extends "res://tests/dark_floor_kit.gd"
const ID := "foresight"
const ORDER := "time+psychic"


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


func _start_pen(m: DuelMatch) -> Stroke:
	var ci: CasterInput = m.inputs[1]
	ci.press(ci.wand_hand())
	ci.look(Vector2(37,-67))
	await frames(2)
	ci.look(Vector2(-27,54))
	await frames(2)
	return ci.stroke


func test_live_rival_ink_changes_before_release_and_never_moves_the_pen() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("listening") and not hits.is_empty()),"a physical entry"):
			t.check(hits.size()==1 and hits[0].h.momentum()>0.0 and c.clockwork.speed(f)<1.0 and notes.has("paid_off"),"actual entry wound, impulse and one local slow")
			var s := await _start_pen(m)
			if t.check(s!=null and notes.has("reading"),"the rival is still drawing"):
				var ci: CasterInput = m.inputs[1]
				var q: Dictionary = c.readings[f.get_instance_id()]
				var first: int = q.count
				ci.look(Vector2(41,23))
				var pen := ci.pen
				await frames(2)
				t.check(q.count>first and q.points==s.points and ci.pen==pen and ci.drawing,"the live pen moved on its own sample")
				t.check(q.mesh.layers==q.layer and q.mesh.light.layers==q.layer and not notes.has("replay"),"private live geometry only")
				for slot in 8:
					t.eq((MagisterCam.view_mask(slot)&int(q.layer))!=0,slot==c.source.slot,"only the caster can see this trace")
				ci.unpress(ci.wand_hand())
				await frames(2)
				t.check(c.readings.is_empty() and notes.has("hidden"),"the spell never replays a finished line")
	await Kit.close(self,m)


func test_an_averted_gaze_keeps_the_enemy_private_but_cannot_stop_time() -> void:
	var m := await duel()
	await lane(m,8.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
		if t.check(await until(HZ,func():return notes.has("averted")),"looked away at entry"):
			t.check(c.clockwork.speed(f)<1.0 and notes.has("pressure") and c.contacts.is_empty(),"the time body still works")
	await Kit.close(self,m)


func test_light_closes_the_eye_but_chaos_pops_the_entire_field() -> void:
	for school: String in ["light","chaos"]:
		var m := await duel()
		await lane(m,6.03,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("listening")),"time window"):
				var s := await _start_pen(m)
				if t.check(s!=null and notes.has("reading"),"real ink visible"):
					pairs_of(m).touch(school,"blunt",f.head.global_position)
					t.check(notes.has("cleared" if school=="light" else "popped") and c.readings.is_empty(),"the reading stops")
					t.eq(f.has_meta(&"hour_grip"),school=="light","only Chaos stops the clock as well")
					t.check(m.inputs[1].stroke==s and m.inputs[1].drawing,"defence never cancels input")
					m.inputs[1].cancel()
		await Kit.close(self,m)


func test_leaving_before_release_removes_the_live_reading() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("listening")),"eye contact"):
			var s := await _start_pen(m)
			if t.check(s!=null and notes.has("reading"),"a live stroke"):
				f.teleport(foot_of(f)+Vector3.RIGHT*3.52,true)
				await frames(3)
				t.check(notes.has("hidden") and c.readings.is_empty() and not f.has_meta(&"hour_grip"),"both benefits end at the rim")
				m.inputs[1].cancel()
	await Kit.close(self,m)
