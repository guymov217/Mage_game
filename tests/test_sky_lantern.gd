extends "res://tests/pair_robe_kit.gd"
const BATCH := ["sky_lantern"]


func test_sky_lantern_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.sky_lantern), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+levitation")
	await forms_on_a_man(BATCH)


func test_sky_lantern_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("sky_lantern")


func test_sky_lantern_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "fire" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "fire+levitation":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_sky_lantern_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.sky_lantern)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_sky_lantern_bot_reads_the_target() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "fire+levitation")
		t.check(not offered.call(), "no flame in view")
		foe.flames = true
		t.check(offered.call(), "fire in view")
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_sky_lantern_real_flames_drive_the_rise_then_gravity_returns() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var y := f.torso.global_position.y
	var c := await cast_pair(m, BOOK.sky_lantern, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("updraft")), "a real flame front feeds the updraft"):
			var high := f.torso.global_position.y
			for i in HZ / 2:
				await Kit.steps(self, 1)
				high = maxf(high, f.torso.global_position.y)
			t.check(high > y + 0.12 and high - y < Tuning.f("levitation.max_drift_m") + 0.3, "bounded rise")
			t.check(not RuneTrap.claim_control(f, 0.12), "the ordinary control immunity is in force")
			if is_instance_valid(c):
				var art := []
				c.paint(art)
				t.check(art.size() > 50, "the lilac crown and flame trail are visible")
				pairs_of(m).touch("gravity", "blunt", f.torso.global_position)
				t.check(c.lifts.is_empty() and marks.has("weight"), "gravity restores the victim's weight")
	await Kit.close(self, m)


func test_sky_lantern_water_removes_the_burner_only() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sky_lantern, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lifted")), "the paid lift landed"):
			await Kit.steps(self, HZ / 5)
			pairs_of(m).touch("water", "blunt", f.torso.global_position)
			await Kit.steps(self, HZ / 6)
			t.check(marks.has("doused") and is_instance_valid(c) and c.lifts.size() == 1 and c.lifts[0].heat == 0.0, "cold hover, no further thrust")
			t.check(await until(HZ * 2, func(): return marks.has("released")), "no permanent float")
	await Kit.close(self, m)


func test_sky_lantern_wet_robe_hangs_without_a_burn() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso, 0.94), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.sky_lantern, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("wet") and marks.has("lifted") and not marks.has("updraft"), "water denies the flame but leaves the lift")
		t.check(hits.size() == 1 and hits[0].safe and not hits[0].sever, "one non-severing impact")
	await Kit.close(self, m)


func test_sky_lantern_stream_deflects_the_fireball_in_flight() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.sky_lantern, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.thrown.size() == 1, "one burning seed"):
		var p: SolidPieces.Piece = c.thrown.front()
		var before := p.vel
		pairs_of(m).touch("water", "blunt", p.pos)
		t.check(c.told.has("deflected") and p.vel.angle_to(before) > 0.25 and p.vel.length() < before.length(), "the moving flame changes course")
	await Kit.close(self, m)
