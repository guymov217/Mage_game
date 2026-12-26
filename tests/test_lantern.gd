extends "res://tests/pair_robe_kit.gd"
const BATCH := ["lantern"]


func test_lantern_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.lantern), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "levitation+fire")
	await forms_on_a_man(BATCH)


func test_lantern_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("lantern")


func test_lantern_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "levitation" and c.spec.payload == "fire" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "levitation+fire":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_lantern_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.lantern)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_lantern_bot_reads_the_target() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "levitation+fire")
		t.check(offered.call(), "stationary target on dry ground")
		foe.airborne = true
		t.check(not offered.call(), "the dripping trap is wasted")
		foe.airborne = false
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_lantern_drifts_straight_then_burns_with_one_budget() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.lantern, "bolt", f.torso.global_position)
	if _paid(c) and t.check(c.motes.size() == 1, "one travelling lantern"):
		var orb: Dictionary = c.motes[0]
		var a: Vector3 = orb.at
		var v: Vector3 = orb.vel
		var marks: Dictionary = c.told
		var cap: float = c.budget
		var heat: float = c.share.fire
		await Kit.steps(self, 12)
		var move: Vector3 = orb.at - a
		t.check(move.length() > 0.08 and move.angle_to(v) < 0.012, "straight travel, no ballistic fall")
		if t.check(await until(2 * HZ, func(): return marks.has("touched")), "body contact"):
			t.check(marks.has("parked") and c.lasting, "one parked zone")
			await Kit.steps(self, HZ / 2)
			t.check(marks.has("dripped"), "hot coals fall after parking")
			var j := 0.0
			for h: Dictionary in hits:
				j += float(h.j)
				t.check(h.safe and not h.sever, "a soft non-severing touch")
			t.check(not hits.is_empty() and j <= cap + 0.001 and float(c._heat.get(f.get_instance_id(), INF)) <= heat + 0.001, "coals never duplicate the bolt allowance")
	await Kit.close(self, m)


func test_lantern_side_wind_moves_the_light_and_changes_the_next_drop() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.lantern, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall") and t.check(c.motes.size() > 3, "a family of lanterns"):
		var mote: Dictionary = c.motes[c.motes.size() >> 1]
		var a: Vector3 = mote.at
		var dir := Vector3.FORWARD
		pairs_of(m).touch("air", "push", a, 0.0, a - dir)
		await Kit.steps(self, HZ / 4)
		var move: Vector3 = mote.at - a
		t.check(mote.turned and move.dot(dir) > 0.35 and absf(move.y) < 0.01, "the whole lamp travels sideways")
		t.check(c.coals.any(func(e): return e.turned and (e.at - a).dot(dir) > 0.17), "a new drip starts downwind")
		var art := []
		c.paint(art)
		t.check(art.size() > 100 and c.glows().size() == c.motes.size(), "each glass lamp emits light")
	await Kit.close(self, m)


func test_lantern_gravity_drops_a_coal_water_douses_another() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.lantern, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall") and t.check(c.motes.size() > 3, "a full row"):
		var a: Vector3 = c.motes.front().at
		var b: Vector3 = c.motes.back().at
		pairs_of(m).touch("gravity", "blunt", a)
		t.check(c.told.has("fell") and c.coals.any(func(e): return e.at == a), "gravity drops the wick")
		pairs_of(m).touch("water", "blunt", b)
		t.check(c.told.has("doused") and not c.motes.any(func(e): return e.at == b), "water removes the other lamp")
		t.check(not c.coals.any(func(e): return e.at == b), "water does not make another coal")
		await Kit.steps(self, HZ / 2)
		t.check(c.patches.any(func(e): return (e.at - a).slide(UP).length() < 0.1), "a short lived patch directly below the dropped lamp")
	await Kit.close(self, m)


func test_lantern_fire_patch_retires_with_its_parent() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.lantern, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall"):
		await Kit.steps(self, HZ)
		t.check(not c.patches.is_empty() and c.lasting, "several lamps and patches share a single zone")
		var lamps: Array = c.motes
		var drops: Array = c.coals
		var hot: Array = c.patches
		c.retire()
		await Kit.steps(self, 3)
		t.check(lamps.is_empty() and drops.is_empty() and hot.is_empty(), "no detached fires when the zone is replaced")
	await Kit.close(self, m)
