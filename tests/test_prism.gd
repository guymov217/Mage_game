extends "res://tests/pair_kit.gd"
## Light and Ice, both orders, drawn. Prism: one ray becomes three through ice and never grows stronger. Snowblind: the
## flash comes back off every piece of ice near his eyes, and that is what makes it long.
const LI := ["plus", "triangle"]
const IL := ["triangle", "plus"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func test_the_ray_lands_at_once_grows_a_crystal_and_leaves_as_three() -> void:
	var m := await lab_match(LI)
	await lane(m)
	var f := m.wizard(1).f
	var vox := _voxels(f)
	var c := await cast_pair(m, LI, "bolt", f.torso.global_position)
	if t.check(c != null, "a drawn plus then triangle Bolt is Prism"):
		t.check(c.told.has("crystal"), "it arrives in the step it leaves")
		t.check(c.told.has("locked") and f.slow_timer > 0.0, "the crystal locks the joint it grew on")
		t.check(await until(40, func(): return c.told.has("fan")), "and the light leaves it as three")
		var kids: Array = c.rays.filter(func(r): return r.edge in c.Ice.EDGE)
		t.eq(kids.size(), 3, "three child rays")
		var a: Vector3 = (kids[0].b - kids[0].a as Vector3).normalized()
		var b: Vector3 = (kids[2].b - kids[2].a as Vector3).normalized()
		t.check(rad_to_deg(a.angle_to(b)) > 30.0, "spread wide enough to read: %.0f deg" % rad_to_deg(a.angle_to(b)))
		await Kit.steps(self, 40)
		var gone := vox - _voxels(f)
		t.check(gone > 0, "the ray burns a pit: %d voxels" % gone)
		t.check(float(c.spent.get(f.get_instance_id(), 0.0)) <= c.budget + 0.01, "one cast never gives him more than its budget")
	await Kit.close(self, m)


func test_ice_in_the_world_splits_the_ray_and_fire_takes_the_ice_away() -> void:
	for melt in [false, true]:
		var m := await lab_match(LI)
		await lane(m)
		var f := m.wizard(1).f
		var mid := m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.4)
		mid.y = 0.0
		var w := await cast_pair(m, LI, "wall", mid)
		if t.check(w != null, "a curtain of crystals"):
			await Kit.steps(self, 40)
			var n: int = w.gems.size()
			t.check(n >= 5, "stands across the lane: %d" % n)
			if melt:
				for g: Dictionary in w.gems.duplicate():
					SpellPhysics.bolt({"school": "fire", "from": g.at + Vector3(1.4, 0.7, 0), "to": g.at + UP * 0.6, "caster": f, "cast": 60 + n, "speed": 22.0})
					await Kit.steps(self, 14)
				t.check(w.told.has("melted"), "fire melts the crystals it meets")
				t.check(w.gems.size() < n, "%d of %d left" % [w.gems.size(), n])
			else:
				await Kit.steps(self, 60)
				var c := await cast_pair(m, LI, "bolt", mid + UP * 1.0)
				t.check(c != null and c.told.has("split"), "a second ray splits in the curtain it meets")
		await Kit.close(self, m)


func test_a_ward_stops_the_ray_and_shadow_swallows_it() -> void:
	var m := await lab_match(LI)
	await lane(m)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	var f := m.wizard(1).f
	var c := await cast_pair(m, LI, "bolt", f.torso.global_position)
	t.check(c != null and c.told.has("ward") and not c.told.has("locked"), "a facing Ward stops the ray, and no crystal grows")
	await Kit.close(self, m)
	m = await lab_match(LI)
	await lane(m)
	f = m.wizard(1).f
	# Shadow hangs in the way of the second ray of a floating crystal.
	var foot := f.torso.global_position
	foot.y = 0.0
	var r := await cast_pair(m, LI, "raise", m.wizard(0).f.torso.global_position.lerp(foot, 0.5) * Vector3(1, 0, 1))
	if t.check(r != null, "a floating crystal"):
		pairs_of(m).touch("shadow", "", m.wizard(0).f.torso.global_position.lerp(f.torso.global_position, 0.75))
		t.check(await until(2 * HZ, func(): return r.told.has("shaded")), "shadow is seen")
		t.check(await until(2 * HZ, func(): return r.told.has("swallowed")), "and swallows a ray that crosses it: %s" % [r.told.keys()])
	await Kit.close(self, m)


func test_blindness_grows_with_the_ice_around_him() -> void:
	var m := await lab_match(IL)
	await lane(m)
	var f := m.wizard(1).f
	var first := await cast_pair(m, IL, "bolt", f.torso.global_position)
	if t.check(first != null and await until(2 * HZ, func(): return first.told.has("blinded")), "the flash blinds him"):
		var bare: Dictionary = first.told.blinded
		t.check(pairs_of(m).blinded(f), "his eyes are gone for a moment")
		m.wizard(1).f.set_meta(&"x", 0)
		await Kit.steps(self, roundi((float(bare.secs) + 2.2) * HZ))
		t.check(not pairs_of(m).blinded(f), "and come back")
		t.check(first.sheets.size() > 0, "frost is left on the floor")
		var again := await cast_pair(m, IL, "bolt", f.torso.global_position)
		if t.check(again != null and await until(2 * HZ, func(): return again.told.has("blinded")), "a second one"):
			var icy: Dictionary = again.told.blinded
			t.check(int(icy.mirrors) > int(bare.mirrors) and float(icy.secs) > float(bare.secs),
				"the frost of the first makes it longer: %d to %d mirrors, %.2f to %.2f s" % [bare.mirrors, icy.mirrors, bare.secs, icy.secs])
	await Kit.close(self, m)


func test_a_blind_bot_sees_nobody() -> void:
	var m := await lab_match(IL)
	var f := m.wizard(1).f
	var lab: Node = pairs_of(m).lab()
	var human := {"slot": 0, "pos": Vector3.ZERO, "head": Vector3.UP, "arm": Vector3.ZERO}
	t.eq(lab.perceived(human).size(), human.size(), "eyes open")
	pairs_of(m).blind(f, 0.5)
	t.check(lab.perceived(human).is_empty(), "blind")
	await Kit.steps(self, HZ)
	t.eq(lab.perceived(human).size(), human.size(), "and open again")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_lives() -> void:
	for order in [LI, IL]:
		for form: String in Pairs.forms_of(order):
			var m := await lab_match(order)
			await lane(m, 4.6 if form in ["burst", "nova"] else 6.0)
			var f := m.wizard(1).f
			var foot := f.torso.global_position
			foot.y = 0.0
			var c := await cast_pair(m, order, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot)
			if t.check(c != null and c.spec.form == form, "%s %s is a live pair cast" % [order, form]):
				var told: Dictionary = c.told
				if form == "imbue":
					t.check(c.get("charges") == 3 or float(c.get("armour")) > 0.0, "%s imbue is worn" % [order])
				else:
					var ok: bool = await until(3 * HZ, func(): return told.has("fan") or told.has("flash"))
					t.check(ok, "%s %s does its work: %s" % [order, form, told.keys()])
			await Kit.close(self, m)
