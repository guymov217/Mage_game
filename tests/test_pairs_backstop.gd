extends "res://tests/pair_robe_kit.gd"
const BATCH := ["backstop"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "air" and c.spec.payload == "necromancy" and c.spec.form == form, "paid " + form)


func _stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var b := m.court.solid.spawn({"cls":"bone", "school":"necromancy", "mat":"bone_chunk",
		"heat":0.0, "size_m":0.18, "mass_kg":0.6, "pos":at + UP * 0.12, "vel":Vector3.ZERO})
	b.state = SolidPieces.REST
	b.rest_t = -10.0
	return b


func test_backstop_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.backstop), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air+necromancy")
	await forms_on_a_man(BATCH)


func test_backstop_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("backstop")


func test_backstop_rival() -> void:
	await from_the_other_seat(BATCH)


func test_backstop_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.backstop)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("gathered") and not marks.has("pressure"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_backstop_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "air+necromancy")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func test_backstop_bare_gust_and_earth() -> void:
	for stop: bool in [true, false]:
		var m := await duel()
		await lane(m, 8.0, 5.0)
		var c := await cast_pair(m, BOOK.backstop, "bolt", m.wizard(1).f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if stop:
				c.home.touch("earth", "", c.ev.tip)
			await Kit.steps(self, HZ)
			if stop:
				t.check(marks.has("stopped") and not marks.has("pressure"), "earth stopped the advancing wind")
			else:
				t.check(marks.has("paid_off") and marks.has("bare"), "the pressure still made contact on a bare floor")
			t.check(not marks.has("gathered") and not marks.has("caught"), "a gust cannot conjure free bones")
		await Kit.close(self, m)


func test_backstop_into_real_arms_then_life() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var spent := _stock(m, foot_of(f) - Vector3.RIGHT * 1.1)
	var start := f.torso.global_position
	var c := await cast_pair(m, BOOK.backstop, "bolt", start)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("gathered")), "the wind gathered exposed stock"):
			t.check(spent.state == SolidPieces.GONE, "one source spent")
			t.check(is_instance_valid(c.walker) and c.walker.get_parent() == m.court and c.walker.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id(), "counted against the ordinary summon ledger")
			t.check((c.walker.global_position - start).dot(c.axis) > 0.5, "the hands appeared downwind")
			t.check(is_equal_approx(c.walker.hp, Tuning.f("necromancy.skeleton_J") * Tuning.f("combo.payload_share")), "payload health only")
			if t.check(await until(HZ, func(): return marks.has("caught")), "caught after the push"):
				t.check(float(marks.travel_m) >= float(c.cfg.carry_m) and is_instance_valid(c.grasp) and not c.grasp.done, "actual measured travel into the grip")
				t.check(marks.get("reaching") == f and marks.has("grip_at") and c.walker.palm.distance_to(marks.grip_at) < 0.19, "the closing palm met the moving rival")
				var hold_ = c.grasp
				c.home.touch("life", "", c.walker.global_position + UP)
				t.check(hold_.done and marks.has("released") and marks.has("dust") and not is_instance_valid(c.walker), "life releases immediately")
	await Kit.close(self, m)


func test_backstop_releases_on_its_own() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	_stock(m, foot_of(f) - Vector3.RIGHT * 1.1)
	var c := await cast_pair(m, BOOK.backstop, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("caught")), "grip started"):
			t.check(await until(2 * HZ, func(): return marks.has("released")), "the short hold ends without input")
			t.check(f.alive and not RuneTrap.claim_control(f, 0.1), "a second grip cannot restart immediately")
	await Kit.close(self, m)


func test_backstop_rear_guard_takes_a_real_projectile() -> void:
	var m := await lab_match(BOOK.backstop)
	await lane(m, 8.0, 5.0)
	var mark := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.7
	_stock(m, mark + Vector3.BACK * 0.42)
	var c := await cast_pair(m, BOOK.backstop, "raise", mark)
	if _paid(c, "raise"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("gathered")), "the raised guard found real remains"):
			await Kit.steps(self, HZ / 3)
			var at: Vector3 = c.walker.global_position + UP
			stone_at(m, at)
			if t.check(await until(HZ, func(): return marks.has("rattled")), "a rival's stone meets the frame"):
				if not marks.has("crumbled"):
					stone_at(m, at)
				t.check(await until(HZ, func(): return marks.has("crumbled")), "the light skeleton can be broken")
	await Kit.close(self, m)


func test_backstop_sidestep_inside_the_catch_radius() -> void:
	var m := await lab_match(BOOK.backstop, {"foe":"still"})
	await lane(m, 8.0, 5.0)
	var mark := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.7
	_stock(m, mark + Vector3.BACK * 0.42)
	var c := await cast_pair(m, BOOK.backstop, "raise", mark)
	if _paid(c, "raise") and t.check(await until(HZ, func(): return is_instance_valid(c.walker) and c.walker.growth >= 1.0), "the raised guard is ready"):
		var w: Node3D = c.walker
		var f := m.wizard(1).f
		var marks: Dictionary = c.told
		f.teleport(w.global_position + Vector3.BACK * 0.96, true)
		if t.check(await until(HZ, func(): return marks.get("reaching") == f), "the hands commit to the approaching wizard"):
			var forward: Vector3 = w.face
			f.teleport(w.global_position - forward.cross(UP) * 0.96, true)
			t.check(await until(HZ / 3, func(): return marks.has("miss")), "the hand finishes empty after a sidestep")
			t.check(c.flat_gap(f, w.global_position) < float(c.cfg.catch_m) and w.clear_to(f.torso.global_position), "still inside the old clear catch radius")
			t.check(not marks.has("grip_at") and not marks.has("caught") and not is_instance_valid(c.grasp), "no remote grab")
	await Kit.close(self, m)
