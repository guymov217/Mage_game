extends "res://tests/pair_robe_kit.gd"
const BATCH := ["frost_weld"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("frost_weld")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.frost_weld)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _stone_face(m: DuelMatch, centre: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(0.24, 5.2, 3.0)
	var cs := CollisionShape3D.new()
	cs.shape = box
	wall.add_child(cs)
	m.court.add_child(wall)
	wall.global_position = centre
	return wall


func test_a_weld_requires_cloth_and_jump_tears_no_flesh() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var stone := _stone_face(m, foot_of(f) + Vector3(0.61, 2.60, 0.0))
	await Kit.steps(self, 3)
	var c := await cast_pair(m, BOOK.frost_weld, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after, "paid frost shard toward the wall"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("welded")), "a real robe touched stone"):
			var bond: Variant = c.lifted[0]
			t.check(bond.wall == stone and bond.sheet != null and not bond.sheet.opened(bond.cell), "a closed cell on the expected wall")
			var whole := _voxels(f)
			var cloth := _open_cells(f)
			m.inputs[1].jump()
			t.check(events.has("torn") and bond.done and bond.sheet.opened(bond.cell), "jump removed the binding stitch")
			t.check(_open_cells(f) > cloth and _voxels(f) == whole, "only the garment was torn")
	await Kit.close(self, m)


func test_gravity_ends_the_real_open_sky_ascent() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.frost_weld, "bolt", f.torso.global_position)
	# Measure after the stance has settled, then require an actual bond.
	var y := f.torso.global_position.y
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "paid lift"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("rising") and f.torso.global_position.y > y + 0.23), "the target rose"):
			t.check(not events.has("welded"), "nothing invisible overhead")
			pairs_of(m).touch("gravity", "blunt", f.torso.global_position)
			t.check(events.has("grounded") and events.has("released"), "the lift ended early")
			await Kit.steps(self, HZ)
			t.check(f.alive and f.torso.global_position.y < y + 0.31, "the wizard returned to the floor")
	await Kit.close(self, m)


func test_fire_melts_a_shard_before_it_lands() -> void:
	var m := await duel()
	await lane(m, 9.0)
	var c := await cast_pair(m, BOOK.frost_weld, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty(), "the paid shard is flying"):
		var events: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("fire", "burn", p.pos)
		await Kit.steps(self, HZ)
		t.check(events.has("melted") and not events.has("paid_off") and not events.has("rising"), "no delayed lift")
	await Kit.close(self, m)


func test_a_real_hanging_shelf_comes_down() -> void:
	var m := await duel()
	await lane(m, 7.8)
	var c := await cast_pair(m, BOOK.frost_weld, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 1.48)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid ice shelf"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("shelf")), "a solid support formed"):
			await Kit.steps(self, 24)
			var at: Vector3 = c.shelf.top
			var hit: Dictionary = m.court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + UP * 0.32, at - UP * 0.32, VoxelPart.LAYER_WORLD))
			t.check(hit.get("collider") == c.shelf.body, "actual walkable surface")
			pairs_of(m).touch("gravity", "blunt", at)
			t.check(await until(HZ, func(): return events.has("shattered")), "the shelf fell and shattered")
	await Kit.close(self, m)


func test_nova_returns_the_same_loose_pebble_as_spent_matter() -> void:
	var m := await duel()
	await lane(m, 5.1)
	var foot := foot_of(m.wizard(0).f)
	var pebble := m.court.solid.spawn({"cast": 5527, "mat": "stone_pebble", "school": "earth",
		"pos": foot + Vector3(1.24, 0.12, 0.48), "mass_kg": 0.24, "size_m": 0.08, "vel": Vector3.ZERO})
	pebble.state = SolidPieces.REST
	pebble.hits = 1
	var c := await cast_pair(m, BOOK.frost_weld, "nova", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "a paid Nova"):
		if t.check(await until(HZ, func(): return pebble.pos.y > foot.y + 0.56), "the existing pebble rose"):
			t.check(pebble.has_meta(&"frost_lift") and pebble.hits == 1, "this is the original spent piece")
			var high := pebble.pos.y
			pairs_of(m).touch("gravity", "blunt", pebble.pos)
			t.check(not pebble.has_meta(&"frost_lift") and pebble.vel.y < 0.0, "Gravity released it")
			t.check(await until(HZ, func(): return pebble.pos.y < high - 0.19), "it fell under its own weight")
	await Kit.close(self, m)
