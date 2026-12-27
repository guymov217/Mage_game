extends "res://tests/glare_kit.gd"
const BATCH := ["glitter_wake"]


func test_glitter_wake_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.glitter_wake), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air+light")
	await forms_on_a_man(BATCH)


func test_glitter_wake_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("glitter_wake")


func test_glitter_wake_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await light_ward("glitter_wake")


func test_glitter_wake_bot() -> void:
	await light_decision("air+light", true)


func test_glitter_wake_freehand_bolts() -> void:
	await noisy_bolts(BATCH)


func test_glitter_wake_samples_real_motion() -> void:
	var m := await _pair_match("glitter_wake")
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.glitter_wake, "bolt", f.torso.global_position)
	if light_paid(c, "glitter_wake", "bolt"):
		var marks: Dictionary = c.told
		t.check(not SignalFire.marked(f), "the front must arrive first")
		if t.check(await until(HZ, func(): return marks.has("paid_off")), "pressure reached the body") and is_instance_valid(c):
			light_limit(c, f)
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
					p.apply_central_impulse(Vector3.BACK * 1.57 * p.mass)
			t.check(await until(HZ, func(): return marks.has("wake") and SignalFire.marked(f)), "measured movement shines")
			var stone := stone_at(m, m.wizard(0).f.torso.global_position)
			t.check(await until(HZ, func(): return marks.has("solid")), "a real stone leaves its own wake")
			t.check(not stone.energy and c.wakes.size() <= int(c.cfg.wake_cap), "bounded physical trails")
			pairs_of(m).touch("shadow", "bolt", f.torso.global_position)
			await Kit.steps(self, roundi(HZ * (float(c.cfg.wake_s) + 0.19)))
			t.check(not SignalFire.marked(f), "the last wake fades when motion is hidden")
	await Kit.close(self, m)


func test_glitter_wake_stops_at_cover() -> void:
	var m := await _pair_match("glitter_wake")
	await lane(m, 6.1, 5.0)
	var block := StaticBody3D.new()
	block.collision_layer = VoxelPart.LAYER_WORLD
	block.collision_mask = 0
	var piece := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 3.3, 6.0)
	piece.shape = box
	block.add_child(piece)
	m.court.add_child(block)
	block.global_position = Vector3(0.0, 1.61, 5.0)
	await Kit.steps(self, 3)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.glitter_wake, "bolt", f.torso.global_position)
	if light_paid(c, "glitter_wake", "bolt"):
		var marks: Dictionary = c.told
		t.check(not c.lanes.is_empty() and c.lanes[0].b.x < 0.1, "the visible trail ends at the front of cover")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off") and not marks.has("flash") and not SignalFire.marked(f), "a wall shelters the opponent from the whole gust")
	await Kit.close(self, m)
