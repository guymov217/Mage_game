extends "res://tests/dark_floor_kit.gd"
const ID := "tamer"
const ORDER := "psychic+beasts"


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
		t.check(await until(HZ*2,func():return notes.has('brow') and notes.brow.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func _friendly_lens() -> void:
	var m := await duel()
	await lane(m, 5.83, 5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f, m.wizard(0).f]:
		body.set_meta(&"duel_side", 0)
		body.set_meta(&"duel_players", 4)
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		# PsychicGaze records the lens passing through a friend. No
		# friendly brow is struck and no companion can change hands.
		t.check(notes.has("passed") and hits.is_empty() and not notes.has("pressure")
				and not notes.has("burned") and not notes.has("brow") and not notes.has("tame")
				and not notes.has("turned") and not notes.has("bite"), "the lens passes a teammate harmlessly")
	await Kit.close(self, m)


func test_bot_opportunities() -> void:
	await _friendly_lens()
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
		t.eq(offer.call(),"wall","crossing lane")
		foe.airborne = true
		t.eq(offer.call(),"","no trap under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func _steal(id: String,sky: bool) -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,6.74,5.0)
	var owner := m.wizard(1).f
	var caster := m.wizard(0).f
	# The second seat keeps the six duel forms until its own paid
	# pair's lab book is opened. Both hands still draw through input.
	m.casters[1].forms_allowed = Pairs.forms_of(BOOK[id]).duplicate()
	var first := await rival_casts(m,BOOK[id],"raise")
	if windy_paid(first,id,"raise"):
		var prior: Array = first.birds if sky else first.pets
		if t.check(prior.size()==1,"one paid rival familiar"):
			var actor = prior[0]
			# Park the runner during the second player's drawing so the
			# test measures allegiance rather than a race to the wand.
			actor.ready_at = float(first.age)+6.0
			var serial: int = actor.get_instance_id()
			var initial: float = actor.health if sky else actor.hp
			t.eq(actor.get_meta(&"raised_by",-1),owner.get_instance_id(),"original slot")
			var c := await cast_pair(m,BOOK[ID],"bolt",owner.torso.global_position)
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				if t.check(await until(HZ,func():return notes.has("turned")),"gaze turns a paid opponent summon"):
					t.check(is_instance_valid(actor) and notes.turned==serial and not prior.has(actor) and not notes.has("tame"),"same actor leaves the previous controller")
					t.check(actor.pair==c and actor.get_meta(&"raised_by",-1)==caster.get_instance_id(),"same ticket on the new side")
					t.check(is_equal_approx(initial,float(actor.health if sky else actor.hp)),"no healing on handover")
					if t.check(await until(HZ*2,func():return notes.has("bite")),"turned beast reaches former owner"):
						t.check(notes.attacker==serial and notes.bite.fighter==owner,"no substitute body or friendly bite")
	await Kit.close(self,m)


func test_a_real_iron_runner_changes_side() -> void:
	await _steal("feral_shock",false)


func test_a_paid_watch_bird_changes_side() -> void:
	await _steal("mockingbird",true)


func test_a_turned_back_lets_the_lens_and_tame_pass() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*7.0,1)
		await Kit.steps(self,HZ)
		t.check(notes.has("passed") and hits.is_empty() and not notes.has("tame"),"no brow or new summon on an averted face")
	await Kit.close(self,m)


func test_no_companion_means_one_new_animal_and_a_real_counter() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tame")),"fallback on a visible unaccompanied foe"):
			var pet: Node3D = c.pets[0]
			t.check(c.pack.size()==1 and not notes.has("turned") and notes.brow==f.head,"one real tame body and one brow impact")
			await Kit.steps(self,8)
			pairs_of(m).touch("psychic","bolt",pet.global_position+Vector3.UP*0.26)
			await Kit.steps(self,HZ)
			t.check(notes.has("scared") and not is_instance_valid(pet) and hits.size()==1,"a later psychic contact drives off this animal")
	await Kit.close(self,m)
