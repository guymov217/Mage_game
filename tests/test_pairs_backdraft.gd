extends "res://tests/flue_kit.gd"
const ID := "backdraft"
const ORDER := "space+fire"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _turn_to_the_chime(false)
	await _turn_to_the_chime(true)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await flue_bot(false)
	await friendly_flue(ID, ORDER)


func _turn_to_the_chime(turn: bool) -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var me := m.wizard(0).f
	var hits := gravity_hits(m, me, ORDER)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "the defender can read the actual exit"):
		var notes: Dictionary = c.told
		var g: Dictionary = c.gates[0]
		if turn:
			aim_at(m, g.exit)
		await Kit.steps(self, HZ)
		t.check(g.passes == 1 and notes.has("ward") == turn, "the front pane protects only after turning")
		t.check(hits.size() == (0 if turn else 1) and notes.has("paid_off") != turn, "one wound or a real Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_full_warning_and_the_back_seam_toward_the_caster() -> void:
	var m := await duel()
	await lane(m, 5.96, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one rear mouth"):
		var g: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var cap: float = c.budget
		var at: Vector3 = g.exit
		var r := (at - (g.at as Vector3)).slide(UP).length()
		var art := []
		c.paint(art)
		t.check(art.size() > 69 and r >= 2.0 and r <= 3.0 and is_equal_approx(g.due - g.born, Tuning.f("combo.space_exit_telegraph_s")), "readable mouth in the stated range")
		await Kit.steps(self, HZ / 5)
		t.check(hits.is_empty() and not notes.has("outlet") and g.passes == 0, "no early hit")
		if t.check(await until(HZ, func(): return notes.has("seam")), "the rear robe actually caught"):
			await Kit.steps(self, 4)
			t.check(g.exit == at and g.passes == 1 and notes.seam.behind and notes.seam.part == f.torso, "fixed rear aperture and back ignition")
			var duration := float(c.cfg.fire_s) * Tuning.f("combo.payload_share") * Tuning.f("combo.back_burn.mult")
			t.check(is_equal_approx(duration, notes.seam.seconds) and (Fire.is_burning(f) or ClothLayer.burning(f)), "a bounded extended burn")
			if t.check(hits.size() == 1, "one rear wound"):
				var h: HitEvent = hits[0].h
				var toward := f.torso.global_position.direction_to(m.wizard(0).f.torso.global_position)
				t.check(h.velocity.normalized().dot(toward) > 0.69 and h.momentum() <= cap and not h.can_sever, "bounded momentum toward the caster")
			t.check(RuneTrap.claim_control(f, 0.13), "burning the back took no control")
			var e: Dictionary = c.embers[0]
			pairs_of(m).touch("water", "bolt", e.p.to_global(e.lp))
			t.check(notes.has("doused") and not c.embers.has(e), "water reached the actual seam")
	await Kit.close(self, m)


func test_arcane_exit_a_new_wall_and_a_real_sidestep() -> void:
	for mode: String in ["arcane", "wall", "step", "water"]:
		var m := await duel()
		await lane(m, 5.81, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one warned mark"):
			var g: Dictionary = c.gates[0]
			var notes: Dictionary = c.told
			var origin: Vector3 = g.exit
			match mode:
				"arcane", "water":
					pairs_of(m).touch(mode, "bolt", origin)
				"wall":
					flue_cover(m.court, (g.at as Vector3).lerp(origin, 0.5) + UP * 0.63, Vector3(0.18, 2.33, 2.53))
				"step":
					f.teleport(g.at + Vector3.FORWARD * 3.8, true)
			await Kit.steps(self, HZ)
			t.check(g.exit == origin and hits.is_empty() and not notes.has("burned"), "fixed countered aperture: " + mode)
			if mode == "step":
				t.check(notes.has("outlet"), "fire still leaves the old exit")
			else:
				t.check(notes.has("closed") and g.passes == 0, "the aperture closed before fire could pass")
		await Kit.close(self, m)


func test_back_against_a_wall_leaves_no_exit() -> void:
	var m := await duel()
	await lane(m, 5.94, 5.0)
	var f := m.wizard(1).f
	flue_cover(m.court, foot_of(f) + Vector3(1.15, 1.35, 0.0), Vector3(0.17, 2.72, 2.56))
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		t.check(notes.has("no_room") and c.gates.is_empty(), "no invisible exit on the far side of a wall")
		await Kit.steps(self, HZ)
		t.check(not notes.has("outlet") and not notes.has("pressure"), "a blocked mouth cannot fire")
	await Kit.close(self, m)


func test_fire_mirror_turns_one_live_bolt_and_leaves_its_owner() -> void:
	var m := await duel()
	await lane(m, 8.17, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", mid)
	if windy_paid(c, ID, "wall"):
		var walls: Array = m.court.solid.blade_walls
		var notes: Dictionary = c.told
		t.check(not walls.has(c), "the warning alone is harmless")
		if t.check(await until(HZ, func(): return walls.has(c)), "the mirror entered the actual sweep"):
			var p := stone_at(m, m.wizard(0).f.torso.global_position)
			var first := p.vel
			if t.check(await until(HZ / 2, func(): return notes.get("mirrored") == p.id), "the rival's Bolt reached the glass"):
				t.check(p.vel.dot(first) < 0.0 and absf(p.vel.length() - first.length()) < 0.15, "same speed back down the lane")
				t.check(p.cast == 991 and p.caster == m.wizard(1).f and p.has_meta(&"space_crossed") and p.hits == 0, "same spent rights, no extra shot")
				t.check(c.gates.any(func(g): return int(g.passes) == 2) and c.gates.all(func(g): return int(g.passes) <= 2), "bounded portal passes")
			c.retire()
			t.check(not walls.has(c), "an expired mirror cannot reflect")
	await Kit.close(self, m)
