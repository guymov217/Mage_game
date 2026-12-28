extends "res://tests/winter_bind_kit.gd"


func tide_bot(crown: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "pair book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction first")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "visible opponent"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"vel": axis * 5.1, "ward": false, "down": false, "drawing": false, "airborne": true}, true)
			var pair := "water+time" if crown else "time+water"
			t.eq(_tide_choice(m, me, foe, pair), "", "an airborne target is not a runner on the floor")
			foe.airborne = false
			t.eq(_tide_choice(m, me, foe, pair), "bolt", "a moving grounded target")
			foe.vel = Vector3.ZERO
			t.eq(_tide_choice(m, me, foe, pair), "" if crown else "bolt", "a still rival, no pen")
			foe.pos = me.pos + axis * 5.1
			foe.drawing = true
			t.eq(_tide_choice(m, me, foe, pair), "beam", "a visible nearby pen")
			foe.pos = me.pos + axis * 2.5
			t.eq(_tide_choice(m, me, foe, pair), "nova" if crown else "burst", "close response")
			foe.ward = true
			t.eq(_tide_choice(m, me, foe, pair), "", "Ward cancels it")
	await Kit.close(self, m)


func _tide_choice(m: DuelMatch, me: Dictionary, foe: Dictionary, pair: String) -> String:
	for candidate: Dictionary in m.bot._pairs.reasons(me, foe):
		if candidate.pair == pair:
			t.check(not candidate.get("instant", false), "travel time counts")
			return candidate.form
	return ""


func stop_tide(id: String, counter: String) -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if winter_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "a swept body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var events: Dictionary = c.told
		pairs_of(m).touch(counter, "blunt", p.pos + UP * 3.0)
		t.check(p.in_flight(), "distant counter misses")
		pairs_of(m).touch(counter, "blunt", p.pos)
		await Kit.steps(self, HZ)
		t.check(not p.in_flight() and events.has("deflected" if counter == "ice" else "popped") and not events.has("paid_off") and not events.has("salt") and not events.has("crown"), "counter before first contact")
	await Kit.close(self, m)


func tide_coat(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[id])
	if winter_paid(c, id, "imbue") and t.check(c.coat > 0.0 and c.lasting, "active paid coat"):
		var marks: Dictionary = c.told
		f.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		await Kit.steps(self, 4)
		t.check(marks.has("shed") and c.coat > 0.0 and c.struck.is_empty() and not marks.has("paid_off"), "real creature contact leaves the effect on the wearer")
		if id == "time_crown":
			t.check(not c.pockets.is_empty() and c.clockwork.rate(f.torso.global_position, true) < 1.0, "projectile pocket appears where he was hit")
		else:
			t.check(c.dry_steps(f) and marks.has("boots"), "the boots still lay salt")
	await shut(d)


func tide_ally(id: String) -> void:
	var m := await duel()
	await lane(m, 2.3, 5.0)
	var own := m.wizard(0).f
	var ally := m.wizard(1).f
	winter_friend(own)
	winter_friend(ally)
	var c := await cast_pair(m, BOOK[id], "nova", ally.torso.global_position)
	if winter_paid(c, id, "nova"):
		await Kit.steps(self, 4)
		t.check(not c.struck.has(ally.get_instance_id()) and not c._given.has(ally.get_instance_id()), "no friendly body blow")
		if id == "time_crown":
			t.check(c.clockwork.rate(own.torso.global_position, true) < 1.0 and c.clockwork.rate(own.torso.global_position) == 1.0,
				"the shell also slows outgoing projectiles and leaves bodies free")
		else:
			t.check(c.clockwork.rate(ally.torso.global_position) < 1.0 and c.clockwork.speed(ally) < 1.0,
				"the time bubble itself is neutral")
	await Kit.close(self, m)
