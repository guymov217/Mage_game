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


## The spray stands: solid pieces from where it hit to beyond, and the man it struck is carried up, over and down.
func test_the_spray_stands_as_an_arch_and_he_goes_over_it() -> void:
	var m := await _pair_match("rainbow")
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var x := f.torso.global_position.x
	var c := await cast_pair(m, BOOK.rainbow, "bolt", f.torso.global_position)
	if light_paid(c, "rainbow", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("arch") and marks.has("ride")), "an arch stands and he is on it"):
			t.check(not pairs_of(m).blinded(f), "one control: the ride, and no flash on top of it")
			var arch: Node3D = c.arches[0]
			await until(HZ / 2, func(): return arch.segs.filter(arch.standing).size() >= int(c.cfg.segments) - 2)
			var up := 0
			for q: Dictionary in arch.segs:
				if arch.standing(q):
					up += 1
					t.check(q.node is StaticBody3D and q.node.collision_layer == VoxelPart.LAYER_WORLD, "each piece is a solid thing")
			t.check(up >= int(c.cfg.segments) - 2, "%d of its pieces stand" % up)
			t.check(await until(2 * HZ, func(): return marks.has("over")), "he comes down the far side")
			t.check(float(marks.get("ride_top", 0.0)) > 1.2, "he went over the crown: %.2f m" % float(marks.get("ride_top", 0.0)))
			t.check(absf(f.torso.global_position.x - x) > 2.5, "and it carried him: %.2f m" % absf(f.torso.global_position.x - x))
			t.check(await until(5 * HZ, func(): return not is_instance_valid(c) or c.arches.is_empty()), "it falls as drops at its end")
	await Kit.close(self, m)


## You may cross it too, no control asked, and leave it with a jump.
func test_the_caster_rides_his_own_arch() -> void:
	var m := await lab_match(BOOK.rainbow)
	await lane(m, 7.6, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.rainbow, "raise", me.torso.global_position.slide(UP) + Vector3.RIGHT * 3.6)
	# (The rival steps out of the way: this is about the rider.)
	m.wizard(1).f.teleport(foot_of(m.wizard(1).f) + Vector3(2.0, 0.0, -4.0), true)
	if light_paid(c, "rainbow", "raise") and t.check(await until(2 * HZ, func(): return not c.arches.is_empty()), "an arch before me"):
		var marks: Dictionary = c.told
		m.inputs[0].move_axis = Vector2(0.0, 1.0)
		t.check(await until(6 * HZ, func(): return marks.has("over")), "I run up it and over: %s at %.2f of it, %.2f m up, %.2f s after it stood" % [marks.keys(),
				c.arches[0].along(me.torso.global_position) if is_instance_valid(c) and not c.arches.is_empty() else -1.0, me.torso.global_position.y, c.age if is_instance_valid(c) else -1.0])
		m.inputs[0].move_axis = Vector2.ZERO
		t.check(float(marks.get("ride_top", 0.0)) > 1.6, "%.2f m up" % float(marks.get("ride_top", 0.0)))
	await Kit.close(self, m)


func _undone(school: String) -> void:
	var m := await _pair_match("rainbow")
	await lane(m, 5.6, 5.0)
	var c := await cast_pair(m, BOOK.rainbow, "bolt", m.wizard(1).f.torso.global_position)
	if light_paid(c, "rainbow", "bolt") and t.check(await until(HZ, func(): return not c.arches.is_empty() and c.arches[0].segs.filter(c.arches[0].standing).size() > 8), "an arch"):
		var arch: Node3D = c.arches[0]
		var at: Vector3 = arch.point(0.5)
		if school == "earth":
			c.felt("earth", at, 0.2, 60.0, at - Vector3.RIGHT)
			t.check(not arch.gone and not c.told.has("arch_broken"), "a light blow only rings on it")
			c.felt("earth", at, 0.2, 22.0 * 16.0 * 0.5, at - Vector3.RIGHT)
			t.check(c.told.has("arch_broken") and not arch.gone and arch.segs.filter(arch.standing).size() < int(c.cfg.segments), "a great one takes two pieces out of it")
		else:
			pairs_of(m).touch(school, "gust" if school == "air" else "bolt", at)
			await Kit.steps(self, HZ / 4)
			t.check(arch.gone if is_instance_valid(arch) else true, school + " brings it down at once")
			t.check(c.told.has("scattered" if school == "air" else "dulled"), "and it says so")
	await Kit.close(self, m)


func test_wind_scatters_it() -> void:
	await _undone("air")


func test_shadow_drops_it() -> void:
	await _undone("shadow")


func test_a_great_blow_takes_two_pieces() -> void:
	await _undone("earth")


func test_rainbow_frozen_carrier() -> void:
	await light_deflection("rainbow", "ice")
