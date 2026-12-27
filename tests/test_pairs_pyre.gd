extends "res://tests/ember_bones_kit.gd"
const BATCH := ["pyre"]


func test_pyre_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.pyre), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+necromancy")
	await forms_on_a_man(BATCH)


func test_pyre_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("pyre")


func test_pyre_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await ward_bones("pyre")


func test_pyre_bot_choice() -> void:
	await bone_decision("fire+necromancy", false)


func test_pyre_bare_ground_still_splashes() -> void:
	var m := await duel()
	await lane(m, 5.7, 5.0)
	var c := await cast_pair(m, BOOK.pyre, "bolt", m.wizard(1).f.torso.global_position)
	if bone_paid(c, "pyre", "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("bare") and marks.has("paid_off") and not marks.has("raised"), "splash without conjuring bones")
	await Kit.close(self, m)


func test_pyre_walks_on_real_bones_and_shards_have_a_budget() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var ledger: Dictionary = c._given
		var cap: float = c.budget
		var flakes: Dictionary = c.flakes
		var limit := int(c.cfg.shard_cap)
		t.check(c.walker.hp <= Tuning.f("necromancy.skeleton_J") * Tuning.f("combo.payload_share") + 0.01, "payload health ceiling")
		if t.check(await until(4 * HZ, func(): return marks.has("scattered")), "a marching fuse reaches contact"):
			t.check(marks.has("march") and marks.has("winding") and marks.has("detonated"), "walk, wind up and burst")
			t.check(not is_instance_valid(c.walker) and not c.shards.is_empty(), "the spent body cannot detonate twice")
			await Kit.steps(self, HZ)
			var id := f.get_instance_id()
			t.check(marks.has("splinter") and int(flakes.get(id, 0)) in range(1, limit + 1), "actual swept fragments hit within their individual cap")
			t.check(f.alive and float(ledger.get(id, 0.0)) > 0.0 and float(ledger.get(id, 0.0)) <= cap + 0.01, "one total contact budget")
	await Kit.close(self, m)


func test_pyre_water_saves_the_walker_but_life_dusts_it() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 5.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var at: Vector3 = c.walker.global_position + UP * 0.38
		pairs_of(m).touch("water", "bolt", at)
		t.check(not c.walker.lit and not Fire.is_burning(c.walker), "water quenches the live core")
		if t.check(await until(2 * HZ, func(): return marks.has("march")), "a plain skeleton still walks"):
			pairs_of(m).touch("life", "bolt", c.walker.global_position + UP * 0.69)
			t.check(marks.has("dust") and not is_instance_valid(c.walker), "life removes the summon")
		await Kit.steps(self, HZ)
		t.check(not marks.has("scattered"), "dust leaves no explosive fragments")
	await Kit.close(self, m)


func test_pyre_cover_blocks_its_walk() -> void:
	var m := await lab_match(BOOK.pyre)
	await lane(m, 6.6, 5.0)
	var c := await bone_raised(m, "pyre")
	if is_instance_valid(c):
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.25, 2.64, 7.8)
		shape.shape = box
		wall.add_child(shape)
		m.court.add_child(wall)
		wall.global_position = Vector3(0.0, 1.32, 5.0)
		await Kit.steps(self, 2 * HZ)
		t.check(is_instance_valid(c.walker) and c.walker.global_position.x < 0.0 and not c.told.has("detonated"), "the body cannot cross a blocking prop")
	await Kit.close(self, m)


func test_pyre_water_deflects_a_live_bolt() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK.pyre, "bolt", m.wizard(1).f.torso.global_position)
	if bone_paid(c, "pyre", "bolt") and t.check(not c.thrown.is_empty(), "a real fireball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel.normalized()
		pairs_of(m).touch("water", "bolt", p.pos + Vector3.BACK * 0.16)
		t.check(c.told.has("deflected") and p.vel.normalized().dot(d) < 0.97, "the moving ball changes heading")
	await Kit.close(self, m)


func test_pyre_two_paid_raises_share_the_real_cap() -> void:
	var m := await lab_match(BOOK.pyre)
	# Keep the first walker on the march while a second spell is drawn.
	# A click during the normal release grace is consumed before drawing.
	await lane(m, 11.6, 5.0)
	var first := await bone_raised(m, "pyre")
	if is_instance_valid(first):
		var ci := m.court.caster
		var events: Dictionary = first.told
		if not t.check(await until(HZ, func(): return ci.can_begin(ci.wand_hand())), "the hand is ready for another real stroke"):
			await Kit.close(self, m)
			return
		var second := await bone_raised(m, "pyre")
		if is_instance_valid(second):
			var slots := 0
			for n: Node in m.court.get_children():
				if n.get_meta(&"raised_by", -1) == m.wizard(0).f.get_instance_id() and not n.is_queued_for_deletion():
					slots += 1
			t.check(slots == Tuning.i("duel.max_summons") and not second._slot(), "no further slot is available to this caster")
			t.check(is_instance_valid(first) and is_instance_valid(first.walker) and first.walker != second.walker, "two independent sources and two bodies, first events %s" % [events.keys()])
	await Kit.close(self, m)
