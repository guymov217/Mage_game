extends "res://tests/menagerie_kit.gd"
const ID := "paper_menagerie"
const ORDER := "beasts+chaos"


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
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_installed_deck_and_tell() -> void:
	verify_pool(ORDER)


func test_native_folding_lurker_links_only_the_bitten_opponent() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"nature")})
	await lane(m,5.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_book(c,ORDER)
		t.check(c.settled=="beasts+nature" and c.plays.size()==1,"a single real Root Lurker")
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("leash") and not hits.is_empty()),"the rolled animal bit and tied an ankle"):
			var ankle: VoxelPart = notes.leash
			t.check(notes.has("unfolded") and ankle==hits[0].part and ankle.fighter==f and notes.pressure==f.get_instance_id(),"the original draw and its physical hit agree")
			pairs_of(m).touch("blades","cut",notes.wood.global_position+UP*0.31)
			t.check(notes.get("loose")=="cut" and c.actor.stems.is_empty(),"the native counter still severs it")
	await Kit.close(self,m)


func test_the_folding_creature_has_a_real_caster_and_a_counter() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"nature")})
	await lane(m,8.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.actor.pets.size()==1,"a solid animal already occupies the lane"):
		var animal: Node3D = c.actor.pets[0]
		var notes: Dictionary = c.told
		t.check(animal.get_meta(&"raised_by")==c.source.get_instance_id() and animal.pair==c.actor,"only this caster's animal refolds")
		var paint := []
		c._marks(paint)
		t.check(not paint.is_empty() and c.age<Tuning.f("combo.chaos.beast_fold_s"),"the magenta shell exists before the reveal")
		pairs_of(m).touch("psychic","bolt",animal.global_position+UP*0.25)
		t.check(notes.has("scared") and not animal.has_meta(&"raised_by"),"the owner lost a real slot occupant")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("leash"),"no hidden attack remained")
	await Kit.close(self,m)


func test_time_erases_the_moving_silhouette_without_a_ghost_bite() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"nature")})
	await lane(m,8.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.actor.pets.is_empty(),"live animal"):
		var animal: Node3D = c.actor.pets[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(animal) and animal.path>1.1),"the silhouette moved independently"):
			pairs_of(m).touch("time","bolt",animal.global_position+UP*0.31)
			t.check(notes.has("rewound") and not animal.has_meta(&"raised_by"),"rewind followed this animal")
			await Kit.steps(self,2*HZ)
			t.check(hits.is_empty() and not notes.has("bite"),"no ghost contact")
	await Kit.close(self,m)


func test_a_blood_contact_is_not_a_second_paid_body() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"blood")})
	await lane(m,5.29,5.0)
	var f := m.wizard(1).f
	f.torso.bleed = 0.73
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_book(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.settled=="beasts+blood" and not Grammar.extras(c.spec).has("blood_price") and is_zero_approx(c.ev.blood_debt),"only the native mosquito contact was bought")
		t.check(await until(2*HZ,func():return not hits.is_empty()),"a real puncture reached the chosen owner")
		t.check(notes.get("pressure")==f.get_instance_id(),"no adjacent fighter received the credit")
	await Kit.close(self,m)


func test_one_free_slot_cannot_be_charged_for_a_two_body_herder() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"animation",1)})
	await lane(m,5.36,5.0)
	var owner := m.wizard(0).f
	for i: int in Tuning.i("duel.max_summons")-1:
		var occupied := Node.new()
		occupied.set_meta(&"raised_by",owner.get_instance_id())
		m.court.add_child(occupied)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_book(c,ORDER)
		t.check(c.ticket.stock==1 and c.settled!="beasts+animation","the unaffordable pair was excluded before payment")
		var row: Dictionary = c.ticket.tickets[0]
		var bill := Cards.Tariff.tariff(row.order)
		t.check(row.order==c.settled and is_equal_approx(float(bill.total),float(c.ticket.price.total)),"the charged outcome is the one actually launched")
	await Kit.close(self,m)
