extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shell_game"]
const Routes := preload("res://scripts/duel/pairs/shell_routes.gd")


func test_shell_all_forms_on_a_person() -> void:
	t.eq(Pairs.forms_of(BOOK.shell_game), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "the eight shells")
	await forms_on_a_man(BATCH)


func test_shell_all_forms_in_the_toad_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shell_game")


func test_shell_from_the_rival() -> void:
	await from_the_other_seat(BATCH)


func _flight(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.shell_game, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == "illusion" and c.spec.payload == "space" and c.thrown.size() == 1, "only the solid body enters the collision queue"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("four")) and is_instance_valid(c), "four exits open on the hit: %s" % [marks.keys()]):
			return c
	return null


func test_the_one_advertised_dark_exit_actually_drops_him() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "illusion+space":
			blows.append(h))
	var c := await _flight(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var g: Dictionary = c.gate
		var dest: Vector3 = g.to
		t.check(g.choices.size() == 4 and g.choices[g.index] == dest and not g.passed, "one dark hole among four visible choices")
		# (The doors of cubes are gone: each choice is a torn floor of its own now, scripts/duel/passage.gd.)
		var lies: Array = c.holes.filter(func(p): return p.alone)
		t.check(c.holes.size() == 4 and lies.size() == 3 and not c.holes[g.index].alone, "three of the four are pictures")
		pairs_of(m).touch("light", "burn", Routes.mouth(g, (int(g.index) + 1) % 4))
		t.check(marks.has("revealed") and lies.all(func(p): return p.going >= 0.0) and c.holes[g.index].going < 0.0 and c.gate.to == dest, "light removes the three pictures without a reroll")
		t.check(await until(HZ, func(): return marks.has("drop")), "actually crosses the portal: %s" % [marks.keys()])
		t.check((f.torso.global_position - dest).slide(UP).length() < float(c.cfg.mouth_m) and f.torso.global_position.y > dest.y + 1.42, "the attached body falls out of the correct mouth")
		t.check(await until(HZ, func(): return not is_instance_valid(c) or not c.gate.has("fall")), "he comes down")
		t.check((f.torso.global_position - dest).slide(UP).length() < 0.45, "on the correct mark (%.2f m off)" % (f.torso.global_position - dest).slide(UP).length())
		t.check(is_instance_valid(c) and blows.size() == 1 and c._given.get(f.get_instance_id(), INF) <= c.budget, "one paid impact within one Bolt budget")
		t.check(not RuneTrap.claim_control(f, 0.1), "the drop shares the immunity clock")
	await Kit.close(self, m)


func test_false_exit_cannot_close_the_real_one_and_occupied_space_never_rerolls() -> void:
	for arc: bool in [true, false]:
		var m := await duel()
		var c := await _flight(m)
		if is_instance_valid(c):
			var g: Dictionary = c.gate
			var marks: Dictionary = c.told
			pairs_of(m).touch("arcane", "burn", Routes.mouth(g, (int(g.index) + 2) % 4))
			t.check(not marks.has("shut"), "Arcane aimed at an illusion is wasted")
			if arc:
				pairs_of(m).touch("arcane", "burn", Routes.mouth(g, int(g.index)))
			else:
				var block := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(1.1, 2.9, 1.1)
				shape.shape = box
				block.add_child(shape)
				block.collision_layer = VoxelPart.LAYER_WORLD
				m.court.add_child(block)
				block.global_position = g.to + UP * 1.45
			await Kit.steps(self, HZ)
			t.check(marks.has("shut" if arc else "blocked") and not marks.has("drop"), "no surprise second exit after a block")
		await Kit.close(self, m)


func test_ward_stops_everything_except_the_soundless_pictures() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.shell_game)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "the rival paid"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("four") and not marks.has("paid_off"), "one real shell stopped")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_escape_is_a_single_blink_of_the_actual_caster() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.shell_game, "nova", me.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and not c.gate.is_empty() and c.gate.f == me, "the nova chooses its own caster"):
		var marks: Dictionary = c.told
		var dest: Vector3 = c.gate.to
		t.check(await until(HZ, func(): return marks.has("blink")) and (me.torso.global_position - dest).slide(UP).length() < 0.52, "the real wizard crosses the escape gate")
	await Kit.close(self, m)


func test_shell_bot_needs_a_grounded_visible_opportunity() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "a real book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false, "airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var test := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "illusion+space")
		t.check(test.call(), "a stationary target")
		foe.airborne = true
		t.check(not test.call(), "an airborne target cannot be dropped through the floor")
	await Kit.close(self, m)
