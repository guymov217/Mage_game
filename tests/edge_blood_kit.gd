extends "res://tests/boil_kit.gd"
const Shares := preload("res://scripts/duel/pairs/edge_flow.gd")
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")


func edge_bot(order: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "bot and decision book ready"):
		m.bot.set_physics_process(false)
		var saw := order == "blades+blood"
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": saw, "ward": false, "open_cut": false}
		var next := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["bolt", "beam", "nova", "wall"]):
				if row.pair == order:
					return row.form
			return ""
		t.eq(next.call(), "bolt", "opening at range")
		foe.ward = true
		t.eq(next.call(), "", "avoid a raised Ward")
		foe.ward = false
		foe.drawing = false
		foe.vel = Vector3.RIGHT * 5.1
		t.eq(next.call(), "", "wait for a spell or for the runner to stop")
		foe.pos = me.pos + Vector3.LEFT * 5.1
		foe.vel = Vector3.RIGHT * 5.1 if saw else Vector3.ZERO
		t.eq(next.call(), "wall" if saw else "beam", "pressure at middle range")
		foe.pos = me.pos + Vector3.LEFT * 2.7
		foe.vel = Vector3.RIGHT * 5.1
		t.eq(next.call(), "nova", "close charge")
		var side := CastBody.side_of(m.bot.input.wand_hand())
		m.wizard(1).f.arm[side].fore.artery = 1.0
		t.eq(next.call(), "nova" if saw else "", "a blood body needs an intact casting arm")
	await Kit.close(self, m)


func edge_guard(id: String) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var foe := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "imbue", foe.torso.global_position, 0.16)
	if boil_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(f: Fighter): applied.append(f.get_instance_id()))
		t.check(c.coat > 0.0 and c.struck.is_empty(), "the sleeve waits")
		# Get into striking distance after drawing. The training opponent
		# must remain within arm's reach when the incoming blow lands.
		var me := m.wizard(0).f
		foe.teleport(foot_of(me) + Vector3.RIGHT * 1.18, true)
		await Kit.steps(self, 9)
		var hand := preload("res://scripts/duel/pairs/searing_lips.gd").hand(foe, me.torso.global_position)
		var gap := me.torso.global_position.distance_to(hand.global_position)
		t.check(gap < float(c.cfg.reach_m) and foe.slot == 1, "a known close attacker, forearm %.2f m away" % gap)
		boil_blow(m)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("burst_coat") and applied.is_empty(), "the sleeve replies outside the hit queue")
		if t.check(await until(HZ, func(): return marks.has("caught")), "a paid sleeve catches its attacker"):
			t.check(marks.caught in ["forearmR", "forearmL"], "the return seeks a hand")
			t.check(applied == [foe.get_instance_id()] and marks.paid_off == foe, "one blow to the sender")
			boil_blow(m)
			await Kit.steps(self, 5)
			t.eq(applied.size(), 1, "no second answer")
	await Kit.close(self, m)
	m = await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, 5.0, 5.0)
	foe = m.wizard(1).f
	c = await cast_pair(m, BOOK[id], "imbue", foe.torso.global_position, 0.16)
	if boil_paid(c, id, "imbue"):
		var remote: Dictionary = c.told
		var replies := []
		c.body_affected.connect(func(f: Fighter): replies.append(f.get_instance_id()))
		boil_blow(m)
		await Kit.steps(self, 32)
		t.check(remote.has("burst_coat") and not remote.has("caught") and replies.is_empty(), "the distant shooter still keeps the hand")
	await Kit.close(self, m)


func edge_beast(id: String, accident: bool) -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var target := beast.get_instance_id()
	var me := d.wizard.f
	var c := await coat_in_room(d, beast, BOOK[id])
	if boil_paid(c, id, "imbue"):
		var marks: Dictionary = c.told
		var applied := []
		c.body_affected.connect(func(f: Fighter): applied.append(f.get_instance_id()))
		me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.44, true)
		await Kit.steps(self, 3)
		var before: int = beast.visual.cell_count()
		me.untouchable = false
		if accident:
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "falling stone")
		else:
			d.strike(beast, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("burst_coat") and c.coat <= 0.0 and applied.is_empty(), "no nested answer")
		if accident:
			await Kit.steps(self, 18)
			t.check(applied.is_empty() and not marks.has("caught"), "do not cut an innocent bystander")
		else:
			t.check(await until(HZ, func(): return not is_instance_valid(beast) or not beast.alive or beast.visual.cell_count() < before), "the beast loses real cells")
			t.check(applied == [target] and marks.has("caught") and marks.has("beast_edge"), "one marked strike on the right creature")
	await shut(d)


func edge_report(m: DuelMatch, f: Fighter, order: String) -> Array:
	var reports := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == order:
			reports.append({"h": h, "p": p, "res": res, "flow": p.bleed}))
	return reports
