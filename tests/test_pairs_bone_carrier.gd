extends "res://tests/pair_robe_kit.gd"
const BATCH := ["bone_carrier"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "necromancy" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func _stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var b := m.court.solid.spawn({"cls":"bone", "school":"necromancy", "mat":"bone_chunk",
		"heat":0.0, "size_m":0.18, "mass_kg":0.6, "pos":at + UP * 0.12, "vel":Vector3.ZERO})
	b.state = SolidPieces.REST
	b.rest_t = -10.0
	return b


func test_bone_carrier_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.bone_carrier), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "necromancy+blades")
	await forms_on_a_man(BATCH)


func test_bone_carrier_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("bone_carrier")


func test_bone_carrier_rival() -> void:
	await from_the_other_seat(BATCH)


func test_bone_carrier_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.bone_carrier)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("gathered") and not marks.has("pressure"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_bone_carrier_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "necromancy+blades")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func _hunter(m: DuelMatch, initial: bool) -> Node:
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var part: VoxelPart = f.by_name.shinR
	if initial:
		# The same existing fracture fixture as test_hook. The hunter gets
		# no direct hit, cut or sever instruction from the test.
		f._fracture(part, Vector3.ZERO, 13.0, {}, 1)
		await Kit.steps(self, HZ / 3)
	var foot := foot_of(f) - Vector3.RIGHT * 2.65
	var piece := _stock(m, foot + Vector3.BACK * 0.53)
	var c := await cast_pair(m, BOOK.bone_carrier, "raise", foot)
	if not _paid(c, "raise") or not t.check(is_instance_valid(c.walker), "a free slot and actual stock"):
		return null
	t.check(piece.state == SolidPieces.GONE and c.told.has("gathered"), "one loose bone consumed")
	return c


func test_bone_carrier_guard_and_pickup() -> void:
	for prior: bool in [false, true]:
		var m := await lab_match(BOOK.bone_carrier, {"foe":"still"})
		var c := await _hunter(m, prior)
		if is_instance_valid(c):
			var marks: Dictionary = c.told
			var f := m.wizard(1).f
			var p: VoxelPart = f.by_name.shinR
			var impacts := []
			m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, limb: VoxelPart, _result: Dictionary):
				if body == f and h.get_meta(&"pair", "") == "necromancy+blades":
					impacts.append({"part":limb, "J":h.momentum()}))
			if t.check(await until(3 * HZ, func(): return marks.has("aimed")), "the hunter committed to a marked target"):
				t.eq(marks.has("qualified"), prior, "a pre-existing wound is required before the swing")
				t.check(not p.severed and not marks.has("taken"), "there was time to respond")
				if prior:
					t.check(marks.aimed == p, "the cracked shin is the intended target")
				t.check(await until(2 * HZ, func(): return marks.has("edge")), "one aimed swing lands")
				t.check(marks.has("edge_at") and is_instance_valid(c.walker) and c.walker.palm.distance_to(marks.edge_at) < 0.19, "the crescent met the struck part")
				await Kit.steps(self, 7)
				t.check(impacts.size() == 1 and impacts[0].part == marks.get("edge") and impacts[0].J > 0.0, "one accepted cut on the body part that intercepted the hand")
				if prior:
					t.check(p.severed and marks.get("taken") == p and not f.by_name.shinL.severed, "only the wounded shin leaves")
					var woke := await until(3 * HZ, func(): return marks.has("crawler"))
					if t.check(woke, "the carrier must walk away before animation"):
						var pace := float(Tuning.value("lab.bone_carrier").return_mps)
						t.check(float(marks.get("retreated", 0.0)) >= pace * Tuning.f("combo.bone_carrier.carry_s"), "actual travel while carrying the limb")
						t.check(marks.crawler == p and p.has_meta(&"ossuary_spent"), "the crawling piece is the original spent limb")
					else:
						print("BONE-CARRIER pickup events=", marks.keys(), " limb=", p.global_position,
							" severed=", p.severed, " spent=", p.has_meta(&"ossuary_spent"), " frozen=", p.freeze)
						if is_instance_valid(c) and is_instance_valid(c.walker):
							print("BONE-CARRIER walker=", c.walker.global_position, " facing=", c.walker.face,
								" clear=", c.walker.clear_to(p.global_position), " walked_m=", c._retreat_m,
								" carrying=", c.carried == p, " elapsed=", c.age - c.taken)
				else:
					t.check(not marks.has("taken") and not marks.has("crawler") and f.alive, "no instant finish on a healthy body")
		await Kit.close(self, m)


func test_bone_carrier_dust_between_aim_and_swing() -> void:
	var m := await lab_match(BOOK.bone_carrier, {"foe":"still"})
	var c := await _hunter(m, true)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var p: VoxelPart = m.wizard(1).f.by_name.shinR
		if t.check(await until(3 * HZ, func(): return marks.has("qualified")), "an actual wind-up"):
			c.home.touch("life", "", c.walker.global_position + UP)
			await Kit.steps(self, HZ)
			t.check(marks.has("dust") and not marks.has("taken") and not p.severed, "life stops the committed swing")
	await Kit.close(self, m)


func test_bone_carrier_spear_is_never_a_finisher() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinR
	f._fracture(p, Vector3.ZERO, 13.0, {}, 1)
	await Kit.steps(self, HZ / 3)
	var c := await cast_pair(m, BOOK.bone_carrier, "bolt", p.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("edge") and not marks.has("taken") and not p.severed, "a spear can seek the prior wound but only a raised swing can finish")
	await Kit.close(self, m)


func test_bone_carrier_counter_to_the_spear() -> void:
	for school: String in ["life","ice","earth"]:
		var m := await duel()
		await lane(m, 10.0, 5.0)
		var c := await cast_pair(m, BOOK.bone_carrier, "bolt", m.wizard(1).f.torso.global_position)
		if _paid(c) and t.check(not c.thrown.is_empty(), "a live bone spear"):
			var marks: Dictionary = c.told
			c.home.touch(school, "", c.thrown.front().pos)
			await Kit.steps(self, HZ)
			t.check(marks.has("stopped") and not marks.has("edge"), school + " stopped the shot")
		await Kit.close(self, m)


func test_the_carry_reserves_the_limb_until_the_handoff() -> void:
	const Stock := preload("res://scripts/duel/pairs/bone_hands.gd")
	const Limb := preload("res://scripts/duel/pairs/galvanic_limb.gd")
	var m := await lab_match(BOOK.bone_carrier, {"foe":"still"})
	var c := await _hunter(m, true)
	if is_instance_valid(c):
		var p: VoxelPart = m.wizard(1).f.by_name.shinR
		var notes: Dictionary = c.told
		if t.check(await until(4 * HZ, func(): return notes.get("taken") == p), "the paid carrier takes a wounded shin"):
			var stock := {"part":p, "piece":null}
			t.check(p.has_meta(&"carried_bone") and not p.has_meta(&"ossuary_spent"), "the carrier owns the intact remnant")
			t.check(not Stock.position(stock).is_finite() and not Stock.spend(stock) and not Limb.cold(p), "neither a walker nor a spark can spend it")
			t.check(await until(3 * HZ, func(): return notes.get("crawler") == p), "only the original carrier can complete its handoff")
	await Kit.close(self, m)


func test_bone_carrier_locked_swing_cannot_follow_a_sidestep_or_cross_cover() -> void:
	for cover: bool in [false, true]:
		var m := await lab_match(BOOK.bone_carrier, {"foe":"still"})
		var c := await _hunter(m, false)
		if is_instance_valid(c) and t.check(await until(3 * HZ, func(): return c.told.has("aimed")), "the swing has a fixed destination"):
			var f := m.wizard(1).f
			var w: Node3D = c.walker
			var forward: Vector3 = w.face
			var part: VoxelPart = c.marked
			if cover:
				var wall := StaticBody3D.new()
				wall.collision_layer = VoxelPart.LAYER_WORLD
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.4, 2.6, 0.09)
				shape.shape = box
				wall.add_child(shape)
				m.court.add_child(wall)
				wall.global_position = w.global_position + forward * 0.75 + UP * 1.3
				wall.look_at(wall.global_position + forward, UP)
			else:
				var offset := (forward * 0.74 - forward.cross(UP) * 0.67).normalized() * 1.64
				f.teleport(f.torso.global_position + w.global_position + offset - part.global_position)
				var line := part.global_position - (w.global_position + UP * 1.04)
				t.check(line.length() <= float(c.cfg.reach_m) + 0.12 and line.slide(UP).normalized().dot(forward) > 0.63, "still inside the old swing cone")
			t.check(await until(HZ, func(): return c.told.has("miss")), "the committed swing ends without contact")
			t.check(not c.struck.has(f.get_instance_id()) and not c.told.has("edge") and not c.told.has("taken"), "no hidden or redirected cut")
		await Kit.close(self, m)
