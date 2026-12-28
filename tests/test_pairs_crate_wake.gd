extends "res://tests/size_wind_kit.gd"
const ID := "crate_wake"
const ORDER := "air+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gauge_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_a_wake_reaches_the_prop_before_the_rival_and_size_undoes_both() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 6.52, 5.0)
		var f := m.wizard(1).f
		var chip := loose_chip(m, Vector3(0, 0.22, 5.22))
		var old_mass := chip.mass
		var mass := Knockback.body_mass(f)
		var solid := chip.get_child(0) as CollisionShape3D
		var hits := gravity_hits(m, f, ORDER)
		var point := f.torso.global_position
		var c := await small_cast(m, ID, point) if back else await cast_pair(m, BOOK[ID], "bolt", point)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			t.eq(bool(c.reverse), back, "the second glyph gives the direction")
			if t.check(await until(HZ, func(): return chip.has_meta(&"ord_loose_measure")), "the front actually changes loose debris"):
				t.check(hits.is_empty(), "the rival has yet to feel it")
				t.check(chip.mass < old_mass if back else chip.mass > old_mass, "the collision body changes mass")
				t.check(solid.scale.x < 1.0 if back else solid.scale.x > 1.0, "the collider changes with the model")
				t.eq(notes.has("scattered"), back, "only a lightened object scatters")
				pairs_of(m).touch("size", "bolt", chip.global_position)
				t.check(await until(HZ, func(): return not chip.has_meta(&"ord_loose_measure")), "no scale remains")
				t.check(chip.is_in_group(&"ammo") and is_equal_approx(chip.mass, old_mass), "return the original item")
			if t.check(await until(HZ, func(): return hits.size() == 1), "one real pressure hit"):
				t.check(Knockback.body_mass(f) < mass if back else Knockback.body_mass(f) > mass, "first body changes too")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(not f.has_meta(&"measure_owner") and is_equal_approx(Knockback.body_mass(f),mass), "release just this step")
		await Kit.close(self,m)


func _support(m: DuelMatch, centre: Vector3) -> StaticBody3D:
	var base := StaticBody3D.new()
	base.collision_layer = VoxelPart.LAYER_WORLD
	base.collision_mask = 0
	var face := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(1.91, 0.12, 1.81)
	face.shape = slab
	base.add_child(face)
	m.court.add_child(base)
	base.global_position = centre
	return base


func test_reversed_debris_waits_for_headroom_then_recovers_on_its_floor() -> void:
	var m := await lab_match(BOOK.crate_wake)
	await lane(m, 6.52, 5.0)
	var chip := loose_chip(m, Vector3(0, 0.32, 5.22))
	var hull := chip.get_child(0) as CollisionShape3D
	var box := hull.shape as BoxShape3D
	box.size = Vector3(0.36, 0.52, 0.41)
	var mass := chip.mass
	var c := await small_cast(m, "crate_wake", m.wizard(1).f.torso.global_position)
	if windy_paid(c, "crate_wake", "bolt") and t.check(await until(HZ, func(): return chip.has_meta(&"ord_loose_measure")), "the actual wake caught the fragment"):
		var k := hull.scale.x
		t.check(k < 1.0 and chip.mass < mass and not chip.is_in_group(&"ammo"), "real shrunken rubble")
		# Repose the already paid chip, tilted and resting on a deck. Only its
		# smaller hull currently fits under a cover. A counter cannot force it.
		var ground := Vector3(0.0, 4.15, 5.25)
		var tilt := Basis(Vector3.BACK, 0.37)
		var full: AABB = Transform3D(tilt, Vector3.ZERO) * AABB(-box.size * 0.5, box.size)
		var y := -full.position.y * k + 0.002
		_support(m, ground - UP * 0.06)
		var lid := _support(m, ground + UP * (0.118 + y * 2.0))
		chip.freeze = true
		chip.angular_velocity = Vector3.ZERO
		chip.linear_velocity = Vector3.ZERO
		chip.global_transform = Transform3D(tilt, ground + UP * y)
		await Kit.steps(self, 4)
		pairs_of(m).touch("size", "bolt", chip.global_position)
		await Kit.steps(self, 12)
		t.check(chip.has_meta(&"ord_loose_measure") and is_equal_approx(hull.scale.x, k) and not chip.is_in_group(&"ammo"), "no full hull inside the cover")
		lid.queue_free()
		if t.check(await until(26, func(): return not chip.has_meta(&"ord_loose_measure")), "restore after the ceiling clears, even on the floor"):
			t.check(is_equal_approx(chip.mass, mass) and hull.scale.is_equal_approx(Vector3.ONE) and chip.is_in_group(&"ammo"), "return the original object, scale and mass")
			var restored: AABB = hull.global_transform * AABB(-box.size * 0.5, box.size)
			t.check(absf(restored.position.y - ground.y) < 0.05, "restored underside stays on its support")
	await Kit.close(self, m)
