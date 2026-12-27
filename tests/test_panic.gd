extends "res://tests/pair_robe_kit.gd"
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const BATCH := ["panic"]


func test_panic_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.panic), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+psychic")
	await forms_on_a_man(BATCH)


func test_panic_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("panic")


func test_panic_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "fire" and c.spec.payload == "psychic" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "fire+psychic":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_panic_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.panic)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_panic_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "fire+psychic")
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


func test_panic_reverses_the_step_only_while_on_fire_and_in_sight() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var w := m.wizard(1)
	var f := w.f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.panic, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("panic")), "the target saw the incoming ball"):
			t.check(hits.size() == 1 and not hits[0].sever and hits[0].j <= c.budget and Fire.is_burning(f), "a paid, non-severing burn")
			var ci: CasterInput = m.inputs[1]
			ci.move_axis = Vector2(0.82, 0.0)
			await Kit.steps(self, 5)
			var request := w.move_world
			var aim := w.face_yaw
			t.check(request.length() > 0.1 and _step(w).dot(request) < -0.03, "the body steps the other way")
			t.check(w.move_world == request and w.face_yaw == aim, "the player keeps their aim and their original input")
			var art := []
			c.paint(art)
			t.check(art.size() >= 44 and not c.glows().is_empty(), "sparks and the reversing arrows are visible together")
			pairs_of(m).touch("light", "blunt", f.torso.global_position)
			t.check(marks.has("clear") and Mind.current(f) == null and _step(w).dot(request) > 0.03, "light restores that same step")
			t.check(Fire.is_burning(f), "light leaves the burn")
			ci.move_axis = Vector2.ZERO
			pairs_of(m).touch("water", "blunt", f.torso.global_position)
			t.check(marks.has("doused") and not Fire.is_burning(f), "water removes the burn")
	await Kit.close(self, m)


func test_panic_dash_is_one_real_jump_and_never_spends_a_dash_charge() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.panic, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("panic")), "burning while watching"):
			var dodge := DuelDodge.of_fighter(f)
			if t.check(dodge != null and await until(HZ / 3, func(): return dodge.can_dash()), "the wearer can react"):
				var charges := dodge.charges
				var jumps := dodge.jumps
				var y := f.torso.global_position.y
				t.check(dodge.dodge(Vector3.BACK), "a panic reaction")
				await Kit.steps(self, HZ / 8)
				t.check(not dodge.dashing() and dodge.charges == charges and dodge.jumps == jumps + 1, "one jump replaces the dash")
				t.check(marks.has("fanned") and f.torso.global_position.y > y + 0.035, "the jump lifts him and fans the flame once")
				if t.check(is_instance_valid(c) and not c.embers.is_empty(), "a live flame to extinguish"):
					pairs_of(m).touch("water", "blunt", c.embers[0].at)
				t.check(Mind.current(f) == null and not Fire.is_burning(f), "ally water clears both at once")
	await Kit.close(self, m)


func test_panic_turning_away_keeps_the_burn_but_avoids_the_jump() -> void:
	var m := await duel()
	await lane(m, 7.2)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.panic, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		aim_at(m, f.torso.global_position + Vector3.RIGHT * 10.0, 1)
		if t.check(await until(HZ, func(): return marks.has("burn")), "the fire still reaches his back"):
			t.check(marks.has("averted") and Fire.is_burning(f) and not marks.has("panic") and Mind.current(f) == null, "eyes averted before contact")
	await Kit.close(self, m)


func test_panic_water_turns_the_projectile_and_a_puddle_prevents_the_fire() -> void:
	for mode: String in ["air", "floor"]:
		var m := await duel()
		await lane(m, 7.3)
		var f := m.wizard(1).f
		if mode == "floor":
			pairs_of(m).water_floor.lay(foot_of(f), 1.63, 5.9)
		var c := await cast_pair(m, BOOK.panic, "bolt", f.torso.global_position)
		if _paid(c) and t.check(not c.thrown.is_empty(), "visible fireball"):
			var marks: Dictionary = c.told
			if mode == "air":
				var p: SolidPieces.Piece = c.thrown.front()
				var v := p.vel
				pairs_of(m).touch("water", "blunt", p.pos)
				t.check(marks.has("deflected") and v.angle_to(p.vel) > 0.71, "the ball visibly turns")
			await Kit.steps(self, HZ)
			t.check(marks.has("entry") == (mode == "floor"), "only the target on wet ground takes the impact")
			t.check(not marks.has("panic") and not Fire.is_burning(f), "no panic without fire")
		await Kit.close(self, m)


func test_panic_an_early_end_to_the_real_flame_restores_walking() -> void:
	var m := await duel()
	await lane(m, 6.1)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.panic, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("panic")), "one real burn"):
			t.check(not RuneTrap.claim_control(f, 0.12), "one shared control window")
			var p: VoxelPart = marks.burn
			t.check(Matter.douse_part(p), "the ordinary fire system quenched the source")
			await Kit.steps(self, 2)
			t.check(Mind.current(f) == null, "no lingering reversal after the source goes out")
	await Kit.close(self, m)


func test_panic_the_rune_only_frightens_a_downward_glance() -> void:
	for down: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.2)
		var f := m.wizard(1).f
		var foot := foot_of(f)
		f.teleport(foot + Vector3.BACK * 4.2, true)
		var c := await cast_pair(m, BOOK.panic, "rune", foot)
		if _paid(c, "rune") and t.check(not c.trap.is_empty(), "a carved eye on the floor"):
			var marks: Dictionary = c.told
			var spot: Vector3 = c.trap.at
			await Kit.steps(self, HZ)
			f.teleport(spot + Vector3.RIGHT * 0.71, true)
			aim_at(m, spot if down else m.wizard(0).f.head.global_position, 1)
			if t.check(await until(HZ, func(): return marks.has("burn")), "the contact ignites the shin"):
				t.check(marks.has("panic") == down, "only looking down gives the flare a hold")
		await Kit.close(self, m)
