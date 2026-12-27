extends "res://tests/pair_contact_kit.gd"
## Payment, counter, hand provenance and bot fixtures shared by AB5/6.
const Eight := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]


func receipt(c: Node, id: String, form := "bolt") -> bool:
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.home.room.spent(c.ev)
			and c.spec.form == form and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == "blood", id + " paid " + form):
		return false
	var ex := Grammar.extras(c.spec)
	var quote := 1.0
	for factor: Variant in ex.cost_parts.values():
		quote *= float(factor)
	if form == "imbue":
		quote *= Tuning.f("blood.debt_rate")
		return t.check(ex.paid_in_blood and is_equal_approx(c.ev.mana_before, c.ev.mana_after)
			and is_equal_approx(c.ev.blood_debt, quote) and is_equal_approx(c.spec.blood_debt, quote)
			and is_equal_approx(c.ev.wound_bleed, quote * Tuning.f("blood.debt_bleed_per_mana")), id + " pays once from the arm")
	return t.check(not ex.paid_in_blood and is_equal_approx(c.spec.mana_cost, quote)
		and is_equal_approx(c.ev.mana_before - c.ev.mana_after, quote) and is_zero_approx(c.ev.blood_debt), id + " ordinary mana price")


func ward_and_turn(id: String, counter: String) -> void:
	var m := await duel()
	await lane(m, 6.47, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 24)
	var c := await rival_casts(m, BOOK[id])
	if receipt(c, id):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("hit") and not marks.has("paid_off"), id + " Ward took body and payload")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
	m = await duel()
	await lane(m, 8.0, 5.0)
	c = await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if receipt(c, id) and t.check(not c.thrown.is_empty(), id + " swept projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch(counter, "", p.pos)
		t.check(marks.has("deflected") and p.vel.angle_to(before) > 0.5, counter + " changed the actual line")
		await Kit.steps(self, HZ)
		t.check(not marks.has("hit") and not marks.has("paid_off"), "a diverted projectile missed")
	await Kit.close(self, m)


func _play(m: DuelMatch, me: Dictionary, seen: Dictionary, id: String) -> String:
	for row: Dictionary in m.bot._pairs.reasons(me, seen):
		if row.pair == GlyphBank.school_of(BOOK[id][0]) + "+blood":
			t.check(not row.get("instant", false), "lead a moving target")
			return row.form
	return ""


func sensed_plan(id: String, second: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the full book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var enemy := m.wizard(0).f
		enemy.torso.bleed = 1.23
		aim_at(m, enemy.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "initial delay")
		var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(seen.get("open_cut", false) and seen.has("ward"), "a real cut was visible"):
			var axis := ((seen.pos as Vector3) - (me.pos as Vector3)).normalized()
			seen.merge({"vel": axis * 4.0, "pos": me.pos + axis * 9.0, "airborne": false,
				"ward": false, "down": false, "drawing": false}, true)
			t.eq(_play(m, me, seen, id), "bolt", "lead a distant runner")
			seen.vel = Vector3.ZERO
			seen.drawing = true
			seen.pos = me.pos + axis * 5.0
			t.eq(_play(m, me, seen, id), second, "intercept a nearby pen")
			seen.airborne = true
			t.eq(_play(m, me, seen, id), "beam" if id == "blood_scent" else "", "a wall needs a floor")
			seen.airborne = false
			seen.pos = me.pos + axis * 2.3
			t.eq(_play(m, me, seen, id), "burst", "short volley")
			seen.ward = true
			t.eq(_play(m, me, seen, id), "", "respect the Ward")
			seen.ward = false
			seen.open_cut = false
			t.eq(_play(m, me, seen, id), "" if id == "blood_scent" else "burst", "a clean foe changes only the water plan")
	await Kit.close(self, m)


func pay_and_grab(id: String) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still"})
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[id], "imbue", f.torso.global_position, 0.16)
	if receipt(c, id, "imbue"):
		var marks: Dictionary = c.told
		t.check(c.coat > 0.0 and c.struck.is_empty(), "no hidden opening hit")
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.88, true)
		var arm: VoxelPart = f.arm.R.fore
		arm.bleed = 0.8
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "R", me.torso)
		f.holding = {"target": {"f": me}, "side": "R", "part": me.torso, "limb": null, "joint": joint, "extra": null}
		me.grabbed_by = f
		if t.check(await until(HZ / 4, func(): return marks.has("knuckles")), "the hand actually touched the wearer"):
			await Kit.steps(self, 5)
			t.check(marks.knuckles == arm and marks.get("scent" if id == "blood_scent" else "swelling") == arm, "the grabbing forearm alone receives the payload")
			var spent := float(c.left_for(f))
			await Kit.steps(self, 12)
			t.check(is_equal_approx(spent, c.left_for(f)), "holding on cannot earn a second blow")
		social.let_go(f)
		var fore: VoxelPart = c.casting_arm()
		var debt: float = m.casters[0].pool.blood_debt_total
		pairs_of(m).touch("life", "", fore.global_position)
		t.check(marks.has("price_sealed") and is_zero_approx(c.ev.open_cut)
			and is_equal_approx(m.casters[0].pool.blood_debt_total, debt), "care closes the price, never refunds it")
	await Kit.close(self, m)


func visit_robe(id: String, anonymous: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[id])
	if receipt(c, id, "imbue"):
		var marks: Dictionary = c.told
		var affected := []
		c.body_affected.connect(func(body: Fighter): affected.append(body.get_instance_id()))
		f.teleport(Vector3(a.pos().x, 0.0, a.pos().z) + a.brain.gaze_axis().slide(UP).normalized() * 1.44, true)
		await Kit.steps(self, 3)
		f.untouchable = false
		if anonymous:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "unowned impact reached wearer")
		else:
			d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("shed") and affected.is_empty(), "no recursive hit during delivery")
		await Kit.steps(self, 14)
		if anonymous:
			t.check(affected.is_empty() and not marks.has("knuckles"), "no attack on an unrelated bystander")
		else:
			t.check(affected == [a.get_instance_id()] and marks.has("knuckles"), "only the actual toad received the return")
	await shut(d)


func sample_flow(p: VoxelPart) -> float:
	return p.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0)
