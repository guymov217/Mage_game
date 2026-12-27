extends "res://tests/pair_robe_kit.gd"
const BATCH := ["thermal"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "light" and c.spec.payload == "air" and c.spec.form == form, "paid " + form)


func test_thermal_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.thermal), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "light+air")
	await forms_on_a_man(BATCH)


func test_thermal_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("thermal")


func test_thermal_rival() -> void:
	await from_the_other_seat(BATCH)


func test_thermal_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.thermal)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_thermal_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "light+air")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


const Mist := preload("res://scripts/duel/pairs/steam.gd")


func test_thermal_shifts_nearby_steam_up() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var c := await cast_pair(m, BOOK.thermal, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.cores.is_empty(), "real heated foot"):
		t.check(c.lasting, "a lingering column counts against the zone limit")
		var at: Vector3 = c.cores[0].at
		var mist := Mist.new(c)
		c.add_child(mist)
		mist.puff(at + UP * 0.62 + Vector3.RIGHT * 1.1,Vector3.ZERO,0.4,3.4)
		mist.puff(at + UP * 0.62 + Vector3.RIGHT * 3.82,Vector3.ZERO,0.4,3.4)
		var local: Dictionary = mist.parcels[0]
		var far: Dictionary = mist.parcels[1]
		await Kit.steps(self,HZ/2)
		t.check(c.told.has("hop") and c.told.has("updraft"),"a real hop and a displaced parcel")
		t.check(local.at.y > far.at.y + 0.36 and absf(local.at.x - at.x) < 0.93,"up through the middle, distant steam left behind")
		c.home.touch("earth","blunt",at + UP * 0.07)
		t.check(c.told.has("weighed") and c.cores.is_empty(),"earth chokes the foot")
	await Kit.close(self,m)


func test_thermal_lifts_a_rolling_bank_off_its_floor() -> void:
	var m := await duel()
	await lane(m, 12.0, 5.0)
	var origin := foot_of(m.wizard(0).f)
	var smoke := await cast_pair(m, BOOK.rolling_smoke, "wall", origin + Vector3.RIGHT * 3.0)
	if t.check(is_instance_valid(smoke) and smoke.ev.stroke != null and smoke.ev.mana_after < smoke.ev.mana_before
			and smoke.spec.subject == "air" and smoke.spec.payload == "shadow" and smoke.spec.form == "wall"
			and not smoke.banks.is_empty(), "a paid row of moving smoke"):
		var bank: Dictionary = smoke.banks[smoke.banks.size() >> 1]
		var ground_y := float(bank.at.y)
		var expiry := float(bank.ends)
		# A press during fire grace turns this drawing into camera motion.
		t.check(await until(HZ, func(): return m.inputs[0].state() == "idle"), "ready to draw the second wall")
		var column := await cast_pair(m, BOOK.thermal, "wall", origin + Vector3.RIGHT * 7.6)
		if _paid(column, "wall"):
			var lift := func(): return not bank.gone and float(bank.at.y) - ground_y > 0.63
			if t.check(await until(HZ, lift), "several updraft samples carry the bank clear of the floor"):
				var track := float(bank.track)
				await Kit.steps(self, 5)
				t.check(lift.call() and float(bank.track) > track, "the rolling edge travels while aloft")
				t.check(is_equal_approx(expiry, float(bank.ends)), "lifting smoke never refreshes its lifetime")
				t.check(not smoke._inside(bank, Vector3(bank.at.x, ground_y + 0.18, bank.at.z)), "a low path opens under the smoke")
	await Kit.close(self, m)


func test_thermal_self_jump() -> void:
	var m := await lab_match(BOOK.thermal)
	await lane(m,5.0,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK.thermal,"imbue",f.torso.global_position)
	if _paid(c,"imbue"):
		var marks: Dictionary = c.told
		var y := f.torso.global_position.y
		t.check(await until(HZ,func(): return marks.has("soared") and f.torso.global_position.y > y + 0.08),"the caster leaves the ground on their own rising current")
		t.check(not marks.has("paid_off"),"no enemy hit credit for a self jump")
	await Kit.close(self,m)
