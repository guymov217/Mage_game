extends "res://tests/pair_wave_kit.gd"
## Air with fire, water and earth, both ways round (docs/tech/pairs_plan.md, wave 1 batch C), drawn in the ordinary duel of seven schools.
const BATCH := ["firestorm", "blastfire", "spindrift", "bubble", "sandblast", "shrapnel"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


# ------------------------------------------------------------------------------------------------ what each of them does of its own

func test_a_wave_takes_him_along_grows_on_fire_and_turns_in_the_wind() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.firestorm, "bolt", f.torso.global_position)
	if t.check(c != null, "the firestorm is drawn"):
		var told: Dictionary = c.told
		var w: Dictionary = c.waves[0]
		var tall := float(w.tall)
		pairs_of(m).touch("fire", "burn", w.at, 6.0, Vector3.ZERO)
		t.check(told.has("fed") and float(w.tall) > tall, "a fire in its way makes it taller: %.1f from %.1f m" % [w.tall, tall])
		var from := f.torso.global_position
		t.check(await until(HZ, func(): return told.has("struck")), "it breaks on him")
		await Kit.steps(self, HZ / 2)
		t.check(told.has("carried") and f.torso.global_position.x - from.x > 0.9, "and takes him along: %.1f m" % (f.torso.global_position.x - from.x))
	await Kit.steps(self, HZ)
	f.teleport(Vector3(3.0, 0, 2.6), true)
	var d := await cast_pair(m, BOOK.firestorm, "bolt", f.torso.global_position)
	if t.check(d != null, "a second one"):
		var way: Vector3 = d.waves[0].dir
		pairs_of(m).touch("air", "wind", d.waves[0].at, 6.0, Vector3.ZERO)
		t.check(d.told.has("turned") and (d.waves[0].dir as Vector3).dot(way) < -0.9, "wind turns it round")
		pairs_of(m).touch("water", "splash", d.waves[0].at, 6.0, Vector3.ZERO)
		t.check(d.told.has("doused"), "water ends it")
	await Kit.close(self, m)


func test_the_ball_breathes_in_and_then_throws_him() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	# (on the floor before him: it draws him to it first)
	var c := await cast_pair(m, BOOK.blastfire, "bolt", foot_of(f) - Vector3(1.3, 0, 0))
	if t.check(c != null, "blastfire is drawn"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("sits")) and not told.has("boom"), "it sits down first")
		var from := f.torso.global_position
		t.check(await until(HZ, func(): return told.has("boom")), "then it goes off")
		t.check(told.has("drawn"), "he was drawn to it")
		var high := from.y
		var far := 0.0
		for i in HZ:
			await get_tree().physics_frame
			high = maxf(high, f.torso.global_position.y)
			far = maxf(far, f.torso.global_position.x - from.x)
		t.check(high > from.y + 0.25 and far > 0.6, "and thrown up and away: %.2f m up, %.1f m off" % [high - from.y, far])
		t.check(f.alive, "alive")
	await Kit.close(self, m)


func test_one_ball_of_the_wall_sets_off_the_next_and_water_puts_them_out() -> void:
	for wet: bool in [false, true]:
		var m := await plain()
		await lane(m, 8.0)
		var mid := (foot_of(m.wizard(1).f) + foot_of(m.wizard(0).f)) * 0.5
		var c := await cast_pair(m, BOOK.blastfire, "wall", mid)
		if t.check(c != null, "a row of balls"):
			await Kit.steps(self, HZ)
			var told: Dictionary = c.told
			t.eq(c.charges.size(), 5, "five hang there")
			if wet:
				for q: Dictionary in c.charges.duplicate():
					pairs_of(m).touch("water", "splash", q.at, 5.0, Vector3.ZERO)
				t.check(told.has("doused") and c.charges.is_empty(), "water puts them out")
			else:
				var whole := _voxels(m.wizard(0).f)
				stone_at(m, m.wizard(0).f.torso.global_position)
				await Kit.steps(self, HZ)
				t.check(told.has("shot_down") and told.has("chain") and c.charges.is_empty(), "a stone sets one off and it the rest: %s" % [told.keys()])
				t.eq(_voxels(m.wizard(0).f), whole, "and the stone never comes")
		await Kit.close(self, m)


func test_the_spray_sweeps_him_and_no_fire_gets_under_the_rainbow() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var from := f.torso.global_position
	var c := await cast_pair(m, BOOK.spindrift, "bolt", from)
	if t.check(c != null, "spindrift from the wand is drawn"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("swept") and f.torso.global_position.x - from.x > 1.2, "he is washed back %.1f m: %s" % [f.torso.global_position.x - from.x, told.keys()])
		t.check(ClothLayer.soak_k(f) > 0.3, "and wet through: %.2f" % ClothLayer.soak_k(f))
		t.check(told.has("rainbow"), "a rainbow stands over the lane")
		var b: Dictionary = c.bows[0]
		var p := SpellPhysics.bolt({"cast": 993, "school": "fire", "from": (b.at as Vector3) + Vector3(1.5, 1.0, 0), "to": (b.at as Vector3) + Vector3(-3, 1.0, 0), "size": "medium",
			"charge": 1.0, "caster": f, "draw": false, "speed": 14.0, "J": 24.0})
		await Kit.steps(self, 30)
		t.check(told.has("doused_shot") and p.heat == 0.0, "a fire that comes under it goes out")
	await Kit.close(self, m)


func test_a_bubble_lifts_him_and_a_blow_drops_him() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var low := f.torso.global_position.y
	var c := await cast_pair(m, BOOK.bubble, "bolt", f.torso.global_position)
	if t.check(c != null, "the bubble is drawn"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("afloat")), "it closes on him")
		await Kit.steps(self, roundi(0.8 * HZ))
		t.check(f.torso.global_position.y > low + 0.5, "he hangs %.2f m up" % (f.torso.global_position.y - low))
		t.check(not told.has("dropped"), "in one piece")
		var h := HitEvent.new()
		h.caster_id = 0
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3(9, 0, 0)
		h.mass_kg = 1.0
		HitQueue.current.push(h, f, f.torso, 9.0, f.torso.global_position, 78, Vector3(1, 0, 0))
		t.check(await until(20, func(): return told.has("dropped")) and told.has("ring"), "a blow bursts it: %s" % [told.keys()])
		await Kit.steps(self, HZ)
		t.check(f.torso.global_position.y < low + 0.25, "and he is on the floor again")
	await Kit.close(self, m)


func test_a_bubble_catches_a_shot() -> void:
	var m := await plain()
	await lane(m, 8.0)
	var mid := (foot_of(m.wizard(1).f) + foot_of(m.wizard(0).f)) * 0.5
	var c := await cast_pair(m, BOOK.bubble, "wall", mid)
	if t.check(c != null, "a screen of bubbles"):
		await Kit.steps(self, HZ / 2)
		var whole := _voxels(m.wizard(0).f)
		var hung: Dictionary = c.bubbles[4]
		var p := stone_at(m, hung.at)
		t.check(await until(HZ, func(): return c.told.has("caught_shot")), "the stone is caught")
		var y := p.pos.y
		await Kit.steps(self, HZ / 2)
		t.check(p.in_flight() and p.pos.y > y + 0.2, "and floats up: %.2f m" % (p.pos.y - y))
		await Kit.steps(self, 2 * HZ)
		t.eq(_voxels(m.wizard(0).f), whole, "it never reaches me")
	await Kit.close(self, m)


func test_sand_blinds_only_who_looks_into_it() -> void:
	for turned: bool in [false, true]:
		var m := await plain()
		await lane(m, 5.0)
		var f := m.wizard(1).f
		if turned:
			aim_at(m, f.torso.global_position + Vector3(6, 0, 0), 1)
			await Kit.steps(self, HZ / 2)
		var c := await cast_pair(m, BOOK.sandblast, "bolt", f.torso.global_position)
		if t.check(c != null, "grit is drawn"):
			var told: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.eq(told.has("blinded"), not turned, "blind only if he faces it: %s" % [told.keys()])
			t.eq(pairs_of(m).blinded(f), not turned, "and the game knows it")
			t.check(told.has("shadow") and c.floor_.size() > 60, "sand lies on the floor, %d cells, and his shadow in it is clean" % c.floor_.size())
			t.check(c._given.get(f.get_instance_id(), 0.0) > 3.0, "it has eaten at him")
		await Kit.close(self, m)


## Aimed past him it still finds him, and a Ward held to the front is no use against what bursts beside him. A pillar is.
func test_the_rock_goes_off_beside_him() -> void:
	for cover: bool in [false, true]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var side := Vector3(0, 0.2, 0.95)
		if cover:
			var b := StaticBody3D.new()
			b.collision_layer = VoxelPart.LAYER_WORLD
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.6, 3.0, 0.2)
			cs.shape = box
			b.add_child(cs)
			m.court.add_child(b)
			b.global_position = f.torso.global_position + Vector3(0, 0.2, 0.5)
			await Kit.steps(self, 3)
		var c := await cast_pair(m, BOOK.shrapnel, "bolt", f.torso.global_position + side)
		if t.check(c != null, "shrapnel is drawn"):
			var told: Dictionary = c.told
			await Kit.steps(self, 2 * HZ)
			t.check(told.has("air_burst") and told.has("star") and not told.has("struck"), "it stops beside him and goes off: %s" % [told.keys()])
			t.eq(told.has("pelted"), not cover, "stone between them keeps the gravel off")
		await Kit.close(self, m)
