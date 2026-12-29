extends "res://tests/dark_floor_kit.gd"
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const ID := "firefly"
const ORDER := "beasts+light"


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


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_the_lamp_follows_one_body_and_water_ends_its_reveal() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.08,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("orbit")),"an actual sting"):
			var body = c.birds[0]
			var at: Vector3 = body.global_position
			t.check(Reveal.marked(f) and marks.orbit==f.get_instance_id() and marks.has("paid_off"),"the bitten body carries its lamp")
			await Kit.steps(self,9)
			t.check(body.global_position.distance_to(at)>0.06 and c.glows()[0].at==body.global_position,"a real moving point light")
			pairs_of(m).touch("water","bolt",body.global_position)
			t.check(not Reveal.marked(f) and marks.has("drowned") and body.collision_layer==0 and not body.has_meta(&"raised_by"),"no lamp, slot or reveal after a soak")
	await Kit.close(self,m)


func test_a_shadow_smothers_only_its_own_light() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.08,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("orbit")),"one firefly"):
			var witness := Node.new()
			m.court.add_child(witness)
			Reveal.mark(witness,f)
			pairs_of(m).touch("shadow","bolt",c.birds[0].global_position)
			t.check(marks.has("smothered") and c.lit.is_empty() and c.glows().is_empty() and Reveal.marked(f),"a different source survives")
			Reveal.clear(witness,f)
			t.check(not Reveal.marked(f),"last light removed")
			witness.queue_free()
	await Kit.close(self,m)


func test_an_earlier_control_prevents_the_sting_flash_but_not_a_burn() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.22,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.71),"existing control")
		if t.check(await until(HZ,func():return marks.has("orbit")),"one contact"):
			await Kit.steps(self,5)
			t.check(not marks.has("flash") and Reveal.marked(f),"no extra control")
			t.check(hits.size()==1 and hits[0].h.kind=="burn" and hits[0].h.heat>0.0,"one hot pit")
	await Kit.close(self,m)


func test_psychic_before_takeoff_removes_the_whole_nova_flock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.44,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.birds.size()==1 and c.tails.size()==1,"one living queen and a queued spark"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("psychic","bolt",c.birds[0].global_position)
		t.check(c.birds.is_empty() and c.tails.is_empty(),"the queen took her sparks")
		await Kit.steps(self,HZ)
		t.check(marks.has("scared") and not Reveal.marked(f) and not marks.has("pressure"),"no delayed reveal or sting")
	await Kit.close(self,m)


func test_direct_court_removal_releases_the_orbit_before_next_step() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("orbit")),"a real lamp on its target"):
			var body: Node = c.birds[0]
			t.check(Reveal.marked(f),"the light has an active claim")
			body.get_parent().remove_child(body)
			t.check(c.birds.is_empty() and c.lit.is_empty() and not Reveal.marked(f),"direct removal released the mark synchronously")
			body.queue_free()
	await Kit.close(self,m)
