extends "res://tests/pair_robe_kit.gd"
const BATCH := ["dead_cut"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "necromancy" and c.spec.form == form, "paid " + form)


func test_dead_cut_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.dead_cut), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+necromancy")
	await forms_on_a_man(BATCH)


func test_dead_cut_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("dead_cut")


func test_dead_cut_rival() -> void:
	await from_the_other_seat(BATCH)


func test_dead_cut_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.dead_cut)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_dead_cut_right_edge_for_a_visible_crossing() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 7.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "visible crossing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"slot":0, "drawing":true, "ward":false, "airborne":false, "down":false, "vel":Vector3.ZERO, "pos":me.pos + Vector3.LEFT * 6.1}
		var pick := func(forms: Array) -> Dictionary:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, forms):
				if row.pair == "blades+necromancy":
					return row
			return {}
		var all_ends := ["bolt", "beam", "wall", "nova"]
		var held: Dictionary = pick.call(all_ends)
		t.check(held.get("form") == "beam" and held.get("arm", false), "steady pen in reach invites the grey saw")
		t.eq(pick.call(["bolt"]).get("form"), "bolt", "a restricted book can still strike that wrist")
		foe.vel = Vector3.RIGHT * 3.5
		var bolt: Dictionary = pick.call(all_ends)
		t.check(bolt.get("form") == "bolt" and bolt.get("arm", false), "the moving pen keeps its aimed shot")
		foe.drawing = false
		t.eq(pick.call(all_ends).get("form"), "wall", "a nearby crossing wins over an optimistic long shot")
		foe.airborne = true
		t.check(pick.call(["wall", "beam"]).is_empty(), "a jump clears the crossing opportunity")
		foe.airborne = false
		foe.ward = true
		t.check(pick.call(all_ends).is_empty(), "a Ward deters the crossing trap")
		foe.vel = Vector3.ZERO
		foe.drawing = true
		t.check(pick.call(all_ends).is_empty(), "a Ward deters the sustained edge")
		foe.ward = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 9.0
		t.eq(pick.call(all_ends).get("form"), "bolt", "preserve the long lane")
	await Kit.close(self, m)


func test_dead_cut_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "blades+necromancy")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func test_dead_cut_real_joint_and_life() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dead_cut, "bolt", f.torso.global_position)
	if _paid(c) and t.check(await until(HZ, func(): return is_instance_valid(c) and c.told.has("numb")), "a paid cut touched living tissue"):
		var p: VoxelPart = c.told.numb
		t.check(p.has_meta(&"dead_cut_k") and p.function() <= Tuning.f("combo.necrotic.strength_mult") + 0.001, "only the marked joint loses strength")
		t.check(p.bleed <= 0.001 and not c.told.has("slip"), "no new bleeding or instant disarm")
		c.home.touch("life", "blunt", f.torso.global_position + Vector3.RIGHT * 3.5)
		t.check(p.has_meta(&"dead_cut_k"), "a distant heal misses")
		c.home.touch("life", "blunt", p.global_position)
		t.check(not p.has_meta(&"dead_cut_k") and c.told.has("feeling"), "direct life restores the real joint")
	await Kit.close(self, m)


func test_dead_cut_rune_times_out() -> void:
	var m := await duel()
	await lane(m, 4.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dead_cut, "rune", foot_of(f))
	if _paid(c,"rune") and t.check(await until(HZ * 2, func(): return is_instance_valid(c) and c.told.has("numb")), "a real trap springs"):
		await Kit.steps(self, 6)
		var parts := RuneTrap.shins_of(f)
		t.check(parts.size() == 2 and parts.all(func(p): return p.has_meta(&"dead_cut_k")), "two feet share a single impulse")
		t.check(c.left_for(f) >= -0.001, "rune budget")
		await Kit.steps(self, HZ * 3)
		t.check(parts.all(func(p): return not p.has_meta(&"dead_cut_k")), "no lingering limb modifier")
	await Kit.close(self, m)


func test_dead_cut_does_not_prefer_a_hand_when_the_torso_is_already_inside() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dead_cut, "wall", foot_of(f))
	if _paid(c, "wall"):
		var marks: Dictionary = c.told
		await Kit.steps(self, 15)
		t.check(marks.get("numb") == f.torso and not marks.has("sleeve"), "a wall on the body stays a body hit")
		for side: String in ["L", "R"]:
			t.check(not f.arm[side].fore.has_meta(&"dead_cut_k"), "the arm does not steal the body contact")
	await Kit.close(self, m)


func test_dead_cut_wall_arm_precedes_body() -> void:
	await _walk_at_grey_wall(false)


func test_dead_cut_wall_turns_on_real_ward() -> void:
	await _walk_at_grey_wall(true)


func _walk_at_grey_wall(shield: bool) -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var w := m.wizard(1)
	var f := w.f
	var side := w.wand_side()
	var wrist: VoxelPart = f.arm[side].fore
	var free: VoxelPart = f.arm["L" if side == "R" else "R"].fore
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m, BOOK.dead_cut, "wall", foot_of(f) + Vector3.LEFT * 2.45)
	if not _paid(c, "wall") or not t.check(not c.posts.is_empty(), "actual grey posts across the lane"):
		await Kit.close(self, m)
		return
	var marks: Dictionary = c.told
	var posts: Array = c.posts.duplicate()
	var width := float(c.cfg.wall_half_m)
	var high := float(c.cfg.wall_high_m)
	var trial := int(c.cast_id)
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _r: Dictionary) -> void:
		if who == f and h.get_meta(&"razor", -1) == trial:
			blows.append([h, p]))
	var start := wrist.global_position
	var power := f.arm_func(side)
	var opposite := 1 - ci.wand_hand()
	if shield:
		ci.press(opposite)
	await Kit.steps(self, 15)
	t.check(posts.all(func(a: Vector3): return (start - a).slide(UP).length() > width) and blows.is_empty() and not marks.has("numb"), "waiting outside the blades costs no grip")
	if shield:
		t.check(DuelWard.held(w), "defender faces the approaching edge with a real Ward")
	ci.move_axis = Vector2(0, 1)
	var crossed := await until(2 * HZ, func(): return marks.has("numb") or marks.has("ward"))
	ci.move_axis = Vector2.ZERO
	t.check(crossed and start.distance_to(wrist.global_position) > 0.35, "the fighter walks into the wall")
	if shield:
		await Kit.steps(self, 9)
		t.check(marks.has("ward") and not marks.has("numb") and not marks.has("paid_off") and blows.is_empty(), "one parry prevents the arm and torso cuts")
		t.check(not wrist.has_meta(&"dead_cut_k") and not free.has_meta(&"dead_cut_k"), "no hidden numbness")
		ci.unpress(opposite)
	elif t.check(marks.has("sleeve") and marks.get("numb") == wrist and blows.size() == 1, "the leading wand forearm took the cut"):
		var h: HitEvent = blows[0][0]
		t.check(blows[0][1] == wrist and h.get_meta(&"pair", "") == "blades+necromancy" and h.caster_id == 0 and h.has_meta(&"necrotic_cut"), "the paid blade owns this exact wound")
		t.check(posts.any(func(a: Vector3): return h.point.y >= a.y and h.point.y <= a.y + high and (h.point - a).slide(UP).length() <= width + 0.001), "real contact is inside the standing edge")
		t.check(wrist.has_meta(&"dead_cut_k") and not free.has_meta(&"dead_cut_k") and not f.torso.has_meta(&"dead_cut_k") and f.arm_func(side) < power, "only the reached arm loses grip")
		var numb := f.arm_func(side)
		c.home.touch("life", "blunt", wrist.global_position)
		t.check(not wrist.has_meta(&"dead_cut_k") and f.arm_func(side) > numb, "direct Life restores the surviving grip")
		await Kit.steps(self, 12)
		t.check(blows.size() == 1, "the torso crossing cannot pay again")
	await Kit.close(self, m)


func test_dead_cut_earth() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var c := await cast_pair(m, BOOK.dead_cut, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "blade actually in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		c.home.touch("earth", "blunt", p.pos)
		t.check(c.told.has("blunted") and p.vel.length() < before.length() and p.vel.angle_to(before) > 0.2, "real deflection")
	await Kit.close(self, m)
