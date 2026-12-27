extends "res://tests/boil_kit.gd"
const Care := preload("res://scripts/duel/pairs/life_suture.gd")


func rain_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "real bot and book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var air := key == "air+blood"
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0, "airborne": false,
			"down": false, "drawing": air, "ward": false, "open_cut": false}
		var offered := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["bolt", "burst", "wall", "nova"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offered.call(), "bolt", "far opening")
		foe.ward = true
		t.eq(offered.call(), "", "do not fire into Ward")
		foe.ward = false
		foe.open_cut = true
		t.eq(offered.call(), "" if air else "bolt", "a pressure cut prefers closed skin")
		foe.open_cut = false
		foe.pos = me.pos + Vector3.LEFT * 5.1
		foe.drawing = not air
		foe.vel = Vector3.RIGHT * 5.1 if air else Vector3.ZERO
		t.eq(offered.call(), "wall", "block the lane")
		foe.pos = me.pos + Vector3.LEFT * 2.7
		foe.vel = Vector3.RIGHT * 5.1
		t.eq(offered.call(), "nova" if air else "burst", "make space before another shot")
		var side := CastBody.side_of(m.bot.input.wand_hand())
		m.wizard(1).f.arm[side].fore.artery = 1.0
		t.eq(offered.call(), "nova" if air else "", "never overdraw a bleeding arm")
	await Kit.close(self, m)


func rain_guard(id: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m, 2.83)
	var target := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "imbue", target.torso.global_position, 0.16)
	if boil_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(f: Fighter): applied.append(f.get_instance_id()))
		t.check(c.ev.open_cut > 0.0 and c.coat > 0.0 and c.struck.is_empty(), "an armed coat costs a real cut")
		if id == "scab_wind":
			var p: VoxelPart = target.by_name.shinR
			seal_side(p, Vector3.LEFT)
		boil_blow(m)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("shed") and applied.is_empty(), "the coat drains before replying")
		if t.check(await until(HZ, func(): return marks.has("returned")), "a paid counter reaches its sender"):
			t.check(marks.returned == target and applied == [target.get_instance_id()], "one body and one answer")
			t.check(marks.has("peeled") if id == "scab_wind" else marks.has("stained"), "the contact carries its own rider")
			boil_blow(m)
			await Kit.steps(self, 4)
			t.eq(applied.size(), 1, "nothing left to trigger a second time")
	await Kit.close(self, m)


func rain_beast(id: String, accident: bool) -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	var c := await coat_in_room(d, beast, BOOK[id])
	if boil_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(f: Fighter): applied.append(f.get_instance_id()))
		me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.47, true)
		await Kit.steps(self, 3)
		var before: int = beast.visual.cell_count()
		me.untouchable = false
		if accident:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "an actual falling stone")
		else:
			d.strike(beast, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("shed") and c.coat <= 0.0 and applied.is_empty(), "no nested reply")
		if accident:
			await Kit.steps(self, 18)
			t.check(applied.is_empty() and not marks.has("returned"), "no attack on a nearby innocent beast")
		else:
			t.check(await until(HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), "the return hits the attacking beast")
			t.check(applied == [target] and marks.has("returned"), "one answer to the right creature")
			t.check(marks.has("pressure") if id == "scab_wind" else marks.has("stained"), "the rider also reaches a creature")
	await shut(d)


func seal_side(p: VoxelPart, facing: Vector3, flow := 2.0) -> void:
	p.bleed = flow
	var local := (p.global_basis.inverse() * facing).normalized()
	p.open_wound(local * p.half_ext, local, false)
	t.check(Care.close(p), "a real wound sealed by Life")
