extends "res://tests/dark_floor_kit.gd"
const ID := "carrion"
const ORDER := "necromancy+beasts"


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
		t.check(await until(HZ*2,func():return notes.has("bird") and notes.get("bone_receipt",-1)==id and notes.get("pressure",-1)==id),"the real moving creature paid for the bird")
	await shut(d)


func test_one_nest_one_slot_and_a_return_trip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*2.67
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var p := cold_arm(m,at+Vector3.BACK*0.73)
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("nest")==p),"the actor perched on the real cut"):
			var body: CharacterBody3D = c.birds[0]
			t.check(body.has_meta(&"raised_by") and p.get_meta(&"ord_carrion_nest")==body and not p.has_meta(&"ossuary_spent"),"the bird reserves one slot and leaves the corpse available")
			if t.check(await until(HZ*2,func():return notes.has("peck")),"the bird dives into a real enemy"):
				t.check(notes.peck.fighter==f and body.global_position.distance_to(p.global_position)>0.96,"the beak and the perch are in different places")
				t.check(await until(HZ,func():return notes.has("perched")),"returns to its exact nest")
			pairs_of(m).touch("life","bolt",p.global_position)
			t.check(c.birds.is_empty() and not body.has_meta(&"raised_by") and not p.has_meta(&"ord_carrion_nest"),"Life frees both leases")
	await Kit.close(self,m)


func test_moving_and_burning_the_nest() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.31
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var p := cold_arm(m,at+Vector3.BACK*0.69)
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("nest")==p),"nest found"):
			var bird: CharacterBody3D = c.birds[0]
			p.global_position += Vector3.LEFT*1.44
			await Kit.steps(self,HZ/3)
			t.check(bird.global_position.distance_to(p.global_position)<0.54,"the moving arm takes the perch with it")
			pairs_of(m).touch("fire","bolt",p.global_position)
			t.check(notes.has("burnt_nest") and not notes.has("peck") and c.birds.is_empty(),"burning the physical limb denies the dive")
	await Kit.close(self,m)


func test_no_corpse_single_pursuit_and_psychic() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.71,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f)+Vector3.LEFT*1.84)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("wild")),"empty floor admits one wild bird"):
			t.eq(c.birds.size(),1,"a single pursuit")
			var bird: CharacterBody3D = c.birds[0]
			pairs_of(m).touch("psychic","bolt",bird.global_position)
			t.check(notes.has("scared") and not notes.has("peck") and not bird.has_meta(&"raised_by"),"a scare releases the slot without a hit")
	await Kit.close(self,m)
