extends "res://tests/pair_robe_kit.gd"
const BATCH := ["dead_cut"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "necromancy" and c.spec.form == form, "paid " + form)


func test_dead_cut_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.dead_cut), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+necromancy")
	await forms_on_a_man(BATCH)


func test_dead_cut_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("dead_cut")


func test_dead_cut_rival() -> void:
	await from_the_other_seat(BATCH)


func test_dead_cut_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.dead_cut)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_dead_cut_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "blades+necromancy")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func test_dead_cut_real_joint_and_life() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dead_cut, "bolt", f.torso.global_position)
	if _paid(c) and t.check(await until(HZ, func(): return is_instance_valid(c) and c.told.has("numb")), "a paid cut touched living tissue"):
		var p: VoxelPart = c.told.numb
		t.check(p.has_meta(&"dead_cut_k") and p.function() <= Tuning.f("combo.necrotic.strength_mult") + 0.001, "only the marked joint loses strength")
		t.check(p.bleed <= 0.001 and not c.told.has("slip"), "no new bleeding or instant disarm")
		c.home.touch("life", "blunt", f.torso.global_position + Vector3.RIGHT * 3.5)
		t.check(p.has_meta(&"dead_cut_k"), "a distant heal misses")
		c.home.touch("life", "blunt", p.global_position)
		t.check(not p.has_meta(&"dead_cut_k") and c.told.has("feeling"), "direct life restores the real joint")
	await Kit.close(self, m)


func test_dead_cut_rune_times_out() -> void:
	var m := await duel()
	await lane(m, 4.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dead_cut, "rune", foot_of(f))
	if _paid(c,"rune") and t.check(await until(HZ * 2, func(): return is_instance_valid(c) and c.told.has("numb")), "a real trap springs"):
		await Kit.steps(self, 6)
		var parts := RuneTrap.shins_of(f)
		t.check(parts.size() == 2 and parts.all(func(p): return p.has_meta(&"dead_cut_k")), "two feet share a single impulse")
		t.check(c.left_for(f) >= -0.001, "rune budget")
		await Kit.steps(self, HZ * 3)
		t.check(parts.all(func(p): return not p.has_meta(&"dead_cut_k")), "no lingering limb modifier")
	await Kit.close(self, m)


func test_dead_cut_earth() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var c := await cast_pair(m, BOOK.dead_cut, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "blade actually in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		c.home.touch("earth", "blunt", p.pos)
		t.check(c.told.has("blunted") and p.vel.length() < before.length() and p.vel.angle_to(before) > 0.2, "real deflection")
	await Kit.close(self, m)
