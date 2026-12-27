extends "res://tests/pair_robe_kit.gd"
const BATCH := ["glint"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "light" and c.spec.form == form, "paid " + form)


func test_glint_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.glint), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+light")
	await forms_on_a_man(BATCH)


func test_glint_coat_obeys_zone_retirement() -> void:
	var m := await lab_match(BOOK.glint)
	await lane(m, 5.0, 5.0)
	var c := await cast_pair(m, BOOK.glint, "imbue", m.wizard(0).f.torso.global_position)
	if _paid(c, "imbue"):
		t.check(c.lasting and c.coat > 0.0, "an armed edge counts against the zone limit")
		c.retire()
		t.check(c.retired and c.coat <= 0.0, "retirement disarms the edge immediately")
	await Kit.close(self, m)


func test_glint_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("glint")


func test_glint_rival() -> void:
	await from_the_other_seat(BATCH)


func test_glint_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.glint)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_glint_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "blades+light")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func test_glint_low_cut_only() -> void:
	var m := await duel()
	await lane(m,4.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.glint,"rune",foot_of(f))
	if _paid(c,"rune"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func(): return marks.has("plane")),"the snare springs a real low sheet")
		t.check(not marks.has("flash"),"ground light cannot dazzle standing eyes")
	await Kit.close(self,m)


func test_glint_high_ring_and_facing() -> void:
	var m := await duel()
	await lane(m,1.2,5.0)
	var c := await cast_pair(m, BOOK.glint,"nova",m.wizard(1).f.torso.global_position)
	if _paid(c,"nova"):
		t.check(c.told.has("plane") and c.told.has("flash"),"head-height ring catches a facing rival")
		var f := m.wizard(1).f
		t.check(f.has_meta(&"paired_light_reveal"),"the body in the sheet is marked")
		await Kit.steps(self,HZ*2)
		t.check(not f.has_meta(&"paired_light_reveal"),"no persistent outline")
	await Kit.close(self,m)


func test_glint_shadow_over_blade() -> void:
	var m := await duel()
	await lane(m,7.0,5.0)
	var c := await cast_pair(m,BOOK.glint,"bolt",m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(),"a moving crescent"):
		var marks: Dictionary = c.told
		c.home.touch("shadow","blunt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(marks.has("snuffed") and marks.has("cut") and not marks.has("plane"),"shadow takes only the flash")
	await Kit.close(self,m)
