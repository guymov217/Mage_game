extends "res://tests/pair_robe_kit.gd"
const BATCH := ["ground_stake"]
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")


func test_ground_stake_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.ground_stake), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "all eight endings")
	await forms_on_a_man(BATCH)


func test_ground_stake_beast() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ground_stake")


func test_ground_stake_rival() -> void:
	await from_the_other_seat(BATCH)


func _stake(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.ground_stake, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == "earth" and c.spec.payload == "lightning", "a paid stone"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("planted")) and is_instance_valid(c), "the stone landed: %s" % [marks.keys()]):
			await Kit.steps(self, 17)
			return c
	return null


func test_ground_stake_arc_range_and_motion() -> void:
	var m := await duel()
	var c := await _stake(m)
	if is_instance_valid(c) and t.check(c.electrodes().size() == 1, "one loose electrode"):
		var f := m.wizard(1).f
		var marks: Dictionary = c.told
		var e: Dictionary = c.electrodes().front()
		var tip: Vector3 = e.at
		var d := Vector3.RIGHT * 2.4
		var high := UP * (float(e.r) + 0.15)
		t.check(marks.has("impact") and marks.has("jolted") and c._given.get(f.get_instance_id(), INF) < c.budget, "one bounded hit and control")
		t.check(not GroundArc.stop(m.court, tip - d + high, tip + d + high).is_finite(), "the near miss passes")
		t.eq(GroundArc.stop(m.court, tip - d, tip + d), tip, "left to right")
		t.eq(GroundArc.stop(m.court, tip + d, tip - d), tip, "right to left")
		var art := []
		c.paint(art)
		t.check(art.size() > 40, "a solid shaft, seams and discharge")
		var b: RigidBody3D = e.body
		var before := b.global_position
		pairs_of(m).touch("air", "push", tip - Vector3.RIGHT * 0.16)
		t.check(marks.has("moved") and c.electrodes().is_empty(), "a loose flying rod cannot ground a current")
		await Kit.steps(self, 25)
		t.check(b.global_position.distance_to(before) > 0.12 and not marks.has("shattered"), "the physical rock actually slid")
		c.retire()
		t.check(not GroundArc.stop(m.court, tip - d, tip + d).is_finite(), "retired casts stop intercepting immediately")
	await Kit.close(self, m)


func test_ground_stake_intercepts_a_paid_pulse() -> void:
	var m := await duel()
	var c := await _stake(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var pulse := await rival_casts(m, BOOK.pulse)
		if t.check(is_instance_valid(pulse) and pulse.ev.mana_before > pulse.ev.mana_after, "the second seat actually fired"):
			var rain: Dictionary = pulse.told
			await Kit.steps(self, HZ)
			t.check(marks.has("grounded") and not rain.has("entry") and not rain.has("paid_off"), "the real swept Bolt ended in the electrode")
	await Kit.close(self, m)


func test_ground_stake_ward() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.ground_stake)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "the rival paid"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("planted") and not marks.has("paid_off"), "Ward stops the body and its payload")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_ground_stake_bot() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "a real book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false, "airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var test := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "earth+lightning")
		t.check(test.call(), "a grounded stationary target")
		foe.airborne = true
		t.check(not test.call(), "no floor here")
		foe.airborne = false
		foe.ward = true
		t.check(not test.call(), "no wasted Bolt against Ward")
	await Kit.close(self, m)
