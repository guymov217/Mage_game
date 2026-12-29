extends "res://tests/held_strike_kit.gd"
const ID := "held_strike"
const ORDER := "shadow+time"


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


func test_next_real_stroke_not_the_flying_wisp_pays_for_one_hit() -> void:
	var m := await duel()
	await lane(m,6.4,5.0)
	var ci: CasterInput = m.inputs[0]
	var f := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("waiting")),"first receipt is a pending strike"):
			t.check(hits.is_empty() and not notes.has("paid_off"),"no early damage")
			ci.press(ci.wand_hand())
			if t.check(ci.drawing,"can still write"):
				var start := ci.pen
				ci.look(Vector2(82.0,-61.0))
				var samples := ci.stroke.points.duplicate()
				await Kit.steps(self,4)
				t.check(ci.drawing and ci.stroke.points==samples and ci.pen.distance_to(start)>32.0,"visual kick leaves sampled hand intact")
				t.check(notes.has("written") and notes.has("pressure") and not notes.has("timeout"),"stroke releases the strike")
				t.eq(hits.size(),1,"actual new stroke spends one blow")
				ci.cancel()
				ci.unpress(ci.wand_hand())
			await Kit.steps(self,3*HZ)
			t.eq(hits.size(),1,"the original timeout cannot repeat it")
			t.check(not f.has_meta(&"dark_time_sleeve"),"no stale trigger")
	await Kit.close(self,m)


func test_chaos_before_the_deadline_or_one_punctual_blow() -> void:
	for counter: bool in [true,false]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.1,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("waiting")),"one reserved charge"):
				var wait_frames := roundi(Tuning.f("combo.held_strike.max_s")*HZ)
				await Kit.steps(self,wait_frames-10)
				t.check(hits.is_empty() and f.has_meta(&"dark_time_sleeve"),"silent up to the deadline")
				if counter:
					pairs_of(m).touch("chaos","bolt",f.torso.global_position)
				await Kit.steps(self,22)
				t.eq(hits.size(),0 if counter else 1,"exact deferred blow count")
				t.check(not f.has_meta(&"dark_time_sleeve") and notes.has("timeout")!=counter and notes.has("undone")==counter,"expiry and cancellation are exclusive")
		await Kit.close(self,m)
