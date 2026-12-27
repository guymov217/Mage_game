extends "res://tests/red_gust_kit.gd"
const ID := "scab_wind"


func test_all_eight_in_the_school_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Air then Blood endings")
	await forms_on_a_man([ID])


func test_all_eight_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_counter_from_each_seat() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)
	await rain_guard(ID)
	await rain_beast(ID, false)
	await rain_beast(ID, true)


func test_pressure_bot_reads_closed_skin() -> void:
	await rain_bot("air+blood")


func test_peel_one_facing_wound_preserve_the_open_one() -> void:
	var m := await duel()
	await lane(m, 8.15, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var old: VoxelPart = f.by_name.shinL
		var fresh: VoxelPart = f.by_name.shinR
		var turned: VoxelPart = f.by_name.forearmR
		var flowing: VoxelPart = f.by_name.forearmL
		seal_side(old, Vector3.LEFT)
		seal_side(fresh, Vector3.LEFT)
		fresh.set_meta(&"char_until", VoxelPart.clock() + 4.0)
		seal_side(turned, Vector3.RIGHT)
		flowing.bleed = 2.3
		flowing.open_wound(Vector3.ZERO, flowing.global_basis.inverse() * Vector3.LEFT, false)
		var marks: Dictionary = c.told
		var expected := 2.0 * minf(1.0, c.spec.power * Tuning.f("combo.payload_share"))
		if t.check(await until(HZ, func(): return marks.has("peeled")), "the paid gust gets past the robe"):
			t.check(marks.peeled == fresh and is_equal_approx(float(marks.flow), expected), "only the newest eligible wound at its payload share")
			t.check(fresh.bleed > 0.0 and fresh.artery == 0.0 and not SpellHits.cauterized(fresh), "a normal cut replaces the closed seal")
			t.check(old.bleed == 0.0 and turned.bleed == 0.0, "older and leeward cuts are untouched")
			t.check(flowing.bleed > 0.0 and flowing.bleed <= 2.3, "an already bleeding wound never doubles")
			t.check(Care.close(fresh), "Life can close it again")
			await Kit.steps(self, 40)
			t.check(fresh.bleed == 0.0 and old.bleed == 0.0, "the tail cannot tear another scab")
	await Kit.close(self, m)


func test_turning_the_wound_away_still_allows_pressure() -> void:
	var m := await duel()
	await lane(m, 7.7, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var side: VoxelPart = f.by_name.shinL
		seal_side(side, Vector3.RIGHT)
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("paid_off")), "the pressure wave arrived")
		t.check(side.bleed == 0.0 and not marks.has("peeled"), "the far side was safe")
	await Kit.close(self, m)


func test_masonry_stops_the_front() -> void:
	var m := await duel()
	await lane(m, 7.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var s := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.36, 3.0, 4.0)
		s.shape = box
		wall.add_child(s)
		m.court.add_child(wall)
		wall.global_position = Vector3(0, 1.5, 5.0)
		await Kit.steps(self, HZ)
		t.check(not marks.has("pressure") and not marks.has("paid_off"), "no blow through cover")
	await Kit.close(self, m)
