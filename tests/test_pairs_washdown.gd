extends "res://tests/canal_kit.gd"
const ID := "washdown"
const ORDER := "arcane+water"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await canal_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await canal_sleeve(ID)
	await canal_beast(ID, false)
	await canal_beast(ID, true)


func test_bot_opportunities() -> void:
	await canal_bot(ORDER)


func _chunk(m: DuelMatch, at: Vector3, cover: bool) -> Breakable.Piece:
	var body := Breakable.Piece.new()
	body.collision_layer = Breakable.LAYER_RUBBLE
	body.collision_mask = VoxelPart.LAYER_WORLD
	body.mass = 0.64
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * 0.136
	block.shape = shape
	body.add_child(block)
	body.set_meta(&"kind", "wood")
	if cover:
		body.set_meta(&"cover", true)
	m.court.add_child(body)
	body.global_position = at
	body.add_to_group(&"ammo")
	Debris.count(body)
	return body


func test_swept_stock_moves_and_pool_can_be_lifted_only_once() -> void:
	var m := await duel()
	await lane(m, 7.6, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if canal_paid(c, ID, "bolt") and t.check(not c.waves.is_empty(), "travelling water"):
		var marks: Dictionary = c.told
		var w: Dictionary = c.waves.front()
		var d: Vector3 = w.dir
		var side := d.cross(UP)
		var start: Vector3 = w.start + d * 1.63
		var home := pairs_of(m)
		var chip := _chunk(m, start + side * 0.68 + UP * 0.11, false)
		var cover := _chunk(m, start - side * 0.85 + UP * 0.11, true)
		var old := chip.global_position
		var guard := cover.global_position
		var pebble := m.court.solid.spawn({"cast": 7877, "mat": "stone_pebble", "school": "earth",
			"pos": start + UP * 0.12 - side * 0.31, "mass_kg": 0.21, "size_m": 0.08, "vel": Vector3.ZERO})
		pebble.state = SolidPieces.REST
		pebble.hits = 1
		pebble.heat = 0.58
		var at: Vector3 = start + d * 1.03
		var patch: Dictionary = home.water_floor.lay(at, 0.55, 4.9, {"charge": 0.64})
		t.check(not patch.is_empty() and home.water_floor.wet_at(at), "one real charged patch")
		t.check(await until(HZ, func(): return marks.has("scooped") and marks.has("carried") and marks.has("ammo")), "the crest catches water, debris and a spent shot")
		t.check(not home.water_floor.wet_at(at) and c.wet_at(at), "the old puddle is gone while the trail is wet")
		t.check(pebble.heat == 0.0 and marks.has("ember_out") and pebble.hits >= 1, "a spent ember cools without rearming")
		if t.check(await until(2 * HZ, func(): return marks.has("dumped")), "the moving water reaches the end"):
			t.check((chip.global_position - old).dot(d) > 0.53 and (pebble.pos - start).dot(d) > 0.49, "the same bodies moved forward")
			t.check((cover.global_position - guard).slide(UP).length() < 0.09, "protected cover stays put")
			t.check(not chip.has_meta(&"wash_stock") and not pebble.has_meta(&"wash_stock"), "released all stock")
			var out: Dictionary = home.water_floor.take(marks.dumped, 0.46)
			t.check(not out.is_empty() and float(out.charge) == 0.64 and float(out.left) < 4.9, "charge survives but time is not reset")
			t.check(home.water_floor.take(marks.dumped, 0.46).is_empty(), "no extra pickup")
	await Kit.close(self, m)


func test_ice_lays_a_real_slick_and_space_removes_the_front() -> void:
	for school: String in ["ice", "space"]:
		var m := await duel()
		await lane(m, 8.4, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if canal_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			await Kit.steps(self, 28)
			if t.check(is_instance_valid(c) and not c.waves.is_empty(), "wave en route"):
				var a: Vector3 = c.waves[0].pos
				pairs_of(m).touch(school, "bolt", a + UP * 0.23)
				t.check(c.waves.is_empty(), "the front stops")
				if school == "ice":
					t.check(marks.has("frozen") and c.ice != null and c.ice.cells.size() >= 2 and c.ice.grip < 1.0, "the swept lane is slippery ice")
				else:
					t.check(marks.has("swallowed") and c.ice == null, "Space leaves no ice or fresh pool")
				await Kit.steps(self, HZ)
				t.check(not marks.has("drenched") and not marks.has("pool"), "no delayed contact or water duplication")
		await Kit.close(self, m)


func test_caltrops_shift_in_place_without_resetting_age() -> void:
	var m := await duel()
	await lane(m, 7.1, 5.0)
	var a := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.33
	var teeth := await cast_pair(m, BOOK.caltrops, "bolt", a)
	if canal_paid(teeth, "caltrops", "bolt"):
		var notes: Dictionary = teeth.told
		if t.check(await until(HZ, func(): return notes.has("scattered")), "real caltrops are down"):
			var bed: Dictionary = teeth.beds.front()
			var where: Vector3 = bed.at
			var expiry: float = bed.end
			# Close shots can land while the wand still eats late fire clicks.
			# Let the second press begin real ink before the short-lived bed melts.
			t.check(await until(HZ, func(): return not m.court.caster.in_grace()), "the pen is ready for the second stroke")
			t.check(is_instance_valid(teeth) and teeth.beds.has(bed) and teeth.age < expiry, "same live scattered bed before drawing")
			var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
			if canal_paid(c, ID, "bolt"):
				var marks: Dictionary = c.told
				t.check(await until(HZ, func(): return where.distance_to(bed.at) > 0.65), "the bed itself moves")
				t.check(marks.has("caltrops") and float(bed.end) == expiry, "no second lease on the ice points")
	await Kit.close(self, m)


func test_breaking_the_force_basin_releases_it_early() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 9.2, 5.0)
	var spot := foot_of(m.wizard(0).f) + Vector3.RIGHT * 3.43
	var c := await cast_pair(m, BOOK[ID], "raise", spot)
	if canal_paid(c, ID, "raise") and t.check(c.basin.is_finite() and c.waves.is_empty(), "the basin is still intact"):
		var at: Vector3 = c.basin
		pairs_of(m).touch("earth", "blunt", at + UP * 0.32, 10.0)
		t.check(c.told.has("broken") and not c.basin.is_finite() and not c.waves.is_empty(), "a real contact opens the basin before its warning ends")
	await Kit.close(self, m)
