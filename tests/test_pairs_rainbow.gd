extends "res://tests/glare_kit.gd"
const BATCH := ["rainbow"]


func test_rainbow_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.rainbow), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "water+light")
	await forms_on_a_man(BATCH)


func test_rainbow_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("rainbow")


func test_rainbow_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await light_ward("rainbow")


func test_rainbow_bot() -> void:
	await light_decision("water+light", false)


func test_rainbow_freehand_bolts() -> void:
	await noisy_bolts(BATCH)


func test_rainbow_catches_the_edge_of_sight() -> void:
	var m := await _pair_match("rainbow")
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.rainbow, "bolt", f.torso.global_position)
	if light_paid(c, "rainbow", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("rainbow") and SignalFire.marked(f)), "a real body colours the spray") and is_instance_valid(c):
			light_limit(c, f)
			var yaw := m.wizard(1).face_yaw
			var front := Vector3(sin(yaw), 0, cos(yaw))
			var eye := Brow.point(f)
			var grazing := eye + front.rotated(UP, deg_to_rad(69.0))
			t.check(not Exposure.looking(c, f, grazing) and Exposure.looking(c, f, grazing, c.arc_mult), "colour sweeps wider than a white flash")
			t.check(not Exposure.looking(c, f, eye - front, c.arc_mult), "turn your back to avoid it")
			t.check(marks.has("damp") and not c.home.water_floor.wet_at(foot_of(f)), "damp cloth without a conductive pool")
			var at: Vector3 = c.mist[0].a
			pairs_of(m).touch("air", "gust", at)
			t.check(marks.has("scattered") and c.mist.is_empty() and not SignalFire.marked(f), "air clears both the spray and the reveal")
			await Kit.steps(self, 26)
			t.check(not SignalFire.marked(f), "the dispersed bank cannot relight the target")
	await Kit.close(self, m)


func test_rainbow_frozen_carrier() -> void:
	await light_deflection("rainbow", "ice")
