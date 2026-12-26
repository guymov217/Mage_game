extends "res://tests/pair_robe_kit.gd"
const BATCH := ["dent"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("dent")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.dent)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_buckle_one_real_greave_open_an_edge_then_dash_out() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	t.check(f.armor_cells(["shinL", "shinR"]).on > 0, "real bronze greaves")
	var c := await cast_pair(m, BOOK.dent, "burst", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid fan of low dies"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("dent")), "the heavy cheek folds surviving bronze after plate wear"):
			t.check(c.folds.size() == 1 and events.has("bruise"), "one fold on one struck limb")
			var fold: Dictionary = c.folds[0]
			var ad: Dictionary = fold.ad
			var p: VoxelPart = fold.part
			var ci: int = fold.ci
			var at: Vector3 = ad.pts[ci]
			t.check(at.length() < (fold.before as Vector3).length() and ad.on[ci] == 1, "plate moves inwards and is still worn")
			t.check(ad.anvil.size() == 1 and ad.anvil.has(ci), "the fold has not ruined the rest of the leg")
			await Kit.steps(self, 4)
			t.check(f.slow_timer > 0.0 and is_equal_approx(f.slow_factor, float(c.cfg.joint_mult)), "still walking on a grinding shin")
			var face := p.to_global(at)
			var incoming := -(p.global_basis * at).normalized()
			var probe := preload("res://scripts/duel/pairs/shear_face.gd")
			t.check(not probe.plate(f, p, face, incoming, 0.091), "the blade reads the dent at contact")
			# A light edge at the bent cell goes through Fighter's real
			# armour path, without knocking all the greave's plates off.
			var result := f.apply_hit(p, {"impulse": 0.24, "type": "edge", "point": face, "dir": incoming, "axis": UP,
				"hardness": 0.74, "edge": incoming, "sharpness": 0.83, "crush": 0.0, "nosever": true})
			t.check(result.get("bent_plate", false), "the wear solver passes the edge at this fold")
			var dodge := DuelDodge.of_fighter(f)
			if t.check(dodge != null and await until(HZ, func(): return dodge.can_dash()), "able to dash while stiff"):
				t.check(dodge.dodge(Vector3.BACK), "shake the loose plate free")
				await Kit.steps(self, 7)
				t.check(events.has("ripped") and ad.on[ci] == 0 and f.slow_timer <= 0.0, "plate shed and gait restored")
	await Kit.close(self, m)


func test_bare_shins_take_only_the_blow() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.dent, "burst", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid bare-leg trial"):
		var events: Dictionary = c.told
		t.check(await until(HZ, func(): return events.has("plain")), "the plain blow lands")
		await Kit.steps(self, 10)
		t.check(events.has("paid_off") and not events.has("dent") and f.slow_timer <= 0.0, "no armour to bind")
	await Kit.close(self, m)


func test_air_turns_the_die_without_a_magnetic_return() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.dent, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "one paid iron-faced die"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var events: Dictionary = c.told
		pairs_of(m).touch("air", "push", p.pos)
		t.check(events.has("deflected") and p.vel.angle_to(before) > 0.44, "side wind changes the actual velocity")
		await Kit.steps(self, HZ)
		t.check(not events.has("paid_off"), "the displaced path misses")
	await Kit.close(self, m)
