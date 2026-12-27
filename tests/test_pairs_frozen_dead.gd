extends "res://tests/ember_bones_kit.gd"
const BATCH := ["frozen_dead"]


func test_frozen_dead_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.frozen_dead), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice+necromancy")
	await forms_on_a_man(BATCH)


func test_frozen_dead_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("frozen_dead")


func test_frozen_dead_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await ward_bones("frozen_dead")


func test_frozen_dead_bot() -> void:
	await bone_decision("ice+necromancy", false)


func _forearm(m: DuelMatch, at: Vector3) -> VoxelPart:
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.forearmL
	var keep := PackedInt32Array()
	for i in p.fx.size():
		if p.alive[i] and p.fy[i] <= 3:
			keep.append(i)
	f.sever(p, {"removed":[], "severed":[]}, keep, true)
	p.freeze = true
	p.global_position = at + UP * 0.24
	return p


func test_frozen_dead_rejects_loose_bone() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var p := bone_at(m.court, foot_of(f) + Vector3.LEFT)
	var c := await cast_pair(m, BOOK.frozen_dead, "bolt", f.torso.global_position)
	if bone_paid(c, "frozen_dead", "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("pierced") and marks.has("bare") and p.state == SolidPieces.REST and not marks.has("frozen"), "the lance alone works without a dead body")
	await Kit.close(self, m)


func test_frozen_dead_holds_its_first_heading_and_fire_thaws_it() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var fore := _forearm(m, foot_of(f) + Vector3.LEFT * 2.27)
	var c := await cast_pair(m, BOOK.frozen_dead, "bolt", f.torso.global_position)
	if bone_paid(c, "frozen_dead", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("frozen")), "a detached forearm is real stock"):
			var e: Dictionary = c.statues[0]
			var d: Vector3 = e.way
			t.check(fore.severed and fore.has_meta(&"ossuary_spent") and not e.print.is_empty(), "retains the severed part's voxel colours")
			f.teleport(foot_of(f) + Vector3.FORWARD * 2.63, true)
			if t.check(await until(HZ, func(): return marks.has("glide")), "real forward slide"):
				t.check(d.dot(e.way) > 0.999 and not marks.has("pin"), "a sidestep is not followed")
				pairs_of(m).touch("fire", "bolt", e.body.global_position + UP * 0.61)
				t.check(c.statues.is_empty() and marks.has("melted"), "fire releases the slot")
	await Kit.close(self, m)


func test_frozen_dead_denial_is_temporary() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var p := _forearm(m, foot_of(m.wizard(0).f) + Vector3.RIGHT * 1.78)
	var c := await cast_pair(m, BOOK.frozen_dead, "nova", m.wizard(1).f.torso.global_position)
	if bone_paid(c, "frozen_dead", "nova"):
		t.check(c.told.has("kept") and p.has_meta(&"ossuary_spent") and c.statues.is_empty(), "denial without a new summon")
		pairs_of(m).touch("life", "bolt", p.global_position)
		t.check(not p.has_meta(&"ossuary_spent") and not p.has_meta(&"cold_kept"), "Life returns this source to play")
	await Kit.close(self, m)


func test_frozen_dead_real_blow_breaks_a_sentinel() -> void:
	var m := await lab_match(BOOK.frozen_dead)
	await lane(m, 6.6, 5.0)
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.5
	_forearm(m, at)
	var c := await cast_pair(m, BOOK.frozen_dead, "raise", at)
	if bone_paid(c, "frozen_dead", "raise") and t.check(not c.statues.is_empty(), "posted a sentinel"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ / 2)
		var a: Vector3 = c.statues[0].body.global_position + UP * 0.82
		var p := stone_at(m, a)
		if t.check(p != null, "real incoming stone"):
			p.kind = "blunt"
			t.check(await until(HZ, func(): return marks.has("shattered")), "a single blunt contact is enough")
	await Kit.close(self, m)


func test_frozen_dead_topples_without_extending_the_fall() -> void:
	var m := await lab_match(BOOK.frozen_dead)
	await lane(m, 6.6, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.47
	_forearm(m, at)
	var c := await cast_pair(m, BOOK.frozen_dead, "raise", at)
	if bone_paid(c, "frozen_dead", "raise") and t.check(not c.statues.is_empty(), "sentinel present"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ / 2)
		f.teleport(c.statues[0].body.global_position + Vector3.RIGHT * 1.07, true)
		if t.check(await until(HZ, func(): return marks.has("pin")), "the prepared weight fell on the new arrival"):
			t.check(marks.has("tipping") and marks.has("weight") and f.down_timer <= Tuning.f("combo.frozen_dead.pin_s") + 0.01, "single short fall")
			await Kit.steps(self, HZ)
			t.check(marks.has("freed") and (not is_instance_valid(c) or c.pinned.is_empty()), "the object no longer holds him down")
	await Kit.close(self, m)
