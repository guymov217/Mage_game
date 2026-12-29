extends "res://tests/dark_floor_kit.gd"
const ID := "smoke_foldling"
const ORDER := "beasts+shadow"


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
		t.eq(offer.call(),"rune","moving lane")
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
		t.check(await until(HZ*2,func():return notes.get("ambush",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_real_lamp_delays_a_bite_until_dark_then_air_clears_the_smoke() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.72,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var lamp := hand_lamp(m.court,f.torso.global_position+UP*0.74)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"a real runner"):
		var body: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("waiting_light")),"visible lamp blocks a bite at the skin"):
			t.check(hits.is_empty() and c.clouds.is_empty() and body.global_position.distance_to(body.origin)>1.5,"the sprint alone is harmless")
			lamp.visible = false
			if t.check(await until(HZ,func():return notes.has("ambush")),"the dark gives an opening"):
				t.check(notes.has("dim") and pairs_of(m).blinded(f) and c.pets.is_empty(),"one blind and a vanished runner")
				pairs_of(m).touch("air","bolt",notes.smoke)
				t.check(c.clouds.is_empty() and not pairs_of(m).blinded(f),"air recovers sight immediately")
				await Kit.steps(self,9)
				t.check(hits.size()==1,"one actual bite")
	await Kit.close(self,m)


func test_psychic_stops_a_sprinting_body_before_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.26,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one commissioned actor"):
		var notes: Dictionary = c.told
		var body: CharacterBody3D = c.pets[0]
		pairs_of(m).touch("psychic","bolt",body.global_position+UP*0.17)
		t.check(c.pets.is_empty() and not body.has_meta(&"raised_by"),"summon cap released")
		await Kit.steps(self,HZ)
		t.check(notes.has("scared") and not notes.has("pressure") and not notes.has("smoke"),"no bite or cover after a scare")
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
