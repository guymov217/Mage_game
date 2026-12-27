extends "res://tests/pair_contact_kit.gd"
## Shared paid input and local counter fixtures. A hit tests the actual
## damage queue. Only the target state and incoming hazard are prepared.


func winter_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, "paid " + id + " " + form)


func winter_ward(id: String) -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[id])
	if winter_paid(c, id, "bolt"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("bound") and not events.has("hooped"),
			"a real Ward blocks body and root together")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func winter_bot(order: String, runner: bool) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false, "airborne": false,
			"down": false, "drawing": not runner, "vel": Vector3.RIGHT * 5.1 if runner else Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(row): return row.pair == order)
		t.check(offered.call(), "the observed opening offers " + order)
		foe.ward = true
		t.check(not offered.call(), "Ward removes the shot")
		foe.ward = false
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "the opening has gone")
	await Kit.close(self, m)


func winter_hit(f: Fighter, p: VoxelPart, impulse: float, kind := "blunt") -> void:
	var h := HitEvent.new()
	h.caster_id = 1 - f.slot
	h.school = "earth" if kind == "blunt" else "blades"
	h.kind = kind
	h.point = p.global_position
	h.velocity = Vector3.RIGHT * impulse
	h.mass_kg = 1.0
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	HitQueue.current.push(h, f, p, impulse, h.point, 994, Vector3.RIGHT)
	HitQueue.current.drain()


func winter_burn(id: String) -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if winter_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "a swept body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		if id == "frost_cocoon":
			t.check(is_equal_approx(p.mass_kg, 0.4) and p.kind == "stab" and p.heat == -1.0, "the unbroken cold shard")
		pairs_of(m).touch("fire", "burn", p.pos + UP * 3.0)
		t.check(p.in_flight(), "a distant flame cannot burn it")
		pairs_of(m).touch("fire", "burn", p.pos)
		await Kit.steps(self, HZ)
		t.check(not p.in_flight() and marks.has("melted") and not marks.has("paid_off"), "flame melts this shot before contact")
	await Kit.close(self, m)


func winter_friend(f: Fighter) -> void:
	# Use the real team rule while keeping the room offline.
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
