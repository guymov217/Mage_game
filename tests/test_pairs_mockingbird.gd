extends "res://tests/dark_floor_kit.gd"
const ID := "mockingbird"
const ORDER := "beasts+time"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has('beak') and notes.beak.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"wall","crossing lane")
		foe.airborne = true
		t.eq(offer.call(),"","no trap under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


# Draw both paid Bolts in parallel. Finish together so the rival has a
# charged spell ready, not an artificial CastEvent pushed at the bird.
func _duet(m: DuelMatch,other: String) -> Node:
	var foe := m.wizard(1).f
	var me := m.wizard(0).f
	m.casters[1].pool.mana = Tuning.f("mana.max")
	m.casters[1].symbols = BOOK[other].duplicate()
	aim_at(m,foe.torso.global_position)
	aim_at(m,me.torso.global_position+Vector3.UP*2.11,1)
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(BOOK[other][-1])
	var how := {"symbols":BOOK[other],"ending":"bolt","noise":0.0,"size":0.23,"speed":1.2,"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size}
	var strokes := [pair_stroke(m,BOOK[ID],"bolt"),practised(m.casters[1],BOOK[other],"bolt",how,pen)]
	var lengths := []
	var cursors := [1,1]
	var total := 0
	for st: Stroke in strokes:
		var duration := ceili(maxf(st.released_at,st.times[-1])*HZ)
		total = maxi(total,duration)
		lengths.append(duration)
	for frame in range(1,total+1):
		for slot in 2:
			var local := frame-total+int(lengths[slot])
			if local<1:
				continue
			var ci: CasterInput = m.inputs[slot]
			if local==1:
				ci.press(ci.wand_hand())
			var st: Stroke = strokes[slot]
			var i: int = cursors[slot]
			while i<st.size() and st.times[i]<=float(local)/HZ:
				ci.look(st.points[i]-st.points[i-1])
				i += 1
			cursors[slot] = i
		await frames(1)
	for ci: CasterInput in m.inputs:
		ci.unpress(ci.wand_hand())
	await Kit.steps(self,6)
	var rival: CasterInput = m.inputs[1]
	if not t.check(m.court.caster.charged() and rival.charged(),"two real charged Bolts"):
		return null
	aim_at(m,foe.torso.global_position)
	await tap(m.court,m.court.caster.wand_hand())
	await Kit.steps(self,2)
	var c: Node = pairs_of(m).last
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if not t.check(await until(HZ/2,func():return notes.has("listening")),"ear in reach"):
		return null
	await Kit.steps(self,HZ/4)
	aim_at(m,me.torso.global_position+Vector3.UP*2.11,1)
	rival.press(rival.wand_hand())
	await frames(2)
	rival.unpress(rival.wand_hand())
	await Kit.steps(self,2)
	var e: CastEvent = m.casters[1].last_event
	if not t.check(e!=null and e.spec!=null and e.spec.form=="bolt" and e.mana_before>e.mana_after,"paid opposing release"):
		return null
	return c


func test_a_paid_hostile_bolt_returns_once_from_the_actual_perch() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,4.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _duet(m,"flare")
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		var original: CastEvent = m.casters[1].last_event
		if t.check(notes.has("recorded") and not c.birds.is_empty(),"listener caught an actual cast"):
			var saved: CastEvent = c.birds[0].route.event
			t.check(saved!=original and saved.spec!=original.spec and is_equal_approx(saved.spec.power,original.spec.power*Tuning.f("combo.payload_share")),"separate reduced copy leaves the original power alone")
			await Kit.steps(self,HZ/2)
			t.check(hits.is_empty() and not notes.has("sang_at"),"a real opportunity to silence it")
			if t.check(await until(HZ,func():return not hits.is_empty()),"returned physical contact"):
				var elapsed := float(notes.sang_at)-float(notes.heard_at)
				t.check(elapsed>=0.999 and elapsed<1.05 and notes.copy=="bolt","one second to the song")
				t.check(hits[0].h.school==original.spec.subject and hits[0].h.get_meta(&"mockingbird_echo","")=="bolt" and hits[0].h.caster_id==0,"original school and return owner")
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and not notes.has("beak") and not f.has_meta(&"hour_grip"),"no free peck or time control on a copy")
	await Kit.close(self,m)


func test_another_bird_goes_unheard_and_allows_only_one_peck() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,4.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _duet(m,ID)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(notes.has("unheard") and notes.has("beak") and hits.size()==1 and not notes.has("sang_at"),"no replay of a replay or a second summon")
	await Kit.close(self,m)


func test_chaos_scrambles_a_recording_before_the_due_frame() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,4.32,5.0)
	var hits := gravity_hits(m,m.wizard(1).f,ORDER)
	var c := await _duet(m,"flare")
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		if t.check(notes.has("recorded") and not c.birds.is_empty(),"loaded beak"):
			var bird: Node3D = c.birds[0]
			pairs_of(m).touch("chaos","bolt",bird.global_position)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("scrambled") and not is_instance_valid(bird) and hits.is_empty(),"the real scheduled blow never lands")
	await Kit.close(self,m)


func test_silence_while_waiting_cancels_the_fallback_peck() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.56,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("listening")),"paper bird present"):
			var bird: Node3D = c.birds[0]
			t.eq(bird.get_meta(&"raised_by",-1),m.wizard(0).f.get_instance_id(),"owner's live summon")
			pairs_of(m).touch("sound","bolt",bird.global_position)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("silenced") and not is_instance_valid(bird) and hits.is_empty() and not notes.has("beak"),"sound spends the one response")
	await Kit.close(self,m)
