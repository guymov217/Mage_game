extends "res://tests/pair_robe_kit.gd"
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Brow := preload("res://scripts/duel/pairs/stone_brow.gd")
const BATCH := ["concussion"]


func test_concussion_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.concussion), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "psychic then earth")
	await forms_on_a_man(BATCH)


func test_concussion_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("concussion")


func test_concussion_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "psychic" and c.spec.payload == "earth" and c.spec.form == form, "paid " + form)


func test_concussion_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.concussion)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _step(w: Wizard) -> Vector3:
	var drive := w.drive_input()
	return Quaternion(Vector3.UP, w.f.yaw) * Vector3(float(drive.mx), 0.0, float(drive.mz))


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "psychic+earth":
			blows.append({"p":p, "school":h.school, "j":h.momentum(), "kind":h.kind, "safe":h.get_meta(&"bone_safe", false)}))
	return blows


func test_concussion_real_steps_and_recovery() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var w := m.wizard(1)
	var f := w.f
	var blows := _observe(m, f)
	var c := await cast_pair(m, BOOK.concussion, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return Mind.owns(c, f)), "a lens reaches the brow and its stone follows"):
			var ci: CasterInput = m.inputs[1]
			var lag := Mind.current(f).delay
			var first_move := Vector3.ZERO
			ci.move_axis = Vector2(0.87, 0.0)
			await Kit.steps(self, 3)
			first_move = w.move_world
			t.check(first_move.length() > 0.2 and _step(w).length() < 0.06, "the same movement has not reached the legs yet")
			t.check(blows.size() == 2 and blows[0].school == "psychic" and blows[1].school == "earth", "ordered contacts")
			t.check(blows.all(func(row): return row.p == f.head and row.safe and row.j > 0.0), "two local, bounded, real head contacts")
			t.check(marks.has("brow") and marks.has("brow_stone") and c.left_for(f) > 0.0, "two halves share one budget")
			t.check(not RuneTrap.claim_control(f, 0.1), "one control reservation")
			await Kit.steps(self, ceili(lag * HZ) + 2)
			t.check(_step(w).dot(first_move) > 0.06, "legs follow the earlier request")
			ci.move_axis = Vector2(-0.87, 0.0)
			await Kit.steps(self, 3)
			t.check(w.move_world.dot(first_move) < 0.0 and _step(w).dot(first_move) > 0.0, "new command and delayed drive disagree for a beat")
			var yaw := w.face_yaw
			var aim: Variant = w.aim_point
			pairs_of(m).touch("light", "blunt", f.head.global_position)
			t.check(not f.has_meta(&"psychic_step") and _step(w).dot(w.move_world) > 0.03, "clear restores current movement immediately")
			t.check(w.face_yaw == yaw and w.aim_point == aim, "no reticle or wand mutation")
			ci.move_axis = Vector2.ZERO
			await Kit.steps(self, 4)
			t.check(_step(w).length() < 0.06, "discard all queued steps")
	await Kit.close(self, m)


func test_concussion_real_helmet_halves_both() -> void:
	var timing := []
	for hard in [false, true]:
		var m := await duel()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		if hard:
			f.set_armor_pieces(["helmet"])
			await Kit.steps(self, 6)
		t.eq(Brow.helmet(f), hard, "only the metal helmet counts")
		var c := await cast_pair(m, BOOK.concussion, "bolt", f.torso.global_position)
		if _paid(c) and t.check(await until(HZ, func(): return Mind.owns(c, f)), "the helmet softens the second blow"):
			var q := Mind.current(f)
			timing.append(Vector2(q.delay, q.left))
			t.eq(c.told.has("helmet"), hard, "armour read at initial impact")
			await Kit.steps(self, ceili(q.left * HZ) + 5)
			t.check(Mind.current(f) == null and not f.has_meta(&"psychic_step"), "short delay expires entirely")
		await Kit.close(self, m)
	if t.check(timing.size() == 2, "bare felt and a steel guard measured"):
		var expected: Vector2 = timing[0] * 0.5
		t.check(expected.distance_to(timing[1]) < 0.036, "both the movement lag and its duration halved")


func test_concussion_air_strips_only_the_grit() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var blows := _observe(m, f)
	var c := await cast_pair(m, BOOK.concussion, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("grit")), "show the stone before it lands"):
			pairs_of(m).touch("air", "blunt", marks.grit)
			await Kit.steps(self, HZ)
			t.check(marks.has("separated") and marks.has("paid_off") and not marks.has("lag"), "air leaves the lens but no control")
			t.check(blows.size() == 1 and blows[0].school == "psychic" and Mind.current(f) == null, "no hidden second hit")
	await Kit.close(self, m)


func test_concussion_light_and_look_away() -> void:
	for light in [true, false]:
		var m := await duel()
		await lane(m, 8.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.concussion, "bolt", f.torso.global_position)
		if _paid(c) and t.check(not c.thrown.is_empty(), "a real lens"):
			var marks: Dictionary = c.told
			if light:
				pairs_of(m).touch("light", "blunt", c.thrown[0].pos)
			else:
				aim_at(m, f.torso.global_position + Vector3.RIGHT * 5.0, 1)
			await Kit.steps(self, HZ)
			t.check(marks.has("deflected" if light else "passed") and not marks.has("brow") and not marks.has("lag"), "neither blow lands")
		await Kit.close(self, m)


func test_concussion_beam_no_chain() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.concussion, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return Mind.owns(c, f)), "beam on a willing viewer"):
			var q := Mind.current(f)
			var first := q.delay
			var span := q.left
			for i in ceili(span * HZ) + 12:
				aim_at(m, f.torso.global_position)
				await get_tree().physics_frame
			t.check(float(marks.get("beam_lag", 0.0)) > first and float(marks.get("beam_lag", 1.0)) <= 0.161, "holding the gaze increases lag only within its cap")
			t.check(Mind.current(f) == null and not RuneTrap.claim_control(f, 0.1), "control expires while immunity remains")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_concussion_creature_movement_window() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.concussion)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return Mind.owns(c, a)), "living viewer in a real creature room"):
			var q := Mind.current(a)
			var output := q.drive(Vector3(2.31, 0.715, -1.54))
			t.check(is_equal_approx(output.y, 0.715) and q.delay > 0.0 and marks.has("brow_stone"), "horizontal lag leaves vertical drive alone")
			await Kit.steps(self, ceili(q.left * HZ) + 8)
			t.check(not is_instance_valid(a) or not a.has_meta(&"psychic_step"), "no permanent effect")
	await shut(d)


func test_concussion_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "psychic+earth")
		t.check(offered.call(), "the rival is looking")
		foe.facing += PI
		t.check(not offered.call(), "the rival turns away")
		foe.facing -= PI
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
