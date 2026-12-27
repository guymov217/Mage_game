extends "res://tests/pair_robe_kit.gd"
const BATCH := ["hood_down"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "shadow" and c.spec.payload == "telekinesis" and c.spec.form == form, "paid " + form)


func test_hood_down_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.hood_down), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "shadow+telekinesis")
	await forms_on_a_man(BATCH)


func test_hood_down_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("hood_down")


func test_hood_down_moving_beast_loses_a_stride_not_its_sight() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.hood_down)
	if _paid(c):
		var marks: Dictionary = c.told
		var home: Node = c.home
		if t.check(await until(2 * HZ, func(): return marks.has("beast_nod")), "caught the moving toad"):
			t.check(marks.has("paid_off") and not marks.has("covered") and not home.blinded(a), "the creature has no hat to blind it")
			t.check(a.alive and a.stagger > 0.0, "it loses a stride")
	await shut(d)


func test_hood_down_rival() -> void:
	await from_the_other_seat(BATCH)


func test_hood_down_real_ward_before_contact() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.hood_down)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("nod") and not marks.has("covered"), "the pane stops the wisp before it reaches the hat")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_hood_down_free_hand_pauses_drawing_then_lifts() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var w := m.wizard(0)
	var ci := m.court.caster
	var c := await rival_casts(m, BOOK.hood_down)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("covered")), "the rival caught the real hat"):
			var home: Node = c.home
			t.check(home.blinded(w.f) and marks.has("nod") and not w.hat.flown, "real grip, nod and obscured sight")
			ci.press(ci.wand_hand())
			ci.look(Vector2(15.0, -32.0))
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 5)
			t.check(ci.drawing and not w.f.has_meta(&"lift_brim"), "the wand can still draw and the other hand cannot sneak in a fix")
			ci.unpress(1 - ci.wand_hand())
			ci.unpress(ci.wand_hand())
			await Kit.steps(self, 6)
			ci.press(1 - ci.wand_hand())
			if t.check(await until(HZ / 4, func(): return w.f.has_meta(&"lift_brim")), "the free hand reaches the brim"):
				t.check(home.blinded(w.f) and not marks.has("lifted"), "the lift takes a moment")
				t.check(await until(HZ, func(): return marks.has("lifted")), "the hand finishes its sweep")
				t.check(not home.blinded(w.f) and not w.hat.has_meta(&"hood_owner") and not w.f.has_meta(&"lift_brim"), "sight, hat and hand are released together")
			ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_hood_down_tilt_and_arcane() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.hood_down, "bolt", w.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("covered")), "hit the wizard in the other seat"):
			await Kit.steps(self, HZ / 5)
			if t.check(is_instance_valid(c) and not w.hat.flown and c.grips.size() == 1, "the hat is still attached"):
				# Headless runs need not render. Sample the actual pose twice on the same frame.
				c._process(0.0)
				var pose := w.hat.mi.global_transform
				var raw: Transform3D = c.head_pose(w.f.head)
				c._process(0.0)
				t.check(pose.is_equal_approx(w.hat.mi.global_transform), "the tilt is relative to the head, never accumulated")
				t.check((raw.affine_inverse() * pose).basis.z.y < -0.18, "the front of the real brim dipped")
				t.check(c.left_for(w.f) >= -0.001, "the impact and the hand together spend at most one cast")
				var out := []
				c.paint(out)
				t.check(out.size() >= 30, "the attached handprint has a silhouette")
				c.home.touch("arcane", "", w.f.head.global_position)
				t.check(marks.has("broken") and not c.home.blinded(w.f) and c.grips.is_empty(), "arcane broke the grip")
				t.check(w.hat.mi.global_transform.is_equal_approx(raw), "the head has its own hat pose back")
	await Kit.close(self, m)


func test_hood_down_hatless_or_removed() -> void:
	for bare: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var w := m.wizard(1)
		if bare:
			w.hat.fly()
		var c := await cast_pair(m, BOOK.hood_down, "bolt", w.f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			var home: Node = c.home
			if bare:
				t.check(await until(HZ, func(): return marks.has("bare_nod")), "a bare head nods")
				t.check(marks.has("nod") and float(marks.nod) > 0.0 and not marks.has("covered") and not home.blinded(w.f), "an actual impulse without blindness")
			elif t.check(await until(HZ, func(): return marks.has("covered")), "a hat to take off"):
				w.hat.fly()
				await Kit.steps(self, 4)
				t.check(marks.has("released") and not home.blinded(w.f), "a flying hat ends the grip")
				t.check(w.hat.flown and is_instance_valid(w.hat.body_) and not w.hat.has_meta(&"hood_owner"), "the loose hat belongs to the world")
		await Kit.close(self, m)


func test_hood_down_timeout() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.hood_down, "bolt", w.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var home: Node = c.home
		if t.check(await until(HZ, func(): return marks.has("covered")), "starts covered"):
			t.check(await until(2 * HZ, func(): return marks.has("released")), "a short automatic escape even if both hands are busy")
			t.check(not home.blinded(w.f) and not w.hat.has_meta(&"hood_owner"), "no stale sight penalty")
	await Kit.close(self, m)


func test_hood_down_bends_in_light() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var c := await cast_pair(m, BOOK.hood_down, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "a wisp in flight"):
		var p: SolidPieces.Piece = c.thrown.front()
		var original := p.vel
		c.home.touch("light", "", p.pos)
		var turned := p.vel
		t.check(c.told.has("turned") and c.look.bright and turned.angle_to(original) > 0.01, "light reveals and changes the actual flight")
		c.home.touch("light", "", p.pos)
		t.check(p.vel.is_equal_approx(turned), "one deflection, never a steering wheel")
	await Kit.close(self, m)


func test_hood_down_imbue_meets_snowblind() -> void:
	var m := await lab_match(BOOK.hood_down, {"pairs_both_seats": true, "foe": "still"})
	await lane(m, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.hood_down, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		var home: Node = c.home
		var rival := await rival_casts(m, BOOK.snowblind)
		if t.check(is_instance_valid(rival) and rival.ev.stroke != null and rival.ev.mana_after < rival.ev.mana_before
				and rival.spec.subject == "ice" and rival.spec.payload == "light" and rival.spec.form == "bolt", "paid Snowblind in the other seat"):
			var flash: Dictionary = rival.told
			t.check(await until(HZ, func(): return flash.has("hood_guard")), "the lining took a real flash")
			t.check(flash.has("flash") and marks.has("shaded") and marks.has("shed") and not home.blinded(f), "a single-use shade before the blind or control reservation")
	await Kit.close(self, m)


func test_hood_down_bot_opportunity() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3(5.0, 0.0, 0.0)}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "shadow+telekinesis")
		t.check(offered.call("bolt"), "reach for an occupied rival's brim")
		foe.drawing = false
		t.check(not offered.call("bolt") and offered.call("wall"), "hang a curtain across a runner's lane instead")
		t.check(not offered.call("nova"), "save the short sweep for close range")
		foe.pos = me.pos + Vector3.RIGHT * 2.5
		t.check(offered.call("nova"), "a pursuer is within reach")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt") and not offered.call("nova"), "respect the raised pane")
	await Kit.close(self, m)
