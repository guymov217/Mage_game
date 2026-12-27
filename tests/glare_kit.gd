extends "res://tests/pair_robe_kit.gd"
## Lighting fixtures. Test casts still travel through the live room, pen
## and mana pool. A contact counter uses the room's public matter hook.
const SignalFire := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Exposure := preload("res://scripts/duel/pairs/glare_flash.gd")
const Brow := preload("res://scripts/duel/pairs/psychic_sight.gd")


func light_paid(c: Node, id: String, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
		and c.spec.form == form, "paid " + id + " " + form)


func light_ward(id: String) -> void:
	var m := await plain({"book":wide()})
	await lane(m, 5.2)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if light_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("flash"), id + " stops at Ward")
		t.check(not SignalFire.marked(m.wizard(0).f) and not marks.has("shimmer"), "no outline or hot puddle through the guard")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func light_deflection(id: String, counter: String) -> void:
	var m := await _pair_match(id)
	await lane(m, 8.6, 5.0)
	var c := await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if light_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), id + " has a real carrier"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch(counter, "bolt", p.pos + Vector3.BACK * 0.17)
		t.check(marks.has("deflected") and before.angle_to(p.vel) > 0.31 and before.length() > p.vel.length(), counter + " diverted a paid carrier")
		await Kit.steps(self, HZ)
		t.check(not marks.has("flash") and not marks.has("rainbow"), "no hidden flash or spray after diversion")
	await Kit.close(self, m)


func light_limit(c: Node, f: Fighter) -> void:
	var j := float(c._given.get(f.get_instance_id(), 0.0))
	t.check(j > 0.0 and j <= float(c.budget) + 0.0001 and f.alive, "one physical budget per living target")


func light_decision(order: String, running: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false, "airborne":false,
			"down":false, "drawing":not running, "vel":Vector3.RIGHT * 5.1 if running else Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == order)
		t.check(offered.call(), "the rival offers " + order)
		foe.ward = true
		t.check(not offered.call(), "the shield changes the plan")
		foe.ward = false
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "wait for the opening")
	await Kit.close(self, m)
