extends "res://tests/kiln_kit.gd"


func lime_bot(key: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == key:
					return row.form
			return ""
		var hand := key.begins_with("telekinesis+")
		t.eq(offer.call(), "bolt", "one far attachment")
		foe.ward = true
		t.eq(offer.call(), "", "do not buy a hit into a real Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "keep feeding a planted limb")
		foe.vel = Vector3.RIGHT * 4.34
		t.eq(offer.call(), "wall" if hand else "rune", "intercept the run")
		foe.airborne = true
		t.eq(offer.call(), "", "the runner already left the floor")
		foe.airborne = false
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova" if hand else "burst", "priority at arm's reach")
	await Kit.close(self, m)


func loose(m: DuelMatch, at: Vector3, kg := 1.29) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"cast":92, "school":"earth", "cls":"stone", "pos":at, "mass_kg":kg, "form":"bolt", "draw":false})
	p.state = SolidPieces.REST
	p.ground = true
	p.vel = Vector3.ZERO
	return p


func incoming(m: DuelMatch, at: Vector3, way: Vector3, owner: Fighter, serial := 321) -> SolidPieces.Piece:
	return m.court.solid.spawn({"cast":serial, "school":"earth", "cls":"stone", "pos":at, "vel":way.normalized()*15.0,
		"mass_kg":0.26, "caster":owner, "form":"bolt", "g":0.0, "can_sever":false, "draw":false})


func glued_hand(id: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m, 5.0, 5.0)
	var w := m.wizard(0)
	var side := w.wand_side()
	var f := w.f
	var wand := w.held_wand()
	var other := "R" if side == "L" else "L"
	var before: bool = f.fixed_hand[other]
	t.check(is_instance_valid(wand) and not f.fixed_hand[side], "free wand")
	var c := await cast_pair(m, BOOK[id], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, id, "imbue") and t.check(is_instance_valid(wand) and c.told.get("lacquer") == wand, "actual equipped wand"):
		t.check(f.fixed_hand[side] and f.release(side) == null and f.weapons[side] == wand, "actual disarm refused")
		t.eq(f.fixed_hand[other], before, "the other hand is free")
		pairs_of(m).alchemy_contact(wand.grip_world())
		t.check(not f.fixed_hand[side] and f.weapons[side] == wand and c.coat <= 0.0, "reversed alchemy releases the lease in place")
	await Kit.close(self, m)


func real_curtain(id: String, form: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m, 8.65, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var spot := foot_of(me).lerp(foot_of(f), 0.49)
	var c := await cast_pair(m, BOOK[id], form, spot)
	if windy_paid(c, id, form) and t.check(await until(HZ, func(): return is_instance_valid(c) and not c.fields.is_empty()), "armed on an empty lane"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.fields[c.fields.size() / 2]
		var h: float = c.height(q)
		var count: int = q.stock.size()
		var direction := (foot_of(me) - foot_of(f)).normalized()
		var aim: Vector3 = q.at + UP * 0.78
		var obj := incoming(m, aim - direction * 1.16, direction, f)
		if t.check(await until(HZ / 2, func(): return notes.get("caught", -1) == obj.id), "actual swept stone stuck at the field"):
			t.check(obj.state == SolidPieces.GONE and obj.outcome == "glued" and int(q.stock.size()) == count + 1, "one receipt and no live duplicate")
			if form == "raise":
				t.check(c.height(q) > h, "the working pillar grows")
			c.unmake(aim, 1.0)
			t.check(q.stock.is_empty() and notes.has("dropped"), "counter releases caught mass")
	await Kit.close(self, m)
