extends "res://tests/pair_robe_kit.gd"
const BATCH := ["soot_wand"]


func test_soot_wand_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.soot_wand), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth then shadow")
	await forms_on_a_man(BATCH)


func test_soot_wand_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("soot_wand")


func test_soot_wand_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "earth" and c.spec.payload == "shadow" and c.spec.form == form, "paid " + form)


func test_soot_wand_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.soot_wand)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _masked(m: DuelMatch) -> bool:
	return m.casters[0].pool.has_meta(&"soot_ink") and m.wizard(0).has_meta(&"soot_ink")


func test_soot_wand_wipe_only_between_strokes() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var ci := m.court.caster
	var w := m.wizard(0)
	var wand := w.held_wand()
	var c := await rival_casts(m, BOOK.soot_wand)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return _masked(m)), "both tip and mana fill covered on the right owner"):
			t.check(not m.casters[1].pool.has_meta(&"soot_ink") and not m.wizard(1).has_meta(&"soot_ink"), "caster keeps a clear tip")
			var seen := BotEyes.self_state(w, m.casters[0])
			t.check(seen.mana < m.casters[0].pool.mana and seen.mana > 0.0, "the bot also loses the exact reserve")
			ci.press(ci.wand_hand())
			if t.check(ci.drawing, "the powder permits a real stroke"):
				ci.look(Vector2(220, 44))
				await Kit.steps(self, 3)
				t.check(_masked(m) and ci.drawing, "a moving stroke stays a stroke")
			ci.cancel("dodge")
			await Kit.steps(self, 6)
			var mana: float = m.casters[0].pool.mana
			ci.look(Vector2(-230, 12))
			await Kit.steps(self, 4)
			t.check(not _masked(m) and marks.has("wiped"), "an idle flick wipes the tip")
			t.check(w.held_wand() == wand and m.casters[0].pool.mana >= mana, "no disarm, mana charge or artificial spell")
	await Kit.close(self, m)


func test_soot_wand_light_clean_and_retire() -> void:
	for lit in [true,false]:
		var m := await duel()
		await lane(m, 5.6)
		var c := await rival_casts(m, BOOK.soot_wand)
		if _paid(c) and t.check(await until(HZ, func(): return _masked(m)), "crystal darkened"):
			var marks: Dictionary = c.told
			var art := []
			c.paint(art)
			t.check(art.size() > 18, "tip and ash visible in the impact")
			if lit:
				pairs_of(m).touch("light","blunt",m.wizard(0).tip())
				t.check(marks.has("lit"), "real light contact washes the mark")
			else:
				c.retire()
			t.check(not m.casters[0].pool.has_meta(&"soot_ink") and not m.wizard(0).has_meta(&"soot_ink"), "both presentations restored")
		await Kit.close(self, m)


func test_soot_wand_expires_without_motion() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var c := await rival_casts(m, BOOK.soot_wand)
	if _paid(c) and t.check(await until(HZ, func(): return _masked(m)), "a real mask has landed"):
		var marks: Dictionary = c.told
		await Kit.steps(self, ceili(float(c.cfg.ink_s) * Tuning.f("combo.payload_share") * HZ) + 5)
		t.check(not _masked(m) and marks.has("clear"), "no gesture required to keep playing")
	await Kit.close(self, m)


func test_soot_wand_air_deflects_only_the_rock() -> void:
	var m := await duel()
	await lane(m, 7.8)
	var c := await rival_casts(m, BOOK.soot_wand)
	if _paid(c) and t.check(not c.thrown.is_empty(), "heavy stone launched"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var way := p.vel.normalized()
		pairs_of(m).touch("air","blunt",p.pos)
		t.check(marks.has("deflected") and p.vel.angle_to(way) > 0.44, "physical deflection")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not _masked(m), "the missed rock cannot soil a crystal")
	await Kit.close(self, m)


func test_soot_wand_wall_sends_dust_back() -> void:
	var m := await duel()
	await lane(m, 9.3)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.soot_wand, "wall", a.lerp(b, 0.44).slide(UP))
	if _paid(c, "wall"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		if t.check(is_instance_valid(c) and not c.posts.is_empty(), "dust wall in an open lane"):
			var stone := stone_at(m, m.wizard(0).f.torso.global_position)
			if t.check(stone != null and await until(HZ, func(): return marks.has("through")), "the swept projectile crossed the wall"):
				t.check(stone.in_flight() and m.wizard(1).has_meta(&"soot_ink") and not _masked(m), "it continues while the shooter loses their glow")
				t.check(not marks.has("paid_off"), "no remote physical blow")
	await Kit.close(self, m)



func test_soot_wand_wall_reads_a_held_stream() -> void:
	var m := await duel()
	await lane(m, 9.3)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.soot_wand, "wall", a.lerp(b,0.46).slide(UP))
	if _paid(c,"wall"):
		var marks: Dictionary = c.told
		var ray := await rival_casts(m, BOOK.soot_wand, "beam")
		if _paid(ray,"beam"):
			t.check(marks.has("stream") and marks.stream == m.wizard(1).f, "the live stream crossed the gate")
			t.check(m.wizard(1).has_meta(&"soot_ink") and not marks.has("paid_off"), "the gate covered the shooter's mana without manufacturing a hit")
	await Kit.close(self, m)


func test_soot_wand_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "earth+shadow")
		t.check(offered.call(), "coat the casting wand")
		foe.drawing = false
		t.check(not offered.call(), "let the reading opponent be")
		foe.ward = true
		foe.drawing = true
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
