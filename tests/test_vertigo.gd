extends "res://tests/pair_robe_kit.gd"
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Art := preload("res://scripts/duel/pairs/vertigo_art.gd")
const BATCH := ["vertigo"]


func test_vertigo_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.vertigo), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air+psychic")
	await forms_on_a_man(BATCH)


func test_vertigo_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("vertigo")


func test_vertigo_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "air" and c.spec.payload == "psychic" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "air+psychic":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_vertigo_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.vertigo)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_vertigo_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.RIGHT * 4.2}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "air+psychic")
		t.check(offered.call(), "a visible viewer in a clear lane")
		foe.facing += PI
		t.check(not offered.call(), "the rival turned away")
		foe.facing -= PI
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func _step(w: Wizard) -> Vector3:
	var drive := w.drive_input()
	return Quaternion(UP, w.f.yaw) * Vector3(float(drive.mx), 0.0, float(drive.mz))


func test_vertigo_diagonal_keeps_the_forward_component_and_only_swaps_strafe() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var w := m.wizard(1)
	var ci: CasterInput = m.inputs[1]
	var f := w.f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.vertigo, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var front := []
		c.paint(front)
		t.check(front.size() > 100 and not marks.has("pressure"), "a travelling wind before impact")
		if t.check(await until(HZ, func(): return marks.has("turned")), "the viewer faced the spiral"):
			var yaw := w.face_yaw
			ci.move_axis = Vector2(0.69, 0.61)
			await Kit.steps(self, 4)
			var request := w.move_world
			var step := _step(w)
			var side := ci.cam.flat_right()
			var ahead := ci.cam.flat_forward()
			t.check(absf(request.dot(side)) > 0.08 and absf(request.dot(ahead)) > 0.08, "a real diagonal movement command")
			t.check(absf(step.dot(side) + request.dot(side)) < 0.004, "the side component is reflected")
			t.check(absf(step.dot(ahead) - request.dot(ahead)) < 0.004, "forward stays forward")
			t.check(w.face_yaw == yaw and request == w.move_world and ci.move_axis == Vector2(0.69, 0.61), "no aim, input or camera mutation")
			t.check(hits.size() == 1 and hits[0].safe and hits[0].j <= c.budget, "one paid pressure contact")
			t.check(not RuneTrap.claim_control(f, 0.1), "one shared control claim")
			if is_instance_valid(w.hat) and not w.hat.flown and is_instance_valid(w.hat.mi) and not c.turns.is_empty():
				var original := w.hat.mi.global_transform
				var head := f.head.global_transform
				var q: Dictionary = c.turns.front()
				Art.tip(q, float(q.start) + 0.15, float(c.cfg.tilt_rad))
				t.check(not w.hat.mi.global_transform.is_equal_approx(original) and head.is_equal_approx(f.head.global_transform), "only the drawing tips")
				Art.undo(q)
				t.check(w.hat.mi.global_transform.is_equal_approx(original), "the render restores the exact original hat")
			pairs_of(m).touch("light", "blunt", f.head.global_position)
			t.check(marks.has("clear") and Mind.current(f) == null and _step(w).is_equal_approx(request), "light restores the same step")
			ci.move_axis = Vector2.ZERO
	await Kit.close(self, m)


func test_vertigo_standing_still_shortens_the_effect() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.vertigo, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("turned")), "the front crossed a standing wizard"):
			var turn := Mind.current(f)
			if t.check(turn != null, "a real drive change"):
				var before := float(c.age)
				var limit := turn.left
				t.check(await until(ceili(limit * HZ), func(): return marks.has("steady")), "a pause gives him his bearings")
				t.check(Mind.current(f) == null and (not is_instance_valid(c) or float(c.age) - before < limit), "recovery before ordinary expiry")
	await Kit.close(self, m)


func test_vertigo_earth_stops_pressure_and_a_turned_back_avoids_only_confusion() -> void:
	for action: String in ["earth", "away"]:
		var m := await duel()
		await lane(m, 7.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.vertigo, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if action == "earth":
				pairs_of(m).touch("earth", "blunt", c.ev.tip)
				t.check(marks.has("blocked_front") and c.wind.gusts.is_empty(), "earth stopped the travelling body")
			else:
				aim_at(m, f.torso.global_position + Vector3.RIGHT * 10.0, 1)
			await Kit.steps(self, HZ)
			t.check(marks.has("pressure") == (action == "away"), "only the averted target feels the gust")
			t.check(not marks.has("turned") and Mind.current(f) == null, "no confusion")
		await Kit.close(self, m)


func test_vertigo_beam_keeps_its_allowance_and_cannot_restore_a_broken_turn() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.vertigo, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("turned")), "the first gust reached the viewer"):
			pairs_of(m).touch("light", "blunt", f.head.global_position)
			for i in 93:
				aim_at(m, f.torso.global_position)
				await Kit.steps(self, 1)
			var total := 0.0
			for h: Dictionary in hits:
				total += float(h.j)
			t.check(hits.size() > 1 and total <= budget + 0.001, "the lane keeps pressure within one allowance")
			t.check(Mind.current(f) == null, "holding the ray does not renew control")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_vertigo_live_creature_keeps_forward_motion_and_loses_only_strafe() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.vertigo)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return marks.has("turned")), "the toad saw the oncoming pressure"):
			var q := Mind.current(a)
			if t.check(q != null and q.sideways, "the live creature owns a lateral turn"):
				var front := a.brain.gaze_axis().slide(UP).normalized()
				var side := front.cross(UP)
				var step := q.drive(front + side + UP)
				t.check(step.dot(front) > 0.99 and step.dot(side) < -0.99 and step.y == 1.0, "a hop still rises and approaches")
				c.retire()
				t.check(Mind.current(a) == null, "the next hop is ordinary")
	await shut(d)
