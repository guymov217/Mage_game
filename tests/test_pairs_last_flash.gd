extends "res://tests/dark_floor_kit.gd"
const ID := "last_flash"
const ORDER := "illusion+light"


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


func test_a_flash_breaks_its_own_lenses_and_a_rivals_live_double() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	# The second desk keeps duel endings until its own pair is equipped.
	m.casters[1].forms_allowed = Pairs.forms_of(BOOK.perfect_quartet).duplicate()
	var foe := await rival_casts(m,BOOK.perfect_quartet,"imbue")
	if not t.check(is_instance_valid(foe) and foe.echoes.size()==3,"the other mage wore three live images"):
		await Kit.close(self,m)
		return
	var prior: Dictionary = foe.told
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pictures.size()==3,"three false rays before impact"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("flared")),"the real ray arrived"):
			t.check(prior.has("revealed") and notes.has("revealed") and c.pictures.is_empty(),"both casts lost their false images")
			t.check(hits.size()==1 and notes.get("flash")==f and pairs_of(m).blinded(f),"one hit and a real sight penalty for the viewer")
			t.check(not RuneTrap.claim_control(f,0.18),"the flash owns a shared immunity window")
			t.check(await until(HZ,func():return not pairs_of(m).blinded(f)),"the glare fades")
	await Kit.close(self,m)


func test_a_turn_avoids_the_blind_without_avoiding_the_hit() -> void:
	var m := await duel()
	await lane(m,8.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
		t.check(await until(HZ,func():return notes.has("averted")) and hits.size()==1 and not pairs_of(m).blinded(f),"the unobserved flare only lands its blunt hit")
	await Kit.close(self,m)


func test_shadow_eats_only_the_actual_ray() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one real member"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("shadow","pulse",p.pos)
		t.check(not p.in_flight() and c.pictures.size()==3,"the bluff passes a shadow counter")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("flash") and not pairs_of(m).blinded(f),"no hidden hit or flash from an image")
	await Kit.close(self,m)


func test_shadow_at_the_victim_suppresses_the_payload_only() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.43,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("shadow","pulse",f.head.global_position)
		t.check(await until(HZ,func():return notes.has("darkened")) and hits.size()==1 and not notes.has("flash"),"only the physical impact reaches the darkened victim")
	await Kit.close(self,m)
