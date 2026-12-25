extends "res://tests/pair_wave_kit.gd"
## Steam, magma and mud, both ways round (docs/tech/pairs_plan.md, wave 1 batch A), drawn in the ordinary duel of seven schools.
const BATCH := ["steam_cloud", "steam_vents", "magma_pool", "magma_rock", "mud_pool", "mud_cast"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


# ------------------------------------------------------------------------------------------------ what each of them does of its own

func test_a_cloud_hides_and_wind_and_frost_take_it() -> void:
	for how: String in ["air", "ice"]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var home := pairs_of(m)
		var c := await cast_pair(m, BOOK.steam_cloud, "bolt", f.torso.global_position)
		if t.check(c != null, "steam is drawn"):
			await Kit.steps(self, HZ)
			var mine := m.wizard(0).f.torso.global_position
			var his := f.torso.global_position
			t.check(home.obscures(mine, his), "nobody sees through the cloud round him")
			t.check(not home.obscures(mine, mine + Vector3(0, 0, 4)), "and past it the view is clear")
			var n: int = c.cloud.parcels.size()
			for i in 3:
				home.touch(how, "wind", his + Vector3(i - 1, 0, 0), 10.0, mine)
			t.check(c.told.has("scattered" if how == "air" else "sleet"), "%s answers it: %s" % [how, c.told.keys()])
			await Kit.steps(self, HZ)
			t.check(c == null or not is_instance_valid(c) or not home.obscures(mine, his), "%s opens the view again (%d puffs before)" % [how, n])
		await Kit.close(self, m)


func test_geysers_lift_a_shot_over_his_head_and_a_man_off_his_feet() -> void:
	var m := await plain()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var mid := (foot_of(f) + foot_of(m.wizard(0).f)) * 0.5
	var c := await cast_pair(m, BOOK.steam_vents, "wall", mid)
	if t.check(c != null, "a row of vents"):
		await Kit.steps(self, HZ / 2)
		var whole := _voxels(m.wizard(0).f)
		var p := stone_at(m, m.wizard(0).f.torso.global_position)
		var top := 0.0
		for i in HZ:
			await get_tree().physics_frame
			top = maxf(top, p.pos.y)
		t.check(c.told.has("lifted_shot") and top > 2.2, "his stone goes up in the steam: %.1f m" % top)
		t.eq(_voxels(m.wizard(0).f), whole, "and over the man behind it")
		var stood := f.torso.global_position.y
		f.teleport(mid, true)
		var high := 0.0
		for i in HZ:
			await get_tree().physics_frame
			high = maxf(high, f.torso.global_position.y)
		t.check(c.told.has("lifted") and high > stood + 0.15, "whoever crosses it is thrown up: %.2f m, %s" % [high, c.told.keys()])
	await Kit.close(self, m)


func test_a_plate_bears_one_step_and_then_the_melt_has_him() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var spot := foot_of(f) + Vector3(-2.8, 0, 0)
	var c := await cast_pair(m, BOOK.magma_pool, "rune", spot)
	if t.check(c != null, "a crust over melt"):
		await Kit.steps(self, 2 * HZ)
		var home := pairs_of(m)
		t.check(home.hazard(c.pool.middle()).is_finite(), "a bot knows it for what it is")
		c.trap = {}                       # (the plates by themselves, without the trap that drops them all)
		f.teleport(c.pool.middle(), true)
		await Kit.steps(self, 12)
		t.check(c.told.has("plate") and not c.told.has("in_melt"), "the plate bears him: %s" % [c.told.keys()])
		f.teleport(c.pool.middle(), true)
		await Kit.steps(self, HZ)
		t.check(c.told.has("in_melt"), "but not for long: %s" % [c.told.keys()])
		home.touch("water", "splash", c.pool.middle(), 8.0, m.wizard(0).f.torso.global_position)
		home.touch("water", "splash", c.pool.middle(), 8.0, m.wizard(0).f.torso.global_position)
		t.check(c.told.has("set") and not home.hazard(c.pool.middle()).is_finite(), "water makes a floor of it")
	await Kit.close(self, m)


func test_a_boulder_has_a_weight_of_its_own() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var mid := (foot_of(f) + foot_of(m.wizard(0).f)) * 0.5
	var c := await cast_pair(m, BOOK.magma_rock, "wall", mid)
	if t.check(c != null, "a row of boulders"):
		await Kit.steps(self, HZ / 2)
		var n: int = c.balls.size()
		t.check(n >= 3 and c.balls.all(func(b): return b.rest), "%d of them lie and wait" % n)
		stone_at(m, c.balls[n / 2].at)
		await Kit.steps(self, HZ / 3)
		t.check(c.told.has("stopped") and c.balls.any(func(b): return not b.rest), "his stone stops at one, and sends it rolling: %s" % [c.told.keys()])
		for b: Dictionary in c.balls:
			if b.rest:
				var at: Vector3 = b.at
				pairs_of(m).touch("water", "splash", at, 6.0, f.torso.global_position)
				t.check(not b.hot, "water leaves a cold stone")
				pairs_of(m).touch("air", "gust", at, 10.0, at - Vector3(0, 0, 1))
				await Kit.steps(self, HZ / 4)
				t.check((b.at as Vector3).distance_to(at) > 0.15, "and wind rolls it on: %.2f m" % (b.at as Vector3).distance_to(at))
				break
	await Kit.close(self, m)


func test_mud_keeps_one_foot_once_and_fire_makes_a_floor_of_it() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.mud_pool, "bolt", foot_of(f) + Vector3(0, 0.1, 0))
	if t.check(c != null, "a bog"):
		t.check(await until(HZ, func(): return c.told.has("held")), "his boot is in it: %s" % [c.told.keys()])
		var held := await until(3 * HZ, func(): return c._grips.values().all(func(g): return not is_instance_valid(g) or g.done))
		t.check(held and f.alive, "and comes out again")
		c.told.erase("held")
		await Kit.steps(self, HZ / 2)
		t.check(not c.told.has("held"), "once is all")
		for i in 6:
			pairs_of(m).touch("fire", "burn", c.bog.middle() + Vector3(i % 3 - 1, 0, i / 3 - 0.5), 8.0, m.wizard(0).f.torso.global_position)
		t.check(c.told.has("baked"), "fire bakes it")
		f.teleport(c.bog.middle(), true)
		await Kit.steps(self, HZ / 4)
		t.check(c.told.has("crumbled"), "and the crust goes to pieces under a boot: %s" % [c.told.keys()])
	await Kit.close(self, m)


func test_a_clod_weighs_on_the_limb_that_wears_it() -> void:
	for how: String in ["wash", "bake"]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var home := pairs_of(m)
		var c := await cast_pair(m, BOOK.mud_cast, "bolt", f.torso.global_position)
		if t.check(c != null and await until(HZ, func(): return not c.casts_.is_empty()), "a clod on him"):
			var told: Dictionary = c.told
			for one: Dictionary in c.casts_.duplicate():
				c._off(one, "test")
			var arm: VoxelPart = c.wand_arm(f)
			var was := arm.mass
			var hand: Variant = home.room.hand(1)
			c._cake(f, arm, arm.global_position + Vector3(-0.05, 0, 0), Vector3(-1, 0, 0), 1.0)
			await Kit.steps(self, 5)
			t.check(arm.mass > was + 3.0, "his wand arm is heavier by %.1f kg" % (arm.mass - was))
			t.check(hand.input.arm_load > 0.3, "and his pen with it: %.2f" % hand.input.arm_load)
			var shin: VoxelPart = RuneTrap.shins_of(f)[0]
			c._cake(f, shin, shin.global_position + Vector3(-0.05, 0, 0), Vector3(-1, 0, 0), 1.0)
			await Kit.steps(self, 5)
			t.check(f.has_meta(&"caked_leg"), "a caked leg does not dash")
			if how == "wash":
				home.touch("water", "splash", arm.global_position, 6.0, m.wizard(0).f.torso.global_position)
				home.touch("water", "splash", shin.global_position, 6.0, m.wizard(0).f.torso.global_position)
				await Kit.steps(self, 5)
				t.check(told.has("washed") and absf(arm.mass - was) < 0.01, "water washes it off, to the gram")
				t.check(hand.input.arm_load <= 0.0 and not f.has_meta(&"caked_leg"), "and he is free")
			else:
				home.touch("fire", "burn", arm.global_position, 6.0, m.wizard(0).f.torso.global_position)
				await Kit.steps(self, 3)
				t.check(told.has("baked") and not told.has("broke_off"), "fire bakes it hard: %s" % [told.keys()])
				var h := HitEvent.new()
				h.caster_id = 0
				h.school = "earth"
				h.kind = "blunt"
				h.velocity = Vector3(9, 0, 0)
				h.mass_kg = 1.0
				HitQueue.current.push(h, f, arm, 9.0, arm.global_position, 78, Vector3(1, 0, 0))
				t.check(await until(20, func(): return told.has("broke_off")), "and the next blow breaks it off him")
		await Kit.close(self, m)
