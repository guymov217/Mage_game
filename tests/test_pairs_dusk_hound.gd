extends "res://tests/dark_floor_kit.gd"
const ID := "dusk_hound"
const ORDER := "shadow+beasts"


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
	var m := await lab_match(BOOK[ID])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.38)
		var notes: Dictionary = c.told
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(UP).length()>0.29,"real forward motion before contact")
		if t.check(await until(HZ*2,func():return notes.has("bite")),"the hound catches a moving foe"):
			await Kit.steps(self,4)
			t.check(hits.size()==2 and hits[0].h.school=="shadow" and hits[1].h.school=="beasts","a wisp then one real bite")
			t.check(float(c._given[f.get_instance_id()])<=float(c.budget),"one shared impulse ceiling")
	await Kit.close(self,m)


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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
		t.check(await until(HZ*2,func():return notes.get("bite",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_reveal_preserves_a_biting_hound_and_psychic_releases_the_grip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.01,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("summon")),"a real body arrived"):
			var body: CharacterBody3D = c.pets[0]
			t.check(body.has_meta(&"raised_by") and body.collision_layer!=0,"a physical summon slot")
			pairs_of(m).touch("light","bolt",body.global_position+UP*0.24)
			t.check(notes.has("revealed") and not body.dark and not body.dead,"light reveals the body")
			if t.check(await until(HZ,func():return notes.has("clamped")),"the revealed animal can still grab"):
				var hold: Node = body.tether
				t.check(body.mouth.fighter==f and not hold.done,"the bite follows the real limb")
				pairs_of(m).touch("psychic","bolt",body.global_position+UP*0.23)
				t.check(notes.has("scared") and hold.done and not body.has_meta(&"raised_by") and c.pets.is_empty(),"the scare frees grip and slot")
	await Kit.close(self,m)


func test_pair_of_hounds_respects_other_summons() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.0,5.0)
	var slot := Node.new()
	m.court.add_child(slot)
	slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		t.check(c.pets.size()==1 and c.told.has("full") and c.pets[0].small,"one of two places remains")
		c.retire()
		t.check(c.pets.is_empty() and slot.has_meta(&"raised_by"),"another summon keeps its place")
	await Kit.close(self,m)


func test_waiting_mantle_follows_fixture_light_before_any_attack() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.2, 5.0)
	dim_hall(m.court)
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.pets.size() == 1, "one physical coat animal"):
		var pet: CharacterBody3D = c.pets[0]
		if t.check(await until(HZ / 3, func(): return is_instance_valid(pet) and pet.waiting and pet.dark), "the untouched heel is dark"):
			var lamp := hand_lamp(m.court, pet.global_position + UP * 1.74)
			t.check(await until(HZ / 3, func(): return is_instance_valid(pet) and not pet.dark), "a fixture reveals its body")
			lamp.visible = false
			t.check(await until(HZ / 3, func(): return is_instance_valid(pet) and pet.dark), "eyes alone remain when it goes out")
			t.check(is_instance_valid(c) and c.coat > 0.0 and c.struck.is_empty() and not c.told.has("shed"), "looking never spends the coat")
	await Kit.close(self, m)
