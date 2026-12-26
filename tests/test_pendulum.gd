extends "res://tests/pair_robe_kit.gd"
const BATCH := ["pendulum"]


func test_pendulum_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.pendulum), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "levitation+blades")
	await forms_on_a_man(BATCH)


func test_pendulum_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("pendulum")


func test_pendulum_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "levitation" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "levitation+blades":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_pendulum_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.pendulum)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_pendulum_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "levitation+blades")
		t.check(offered.call(), "stationary on the floor")
		foe.airborne = true
		t.check(not offered.call(), "leave a jumping rival alone")
		foe.airborne = false
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func _gate(m: DuelMatch) -> Node:
	# Give all three pivots stone to hang over, clear of the fountain.
	await lane(m, 7.4, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.pendulum, "wall", at)
	if _paid(c, "wall") and t.check(c.pivots.size() == 3, "three live hinges across the lane"):
		return c
	return null


func test_pendulum_the_return_is_really_safe_then_the_gold_edge_bites() -> void:
	var m := await duel()
	var c := await _gate(m)
	if is_instance_valid(c):
		var state: Dictionary = c.told
		var pivot: Dictionary = c.pivots[1]
		var f := m.wizard(1).f
		var hits := _observe(m, f)
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return pivot.frame.phase > 0.62), "start under the silver return"):
			var at: Vector3 = pivot.at
			f.teleport(at.slide(UP), true)
			await Kit.steps(self, HZ / 6)
			t.check(not pivot.frame.cutting and hits.is_empty() and not state.has("nick"), "the walker really passes during backswing")
			if t.check(await until(HZ, func(): return state.has("nick")), "the next forward pass reaches his legs"):
				await Kit.steps(self, 6)
				t.check(not hits.is_empty(), "actual blade contact")
				var spent := 0.0
				for h: Dictionary in hits:
					spent += float(h.j)
					t.check(h.kind == "cut" and h.safe and not h.sever, "slow edge cannot sever")
				t.check(spent <= cap + 0.001, "one body allowance")
	await Kit.close(self, m)


func test_pendulum_earth_blunts_one_blade_and_gravity_drops_the_hub() -> void:
	var m := await duel()
	var c := await _gate(m)
	if is_instance_valid(c):
		var pivot: Dictionary = c.pivots[1]
		var at: Vector3 = pivot.at
		await Kit.steps(self, HZ / 4)
		var shown := []
		c.paint(shown)
		t.check(shown.size() > 160 and c.told.has("swing"), "visible clockwork and an outward whistle")
		pairs_of(m).touch("earth", "blunt", pivot.frame.at)
		t.check(pivot.dull and not pivot.frame.cutting and c.pivots.size() == 3, "a blunted edge keeps swinging")
		pairs_of(m).touch("gravity", "blunt", at)
		t.check(pivot not in c.pivots and c.told.has("fell"), "gravity ends that suspension")
		await Kit.steps(self, HZ / 6)
		t.check(c.dropped.any(func(e): return e.at.y < at.y - 0.05), "the dropped lamp falls through space")
	await Kit.close(self, m)


func test_pendulum_burst_crosses_out_of_phase() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var c := await cast_pair(m, BOOK.pendulum, "burst", m.wizard(1).f.torso.global_position)
	if _paid(c, "burst") and t.check(c.pivots.size() == 3, "one family of three"):
		await Kit.steps(self, HZ)
		var first: Dictionary = c.pivots[0]
		var second: Dictionary = c.pivots[1]
		var third: Dictionary = c.pivots[2]
		t.check(first.mode == "park" and second.mode == "park" and third.mode == "park", "the emitters are suspended")
		t.check(absf(float(first.frame.phase) - float(second.frame.phase)) > 0.1 and absf(float(second.frame.phase) - float(third.frame.phase)) > 0.1, "distinct phases")
		t.check(c.lasting and c.pivots.any(func(e): return e.frame.cutting) and c.pivots.any(func(e): return not e.frame.cutting), "one gate with different timings")
	await Kit.close(self, m)


func test_pendulum_bolt_meets_a_body_before_it_parks() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.pendulum, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return marks.has("thump")), "a close contact with the flying hub"):
			t.check(marks.has("parked") and c.pivots[0].mode == "park", "the hub stops at that body")
			t.check(c.pivots[0].at.y > f.torso.global_position.y, "the hinge rises above the swing")
	await Kit.close(self, m)
