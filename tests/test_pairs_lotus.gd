extends "res://tests/dark_floor_kit.gd"
const ID := "lotus"
const ORDER := "nature+psychic"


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


func test_aimed_side_sets_the_petals_and_one_physical_step_not_a_camera_change() -> void:
	for sign_: float in [-1.0,1.0]:
		var m := await duel()
		await lane(m,6.11,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var side := Vector3.BACK*sign_
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+side*0.32)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("warn")),"visible petals in the actual gaze"):
				var look: Vector3 = m.inputs[1].cam.look_dir()
				var hand: int = m.inputs[1].wand_hand()
				var pos := f.torso.global_position
				t.check((notes.petal as Vector3).dot(side)>0.93 and not notes.has("sidestep"),"caster chooses the side, warning comes first")
				if t.check(await until(HZ,func():return notes.has("sidestep")),"continued looking triggers one sideways force"):
					var expiry: float = RuneTrap._cc_until[f.get_instance_id()]
					await Kit.steps(self,8)
					t.check((f.torso.global_position-pos).dot(side)>0.029 and (notes.side as Vector3).dot(side)>0.93,"real motion in advertised direction")
					t.check(look.is_equal_approx(m.inputs[1].cam.look_dir()) and m.inputs[1].wand_hand()==hand,"player retains aim and hand")
					await Kit.steps(self,HZ*2)
					t.check(hits.size()==1 and RuneTrap._cc_until[f.get_instance_id()]==expiry,"one shin hit and no stacked control")
		await Kit.close(self,m)


func test_averting_eyes_cancels_the_warning_and_light_prevents_a_second_try() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("warn")),"gaze is real"):
			var s: Dictionary = c.stand.trees[0]
			aim_at(m,f.torso.global_position+Vector3.BACK*5.0,1)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("averted") and not notes.has("sidestep"),"turning away beats the flower")
			pairs_of(m).touch("light","blunt",f.head.global_position)
			aim_at(m,c._centre(s),1)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("cleared") and not notes.has("sidestep") and RuneTrap.claim_control(f,0.09),"Light protects a second look without spending immunity")
	await Kit.close(self,m)


func test_a_real_bloom_is_cheap_to_cut_or_burn_and_uses_one_wall_seat() -> void:
	for school: String in ["blades","fire"]:
		var m := await duel()
		await lane(m,5.61,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("warn")),"living shoot in the crossing"):
				var s: Dictionary = c.stand.trees[0]
				var slot: SpellFx = c.stand.cover
				t.check(is_instance_valid(s.body) and s.body.kind=="wood" and is_instance_valid(slot) and not slot.done,"real wood and a live slot")
				pairs_of(m).touch(school,"cut" if school=="blades" else "blunt",c._centre(s))
				t.check(c.stand.trees.is_empty() and notes.has("cut" if school=="blades" else "burnt"),"one counter fells the bloom")
				await Kit.steps(self,HZ/2)
				t.check(not notes.has("sidestep") and (not is_instance_valid(slot) or slot.done),"no invisible trap or occupied wall seat")
		await Kit.close(self,m)


func test_creature_uses_its_own_visible_brain_heading_and_can_break_sight() -> void:
	var d := await room("alchemy_toad")
	var f: Creature = d.active[0]
	var c := await cast_at(d,f,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("flower")),"living toad grew its own bloom"):
			var s: Dictionary = c.stand.trees[0]
			t.check(preload("res://scripts/duel/pairs/sight_garden.gd").direction(c,f).is_equal_approx(f.brain.gaze_axis().normalized()),"the creature's heading is independent of the camera")
			c.flame(c._centre(s),0.76)
			await Kit.steps(self,HZ/2)
			t.check(not notes.has("sidestep") and notes.has("burnt"),"the counter works in a creature room")
	await shut(d)
