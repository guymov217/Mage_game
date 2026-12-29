extends "res://tests/dark_floor_kit.gd"
const ID := "falcon"
const ORDER := "telekinesis+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("bite") and notes.bite.fighter==a and notes.get("pressure",-1)==id),"the launched bird reaches moving flesh")
	await shut(d)


func test_committed_miss_has_no_pursuit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.head.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.birds.size()==1,"one thrown hull"):
		var b: CharacterBody3D = c.birds[0]
		var axis: Vector3 = b.axis
		var notes: Dictionary = c.told
		f.teleport(foot_of(f)+Vector3.BACK*1.91,true)
		aim_at(m,f.torso.global_position)
		await Kit.steps(self,HZ/7)
		if t.check(is_instance_valid(b),"still airborne"):
			t.check((b.heading as Vector3).dot(axis)>0.999,"moving the reticle never bends a launch")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("bite") and not f.has_meta(&"ord_falcon_rider"),"the shifted opponent escaped")
	await Kit.close(self,m)


func test_a_stationary_hand_cannot_auto_peck_and_both_counters_release() -> void:
	for counter: String in ["psychic","arcane"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.41,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.head.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("mounted")),"a real bite is followed by a rider"):
				var body: CharacterBody3D = c.birds[0]
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and not notes.has("pecks") and not pairs_of(m).blinded(f),"one bite and no automatic assault or full blindness")
				var viewer := m.wizard(1)
				var author := m.wizard(0)
				var d := author.tip()-f.head.global_position
				var yaw := viewer.face_yaw
				viewer.face_yaw = atan2(d.x,d.z)+0.81
				var left := m.court.can_read_trace(viewer,author)
				viewer.face_yaw = atan2(d.x,d.z)-0.81
				var right := m.court.can_read_trace(viewer,author)
				viewer.face_yaw = yaw
				t.check(left!=right,"opposite margins never hide the same trace together")
				if t.check(is_instance_valid(body) and f.has_meta(&"ord_falcon_rider"),"the wing still belongs to the same head"):
					pairs_of(m).touch(counter,"bolt",body.global_position)
					t.check(c.birds.is_empty() and not body.has_meta(&"raised_by") and not f.has_meta(&"ord_falcon_rider"),"counter clears the lease and slot immediately")
		await Kit.close(self,m)


func test_real_held_release_with_a_deliberate_flick() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.54,5.0)
	var f := m.wizard(1).f
	var ci := m.court.caster
	var hits := gravity_hits(m,f,ORDER)
	aim_at(m,f.head.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke:return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"a real launch is charged"):
		var hand := ci.wand_hand()
		aim_at(m,f.head.global_position)
		ci.press(hand)
		await Kit.steps(self,2)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("mounted")),"rider settled"):
				await Kit.steps(self,HZ/2)
				for side: float in [-1.0,1.0,-1.0]:
					aim_at(m,f.head.global_position+Vector3.BACK*0.23*side)
					await Kit.steps(self,HZ/3+2)
				t.check(int(notes.get("pecks",0))>=1 and int(notes.get("pecks",0))<=Tuning.i("combo.tk_beasts.pecks"),"bounded pecks from real held aim")
				t.check(hits.size()>1 and not pairs_of(m).blinded(f),"additional real cuts without a blind")
		ci.unpress(hand)
	await Kit.close(self,m)


func test_a_new_paid_cast_cannot_steer_the_previous_falcon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.54,5.0)
	var f := m.wizard(1).f
	var ci := m.court.caster
	var c := await cast_pair(m,BOOK[ID],"bolt",f.head.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mounted")),"a real living rider"):
			# A fast bird mounts inside the previous shot's fire grace.
			# A press that early is consumed instead of starting a stroke.
			var ready := await until(HZ / 2, func(): return ci.can_begin(ci.wand_hand()))
			t.check(ready, "the wand accepts the next stroke while the first bird rides")
			aim_at(m,f.head.global_position)
			m.casters[0].pool.mana = Tuning.f("mana.max")
			await draw(m.court,pair_stroke(m,BOOK[ID],"bolt",0.24),ci.wand_hand())
			if t.check(ci.charged(),"the next real stroke charged during the ride"):
				var hand := ci.wand_hand()
				aim_at(m,f.head.global_position+Vector3.BACK*2.24)
				ci.press(hand)
				await Kit.steps(self,2)
				var next: Node = pairs_of(m).last
				if windy_paid(next,ID,"bolt") and t.check(is_instance_valid(c) and next!=c and not c.birds.is_empty(),"the old rider and new cast overlap"):
					t.check(not c._held() and next._held(),"the newest paid event owns the held aim")
					var body: CharacterBody3D = c.birds[0]
					c._aim(body,1.0/HZ)
					t.check(not (body.route.last as Vector3).is_finite() and not notes.has("pecks"),"the stale aim has no queued peck")
				ci.unpress(hand)
	await Kit.close(self,m)
