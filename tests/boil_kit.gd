extends "res://tests/pair_robe_kit.gd"
## A blood body replaces the release's mana price with real debt.
## Check the source event and the forearm charge in both kinds of room.


func boil_paid(c: Node, id: String, form: String) -> bool:
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form, id + " exact hand and ending"):
		return false
	if c.spec.subject != "blood":
		return t.check(c.ev.mana_after < c.ev.mana_before, id + " paid in mana")
	var quoted := Tuning.f("blood.debt_rate")
	var ex := Grammar.extras(c.spec)
	for factor: Variant in ex.cost_parts.values():
		quoted *= float(factor)
	var used := float(c.ev.blood_debt)
	return t.check(ex.paid_in_blood and used > 0.0 and is_equal_approx(used, quoted)
		and is_equal_approx(used, c.spec.blood_debt) and is_zero_approx(c.spec.mana_cost)
		and is_equal_approx(c.ev.mana_before, c.ev.mana_after)
		and is_equal_approx(c.ev.wound_bleed, used * Tuning.f("blood.debt_bleed_per_mana")),
		id + " paid once through the casting cut")


func blood_beast(id: String) -> void:
	for form: String in ["bolt", "imbue"]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var before: int = beast.visual.cell_count()
		var c := await coat_in_room(d, beast, BOOK[id]) if form == "imbue" else await cast_at(d, beast, BOOK[id])
		if boil_paid(c, id, form):
			if form == "bolt":
				var marks: Dictionary = c.told
				var hits: Dictionary = c.struck
				var target := beast.get_instance_id()
				t.check(await until(2 * HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), id + " removes matter from the walking creature")
				t.check(marks.has("paid_off") and hits.has(target), id + " own strike reached the creature")
			else:
				t.check(c.coat > 0.0 and c.struck.is_empty(), id + " paid coat sits on the owner before a blow")
		await shut(d)


func boil_ward(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if boil_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and hits.is_empty() and not marks.has("paid_off")
			and not marks.has("boiled") and not marks.has("scalded") and not marks.has("ignited"), id + " Ward leaves the skin untouched")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func boil_blow(m: DuelMatch) -> void:
	var me := m.wizard(0).f
	var h := HitEvent.new()
	h.caster_id = 1
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3.LEFT * 9.0
	h.mass_kg = 1.0
	HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77, Vector3.LEFT)


func boil_choice(order: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "decision book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0, "airborne":false,
			"down":false, "drawing":false, "ward":false, "open_cut":true}
		var first := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam"]):
				if row.pair == order:
					return str(row.form)
			return ""
		t.eq(first.call(), "bolt", "range")
		foe.pos = me.pos + Vector3.LEFT * 4.91
		t.eq(first.call(), "beam", "steady at midrange")
		foe.vel = Vector3.LEFT * 4.6
		t.eq(first.call(), "wall", "cut off a runner")
		foe.pos = me.pos + Vector3.LEFT * 2.8
		t.eq(first.call(), "nova", "near pressure takes priority")
		foe.ward = true
		t.eq(first.call(), "", "do not cast into Ward")
		foe.ward = false
		foe.open_cut = false
		t.eq(first.call(), "nova" if order.begins_with("blood+") else "", "a plume needs a cut, the scald does not")
		foe.open_cut = true
		var side := CastBody.side_of(m.bot.input.wand_hand())
		m.wizard(1).f.arm[side].fore.artery = 1.0
		t.eq(first.call(), "" if order.begins_with("blood+") else "nova", "only the blood body checks the casting arm")
	await Kit.close(self, m)


func boil_director_contact(id: String) -> void:
	for owned: bool in [false, true]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var me := d.wizard.f
		var c := await coat_in_room(d, beast, BOOK[id])
		if boil_paid(c, id, "imbue") and t.check(_story_receipt(c, id, "imbue") and c.coat > 0.0 and c.lasting, "live coat"):
			var marks: Dictionary = c.told
			var victims := []
			c.body_affected.connect(func(body: Fighter): victims.append(body.get_instance_id()))
			var who := beast.get_instance_id()
			me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.44, true)
			await Kit.steps(self, 3)
			var cells: int = beast.visual.cell_count()
			me.untouchable = false
			if owned:
				d.strike(beast, "earth", 0.4)
			else:
				t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "an unowned impact")
			d.yard.hits.drain()
			t.check(marks.has("shed") and victims.is_empty(), "defer the response until after the queue")
			if owned:
				t.check(await until(HZ, func(): return marks.has("paid_off") and (not is_instance_valid(beast) or beast.visual.cell_count() < cells)), "the attacking toad lost matter")
				t.eq(victims, [who], "the one close attacker")
			else:
				await Kit.steps(self, 12)
				t.check(victims.is_empty() and not marks.has("paid_off"), "no return on a bystander")
		await shut(d)
