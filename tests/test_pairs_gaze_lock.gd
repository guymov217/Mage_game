extends "res://tests/pair_robe_kit.gd"
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const BATCH := ["gaze_lock"]


func test_gaze_lock_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.gaze_lock), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "psychic then telekinesis")
	await forms_on_a_man(BATCH)


func test_gaze_lock_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("gaze_lock")


func test_gaze_lock_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "psychic" and c.spec.payload == "telekinesis" and c.spec.form == form, "paid " + form)


func test_gaze_lock_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.gaze_lock)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_gaze_lock_opening_and_same_caster() -> void:
	var m := await duel()
	await lane(m, 4.9)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var c := await cast_pair(m, BOOK.gaze_lock, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lock")), "a watcher was caught"):
			aim_at(m, f.torso.global_position + Vector3.RIGHT * 7.0, 1)
			await Kit.steps(self, 7)
			t.check(not Sight.sees(c, f, Sight.point(owner)), "the real viewer turns freely away")
			t.check(c.allows(f, owner) and not c.allows(f, f) and c.facing(f), "effective sight only for this caster")
			t.check(not f.has_meta(&"psychic_step") and f.state == "stand" and not RuneTrap.claim_control(f, 0.1), "one control, no movement lock")
			var follow := await cast_pair(m, BOOK.hat_wick, "bolt", f.torso.global_position)
			if t.check(is_instance_valid(follow) and follow.ev.stroke != null and follow.ev.mana_before > follow.ev.mana_after and follow.spec.payload == "fire", "paid follow-up from same wand"):
				var follow_marks: Dictionary = follow.told
				t.check(await until(HZ, func(): return follow_marks.has("brow")), "the following gaze reaches someone still turned away")
				t.check(is_instance_valid(c) and c.allows(f, owner), "the first opening still holds at arrival")
	await Kit.close(self, m)


func test_gaze_lock_walking_behind_a_pillar() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.gaze_lock, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lock")), "grip intact across the open lane"):
			var ci: CasterInput = m.inputs[1]
			ci.move_axis = Vector2(0.91, 0.0)
			await Kit.steps(self, 6)
			var w := m.wizard(1)
			var drive := w.drive_input()
			var step := Quaternion(Vector3.UP, f.yaw) * Vector3(drive.mx, 0.0, drive.mz)
			t.check(step.dot(w.move_world) > 0.1 and not f.has_meta(&"psychic_step"), "voluntary movement and the line are independent")
			ci.move_axis = Vector2.ZERO
			var barrier := StaticBody3D.new()
			barrier.collision_layer = VoxelPart.LAYER_WORLD
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.46, 2.74, 1.82)
			col.shape = box
			barrier.add_child(col)
			m.court.add_child(barrier)
			barrier.global_position = Sight.point(f).lerp(Sight.point(m.wizard(0).f), 0.5)
			await Kit.steps(self, 5)
			t.check(marks.has("broken") and not f.has_meta(&"held_gaze"), "solid cover severs the real line")
	await Kit.close(self, m)


func test_gaze_lock_breaks_and_releases() -> void:
	for school in ["light","arcane","expiry"]:
		var m := await duel()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.gaze_lock, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("lock")), "opened by sight"):
				if school == "expiry":
					await Kit.steps(self, ceili(HZ * Tuning.f("combo.gaze_lock.s")) + 5)
					t.check(marks.has("released"), "no persistent hold")
				else:
					pairs_of(m).touch(school, "blunt", Sight.point(f))
					t.check(marks.has("unbound"), "real counter at the held cheek")
				t.check(not f.has_meta(&"held_gaze") and not RuneTrap.claim_control(f, 0.1), "free to turn with immunity intact")
		await Kit.close(self, m)


func test_gaze_lock_turned_before_impact() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.gaze_lock, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		aim_at(m, f.torso.global_position + Vector3.RIGHT * 8.1, 1)
		await Kit.steps(self, HZ)
		t.check(marks.has("passed") and not marks.has("lock") and not marks.has("paid_off"), "must first make eye contact")
	await Kit.close(self, m)


func test_gaze_lock_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "psychic+telekinesis")
		t.check(offered.call(), "the rival is watching")
		foe.facing += PI
		t.check(not offered.call(), "the rival turns away")
		foe.facing -= PI
		foe.ward = true
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
