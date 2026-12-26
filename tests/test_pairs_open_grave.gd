extends "res://tests/pair_wave_kit.gd"
## Draw a paid cast. Only the loose bone and optional exit obstruction are
## fixtures. Observe the actual portal, room hits and resulting positions.
const BATCH := ["open_grave"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _bone(yard: Courtyard, at: Vector3) -> SolidPieces.Piece:
	var p := yard.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.19, "mass_kg": 0.45, "pos": at + UP * 0.11, "vel": Vector3.ZERO, "clash": false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func _slots(m: DuelMatch) -> int:
	var count := 0
	for child: Node in m.court.get_children():
		if child.get_meta(&"raised_by", -1) == m.wizard(0).f.get_instance_id() and not child.is_queued_for_deletion():
			count += 1
	return count


func _block(m: DuelMatch, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(1.74, 2.68, 1.74)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = at + UP * 1.34


func test_grave_takes_him_to_the_nearest_bones_just_once() -> void:
	var m := await lab_match(BOOK.open_grave)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var start := foot_of(f)
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == who and h.get_meta(&"pair", "") == "necromancy+space":
			hits.append(h))
	var c := await cast_pair(m, BOOK.open_grave, "bolt", f.torso.global_position)
	if t.check(c != null and c.ev.mana_before > c.ev.mana_after and not c.thrown.is_empty(), "one paid bone spear"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		_bone(m.court, start + Vector3.BACK * 5.55)
		var nearest := _bone(m.court, start + Vector3.BACK * 4.02)
		if t.check(await until(HZ, func(): return told.has("grave")), "an exit beside real loose bone"):
			var g: Dictionary = c.graves[0]
			var at: Vector3 = g.to
			t.check(g.bone.piece == nearest and at.distance_to(nearest.pos) < 1.5 and at.distance_to(start) > 1.6,
				"the nearer of the two cold bones sets the exit")
			t.check(_slots(m) == 1 and c.hazard(g.base).is_finite(), "the warning occupies one ordinary summon slot and tells a bot to move")
			await Kit.steps(self, HZ / 4)
			var art := []
			c.paint(art)
			t.check(art.size() > 210 and not told.has("pass") and foot_of(f).distance_to(start) < 1.13,
				"both mouths and their articulated hands are visible before passage")
			if t.check(await until(HZ, func(): return told.has("pass")), "the stationary target passes"):
				t.check(foot_of(f).distance_to(at) < 0.58 and is_instance_valid(g.hook) and not g.hook.done,
					"he is gripped at floor level beside the dead")
				t.check(not RuneTrap.claim_control(f, 0.1), "a second control cannot be stacked")
				await Kit.steps(self, HZ)
				t.check(int(g.passes) == 1 and f.alive and f.slow_timer <= 0.0 and _slots(m) == 0,
					"the body passes once, gets free and the summon leaves")
				if t.check(hits.size() == 2 and told.has("ankle"), "one spear blow and one actual ankle blow"):
					t.check(hits[1].school == "space" and not hits[1].can_sever and hits[0].momentum() + hits[1].momentum() <= budget,
						"the same paid budget covers both contacts")
	await Kit.close(self, m)


func test_escape_by_moving_or_a_real_ceiling_block() -> void:
	for move: bool in [true, false]:
		var m := await lab_match(BOOK.open_grave)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var start := foot_of(f)
		var c := await cast_pair(m, BOOK.open_grave, "bolt", f.torso.global_position)
		if t.check(c != null, "a live spear"):
			var told: Dictionary = c.told
			_bone(m.court, start + Vector3.BACK * 4.12)
			if t.check(await until(HZ, func(): return told.has("grave")), "the two mouths are still open"):
				if move:
					f.teleport(start + Vector3.LEFT * 2.28, true)
				else:
					_block(m, told.grave)
				await Kit.steps(self, HZ)
				t.check(told.has("escaped" if move else "blocked") and not told.has("pass") and not told.has("ankle")
						and not told.has("drop") and _slots(m) == 0, "a missed grasp or newly occupied exit cancels without retargeting")
				t.check(RuneTrap.claim_control(f, 0.1), "no control claim was spent on a failed portal")
		await Kit.close(self, m)


func test_live_material_and_both_counter_spells() -> void:
	for school: String in ["arcane", "life", "fire"]:
		var m := await lab_match(BOOK.open_grave)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.open_grave, "bolt", f.torso.global_position)
		if t.check(c != null, "a travelling bolt"):
			var told: Dictionary = c.told
			var piece := _bone(m.court, foot_of(f) + Vector3.BACK * 4.13)
			if t.check(await until(HZ, func(): return told.has("grave")), "a visible destination"):
				var target: Vector3 = piece.pos if school == "fire" else (told.grave if school == "arcane" else told.warn)
				pairs_of(m).touch(school, "blunt", target + UP * 5.0)
				t.check(c.graves.size() == 1, "a distant counter misses")
				pairs_of(m).touch(school, "blunt", target)
				var reason: String = {"life": "dust", "fire": "cleared", "arcane": "closed"}[school]
				await Kit.steps(self, HZ)
				t.check(told.has(reason) and not told.has("pass") and not told.has("drop") and _slots(m) == 0,
					"the right contact stops both mouths and frees the slot")
				if school == "fire":
					t.check(piece.state == SolidPieces.GONE, "the burned bone cannot offer another grave")
		await Kit.close(self, m)


func test_empty_field_is_a_short_local_drop_and_never_a_grip() -> void:
	var m := await lab_match(BOOK.open_grave)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.open_grave, "bolt", f.torso.global_position)
	if t.check(c != null, "an empty-yard spear"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("empty")), "no corpse, no remote exit"):
			var g: Dictionary = c.graves[0]
			var before := f.torso.global_position.y
			if t.check(await until(HZ, func(): return told.has("drop")), "the fallback is a local drop"):
				t.check(g.hook == null and not told.has("pass") and foot_of(f).distance_to(g.base) < 0.49
						and f.torso.global_position.y > before + 0.6, "one short fall over his own spot without an ankle hold")
				await Kit.steps(self, HZ)
				t.check(f.alive and _slots(m) == 0 and f.torso.global_position.y < before + 0.5, "he lands and both mouths close")
	await Kit.close(self, m)


func test_a_real_ward_blocks_the_spear_before_either_mouth_opens() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.open_grave)
	if t.check(c != null, "a paid rival spear"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("marked") and not told.has("warn"), "a facing Ward denies both contacts")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_bone_spear_strikes_a_real_beast_before_the_grasp() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.open_grave)
	if t.check(c != null, "a drawn bone spear in the creature room"):
		var told: Dictionary = c.told
		var id: int = c.trial_id
		t.check(await until(2 * HZ, func(): return told.has("marked") and a.last_spell_id == id and a.visual.cell_count() < cells),
			"the story adapter applies the paid physical wound")
		t.check(a.alive and not told.has("ankle"), "the spear itself cannot pull or stun-lock a creature")
		if told.has("warn"):
			pairs_in(d).touch("arcane", "blunt", told.warn)
			t.check(told.has("closed") and not told.has("pass"), "the same warning can be answered in a creature room")
	await shut(d)
