extends "res://tests/pair_wave_kit.gd"
## THE TORN FLOOR (scripts/duel/passage.gd): a body goes through it part by part, is never two men nor half a one, and nothing of the
## passage stays on him however it ends. Freefall (gravity+space) is its first user, Shell Game (illusion+space) its second.
const Passage := preload("res://scripts/duel/passage.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")


func _freefall(m: DuelMatch, form := "bolt") -> Node:
	return await cast_pair(m, BOOK.freefall, form, m.wizard(1).f.torso.global_position)


func _falling(m: DuelMatch) -> Node:
	await lane(m, 5.4)
	var c := await _freefall(m)
	if t.check(is_instance_valid(c) and await until(HZ, func(): return c.told.has("passes")), "he goes through"):
		return c
	return null


func _clean(f: Fighter, what: String) -> void:
	t.check(not is_instance_valid(f) or (not f.has_meta(&"freefall_first") and not f.has_meta(&"passage_y")), what + ": no mark stays on him")


func test_the_whole_body_moves_by_the_length_of_the_shaft() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var all := Path.limbs(f)
	t.check(all.size() > 9 and f.weapons.values().any(func(w): return w in all), "his limbs and his wand")
	for i in all.size():
		all[i].linear_velocity = Vector3(i * 0.1, -i * 0.2, 0.3)
		all[i].angular_velocity = Vector3(0.1 * i, 0.4, -0.2)
	var was := all.map(func(b): return [b.global_position, b.linear_velocity, b.angular_velocity, b.global_basis])
	Passage.carry(f, UP * 3.0, Vector3.DOWN * 2.0)
	var ok := true
	for i in all.size():
		ok = ok and all[i].global_position.is_equal_approx(was[i][0] + UP * 3.0) and all[i].linear_velocity.is_equal_approx(was[i][1] + Vector3.DOWN * 2.0) \
			and all[i].angular_velocity.is_equal_approx(was[i][2]) and all[i].global_basis.is_equal_approx(was[i][3])
	t.check(ok, "each by the same way, with its own speed, spin and turn")
	await Kit.close(self, m)


## What is drawn of a point of him: far of the plane overhead as himself, near of the floor as his image. Always exactly one of them.
func test_the_two_halves_are_one_man() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _falling(m)
	if c != null:
		var hole: Node3D = c.wells[0].hole
		var steps := 0
		var both := false
		var bad := 0
		while is_instance_valid(hole) and hole.inside.has(f.get_instance_id()) and steps < 300:
			var n := [0, 0]
			for p: VoxelPart in f.parts:
				for k in 5:
					var y := (p.global_transform * Vector3(0.0, p.half_ext.y * (k - 2) * 0.5, 0.0)).y
					var sides: Array = hole.sides(f, y)
					n[0] += int(sides[0])
					n[1] += int(sides[1])
					if sides[0] == sides[1]:
						bad += 1
			both = both or (n[0] > 0 and n[1] > 0)
			steps += 1
			await Kit.steps(self, 1)
		t.check(bad == 0, "every bit of him is drawn once (%d were not)" % bad)
		t.check(both and steps > 60, "he is on both sides at once, for %d steps" % steps)
		t.check(c.told.has("landed"), "until he lands")
		_clean(f, "landed")
	await Kit.close(self, m)


func test_nothing_of_it_stays_however_it_ends() -> void:
	for how: String in ["dash", "arcane", "lift", "death", "round", "gone"]:
		var m := await duel()
		var f := m.wizard(1).f
		var c := await _falling(m)
		if c != null:
			await Kit.steps(self, 22)
			var hole: Node3D = c.wells[0].hole
			t.check(hole.inside.size() == 1, how + ": half way through")
			match how:
				"dash": t.check(DuelDodge.of_fighter(f).dodge(c.flat_aim().cross(UP)), "the dash is his")
				"arcane": pairs_of(m).touch("arcane", "blunt", c.wells[0].at)
				"lift": pairs_of(m).touch("levitation", "push", c.wells[0].at)
				"death": f.die("test") if f.has_method("die") else f.set("alive", false)
				"round": c.retire()
				"gone": c.queue_free()
			await Kit.steps(self, 40 if how != "lift" else 2 * HZ)
			t.check(not is_instance_valid(hole) or hole.inside.is_empty(), how + ": nobody is left in it")
			_clean(f, how)
			await Kit.steps(self, 2 * HZ)
			t.check(not is_instance_valid(hole), how + ": and it is gone")
			t.eq(Passage.second_drawings, 0, how + ": no second drawing left over")
			if how in ["dash", "arcane", "lift"]:
				t.check(f.alive and absf(f.torso.global_position.y - f.torso_y) < 0.5, how + ": he is back on the floor")
		await Kit.close(self, m)


## The floor he broke does not save the next man.
func test_a_second_fall_on_the_same_broken_floor() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _falling(m)
	if c != null:
		t.check(await until(2 * HZ, func(): return c.told.has("landed")), "the first fall")
		t.check(c.told.get("broke", false), "the flagstone broke under him")
		await until(12 * HZ, func(): return f.state == "stand" and not is_instance_valid(c))
		await Kit.steps(self, HZ)
		if t.check(f.alive and f.state == "stand", "he got up"):
			m.casters[0].pool.mana = Tuning.f("mana.max")
			var again := await _freefall(m)
			if t.check(is_instance_valid(again), "cast again"):
				t.check(await until(2 * HZ, func(): return again.told.has("landed")), "he falls again")
				t.check(again.told.get("passes", 0) == int(again.cfg.body_passes) and not again.told.has("grounded"), "all the way")
	await Kit.close(self, m)


func test_the_same_cast_ends_the_same_twice() -> void:
	var ends := []
	for i in 2:
		var m := await duel({"seed": 5})
		var f := m.wizard(1).f
		var c := await _falling(m)
		if c != null:
			await until(2 * HZ, func(): return c.told.has("landed"))
			# (The fall and the blow. How the pieces of a broken flagstone then roll under him is the host's to tell.)
			var where := f.torso.global_position
			await Kit.steps(self, 12)
			ends.append([[_voxels(f), c.told.passes, snappedf(c.told.landed, 0.001)], where])
			await Kit.steps(self, HZ)
		await Kit.close(self, m)
	t.check(ends.size() == 2 and str(ends[0][0]) == str(ends[1][0]) and ends[0][1].distance_to(ends[1][1]) < 0.03, "%s and %s" % [ends.front(), ends.back()])


## What has gone in is drawn on in the shaft, on every setting: the whole of him, dressed, and both his pictures fit in one mouth.
func test_who_has_gone_in_is_a_whole_man_there_too() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var rows: Array = Passage._man(f, f.torso.global_position)
	t.check(rows.size() >= 14 and rows.size() * 2 <= Passage.Art.MOST, "%d limbs" % rows.size())
	var box := AABB(rows[0][0], Vector3.ZERO)
	for row: Array in rows:
		box = box.expand(row[0]).expand(row[1])
	t.check(box.size.y > 1.6 and box.size.y < 2.6 and box.size.x < 2.2 and box.size.z < 2.2, "as tall as he is: %s" % box.size)
	var skin := rows.filter(func(row): return (row[3] as Color).is_equal_approx(WizardLook.skin_color(m.wizard(1))))
	t.check(skin.size() >= 3, "a face and two hands")
	await Kit.close(self, m)
