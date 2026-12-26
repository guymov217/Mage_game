extends "res://tests/pair_robe_kit.gd"
const Batch := preload("res://tests/duel_bot_kit.gd")


func test_instant_bolt_keeps_sighting_delay_only() -> void:
	var me := {"pos":Vector3.ZERO}
	var foe := {"pos":Vector3(10, 0, 0), "vel":Vector3(0, 0, 3)}
	var plan := {"symbols":BOOK.fulgurite, "ending":"bolt", "instant_subject":"lightning", "speed":1.0, "size":0.24, "charge_s":0.0}
	var speed := BotAim.bolt_speed("lightning", plan, null)
	var at := BotAim.target(me, foe, 0.3, speed, 0.85, false, false, "bolt", 4.0)
	t.check(is_inf(speed) and is_equal_approx(at.z, 3.0 * 0.3 * 0.85), "compensate for the old snapshot, never a projectile that does not exist")
	t.check(is_finite(BotAim.bolt_speed("earth", plan, null)), "a different orb colour overrides the plan")
	plan.erase("instant_subject")
	var plain := BotAim.bolt_speed("lightning", plan, null)
	t.check(is_finite(plain) and plain > 0.0, "the unmarked lightning projectile keeps its flight time")
	var aim := BotAim.target(me, foe, 0.3, plain, 0.85, false, false, "bolt", 4.0)
	t.check(is_equal_approx(aim.z - at.z, 3.0 * 10.0 / plain * 0.85), "travel time still matters for projectiles")


func test_real_pair_choices_pass_their_own_timing() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the live bot has its ordinary pair choices"):
		m.bot.set_physics_process(false)
		await lane(m, 6.0)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false, "airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		for id: String in ["fulgurite","shock_fire","ground_stake"]:
			foe.vel = Vector3.BACK * 3.0 if id == "fulgurite" else Vector3.ZERO
			var plan := {}
			for i in 36:
				plan = m.bot._pairs.attack(me, foe, BOOK[id], {})
				if plan.get("symbols", []) == BOOK[id] and plan.get("ending", "") == "bolt":
					break
			if t.check(plan.get("symbols", []) == BOOK[id] and plan.get("ending", "") == "bolt", "ordinary decision for " + id):
				var speed := BotAim.bolt_speed(GlyphBank.school_of(BOOK[id][0]), plan, null)
				t.eq(is_inf(speed), id != "ground_stake", "the reverse order throws a real stone")
	await Kit.close(self, m)


func test_water_contact_count_is_separate_from_the_delayed_shock() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var counts := Batch.watch_projectiles(m)
	var f := m.wizard(1).f
	var landed := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "water+lightning":
			landed.append(h))
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "real paid water jet"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("washed")), "first water contact"):
			t.eq(counts[0].get("water+lightning", 0), 1, "one opposing body reached")
			t.check(landed.is_empty(), "the initial wash never counted as damage")
			t.check(await until(HZ, func(): return not landed.is_empty()), "the delayed shock reaches the existing hit queue")
			t.eq(counts[0].get("water+lightning", 0), 1, "the shock does not count as another projectile")
			t.check(counts[1].is_empty(), "correct casting seat")
	await Kit.close(self, m)


func test_ward_stops_a_projectile_before_body_credit() -> void:
	var m := await plain({"book":wide()})
	await lane(m, 6.0)
	var counts := Batch.watch_projectiles(m)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.charged)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid rival cast"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and counts[0].is_empty() and counts[1].is_empty(), "a Ward does not count as body contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
