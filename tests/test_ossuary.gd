extends "res://tests/pair_wave_kit.gd"
const BATCH := ["ossuary"]
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Art := preload("res://scripts/duel/pairs/ossuary_art.gd")
const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")


func test_all_eight_ossuary_endings() -> void:
	t.eq(Pairs.forms_of(BOOK.ossuary), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "star then square")
	await forms_on_a_man(BATCH)


func test_ossuary_on_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_ossuary_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.spec.subject == "necromancy" and c.spec.payload == "earth" and c.spec.form == form
		and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after, "actual star, square and paid " + form)


func _raise(m: DuelMatch, with_bone: bool) -> Node:
	await lane(m, 7.0)
	var at := foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.45
	var bone: SolidPieces.Piece
	if with_bone:
		bone = m.court.solid.spawn({"cls": "bone", "school": "necromancy", "mat": "bone_chunk", "heat": 0.0,
			"size_m": 0.18, "mass_kg": 0.6, "pos": at + UP * 0.12 + Vector3.BACK, "vel": Vector3.ZERO})
		bone.state = SolidPieces.REST
		bone.rest_t = -10.0
	var c := await cast_pair(m, BOOK.ossuary, "raise", at)
	if not _paid(c, "raise") or not t.check(is_instance_valid(c.guard), "a free piece of floor"):
		return null
	var g: Guard = c.guard
	if with_bone:
		t.check(bone.state == SolidPieces.GONE and c.told.has("gathered"), "the nearby loose material has been spent")
		t.check(g.k == 1.0 and g.full.y > 2.3, "the fully ribbed giant")
	else:
		t.check(c.told.has("bare") and g.k < 1.0 and g.full.y < 2.0, "a smaller stone fighter on a bare floor")
	t.check(g.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id() and g.get_parent() == m.court, "shares the ordinary summon ledger")
	await Kit.steps(self, HZ / 2)
	return c


func test_bare_guard_moves_and_braces_to_strike_once() -> void:
	var m := await lab_match(BOOK.ossuary)
	var c := await _raise(m, false)
	if is_instance_valid(c):
		var g: Guard = c.guard
		var start := g.global_position
		var told: Dictionary = c.told
		var f := m.wizard(1).f
		var guard_hit := []
		m.court.hits.landed.connect(func(h: HitEvent, _who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
			if h.has_meta(&"ossuary"):
				guard_hit.append(h))
		if t.check(await until(3 * HZ, func(): return told.has("windup")), "the fist visibly winds back"):
			t.check(g.global_position.distance_to(start) > 0.38 and guard_hit.is_empty(), "it walked to its victim before winding up")
			var out := []
			c.paint(out)
			t.check(out.size() > 100 and Art.spear(0.2, 19.0).size() > 56, "the giant has a ribcage and the spear has a caged head")
			await Kit.steps(self, HZ * 2)
			t.check(told.has("fist") and guard_hit.size() == 1 and guard_hit[0].kind == "blunt", "single blunt impact")
			t.check(float(c._given.get(f.get_instance_id(), INF)) <= c.budget and f.alive, "one body's budget and a survivable strike")
	await Kit.close(self, m)


func test_real_cover_air_knees_and_life_returns_usable_stone() -> void:
	var m := await lab_match(BOOK.ossuary, {"pairs_both_seats": true})
	var c := await _raise(m, true)
	if is_instance_valid(c):
		var g: Guard = c.guard
		var f := m.wizard(1).f
		var at := g.frame.global_position
		var ray := SpellPhysics.beam_contact(f.torso.global_position, m.wizard(0).f.torso.global_position, f)
		t.check(ray.get("collider") == g, "a cast aimed through the guard hits its body")
		pairs_of(m).touch("life", "push", at + Vector3.RIGHT * 4.0)
		t.check(not g.spent, "a distant blessing misses")
		var high := g.box.size.y
		pairs_of(m).touch("air", "push", at)
		await Kit.steps(self, HZ / 5)
		t.check(c.told.has("stumbled") and g.wind <= 0.0 and g.box.size.y < high * 0.6, "the gust opens a real lane over its shoulders")
		var told: Dictionary = c.told
		pairs_of(m).touch("life", "push", g.frame.global_position)
		t.check(told.has("dust") and g.collision_layer == 0 and not g.has_meta(&"raised_by") and c.fallen.size() == 3, "life releases its summon slot and leaves three stones")
		if t.check(await until(3 * HZ, func(): return told.has("loose")), "the loose stone comes to rest"):
			var rock: Dictionary = c.laid[0]
			f.teleport((rock.at as Vector3).slide(UP) + Vector3.RIGHT * 0.85, true)
			await Kit.steps(self, 20)
			var shot := await rival_casts(m, BOOK.quarry)
			t.check(is_instance_valid(shot) and shot.ev.stroke != null and shot.ev.mana_before > shot.ev.mana_after and shot.told.has("reused") and told.has("reclaimed"), "the other wizard draws Quarry and lifts the fallen stone")
	await Kit.close(self, m)


func test_bone_anchor_follows_motion_and_cannot_be_spent_twice() -> void:
	var p := SolidPieces.Piece.new()
	p.cls = "bone"
	p.state = SolidPieces.LOOSE
	var found := {"piece": p, "part": null}
	p.pos = Vector3(0.5, 0.4, 2.1)
	t.eq(Hands.position(found), p.pos, "current bone position")
	p.pos += Vector3.RIGHT
	t.eq(Hands.position(found), p.pos, "the bone moved")
	p.heat = 2.0
	t.check(not Hands.spend(found), "a burning bone will not answer the call")
	p.heat = 0.0
	t.check(Hands.spend(found) and not Hands.spend(found) and not Hands.position(found).is_finite(), "one use across both pairs")
	var open := []
	var closed := []
	Hands.hand(open, Vector3.ZERO, UP, Vector3.FORWARD, 1.0, 0.0)
	Hands.hand(closed, Vector3.ZERO, UP, Vector3.FORWARD, 1.0, 1.0)
	t.check(open.size() > 30 and open != closed, "the phalanges physically curl")


func test_wall_has_separate_breakable_bays() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var at := foot_of(f) - Vector3.RIGHT * 3.2
	var c := await cast_pair(m, BOOK.ossuary, "wall", at)
	if _paid(c, "wall"):
		await Kit.steps(self, HZ / 2)
		var ray := SpellPhysics.beam_contact(f.torso.global_position, m.wizard(0).f.torso.global_position, f)
		if t.check(ray.get("collider") in c.cover, "a real beam hits the central skull"):
			var count := int(c.cover.size())
			pairs_of(m).touch("life", "push", ray.at)
			t.check(not c.cover.is_empty() and c.cover.size() < count, "a local blessing only dusts the bays it touches")
	await Kit.close(self, m)


func test_ward_stops_ossuary_bolt_before_a_fracture() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.ossuary)
	if _paid(c, "bolt"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("cracked") and not told.has("paid_off"), "a pane turns the whole spear")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_grip_releases_to_life_but_preserves_the_control_clock() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.ossuary, "nova", f.torso.global_position)
	if _paid(c, "nova"):
		var told: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return told.has("gripped")), "one ground hand reached his ankle"):
			var g: Node = c.claws[0]
			t.check(c.claws.size() == 1 and g.limbs[0] in RuneTrap.shins_of(f), "one ankle is held")
			pairs_of(m).touch("life", "push", g.anchor)
			t.check(g.done and not RuneTrap.claim_control(f, 0.1), "the hand lets go without renewing control")
	await Kit.close(self, m)


func test_armor_has_weight_and_sheds_only_its_own_pieces() -> void:
	var m := await lab_match(BOOK.ossuary)
	await lane(m, 5.0)
	var f := m.wizard(0).f
	f._add_armor(f.torso, "lorica")
	var before: Array = f.torso.get_meta("armor").duplicate()
	var c := await cast_pair(m, BOOK.ossuary, "imbue", f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		await Kit.steps(self, 18)
		t.check(c.plates.size() >= 3 and f.torso.get_meta("armor").size() == before.size() + 1 and f.slow_factor < 1.0 and f.slow_timer > 0.0, "a stone cuirass and bone greaves slow the caster")
		pairs_of(m).touch("life", "push", f.torso.global_position)
		t.check(c.told.has("shed") and not f.has_meta(&"ossuary_coat") and f.torso.get_meta("armor") == before, "all the original equipment remains")
	await Kit.close(self, m)


func test_paid_ossuary_bolt_on_the_toad() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var before: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.ossuary)
	if _paid(c, "bolt"):
		t.check(await until(2 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < before), "the creature director takes a real impact")
	await shut(d)


func test_ossuary_imbue_in_the_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var recipe := {"symbols": BOOK.ossuary, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != BOOK.ossuary:
			continue
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			c = pairs_in(d).last
			break
		await Kit.steps(self, 38)
	if _paid(c, "imbue"):
		t.check(c.told.has("plated") and c.coat > 0.0 and c.struck.is_empty(), "the armor belongs to the caster in a creature room")
		pairs_in(d).touch("life", "push", f.torso.global_position)
		t.check(c.plates.is_empty(), "the plates release in the creature room")
	await shut(d)


func test_a_real_shin_hit_cracks_exactly_one_bone() -> void:
	var m := await duel()
	await lane(m, 3.6)
	var f := m.wizard(1).f
	var shin: VoxelPart = f.by_name.shinR
	var c := await cast_pair(m, BOOK.ossuary, "bolt", shin.global_position)
	if _paid(c, "bolt"):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("cracked")), "the stone point reaches a limb bone"):
			var cracked: VoxelPart = told.cracked
			t.check(cracked.fracture == 1 and not cracked.fractured and not cracked.severed, "a single fissure")
			t.check(f.parts.filter(func(p): return is_instance_valid(p) and p.fracture > 0).size() == 1, "no free second fracture")
	await Kit.close(self, m)


func _ossuary_sweep(mode: String) -> void:
	var m := await lab_match(BOOK.ossuary)
	var c := await _raise(m, true)
	if is_instance_valid(c):
		await preload("res://tests/stone_contact_kit.gd").check_hand(self, m, c, c.guard, "fist", mode, HZ)
	await Kit.close(self, m)


func test_walking_guard_hits_with_its_rendered_fist() -> void:
	await _ossuary_sweep("strike")


func test_walking_guard_can_miss_inside_its_original_cone() -> void:
	await _ossuary_sweep("dodge")


func test_walking_guard_cannot_drive_a_fist_through_new_cover() -> void:
	await _ossuary_sweep("cover")


func test_wall_bay_spends_its_blow_on_an_actual_hand_contact() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var mark := foot_of(f) - Vector3.RIGHT * 3.2
	var c := await cast_pair(m, BOOK.ossuary, "wall", mark)
	if _paid(c, "wall") and t.check(not c.cover.is_empty(), "real wall"):
		await Kit.steps(self, HZ/2)
		var g: Guard = c.cover[c.cover.size() >> 1]
		# Back to the wall so the wand is clear of the rising bay.
		preload("res://tests/stone_contact_kit.gd").place(f, g.global_position - g.way * 0.68)
		await preload("res://tests/stone_contact_kit.gd").check_hand(self, m, c, g, "ribs", "strike", HZ)
	await Kit.close(self, m)
