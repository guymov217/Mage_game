extends "res://tests/pair_wave_kit.gd"
const BATCH := ["freefall"]


func test_all_eight_freefall_endings() -> void:
	t.eq(Pairs.forms_of(BOOK.freefall), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "anchor then stairs")
	await forms_on_a_man(BATCH)


func test_freefall_on_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_freefall_from_the_other_hand() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.spec.subject == "gravity" and c.spec.payload == "space"
		and c.spec.form == form and c.ev.mana_after < c.ev.mana_before, "one paid " + form)


func _loop(m: DuelMatch) -> Node:
	await lane(m, 5.4)
	var c := await cast_pair(m, BOOK.freefall, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.wells.size() == 1 and not c.wells[0].open, "one fixed warning on the floor"):
		return c
	return null


func test_one_payment_four_falls_one_landing() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var hits := []
	var speeds := []
	pairs_of(m).said.connect(func(owner: Node, event: String) -> void:
		if event == "exit_speed":
			speeds.append(owner.told.exit_speed))
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "gravity+space":
			hits.append(h.momentum()))
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var J: float = c.budget
		var high := f.torso.global_position.y
		var open_at: float = c.wells[0].due
		t.check(is_equal_approx(open_at, Tuning.f("combo.gravity_drop_delay_s")), "a full warning")
		await Kit.steps(self, 35)
		# (The rings of cubes are gone: the warning is the floor itself, cracked and not yet open, with its other mouth overhead.)
		var hole: Node3D = c.wells[0].hole
		t.check(is_instance_valid(hole) and not hole.is_torn() and hole.clock > 0.2 and absf(hole.shift.y - c.height) < 0.001 and not told.has("passes"), "the floor strains during the warning")
		if t.check(await until(HZ, func(): return told.has("passes")), "first bodily pass"):
			t.check(f.torso.global_position.y > high + 1.5 and hits.is_empty(), "the real torso goes up before any injury")
			t.check(not RuneTrap.claim_control(f, 0.1), "no second hold on a falling fighter")
			t.check(await until(2 * HZ, func(): return told.has("landed")), "the floor closed")
			await Kit.steps(self, HZ / 2)
			# (Four falls, each entered faster than the last, and the floor meets the whole of it.)
			t.check(speeds.size() == int(c.cfg.body_passes), "every fall is counted")
			for i in range(1, speeds.size()):
				t.check(speeds[i] > speeds[i - 1], "momentum carries through mouth %d" % (i + 1))
			t.check(told.get("landed", 0.0) >= speeds[-1] and told.get("landed", 0.0) > 12.0, "nothing brakes him before the stone")
			# (The one landing is shared between what he lands on, and a slab may brush him on the way: never above the cast's budget.)
			t.check(f.alive and hits.size() >= 1 and hits.size() <= 6 and hits.reduce(func(a, b): return a + b, 0.0) <= J + 0.01, "one surviving victim and one bounded impact")
			t.check(String(told.get("landed_on", "")).begins_with("shin"), "the boot he stands on takes it first")
			t.check(not f.has_meta(&"freefall_first") and not f.has_meta(&"passage_y"), "no airborne dash and no held eye left over")
	await Kit.close(self, m)


func test_walk_off_and_arcane_at_the_high_mouth() -> void:
	for walk: bool in [true, false]:
		var m := await duel()
		var c := await _loop(m)
		if is_instance_valid(c):
			var told: Dictionary = c.told
			var base: Vector3 = told.marker
			pairs_of(m).touch("arcane", "blunt", base + Vector3.BACK * 5.0)
			t.check(not told.has("closed"), "a distant cut misses")
			if walk:
				m.wizard(1).f.teleport(base + Vector3.FORWARD * 4.4, true)
			else:
				pairs_of(m).touch("arcane", "blunt", base + UP * c.height)
				t.check(told.has("closed") and c.wells.is_empty(), "either ring can be closed")
			await Kit.steps(self, 2 * HZ)
			t.check(not told.has("passes") and not told.has("paid_off"), "the empty floor has no target")
		await Kit.close(self, m)


func test_spend_one_dash_at_the_first_lip() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var dash := DuelDodge.of_fighter(f)
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return f.has_meta(&"freefall_first")), "first exit"):
			var start := dash.charges
			t.check(not dash.dodge(c.flat_aim()), "the escape must be sideways")
			t.check(dash.dodge(c.flat_aim().cross(UP)), "an ordinary paid dodge works at the lip")
			await Kit.steps(self, HZ)
			t.check(told.has("escaped") and told.passes == 1 and not told.has("landed"), "no second fall")
			t.check(dash.charges == start - 1 and not f.has_meta(&"freefall_first"), "normal dodge cost, no lingering permission")
	await Kit.close(self, m)


func test_a_lift_at_the_marker_cushions_the_landing() -> void:
	var m := await duel()
	var c := await _loop(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var cap: float = c.cfg.cap_mps * c.cfg.soft_k
		pairs_of(m).touch("levitation", "push", told.marker)
		t.check(told.has("softened"), "the lift catches the shadow")
		t.check(await until(3 * HZ, func(): return told.has("landed")), "one softened landing")
		t.check(told.get("passes", 0) == 1 and float(told.get("landed", INF)) <= cap + 0.01, "no second drop or hard landing")
	await Kit.close(self, m)


func test_the_same_falling_projectile_crosses_exactly_twice() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var floor_ := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.8
	var c := await cast_pair(m, BOOK.freefall, "wall", floor_)
	if _paid(c, "wall") and t.check(not c.wells.is_empty(), "a standing row"):
		var mid: Vector3 = c.wells[c.wells.size() / 2].at
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		var p := SpellPhysics.bolt({"cast": 932, "school": "earth", "from": mid + UP * 1.6, "to": mid, "J": 8.0,
			"speed": 8.0, "size": 0, "caster": m.wizard(1).f, "draw": false})
		if t.check(p != null, "a physical stone"):
			t.check(await until(2 * HZ, func(): return p.get_meta(&"freefall_passes", 0) == 2), "its second pass")
			t.check(p.vel.y < -8.0 and p.has_meta(&"space_crossed"), "a faster stone with no pass left")
			await Kit.steps(self, HZ)
			t.check(p.get_meta(&"freefall_passes", 0) == 2 and told.get("piece_passes", 0) == 2, "no third exit")
	await Kit.close(self, m)


func test_ward_below_is_no_roof() -> void:
	var m := await duel()
	await lane(m, 5.8)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.freefall)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(3 * HZ, func(): return told.has("paid_off")), "a drop from above still lands")
		t.check(not told.has("ward"), "no false projectile contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_freefall_uses_the_creature_impact_path() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.freefall)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(HZ * 5, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the director takes cells")
		t.check(told.has("paid_off") and int(told.get("passes", 0)) <= 2, "the same pass ceiling against beasts")
	await shut(d)


func test_freefall_imbue_in_the_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var recipe := {"symbols": BOOK.freefall, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != BOOK.freefall:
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
		var out := []
		c.paint(out)
		t.check(c.coat > 0.0 and out.size() > 34 and c.struck.is_empty(), "a rotating rim around the caster")
		var h := HitEvent.new()
		h.caster_id = 1
		h.school = "earth"
		h.kind = "blunt"
		h.point = f.torso.global_position
		h.velocity = Vector3.LEFT * 7.5
		h.mass_kg = 0.8
		f.untouchable = false
		d.yard.hits.push(h, f, f.torso)
		d.yard.hits.drain()
		t.check(c.told.has("shed") and c.coat == 0.0, "the coat answers once in the trial")
	await shut(d)
