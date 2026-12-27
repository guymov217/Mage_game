extends "res://tests/glare_kit.gd"
const BATCH := ["flare"]


func test_flare_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.flare), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+light")
	await forms_on_a_man(BATCH)


func test_flare_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("flare")


func test_flare_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await light_ward("flare")


func test_flare_bot() -> void:
	await light_decision("fire+light", false)


func test_flare_freehand_bolts() -> void:
	await noisy_bolts(BATCH)


func test_flare_on_a_live_robe() -> void:
	var m := await _pair_match("flare")
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.flare, "bolt", f.torso.global_position)
	if light_paid(c, "flare", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("white")), "white fire took") and is_instance_valid(c):
			light_limit(c, f)
			t.check(marks.has("flash") and pairs_of(m).blinded(f), "the facing rival saw a flare")
			t.check(c._burns(f) and SignalFire.marked(f), "the light belongs to a real flame")
			var eye := Brow.point(f)
			var yaw := m.wizard(1).face_yaw
			var front := Vector3(sin(yaw), 0, cos(yaw))
			t.check(Exposure.looking(c, f, eye + front) and not Exposure.looking(c, f, eye - front), "a turn protects sight")
			var until_s := float(f.get_meta(&"pair_blind", -1.0))
			t.eq(Exposure.flash(c, eye + front, 2.3, 1.5), 0, "the same flame cannot dazzle twice")
			t.eq(float(f.get_meta(&"pair_blind", -1.0)), until_s, "no extension")
			var at := f.torso.global_position
			var before: Array = c.glows()
			pairs_of(m).touch("shadow", "bolt", at)
			var after: Array = c.glows()
			t.check(not before.is_empty() and not after.is_empty() and after[0].e < before[0].e, "shade cuts intensity without extinguishing fire")
			var second := Node.new()
			m.court.add_child(second)
			SignalFire.mark(second, f)
			pairs_of(m).touch("water", "bolt", at)
			t.check(marks.has("quenched") and not c._burns(f) and c.glows().is_empty(), "water extinguishes flame and light together")
			t.check(SignalFire.marked(f), "a separate reveal survives")
			SignalFire.clear(second, f)
			t.check(not SignalFire.marked(f), "the last source gives up the mark")
			second.queue_free()
	await Kit.close(self, m)


func test_flare_wet_intercept() -> void:
	await light_deflection("flare", "water")
