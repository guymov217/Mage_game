extends "res://tests/pair_robe_kit.gd"
const BATCH := ["winded"]


func test_winded_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.winded), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "psychic+air")
	await forms_on_a_man(BATCH)


func test_winded_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("winded")


func test_winded_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "psychic" and c.spec.payload == "air" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "psychic+air":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_winded_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.winded)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_winded_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.RIGHT * 4.2}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "psychic+air")
		t.check(offered.call(), "a visible viewer in a clear lane")
		foe.facing += PI
		t.check(not offered.call(), "the rival turned away")
		foe.facing -= PI
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_winded_walking_and_drawing_stay_free_while_the_lungs_recover() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var w := m.wizard(1)
	var ci: CasterInput = m.inputs[1]
	var f := w.f
	var dodge := DuelDodge.of_fighter(f)
	var c := await cast_pair(m, BOOK.winded, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("winded")), "a gaze catches his breath"):
			t.check(f.has_meta(&"winded_gasp") and marks.has("chest") and marks.brow == f.head, "a real brow contact and an upper body gust")
			t.check(not RuneTrap.claim_control(f, 0.1), "the effect spends one control window")
			var art := []
			c.paint(art)
			t.check(art.size() > 78 and not c.glows().is_empty(), "breath at the mouth and wind over the ribs")
			# Duels use walking by default. Exercise the same sprint request
			# passed to the fighter in a group match.
			ci.move_axis = Vector2(0.0, 0.71)
			await Kit.steps(self, 7)
			w.sprint = true
			var step := w.drive_input()
			t.check(not step.has("sprint") and Vector2(step.mx, step.mz).length() > 0.25 and w.sprint, "walking is free and the sprint request is preserved")
			var jumps := dodge.jumps
			ci.jump()
			t.check(dodge.jumps == jumps, "no jump at takeoff")
			ci.press(ci.wand_hand())
			ci.look(Vector2(16.0, 24.0))
			t.check(ci.drawing and ci.stroke != null, "drawing remains available")
			ci.cancel("esc")
			ci.unpress(ci.wand_hand())
			if t.check(await until(2 * HZ, func(): return not f.has_meta(&"winded_gasp")), "breath returned"):
				t.check(marks.has("breath") and w.drive_input().get("sprint", false), "the original sprint request resumes")
				ci.move_axis = Vector2.ZERO
				w.sprint = false
				if t.check(await until(HZ / 2, func(): return f.on_ground and f.state == "stand"), "ground contact"):
					ci.jump()
					t.check(dodge.jumps == jumps + 1, "the same jump input works again")
	await Kit.close(self, m)


func test_winded_earth_braces_the_push_but_does_not_block_the_gaze() -> void:
	var m := await duel()
	await lane(m, 5.2)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.winded, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", f.torso.global_position)
		if t.check(await until(HZ, func(): return marks.has("braced")), "close earth contact braces the extra gust"):
			t.check(marks.has("winded") and not marks.has("chest") and f.has_meta(&"winded_gasp"), "the eye still took his breath")
			c.retire()
			t.check(not f.has_meta(&"winded_gasp"), "early retirement restores movement options")
	await Kit.close(self, m)


func test_winded_turning_away_and_light_answer_the_moving_lens() -> void:
	for away: bool in [true, false]:
		var m := await duel()
		await lane(m, 7.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.winded, "bolt", f.torso.global_position)
		if _paid(c) and t.check(not c.thrown.is_empty(), "a physical ripple in flight"):
			var marks: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown.front()
			if away:
				aim_at(m, f.torso.global_position + Vector3.RIGHT * 10, 1)
			else:
				var v := p.vel
				pairs_of(m).touch("light", "blunt", p.pos)
				t.check(v.angle_to(p.vel) > 0.9, "a deflection in flight")
			await Kit.steps(self, HZ)
			t.check(marks.has("passed" if away else "deflected") and not marks.has("paid_off") and not f.has_meta(&"winded_gasp"), "pressure and breath both avoided")
		await Kit.close(self, m)


func test_winded_beam_presses_again_but_can_never_refresh_the_clock() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.winded, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("winded")), "initial contact"):
			var window: Dictionary = c.lungs[0]
			var finish := float(window.end)
			for i in range(ceili(HZ * (float(window.end) - float(window.born))) + 4):
				aim_at(m, f.torso.global_position)
				await Kit.steps(self, 1)
			var sum := 0.0
			for h: Dictionary in hits:
				sum += float(h.j)
			t.check(int(marks.get("chest", 0)) > 1 and hits.size() >= 2 and sum <= budget + 0.001, "pressure continues within one allowance")
			t.check(marks.has("breath") and is_equal_approx(finish, float(window.end)) and not f.has_meta(&"winded_gasp"), "no renewal while held")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_winded_marks_a_live_toad_at_its_own_normal_pace() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK.winded)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return marks.has("winded")), "the moving creature saw the lens"):
			if t.check(a.has_meta(&"winded_gasp"), "the toad pauses voluntary leaps"):
				var state: Dictionary = a.get_meta(&"winded_gasp")
				t.check(is_equal_approx(float(state.pace), a.brain.speed) and marks.has("chest"), "normal pace, entering pressure")
				c.retire()
				t.check(not a.has_meta(&"winded_gasp"), "no lingering movement lock")
	await shut(d)
