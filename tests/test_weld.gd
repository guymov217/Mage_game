extends "res://tests/pair_robe_kit.gd"
const BATCH := ["weld"]


func test_weld_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.weld), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+metal")
	await forms_on_a_man(BATCH)


func test_weld_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("weld")


func test_weld_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "fire" and c.spec.payload == "metal" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "fire+metal":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "tick": h.has_meta(&"weld_tick"), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_weld_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.weld)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_weld_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "fire+metal")
		t.check(offered.call(), "the rival is drawing")
		foe.drawing = false
		t.check(not offered.call(), "a moving casting hand is the tell")
		foe.drawing = true
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
		foe.ward = false
		pairs_of(m).water_floor.lay(foot_of(m.wizard(0).f), 1.5, 3.0)
		t.check(not offered.call(), "do not choose a weld over a puddle")
	await Kit.close(self, m)


func _pillar(m: DuelMatch, f: Fighter) -> Breakable:
	var base := foot_of(f) + Vector3.BACK * 1.31
	var box := BoxShape3D.new()
	box.size = Vector3(1.48, 2.39, 0.32)
	return Breakable.make(m.court, "ac_column", "iron", base, 0.0, box, UP * 1.195, [], {}, false, 2.0)


func _clad(m: DuelMatch, z := 2.6) -> Fighter:
	await lane(m, 5.6, z)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	t.check(f.armor_cells(["torso"]).on > 0, "a real iron breastplate")
	return f


func test_weld_draws_the_wearer_sideways_then_burns_the_selected_tile() -> void:
	var m := await duel()
	# The marble column at (3, 3.5) blocks the test post from the
	# struck forearm in the usual lane. Move both outside the column.
	var f := await _clad(m, 5.0)
	var post := _pillar(m, f)
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("pull")), "a surviving hot plate receives magnetic pull"):
			var j: Dictionary = c.joints.front()
			var initial := f.torso.global_position
			t.check(marks.has("entry") and marks.has("cherry") and j.anchor.get("prop") == post, "the nearest iron face receives the hottest tile")
			t.check(float(j.end) - float(j.born) <= Tuning.f("combo.weld.hold_s") + 0.001, "travel counts against the hold")
			await Kit.steps(self, HZ / 3)
			t.check(f.torso.global_position.z - initial.z > 0.084, "a measured movement across the line of fire")
			t.check(marks.has("seared") and hits.any(func(h): return h.tick and h.part == j.tile.p), "a second real blow through the same plate")
			var art := []
			if is_instance_valid(c):
				c.paint(art)
				t.check(not c.glows().is_empty() and art.size() > 6, "hot metal and a joining line")
			await Kit.steps(self, 2 * HZ)
			t.check(int(marks.pull) == 1 and f.alive and f.slow_timer <= 0.0, "one hold has fully expired")
			var spent := 0.0
			for h: Dictionary in hits:
				spent += float(h.j)
				t.check(not h.sever and h.safe, "no blade stage from the heat")
			t.check(spent <= budget + 0.001, "heat and impact obey one allowance")
	await Kit.close(self, m)


func test_weld_quench_or_scramble_releases_without_breaking_armour() -> void:
	for school: String in ["water", "lightning"]:
		var m := await duel()
		var f := await _clad(m)
		_pillar(m, f)
		var c := await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("pull")), "a live weld to counter"):
				var j: Dictionary = c.joints.front()
				pairs_of(m).touch(school, "blunt", j.at)
				t.check(c.joints.is_empty() and marks.has("quenched" if school == "water" else "scrambled"), "the contact broke the bond")
				await Kit.steps(self, HZ / 2)
				t.check(j.tile.ad.on[j.tile.i] == 1 and not marks.has("seared") and f.slow_timer <= 0.0, "wearer free and plate still on")
		await Kit.close(self, m)


func test_weld_dashing_tears_the_bound_cell_off() -> void:
	var m := await duel()
	var f := await _clad(m)
	_pillar(m, f)
	var c := await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pull")), "plate held"):
			var tile: Dictionary = c.joints[0].tile
			var dodge := DuelDodge.of_fighter(f)
			if t.check(dodge != null and await until(HZ / 2, func(): return dodge.can_dash()), "dash still available"):
				t.check(dodge.dodge(Vector3.RIGHT), "dash away from the hot plate")
				await Kit.steps(self, 9)
				t.check(marks.has("torn") and tile.ad.on[tile.i] == 0 and f.slow_timer <= 0.0, "the real plate is off and the pull is gone")
	await Kit.close(self, m)


func test_weld_water_deflects_the_ball_and_a_robe_cannot_be_welded() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "one orange projectile"):
		var p: SolidPieces.Piece = c.thrown.front()
		var before := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("water", "blunt", p.pos)
		t.check(marks.has("deflected") and before.angle_to(p.vel) > 0.5 and p.vel.length() < before.length(), "water turns the live flight")
		await Kit.steps(self, HZ)
		t.check(not marks.has("entry"), "the turned ball misses")
	await Kit.close(self, m)
	m = await duel()
	await lane(m, 5.0)
	f = m.wizard(1).f
	_pillar(m, f)
	var whole := _voxels(f)
	c = await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("plain") and marks.has("paid_off") and _voxels(f) < whole, "real heat and recoil in robes")
		t.check(not marks.has("pull") and not marks.has("seared"), "no imaginary plate on a robe")
	await Kit.close(self, m)


func test_weld_sustained_torch_takes_control_only_once() -> void:
	var m := await duel()
	var f := await _clad(m)
	_pillar(m, f)
	var c := await cast_pair(m, BOOK.weld, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		var spent := 0.0
		for i in 2 * HZ:
			aim_at(m, f.torso.global_position)
			await Kit.steps(self, 1)
			if is_instance_valid(c):
				spent = float(c._given.get(f.get_instance_id(), 0.0))
		t.check(marks.has("cherry") and int(marks.get("pull", 0)) == 1, "sustained torch binds one plate once")
		t.check(spent > 0.2 * budget and spent <= budget + 0.001, "all beam beats within one body allowance")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_weld_post_is_real_iron_for_other_spells_and_water_opens_it() -> void:
	var m := await lab_match(BOOK.weld)
	await lane(m, 7.0)
	var at := foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.2
	var c := await cast_pair(m, BOOK.weld, "raise", at)
	if _paid(c, "raise") and t.check(c.posts.size() == 1, "one post"):
		await Kit.steps(self, HZ / 2)
		var sites := []
		c.iron_sites(sites, null)
		var art := []
		c.paint(art)
		if t.check(sites.size() == 1 and art.size() > 160, "visible hooks around a ferrous core"):
			var point: Vector3 = sites[0].at
			t.check(c.hazard(point).is_finite(), "a bot can read the hot post")
			pairs_of(m).touch("water", "blunt", point)
			sites.clear()
			c.iron_sites(sites, null)
			t.check(sites.is_empty() and not c.hazard(point).is_finite(), "a doused post stops drawing metal at once")
	await Kit.close(self, m)


func test_weld_stone_gallery_blocks_iron_and_the_arm_folds_inward() -> void:
	var m := await duel()
	var f := await _clad(m)
	var middle := foot_of(f).lerp(foot_of(m.wizard(0).f), 0.5)
	# Solid masonry between the plate and an iron pillar. Both players
	# stand inside the clear lane, with no obstacle between their hands.
	for i in 4:
		var sides := i < 2
		var d := (Vector3.BACK if sides else Vector3.RIGHT) * (1.0 if i % 2 else -1.0)
		var box := BoxShape3D.new()
		box.size = Vector3(10.0, 4.0, 0.22) if sides else Vector3(0.22, 4.0, 2.32)
		Breakable.make(m.court, "sp_wall_stone", "stone", middle + d * (1.02 if sides else 4.75),
			0.0, box, UP * 2.0, [], {}, false)
	_pillar(m, f)
	var c := await cast_pair(m, BOOK.weld, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("self_lock")), "no magnet through stone"):
			var j: Dictionary = c.joints.front()
			t.check(j.own and j.tile.p != j.anchor.tile.p, "join separate pieces of worn metal")
			await Kit.steps(self, HZ / 6)
			t.check(f.slow_timer <= 0.0, "an arm against his own chest leaves both feet free")
	await Kit.close(self, m)
