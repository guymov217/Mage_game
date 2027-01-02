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


func test_loose_bone_stays_and_he_meets_himself() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var p := bone_at(m.court, foot_of(f) + Vector3.LEFT)
	var c := await cast_pair(m, BOOK.frozen_dead, "bolt", f.torso.global_position)
	if bone_paid(c, "frozen_dead", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("frozen")), "with no dead body near, the living man is copied"):
			var e: Dictionary = c.statues[0]
			t.check(marks.has("likeness") and e.of == f and p.state == SolidPieces.REST, "his own likeness, and the loose bone is left alone")
			var from: Vector3 = f.torso.global_position
			var behind = (e.body.global_position - from).slide(UP)
			t.check(behind.normalized().dot((from - m.wizard(0).f.torso.global_position).slide(UP).normalized()) > 0.6 and behind.length() > 1.6, "it comes up behind him (%.2f)" % behind.length())
			await Kit.steps(self, HZ / 2)
			t.check((e.way as Vector3).dot(-behind.normalized()) > 0.9 and e.body.tall > 2.2, "a head taller, and it faces him")
			t.check(await until(2 * HZ, func(): return marks.has("tipping")), "it reaches him and leans")
			t.check(not marks.has("weight"), "the lean gives him time")
			t.check(await until(HZ, func(): return marks.has("weight") and marks.has("pin")), "and it falls on him")
			t.check(f.down_timer <= Tuning.f("combo.frozen_dead.pin_s") + 0.02, "one short fall")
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
			t.check(fore.severed and fore.has_meta(&"ossuary_spent") and not e.print.is_empty(), "retains the severed part's voxel colours")
			if t.check(await until(HZ, func(): return marks.has("glide")), "real forward slide"):
				var d: Vector3 = e.way
				f.teleport(foot_of(f) + Vector3.FORWARD * 2.63, true)
				await Kit.steps(self, HZ / 8)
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


## The fall can be walked out of, and it is then a heap of ice and bones.
func test_who_steps_aside_in_the_lean_is_not_hit() -> void:
	var m = await duel()
	await lane(m, 5.0, 5.0)
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK.frozen_dead, "bolt", f.torso.global_position)
	if bone_paid(c, "frozen_dead", "bolt"):
		var marks: Dictionary = c.told
		var list: Array = c.statues
		if t.check(await until(4 * HZ, func(): return marks.has("tipping")), "it leans over him"):
			await Kit.steps(self, HZ / 8)
			f.teleport(foot_of(f) + (marks.tipping as Vector3).cross(UP) * 1.3, true)
			await Kit.steps(self, HZ)
			t.check(marks.has("dodged") and not marks.has("weight") and not marks.has("pin"), "it falls beside him")
			t.check(list.is_empty(), "and is broken")
	await Kit.close(self, m)


func test_shift_pulls_him_out_in_the_second_half() -> void:
	var m = await duel()
	await lane(m, 5.0, 5.0)
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK.frozen_dead, "bolt", f.torso.global_position)
	if bone_paid(c, "frozen_dead", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(4 * HZ, func(): return marks.has("pin")), "pinned"):
			await Kit.steps(self, HZ / 10)
			m.inputs[1].dodge()
			t.check(not marks.has("slipped_out"), "not at once")
			await Kit.steps(self, HZ / 2)
			m.inputs[1].dodge()
			t.check(marks.has("slipped_out") and c.pinned.is_empty() and f.down_timer <= 0.0, "Shift frees him")
	await Kit.close(self, m)


func test_the_wall_is_cover_and_the_ray_is_a_post() -> void:
	for form: String in ["wall", "beam", "nova"]:
		var m = await duel()
		await lane(m, 3.2 if form == "nova" else 6.0, 5.0)
		var f = m.wizard(1).f
		var own = foot_of(m.wizard(0).f)
		var at = own.lerp(foot_of(f), 0.5) if form == "wall" else f.torso.global_position
		var was = f.torso.global_position
		var c = await cast_pair(m, BOOK.frozen_dead, form, at)
		if bone_paid(c, "frozen_dead", form):
			var marks: Dictionary = c.told
			match form:
				"wall":
					await Kit.steps(self, HZ / 2)
					t.check(c.statues.size() >= 5, "a row of him (%d)" % c.statues.size())
					var hit = m.court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(own + UP * 1.4, foot_of(f) + UP * 1.4, VoxelPart.LAYER_WORLD))
					t.check(not hit.is_empty() and hit.collider is CharacterBody3D, "solid cover")
					var row_: Array = c.statues.map(func(e): return e.body.global_position)
					f.teleport((row_[row_.size() >> 1] as Vector3) + Vector3.RIGHT * 0.72, true)
					t.check(await until(HZ, func(): return marks.has("weight")), "it falls on who touches it")
				"beam":
					t.check(await until(3 * HZ, func(): return marks.has("rammed")), "the post reaches him %s" % [marks])
					await Kit.steps(self, HZ)
					t.check(f.torso.global_position.distance_to(was) > 1.1, "and shoves him along (%.2f)" % f.torso.global_position.distance_to(was))
				"nova":
					t.check(await until(HZ, func(): return c.statues.size() == 1), "one stands before him")
					t.check(await until(2 * HZ, func(): return marks.has("weight")), "and leans outward on him")
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)


func test_his_own_likeness_guards_the_back() -> void:
	var m = await lab_match(BOOK.frozen_dead)
	await lane(m, 5.0, 5.0)
	var own = m.wizard(0).f
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK.frozen_dead, "imbue", f.torso.global_position, 0.16)
	if bone_paid(c, "frozen_dead", "imbue") and t.check(c.statues.size() == 1 and c.statues[0].of == own, "his own likeness stands behind him"):
		await Kit.steps(self, HZ / 2)
		var e: Dictionary = c.statues[0]
		t.check(e.body.global_position.distance_to(foot_of(own)) < 1.5, "close at his back")
		own.teleport(foot_of(own) + Vector3.FORWARD * 1.5, true)
		await Kit.steps(self, HZ / 2)
		t.check(e.body.global_position.distance_to(foot_of(own)) < 1.6, "it keeps there")
		f.teleport(foot_of(own) + Vector3.RIGHT * 1.0, true)
		await Kit.steps(self, 4)
		var h = HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.point = own.torso.global_position
		h.velocity = Vector3.LEFT * 8.0
		h.mass_kg = 1.0
		h.can_sever = false
		h.set_meta(&"bone_safe", true)
		HitQueue.current.push(h, own, own.torso, 8.0, h.point, 995, Vector3.LEFT)
		HitQueue.current.drain()
		var marks: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return marks.has("called") and marks.has("tipping")), "it answers who struck him")
	await Kit.close(self, m)


## The rune's statue rises before him and falls on him; a raised Ward holds it.
func test_his_ward_holds_the_statue_of_the_rune() -> void:
	for up: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		if up:
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 22)
		var c := await cast_pair(m, BOOK.frozen_dead, "rune", foot_of(f))
		if c != null:
			var notes: Dictionary = c.told
			var felled := false
			for i in 3 * HZ:
				await get_tree().physics_frame
				aim_at(m, m.wizard(0).f.torso.global_position, 1)
				felled = felled or f.state != "stand"
			print("   FROZEN DEAD rune, Ward %s: %s, felled %s" % [up, notes.keys(), felled])
			t.check(notes.has("frozen") and felled != up, "Ward %s: felled %s" % [up, felled])
		if up:
			ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)
