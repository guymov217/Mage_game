extends "res://tests/dark_floor_kit.gd"
const ID := "quickling"
const ORDER := "time+beasts"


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
		t.check(await until(HZ*2,func():return notes.has('hatch') and notes.get("pressure",-1)==who),"contact on a live toad")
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
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_local_clock_and_two_real_bites_at_different_sizes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hatch")),"egg opens at the paid contact"):
			var body = c.pets[0]
			t.check(is_equal_approx(float(notes.hatch),float(c.cfg.hp)*Tuning.f("combo.time_beasts.start_frac")),"one living hatchling with juvenile health")
			t.check(c.slow.speed(f)<1.0 and c.slow.speed(m.wizard(0).f)==1.0 and not body.has_meta(&"hour_grip"),"only the enemy is slowed")
			if t.check(await until(HZ*2,func():return hits.size()>=2),"front then first bite"):
				var first: float = notes.share
				t.check(hits[1].h.kind=="cut" and first<Tuning.f("combo.payload_share"),"early contact is a light cut")
				if t.check(await until(HZ*2,func():return hits.size()==3),"second bite after growth"):
					t.check(notes.has("grown") and is_equal_approx(float(notes.share),Tuning.f("combo.payload_share")),"adult at the bubble rim")
					t.check(hits[2].h.momentum()>hits[1].h.momentum() and hits[2].h.kind=="cut" and first<notes.share,"stronger paid bite")
					t.check(not f.has_meta(&"hour_grip"),"time restored after the bubble")
	await Kit.close(self,m)


func test_chaos_stunts_the_cub_without_killing_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hatch")),"living small cub"):
			var body = c.pets[0]
			var health: float = body.hp
			pairs_of(m).touch("chaos","bolt",notes.hour)
			await Kit.steps(self,HZ/3)
			t.check(notes.has("stunted") and is_instance_valid(body) and is_equal_approx(float(body.hp),health),"health stops growing on the same actor")
			t.check(not f.has_meta(&"hour_grip") and c.slow.speed(f)==1.0,"immediate release")
			if t.check(await until(HZ,func():return notes.has("bite")),"small animal still bites"):
				t.check(is_equal_approx(float(notes.stunted),float(notes.share)) and not notes.has("grown"),"juvenile damage survives the pop")
	await Kit.close(self,m)


func test_a_real_pebble_can_kill_the_hatchling() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hatch")),"fresh hatchling"):
			var pet: Node3D = c.pets[0]
			var rock := m.court.solid.spawn({"cast":39811,"mat":"stone_pebble","school":"earth","pos":pet.global_position+Vector3.UP*0.97,"caster":f,"vel":Vector3.DOWN*13.7,"mass_kg":0.57,"g":0.0})
			t.check(rock!=null and await until(HZ/2,func():return notes.has("slain")),"incoming stone really intersects the small summon")
			await Kit.steps(self,HZ*2)
			t.check(not is_instance_valid(pet) and hits.size()==1 and not notes.has("grown") and not notes.has("bite"),"no phantom growth or bite after death")
	await Kit.close(self,m)


func test_psychic_drives_off_the_cub_but_keeps_the_clock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.88,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hatch")),"one owner slot"):
			var pet: Node3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",pet.global_position+Vector3.UP*0.26)
			await Kit.steps(self,5)
			t.check(notes.has("scared") and not is_instance_valid(pet) and c.slow.speed(f)<1.0,"psychic only dismisses the animal")
			await Kit.steps(self,HZ*2)
			t.check(not f.has_meta(&"hour_grip") and not notes.has("bite"),"the remaining clock expires cleanly")
	await Kit.close(self,m)

func test_popping_the_clock_before_the_rolling_egg_arrives() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/4,func():return notes.has("egg")),"a paid beam has a rolling egg"):
			t.check(not notes.has("hatch"),"the clock is still ahead of the animal")
			pairs_of(m).touch("chaos","bolt",notes.hour)
			m.court.caster.unpress(m.court.caster.wand_hand())
			if t.check(await until(HZ,func():return notes.has("hatch")),"the original egg still arrives"):
				var cub: CharacterBody3D = c.pets[0]
				await Kit.steps(self,HZ/5)
				t.check(cub.route.frozen and is_equal_approx(float(cub.route.fraction),Tuning.f("combo.time_beasts.start_frac")),"no extra health or bite from the cancelled clock")
				t.check(not notes.has("grown") and c.slow.speed(f)==1.0,"the cancelled slow did not come back")
	await Kit.close(self,m)
