extends "res://tests/pair_robe_kit.gd"
const BATCH := ["fulgurite"]
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")


func test_fulgurite_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.fulgurite), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "all eight endings")
	await forms_on_a_man(BATCH)


func test_fulgurite_beast() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("fulgurite")


func test_fulgurite_rival() -> void:
	await from_the_other_seat(BATCH)


func _glass(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.fulgurite, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == "lightning" and c.spec.payload == "earth", "a paid arc"):
		var marks: Dictionary = c.told
		if t.check(marks.has("entry") and marks.has("fused") and marks.segments == 1 and c.crowns.size() == 1, "one entry, no jump and one crown: %s" % [marks.keys()]):
			return c
	return null


func test_fulgurite_spends_one_allowance_and_silence_helps() -> void:
	var m := await duel()
	var c := await _glass(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var marks: Dictionary = c.told
		var e: Dictionary = c.crowns.front()
		var foot: Vector3 = e.foot
		t.check(await until(HZ, func(): return marks.has("cuts")), "the fused floor actually reaches a boot")
		t.check(marks.has("slowed") and not RuneTrap.claim_control(f, 0.1), "shared control immunity")
		var art := []
		c.paint(art)
		t.check(art.size() > 90 and e.ribs.size() > 5, "the crown has supported forks")
		var tip: Vector3 = e.at
		t.check(not GroundArc.stop(m.court, tip - Vector3.RIGHT, tip + Vector3.RIGHT).is_finite(), "ordinary glass does not eat other spells")
		pairs_of(m).touch("air", "push", tip, 38.0)
		pairs_of(m).touch("earth", "blunt", tip, 0.8)
		pairs_of(m).touch("sound", "wave", tip + Vector3.LEFT * 6.0)
		t.check(c.crowns.size() == 1 and c.hazard(foot).is_finite(), "air, a tap and distant sound cannot break it")
		await Kit.steps(self, HZ / 2)
		var cuts := int(marks.get("cuts", 0))
		var across := Vector3.LEFT if f.torso.global_position.x >= foot.x else Vector3.RIGHT
		f.teleport(foot + across * 1.17, true)
		t.check(await until(HZ, func(): return int(marks.get("cuts", 0)) > cuts), "a new stride makes a fresh cut")
		t.check(c._given.get(f.get_instance_id(), INF) <= c.budget + 0.001 and f.alive, "all cuts share the original allowance")
		pairs_of(m).touch("sound", "wave", tip)
		t.check(marks.has("shattered") and c.crowns.is_empty() and not c.hazard(foot).is_finite(), "sound takes the hazard away immediately")
	await Kit.close(self, m)


func test_wood_under_the_next_foot_does_not_fuse() -> void:
	var m := await duel()
	var c := await _glass(m)
	if is_instance_valid(c):
		var p: Vector3 = c.crowns.front().foot + Vector3.LEFT * 1.26
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.72, 0.44, 0.72)
		shape.shape = box
		block.add_child(shape)
		block.set_meta(&"material", "wood")
		block.collision_layer = VoxelPart.LAYER_WORLD
		m.court.add_child(block)
		block.global_position = p + UP * 0.22
		await Kit.steps(self, 3)
		var seed := p + UP * 0.77
		t.check(c.ground(seed).is_equal_approx(p + UP * 0.44) and not c._floor_at(seed).is_finite(), "there really is support but timber cannot be fused")
		block.set_meta(&"material", "slate")
		t.check(c._floor_at(seed).is_finite(), "the same shape made of slate is vulnerable")
	await Kit.close(self, m)


func test_raised_spire_grounds_then_breaks_to_a_real_stone() -> void:
	var m := await lab_match(BOOK.fulgurite)
	await lane(m, 7.0)
	var mark := foot_of(m.wizard(1).f) + Vector3.LEFT * 2.25
	var c := await cast_pair(m, BOOK.fulgurite, "raise", mark)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and c.spec.form == "raise" and c.crowns.size() == 1, "a paid glass spire"):
		var marks: Dictionary = c.told
		var e: Dictionary = c.crowns.front()
		var tip: Vector3 = e.at
		var d := Vector3.FORWARD * 3.5
		t.eq(GroundArc.stop(m.court, tip - d, tip + d), tip, "the tall crown redirects arcs")
		var rock := stone_at(m, e.foot + UP * 1.25)
		t.check(rock != null and await until(HZ, func(): return marks.has("shattered")), "a swept stone hits the actual shaft")
		t.check(not GroundArc.stop(m.court, tip - d, tip + d).is_finite(), "no phantom sink left")
	await Kit.close(self, m)


func test_fulgurite_ward() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.fulgurite)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "the rival paid"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("fused") and not marks.has("paid_off"), "Ward stops the body and its payload")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_fulgurite_bot() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "a real book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false, "airborne": false, "down": false, "drawing": true, "vel": Vector3.LEFT * 6.0}
		var test := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "lightning+earth")
		t.check(test.call(), "a grounded runner")
		foe.airborne = true
		t.check(not test.call(), "no floor here")
		foe.airborne = false
		foe.ward = true
		t.check(not test.call(), "no wasted Bolt against Ward")
	await Kit.close(self, m)
