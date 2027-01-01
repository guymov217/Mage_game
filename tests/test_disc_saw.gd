extends "res://tests/pair_robe_kit.gd"
const BATCH := ["disc_saw"]
const Track := preload("res://scripts/duel/pairs/saw_track.gd")


func test_disc_saw_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.disc_saw), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "metal+blades")
	await forms_on_a_man(BATCH)


func test_disc_saw_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("disc_saw")


func test_disc_saw_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "metal" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "metal+blades":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_disc_saw_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.disc_saw)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_disc_saw_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "metal+blades")
		t.check(offered.call(), "stationary on the floor")
		foe.airborne = true
		t.check(not offered.call(), "leave a jumping rival alone")
		foe.airborne = false
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)



func _clad(m: DuelMatch) -> Fighter:
	await lane(m, 5.6)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	t.check(f.armor_cells(["torso"]).on > 0, "a real iron breastplate")
	return f


func test_lightning_between_contact_and_seating() -> void:
	var m := await duel()
	var f := await _clad(m)
	var countered := []
	var c := await cast_pair(m, BOOK.disc_saw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		# Registered after the paid cast, this listener runs after its contact handler.
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
			if who == f and h.has_meta(&"grinder") and is_instance_valid(c) and not c._orders.is_empty():
				var contact := p.to_global(h.get_meta(&"saw_point"))
				c.spark(contact + Vector3.UP * 2.0, 0.4)
				t.check(not c._orders.is_empty(), "distant lightning leaves this tooth alone")
				c.spark(contact, 0.4)
				countered.append(c._orders.is_empty()))
		await Kit.steps(self, HZ)
		t.eq(countered, [true], "a shock can throw off a tooth before it seats")
		t.check(not marks.has("lodged"), "the tooth cannot reattach on the next tick")
	await Kit.close(self, m)


func test_disc_saw_spins_on_plate_then_drops_two_halves() -> void:
	var m := await duel()
	var f := await _clad(m)
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.disc_saw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("lodged")), "a real tile survived the first blow %s" % [marks]):
			var d: Dictionary = c.discs.front()
			var tile: Dictionary = d.tile
			t.check(d.kg > 0.0 and d.kg <= Tuning.f("metal.lodge_mass") and not d.thick, "the lodged disc weighs down a single layer")
			t.check(d.row.size() <= int(c.cfg.width_n) and tile.ad.on[tile.i] == 1, "target and neighbouring tiles are live")
			if t.check(await until(HZ, func(): return marks.has("score")), "the moving teeth have crossed a tile"):
				t.check(tile.ad.on[tile.i] == 1 and tile.ad.wear[tile.i] > 0, "wear before breakage")
				var art := []
				c.paint(art)
				t.check(art.size() > 60 and not c.glows().is_empty(), "rotating teeth, axle and hot chips")
			if t.check(await until(2 * HZ, func(): return marks.has("split")), "the scored strip releases"):
				t.check(tile.ad.on[tile.i] == 0 and c.shards.size() == 2, "a real opening and two pieces")
				t.check(c.shards[0].body.linear_velocity.distance_to(c.shards[1].body.linear_velocity) > 1.0, "the two halves part in opposite directions")
				t.check(c.discs.is_empty() and f.alive, "the weight falls away")
			t.check(hits.size() == 1 and hits[0].safe and not hits[0].sever and hits[0].j <= budget + 0.001, "one paid impact, grinding removes only plate")
	await Kit.close(self, m)


func test_disc_saw_lightning_disarms_and_earth_dulls() -> void:
	for school: String in ["lightning", "earth"]:
		var m := await duel()
		var f := await _clad(m)
		var c := await cast_pair(m, BOOK.disc_saw, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("lodged")), "a lodged saw to counter %s" % [marks]):
				var d: Dictionary = c.discs.front()
				pairs_of(m).touch(school, "blunt", d.at)
				if school == "lightning":
					t.check(c.discs.is_empty() and marks.has("knocked"), "the disc is thrown off")
				else:
					t.check(not c.discs.is_empty() and d.done and marks.has("dull"), "earth stops the cutting but leaves the weight")
				await Kit.steps(self, 2 * HZ)
				t.check(not marks.has("split") and d.tile.ad.on[d.tile.i] == 1, "the tile survived")
		await Kit.close(self, m)


func test_disc_saw_a_robe_takes_one_cut_without_a_sever_stage() -> void:
	var m := await duel()
	await lane(m, 6.4)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.disc_saw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var expected := float(c.cfg.depth[clampi(int(c.spec.size_class) + 1, 0, 2)])
		await Kit.steps(self, HZ * 2)
		if t.check(hits.size() == 1 and marks.has("cut") and not marks.has("lodged"), "one blow on the plain robe"):
			var h: Dictionary = hits[0]
			t.check(h.school == "metal" and h.kind == "cut" and not h.sever and h.safe and f.alive, "a cut without a sever stage")
			t.check(is_equal_approx(float(h.depth), expected), "one deeper size within the ceiling")
	await Kit.close(self, m)


func test_disc_saw_a_fin_out_of_the_floor_goes_for_him() -> void:
	var m := await lab_match(BOOK.disc_saw)
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var away := foot_of(f) - Vector3(2.55, 0.0, 0.39)
	var c := await cast_pair(m, BOOK.disc_saw, "raise", away)
	if _paid(c, "raise") and t.check(not c.crab.is_empty(), "a saw half out of the floor"):
		var marks: Dictionary = c.told
		var initial: Vector3 = c.crab.foot
		await Kit.steps(self, HZ / 4)
		if t.check(not c.crab.is_empty() and c.crab.stride > 0.31, "it gains ground"):
			t.check(foot_of(f).distance_to(c.crab.foot) < foot_of(f).distance_to(initial), "toward the wearer")
			var art := []
			c.paint(art)
			t.check(art.size() > 20 and not c.grooves.is_empty(), "a fin coming through the paving, with its slit behind it")
		t.check(await until(2 * HZ, func(): return marks.has("bit") and marks.has("paid_off")), "contact after travel")
	await Kit.close(self, m)


func test_disc_saw_can_be_stolen_by_a_rival_field() -> void:
	var m := await duel()
	await lane(m, 7.4)
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(m.wizard(1).f)
	var wall := await cast_pair(m, BOOK.iron_edge, "wall", a.lerp(b, 0.5))
	if t.check(is_instance_valid(wall) and not wall.posts.is_empty() and wall.ev.mana_after < wall.ev.mana_before, "a paid magnetic gate"):
		var c := await rival_casts(m, BOOK.disc_saw)
		if _paid(c):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("intercept")), "the gate catches the incoming saw")
			await Kit.steps(self, HZ / 2)
			t.check(not marks.has("paid_off") and not marks.has("lodged"), "no stray damage beyond the gate")
	await Kit.close(self, m)


func test_disc_saw_backing_is_a_second_skin_not_an_adjacent_tile() -> void:
	# Geometry fixture, separate from the paid end-to-end strike above.
	var m := await duel()
	var f := await _clad(m)
	var plate := {}
	for ad: Dictionary in f.torso.get_meta("armor", []):
		if ad.id == "lorica":
			plate = ad
			break
	if t.check(not plate.is_empty(), "actual chest armour is present"):
		var tile := {"ad": plate, "p": f.torso, "i": 0}
		var n := Track.face(tile)
		var axis := Vector3.RIGHT.slide(n).normalized()
		if axis.is_zero_approx():
			axis = UP.slide(n).normalized()
		var cfg: Dictionary = Tuning.value("lab.disc_saw")
		var thin := Track._line(f, tile, n, axis, cfg)
		t.check(not thin.is_empty() and not thin.thick, "the other side of one breastplate does not count")
		f._add_armor(f.torso, "lorica")
		var backed := Track._line(f, tile, n, axis, cfg)
		t.check(not backed.is_empty() and backed.thick and backed.row.size() == thin.row.size(), "a second layer protects the first and stays out of the cut")
	await Kit.close(self, m)


func test_disc_saw_goes_through_wood_and_on() -> void:
	var m = await duel()
	await lane(m, 7.0)
	var own = foot_of(m.wizard(0).f)
	var wood = preload("res://tests/wave1c_kit.gd").tall_thing(m.court, own.lerp(foot_of(m.wizard(1).f), 0.45), 0.5, "wood")
	if t.check(wood != null, "a wooden thing"):
		await Kit.steps(self, 8)
		var what: String = wood.model
		var c = await cast_pair(m, BOOK.disc_saw, "bolt", wood.global_position + UP * 0.5)
		if _paid(c):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("sawn")), "it saws it (%s %s)" % [what, marks])
			if not c.rolls.is_empty():
				var d: Dictionary = c.rolls[0]
				var was: Vector3 = d.p.pos
				t.check(d.p.vel.length() < 9.6, "the cut costs it pace (%.1f)" % d.p.vel.length())
				await Kit.steps(self, HZ / 6)
				t.check(d.p.pos.distance_to(was) > 0.4 or d.lie >= 0.0, "and it goes on")
				t.check(await until(4 * HZ, func(): return d.lie >= 0.0), "it falls on its side")
			t.check(not is_instance_valid(wood) or wood.broken or wood._alive_count() < wood._chunks.size(), "its foot is gone")
	await Kit.close(self, m)


func test_disc_saw_is_jumped_and_stone_stops_it() -> void:
	var m = await duel()
	await lane(m, 6.4)
	var f = m.wizard(1).f
	var hits = _observe(m, f)
	var c = await cast_pair(m, BOOK.disc_saw, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await until(HZ, func(): return not c.rolls.is_empty() and (c.rolls[0].p.pos as Vector3).distance_to(foot_of(f)) < 3.4)
		f.jump_t = 0.9
		for i in HZ / 3:
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and i < HZ / 6:
					p.linear_velocity.y = maxf(p.linear_velocity.y, 3.4)
			await get_tree().physics_frame
		t.check(hits.is_empty(), "a leap carries him over it %s %s torso %.2f" % [hits, marks, f.torso.global_position.y])
		t.check(await until(3 * HZ, func(): return marks.has("cover") or marks.has("lay")), "a stone wall or its own pace ends it")
	await Kit.close(self, m)


func test_disc_saw_ray_is_one_saw_on_an_arm() -> void:
	var m = await duel()
	await lane(m, 5.0)
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK.disc_saw, "beam", f.torso.global_position - UP * 0.5)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return not c.arm.is_empty() and marks.has("paid_off")), "it reaches him")
		t.check(c.thrown.is_empty(), "nothing is thrown")
		await Kit.steps(self, 2 * HZ)
		t.check(c.arm.is_empty(), "after a second and a half it drops")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)
