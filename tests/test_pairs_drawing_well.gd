extends "res://tests/aperture_kit.gd"
const ID := "drawing_well"
const ORDER := "size+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_levitation_frees_real_feet_for_the_rest_of_the_well() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.47,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.has("pull")),"the sink holds the feet"):
			var q: Dictionary=c.fields[0]
			var r := float(q.r)
			pairs_of(m).touch("levitation","bolt",f.torso.global_position)
			t.check(notes.get("free")==id and notes.has("updraft"),"room above for a small release impulse")
			await Kit.steps(self,HZ/5)
			t.check(float(q.r)>r and c.spared.has(id),"the well grows but cannot recapture him")
	await Kit.close(self,m)


func test_reverse_starts_wide_and_gives_ground_back() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.95,5.0)
	var c := await small_cast(m,ID,m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("well")),"a real reversed size cast"):
			var q: Dictionary=c.fields[0]
			var before := float(q.r)
			await Kit.steps(self,HZ/4)
			t.check(c.reverse and before>float(q.peak) and float(q.r)<before,"the feet get their lane back")
	await Kit.close(self,m)


func test_burst_pulls_only_free_rubble_and_can_catch_the_caster() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.9,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary=c.told
		var at := foot_of(me)
		var piece := hour_stone(m,at+Vector3.RIGHT*1.52+UP*0.092)
		var claimed := hour_stone(m,at+Vector3.RIGHT*2.17+UP*0.092)
		claimed.set_meta(&"hour_debris",self)
		var before := piece.global_position
		if t.check(await until(HZ,func():return notes.has("gather")),"stone within the growing rim"):
			me.teleport(at+Vector3.LEFT*1.41,true)
			await Kit.steps(self,HZ/4)
			t.check(not piece.freeze and piece.global_position.x<before.x-0.021 and claimed.freeze,"only free rubble slides inward")
			t.check(notes.has("own_pull") and not notes.has("pressure"),"real self-risk without a self-hit")
	await Kit.close(self,m)
