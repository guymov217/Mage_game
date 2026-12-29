extends "res://tests/dark_floor_kit.gd"
const ID := "mender"
const ORDER := "beasts+life"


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


func test_friendly_bolt_closes_the_worst_cut_then_waits() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.88,5.0)
	var f := m.wizard(1).f
	for ally: Fighter in [f,m.wizard(0).f]:
		ally.set_meta(&"duel_side",0)
		ally.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		f.torso.bleed = 1.94
		f.head.bleed = 0.87
		if t.check(await until(2*HZ,func():return notes.has("lick")),"a real visit reached the ally"):
			t.check(notes.lick==f.torso and f.torso.bleed==0.0 and f.head.bleed>0.0,"worst first")
			await Kit.steps(self,HZ/3)
			t.check(notes.get("healed")==1 and f.head.bleed>0.0 and hits.is_empty(),"one tongue, one clock and no friendly blow")
			if t.check(is_instance_valid(c) and not c.pets.is_empty(),"the healer is still physically present"):
				pairs_of(m).touch("psychic","bolt",c.pets[0].global_position+UP*0.27)
				await Kit.steps(self,HZ)
				t.check(notes.get("healed")==1 and not notes.has("bite"),"psychic stops further treatment")
	await Kit.close(self,m)


func test_the_vine_is_tied_to_the_paid_shin_and_burns() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("rooted")),"a hostile bite claimed control"):
			var grip: Node = c.pins[0].grip
			t.check(not hits.is_empty() and hits[0].part==notes.rooted and grip.limbs==[notes.rooted],"only the bitten leg is tied")
			t.check(notes.rooted in RuneTrap.shins_of(f) and grip.left>0.0,"a grounded living shin")
			pairs_of(m).touch("fire","bolt",grip.anchor)
			t.check(grip.done and c.pets.is_empty(),"fire frees the leg and scares off the animal")
	await Kit.close(self,m)


func test_raise_treats_the_caster_but_never_sets_bone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.62,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"raise",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		var arm: VoxelPart = me.by_name["forearmL"]
		arm.fracture = 1
		arm.bleed = 1.68
		var before := me.blood
		if t.check(await until(HZ*2,func():return notes.has("healed")),"a guard attended its owner"):
			t.check(arm.bleed==0.0 and arm.fracture==1 and me.blood<=before,"bleeding stopped with no bone repair or refund")
			t.check(not notes.has("pressure"),"no remote attack during nursing")
	await Kit.close(self,m)


func test_incursion_into_a_moving_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(2*HZ,func():return notes.get("receipt")==id and notes.has("bite")),"a real animal lost cells to the mender")
	await shut(d)
