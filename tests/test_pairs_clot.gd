extends "res://tests/pair_wave_kit.gd"
const BATCH := ["clot"]
const Cuff := preload("res://scripts/duel/pairs/clot_cuff.gd")
const Art := preload("res://scripts/duel/pairs/clot_art.gd")


func test_eight_clot_forms_including_the_paid_mantle() -> void:
	t.eq(Pairs.forms_of(BOOK.clot), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Blood before Earth")
	await forms_on_a_man(BATCH)


func test_clot_follows_the_moving_toad() -> void:
	await forms_on_a_beast(BATCH)


func test_clot_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	if not t.check(is_instance_valid(c) and c.spec.subject == "blood" and c.spec.payload == "earth" and c.spec.form == form and c.ev.stroke != null, "drop, square, " + form):
		return false
	var ex := Grammar.extras(c.spec)
	var quoted := Tuning.f("blood.debt_rate")
	for price: Variant in ex.cost_parts.values():
		quoted *= float(price)
	var amount := float(c.ev.blood_debt)
	return t.check(bool(ex.paid_in_blood) and amount > 0.0 and is_equal_approx(quoted, amount) and is_equal_approx(amount, c.spec.blood_debt)
		and is_zero_approx(c.spec.mana_cost) and is_equal_approx(c.ev.mana_after, c.ev.mana_before)
		and is_equal_approx(c.ev.wound_bleed, amount * Tuning.f("blood.debt_bleed_per_mana")), "one actual casting wound at the control-tier price")


func _hit(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clot, "bolt", f.torso.global_position)
	if not _paid(c):
		return null
	var told: Dictionary = c.told
	if not t.check(await until(2 * HZ, func(): return told.has("locked")) and is_instance_valid(c) and c.cuffs.size() == 1, "one nearest joint"):
		return null
	await Kit.steps(self, 5)
	return c


func test_joint_is_physically_braced_then_takes_one_harmless_knock() -> void:
	var m := await duel()
	var cuts := []
	m.court.hits.landed.connect(func(h: HitEvent, _f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if h.get_meta(&"pair", "") == "blood+earth":
			cuts.append(h))
	var c := await _hit(m)
	if is_instance_valid(c) and not c.cuffs.is_empty():
		var k: Cuff = c.cuffs[0]
		var p := k.limb
		var f := k.f
		t.check(cuts.size() == 1 and cuts[0].kind == "cut" and cuts[0].wet > 0.0 and not cuts[0].can_sever, "one shallow, wet cut")
		t.check(c.told.has("paid_off") and c._given[f.get_instance_id()] <= c.budget, "one contact budget")
		t.check(p.get_meta(Cuff.MARK) == k and p.frozen_until <= VoxelPart.clock(), "dry stone does not set any frost state")
		t.check(k.brace.node_a == p.parent_part.get_path() and k.brace.node_b == p.get_path(), "the two joined bodies keep their own motors")
		t.check(k.brace.get_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT) < 0.1, "less than a tenth of a radian of play")
		t.check(not RuneTrap.claim_control(f, 0.1), "shares the immunity clock")
		await Kit.steps(self, 26)
		var cubes := []
		c.paint(cubes)
		t.check(cubes.size() > 40 and Art.dart(0.12, 17.0).size() > 50, "stone bands and the twin-barbed dart")
		var before := [p.fracture, p.alive_count, p.bleed, p.artery]
		var h := HitEvent.new()
		h.kind = "blunt"
		h.school = "earth"
		h.caster_id = f.slot
		h.velocity = Vector3.DOWN * 16.0
		h.mass_kg = 1.0
		h.point = k.point()
		var absorbed := []
		m.court.hits.landed.connect(func(ev: HitEvent, _who: Fighter, _part: VoxelPart, res: Dictionary) -> void:
			if ev == h:
				absorbed.append(res.get("clot", false)))
		m.court.hits.push(h, f, p, h.momentum(), h.point, 921, Vector3.DOWN)
		m.court.hits.drain()
		t.eq(absorbed, [true], "the stone takes the directed blow")
		t.eq([p.fracture, p.alive_count, p.bleed, p.artery], before, "the limb takes no wound or shatter")
		t.check(k.done and not p.has_meta(Cuff.MARK) and c.told.has("knocked"), "one tap lets the limb go")
		t.check(not RuneTrap.claim_control(f, 0.1), "breaking free cannot grant another grip")
	await Kit.close(self, m)


func test_fire_leaves_it_water_releases_it_air_crumbles_it() -> void:
	for answer: String in ["water", "air"]:
		var m := await duel()
		var c := await _hit(m)
		if is_instance_valid(c) and not c.cuffs.is_empty():
			var k: Cuff = c.cuffs[0]
			var p := k.limb
			var told: Dictionary = c.told
			pairs_of(m).touch("fire", "burn", k.point())
			t.check(not k.done and not k.brittle, "a flame cannot melt the cuff")
			pairs_of(m).touch(answer, "push", k.point() + Vector3.RIGHT * 3.0)
			t.check(not k.done and not k.brittle, "distant contact leaves it intact")
			pairs_of(m).touch(answer, "push", k.point())
			if answer == "water":
				t.check(told.has("softened") and k.done, "water immediately frees the limb")
			else:
				t.check(k.brittle and not k.done, "a gust dries it before the shell falls")
				t.check(await until(HZ, func(): return told.has("crumbled")), "the dried plates fall early")
			t.check(not p.has_meta(Cuff.MARK), "no stale guard on the limb")
		await Kit.close(self, m)


func test_the_spell_cannot_take_a_second_control() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clot, "bolt", f.torso.global_position)
	if _paid(c):
		t.check(RuneTrap.claim_control(f, 0.15), "a different control won the clock")
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("paid_off") and told.has("immune") and not told.has("locked"), "the cut lands, the joint stays free")
	await Kit.close(self, m)


func test_blood_responds_to_ward_before_the_cut() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.clot)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("locked") and not told.has("paid_off"), "the Ward turns the wet dart")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_beam_pays_while_held_and_never_rebinds_a_freed_joint() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clot, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var pool: ManaPool = m.casters[0].pool
		var price := pool.blood_debt_total
		var rate := float(Grammar.extras(c.spec).beam_blood_per_s)
		var told: Dictionary = c.told
		if t.check(await until(HZ / 4, func(): return told.has("locked")), "the jet plates a joint"):
			var k: Cuff = c.cuffs[0]
			var spent := float(c._given[f.get_instance_id()])
			pairs_of(m).touch("water", "push", k.point())
			t.check(k.done, "the wash works while the caster holds the beam")
			await Kit.steps(self, HZ / 5)
			t.check(rate > 0.0 and pool.blood_debt_total > price, "a held blood beam keeps charging the casting arm")
			t.check(c.cuffs.is_empty() and c._given[f.get_instance_id()] == spent, "no second cut or fresh brace")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_only_the_nearest_old_ally_cut_closes_and_nothing_heals() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
	f.blood = 76.0
	var whole := _voxels(f)
	var c := await cast_pair(m, BOOK.clot, "bolt", f.torso.global_position)
	if _paid(c):
		f.torso.bleed = 1.3
		f.torso.artery = 0.4
		f.by_name.shinL.bleed = 1.1
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.get("sealed") == f.torso and f.torso.bleed + f.torso.artery == 0.0, "the nearest wound stops flowing")
		t.check(f.by_name.shinL.bleed > 0.0 and f.blood <= 76.0, "another cut and lost blood remain")
		t.check(_voxels(f) == whole and not told.has("paid_off") and not told.has("locked"), "no hit or brace on a friend")
	await Kit.close(self, m)


func test_imbue_cannot_plug_its_own_casting_cost() -> void:
	var m := await lab_match(BOOK.clot)
	await lane(m, 5.0)
	var me := m.wizard(0).f
	me.torso.bleed = 1.5
	me.blood = 82.0
	var c := await cast_pair(m, BOOK.clot, "imbue", me.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var fore: VoxelPart = me.arm[CastBody.side_of(c.ev.hand)].fore
		t.check(me.torso.bleed == 0.0 and me.blood <= 82.0, "plugs the cut without restoring lost blood")
		t.check(fore.bleed > 0.0 and c.coat > 0.0 and c.struck.is_empty(), "the caster pays even for a fresh coat")
	await Kit.close(self, m)


func test_stone_ribs_block_a_real_shot_and_water_opens_a_gap() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var at := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.7
	var c := await cast_pair(m, BOOK.clot, "wall", at)
	if _paid(c, "wall"):
		await Kit.steps(self, HZ / 2)
		var beam := SpellPhysics.beam_contact(m.wizard(1).f.torso.global_position, m.wizard(0).f.torso.global_position, m.wizard(1).f)
		if t.check(beam.has("collider") and c.ribs.any(func(s): return s.body == beam.collider), "the stepped heart is physical cover"):
			var count := int(c.ribs.size())
			pairs_of(m).touch("fire", "burn", beam.at)
			t.check(c.ribs.size() == count, "no melting the wall")
			var stone := stone_at(m, beam.at)
			t.check(await until(HZ, func(): return c.told.has("breach")), "the heavy stone opens one rib")
			t.check(stone.contacts > 0 and c.ribs.size() == count - 1, "the shot actually hit the masonry")
			pairs_of(m).touch("water", "push", beam.at)
			t.check(c.ribs.size() < count - 1 and not c.ribs.is_empty(), "a wash widens only the nearby gap")
	await Kit.close(self, m)


func test_clot_bolt_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.clot)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "a real wound on the moving toad")
		t.check(told.has("paid_off"), "the director received the cast")
	await shut(d)


func test_the_toad_room_also_accepts_the_self_directed_coat() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var recipe := {"symbols": BOOK.clot, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	# The self hook aims at the caster on the creature room's own camera.
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != BOOK.clot:
			continue
		f.torso.bleed = 1.3
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			c = pairs_in(d).last
			break
		await Kit.steps(self, 38)
	if _paid(c, "imbue"):
		t.check(c.told.has("sealed") and f.torso.bleed == 0.0, "the coat seals a real cut in a creature room")
		t.check(c.coat > 0.0 and c.struck.is_empty(), "a defensive ending spends no attack on the toad")
	await shut(d)


func test_rival_only_risks_blood_with_a_sound_arm_and_an_exposed_target() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the rival knows its book"):
		m.bot.set_physics_process(false)
		var own := m.wizard(1)
		var me := BotEyes.self_state(own, m.casters[1])
		var seen := {"pos": m.wizard(0).f.torso.global_position, "drawing": true, "ward": false,
			"airborne": false, "down": false, "vel": Vector3.ZERO, "slot": 0}
		var choose := func(forms: Array) -> bool:
			return m.bot._pairs.reasons(me, seen, forms).any(func(r): return r.pair == "blood+earth")
		t.check(choose.call(["bolt"]) and not choose.call(["wall"]), "the exposed drawing hand suggests a dart, only in a book with Bolt")
		seen.ward = true
		t.check(not choose.call(["bolt"]), "do not spend blood against a Ward")
		seen.ward = false
		own.f.blood = 5.0
		t.check(not choose.call(["bolt"]), "keep what little blood is left")
	await Kit.close(self, m)
