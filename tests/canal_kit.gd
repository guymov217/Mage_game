extends "res://tests/pair_robe_kit.gd"


func canal_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, id + " paid exact hand and ending")


func canal_ward(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if canal_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and hits.is_empty() and not marks.has("paid_off") and not marks.has("drenched"), "Ward keeps water out")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func canal_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var rod := key == "water+arcane"
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam", "burst"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "clear distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "do not spend into a Ward")
		foe.ward = false
		foe.airborne = true
		t.eq(offer.call(), "bolt" if rod else "", "floor wave has no target in the air")
		foe.airborne = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		foe.vel = Vector3.ZERO if rod else Vector3.RIGHT * 4.91
		t.eq(offer.call(), "beam" if rod else "wall", "rod on a still foe, moat across a runner")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		foe.vel = Vector3.RIGHT * 4.91
		t.eq(offer.call(), "nova" if rod else "burst", "make space against a charge")
	await Kit.close(self, m)


func canal_sleeve(id: String) -> void:
	await _canal_contact(id, false)
	await _canal_contact(id, true)


func _canal_contact(id: String, close: bool) -> void:
	var m := await lab_match(BOOK[id], {"foe": "still"})
	await lane(m, 1.61 if close else 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[id], "imbue", f.torso.global_position, 0.16)
	if canal_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		# Drawing takes long enough for the two stances to settle apart.
		# Measure the attacker's actual surface at impact, not the spawn gap.
		var torso := f.torso
		var start := me.torso.global_position
		var before := start.distance_to(torso.to_global(torso.to_local(start).clamp(-torso.half_ext, torso.half_ext)))
		if close:
			f.teleport(foot_of(me) + Vector3.RIGHT * 1.43, true)
			await Kit.steps(self, 9)
		start = me.torso.global_position
		var face := torso.to_global(torso.to_local(start).clamp(-torso.half_ext, torso.half_ext))
		var gap := start.distance_to(face)
		print("CANAL %s close=%s after_draw=%.3f at_contact=%.3f reach=%.3f" % [id, close, before, gap, c.cfg.reach_m])
		t.check(c.coat > 0.0 and c.sees(start, face) and (gap <= float(c.cfg.reach_m)) == close,
			"only the close attacker is inside real sleeve reach in an open lane")
		for i in 2:
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.LEFT * 9.0
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77 + i, Vector3.LEFT)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("shed") and applied.is_empty(), "one deferred reply")
		if close:
			t.check(await until(HZ, func(): return marks.has("returned")), "contact answered by a real water strike")
			await Kit.steps(self, 10)
			t.check(applied == [f.get_instance_id()] and marks.get("drenched") == f.get_instance_id(), "the right wizard once")
		else:
			await Kit.steps(self, HZ)
			t.check(applied.is_empty() and not marks.has("returned") and not marks.has("drenched"), "a distant attack spends the coat without a return")
	await Kit.close(self, m)


func canal_beast(id: String, stray: bool) -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	var c := await coat_in_room(d, beast, BOOK[id])
	if canal_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.41, true)
		await Kit.steps(self, 3)
		var before: int = beast.visual.cell_count()
		me.untouchable = false
		if stray:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "falling debris")
		else:
			d.strike(beast, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("shed") and c.coat <= 0.0 and applied.is_empty(), "no re-entry from the hit queue")
		if stray:
			await Kit.steps(self, 22)
			t.check(applied.is_empty() and not marks.has("returned"), "never choose a nearby bystander")
		else:
			t.check(await until(HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), "the attacking beast loses cells")
			t.check(applied == [target] and marks.get("returned") == target and marks.get("drenched") == target, "one reply to the real attacker")
	await shut(d)
