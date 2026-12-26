extends "res://tests/pair_wave_kit.gd"
## Ice with water, earth and air, both ways round (docs/tech/pairs_plan.md, wave 1 batch B), drawn in the ordinary duel of seven schools.
const BATCH := ["black_ice", "ice_star", "hailstone", "permafrost", "snow_drive", "snow_whirl"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


# ------------------------------------------------------------------------------------------------ what each of them does of its own

func blow_on(f: Fighter, part: VoxelPart, J := 9.0, id := 78) -> void:
	var h := HitEvent.new()
	h.caster_id = 0
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3(9, 0, 0)
	h.mass_kg = J / 9.0
	HitQueue.current.push(h, f, part, J, part.global_position, id, Vector3(1, 0, 0))


## It is water first and ice a breath later; he goes down the lane in it, stiff, and what strikes him breaks him out.
func test_the_water_on_him_sets_and_he_glides_in_it() -> void:
	Fighter.trace_falls = true
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.black_ice, "bolt", f.torso.global_position)
	if t.check(c != null, "freezing by the water is drawn"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("soaked")) and c.frozen(f) == null, "he is wet first, and not frozen")
		var from := f.torso.global_position
		t.check(await until(HZ, func(): return told.has("froze")), "then it sets")
		t.check(f.slow_timer > 0.0 and f.slow_factor <= 0.01 and f.by_name["forearmR"].frozen_until > VoxelPart.clock(), "he cannot step, and his arms are stiff")
		var fell := ""
		for i in roundi(0.75 * HZ):
			await get_tree().physics_frame
			if fell == "" and f.state != "stand":
				fell = "%s after %.2f s: %s" % [f.state, i / float(HZ), f.fall_stack.slice(0, 3)]
		t.eq(fell, "", "he stands in it like a figure in glass")
		t.check((f.torso.global_position - from).slide(UP).length() > 1.2, "and he glides: %.1f m" % (f.torso.global_position - from).slide(UP).length())
		t.check(told.has("slips"), "the floor under him is slippery")
		blow_on(f, f.torso)
		t.check(await until(20, func(): return told.has("cracked")), "a blow breaks the ice off him: %s" % [told.keys()])
		await Kit.steps(self, 6)
		t.check(f.by_name["forearmR"].frozen_until <= VoxelPart.clock() and f.slow_timer <= 0.0, "and he is loose")
		pairs_of(m).touch("fire", "burn", c.ice.middle(), 6.0, from)
		t.check(told.has("melted"), "fire melts the floor")
		await Kit.steps(self, roundi(6.5 * HZ))
		t.check(absf(float(f.mods.accel) - 1.0) < 0.001, "and nobody keeps the slip: %.2f" % float(f.mods.accel))
	await Kit.close(self, m)


## The same star: in the open it only locks a limb, with a wall behind him it nails him to it.
func test_a_star_nails_him_to_what_is_near() -> void:
	for near_wall: bool in [false, true]:
		var m := await plain()
		await lane(m, 5.0)
		var f := m.wizard(1).f
		if near_wall:
			var b := StaticBody3D.new()
			b.collision_layer = VoxelPart.LAYER_WORLD
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.4, 3.0, 3.0)
			cs.shape = box
			b.add_child(cs)
			m.court.add_child(b)
			b.global_position = f.torso.global_position + Vector3(0.15, 0.2, 0.62)
			b.rotation.y = PI * 0.5
			await Kit.steps(self, 3)
		var c := await cast_pair(m, BOOK.ice_star, "bolt", f.torso.global_position)
		if t.check(c != null, "freezing by the ice is drawn"):
			var told: Dictionary = c.told
			t.check(await until(HZ, func(): return told.has("starred")), "the star stands on him")
			await Kit.steps(self, 10)
			t.eq(told.has("nailed"), near_wall, "nailed only where there is a wall: %s" % [told.keys()])
			pairs_of(m).touch("fire", "burn", f.torso.global_position, 6.0, Vector3.ZERO)
			t.check(told.has("melted") or told.has("thawed"), "fire frees him")
		await Kit.close(self, m)


## The stone goes on after the ice has burst: over him, and down on his head. A Ward before him does not stop the second.
func test_the_stone_comes_down_on_his_head() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.hailstone, "bolt", f.torso.global_position)
	if t.check(c != null, "a hailstone is drawn"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("struck")), "it strikes him")
		t.check(not told.has("came_down"), "once")
		t.check(await until(2 * HZ, func(): return told.has("came_down")), "and comes down on him: %s" % [told.keys()])
	# (thrown at a man who stands still a second time: he does not fly off from under it)
	await Kit.steps(self, 3 * HZ)
	for k in 2:
		f.teleport(Vector3(2.5, 0, 0.6 * k), true)
		await Kit.steps(self, HZ / 2)
		var d := await cast_pair(m, BOOK.hailstone, "bolt", f.torso.global_position + Vector3(0, 0.12, 0))
		if t.check(d != null, "another"):
			var seen: Dictionary = d.told
			t.check(await until(3 * HZ, func(): return seen.has("came_down")), "and that one comes down on him: %s" % [seen.keys()])
		await Kit.steps(self, 2 * HZ)
	await Kit.close(self, m)


func test_a_hailstone_goes_round_a_corner_and_hail_beats_a_shot_down() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	# (aimed at the floor between them: it skips off it and reaches him)
	var mid := (foot_of(f) + foot_of(m.wizard(0).f)) * 0.5
	var c := await cast_pair(m, BOOK.hailstone, "bolt", mid + Vector3(0.6, 0, 0))
	if t.check(c != null, "a hailstone at the floor"):
		var told: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(told.has("bounced"), "it bounces: %s" % [told.keys()])
	await Kit.steps(self, HZ)
	var w := await cast_pair(m, BOOK.hailstone, "wall", mid)
	if t.check(w != null, "a curtain of hail"):
		await Kit.steps(self, HZ / 2)
		var whole := _voxels(m.wizard(0).f)
		stone_at(m, m.wizard(0).f.torso.global_position)
		await Kit.steps(self, HZ)
		t.check(w.told.has("downed_shot"), "his stone is beaten down in it")
		t.eq(_voxels(m.wizard(0).f), whole, "and never comes to me")
	await Kit.close(self, m)


## The rock falls short, and the ground still brings it to him. Planted, a blow moves him nowhere.
func test_the_crack_runs_on_and_plants_him() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.permafrost, "bolt", foot_of(f) - Vector3(2.4, 0, 0))
	if t.check(c != null, "permafrost is drawn"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("planted")), "short of him, it reaches him through the floor: %s" % [told.keys()])
		t.check(not told.has("struck"), "the rock itself did not")
		await Kit.steps(self, 20)
		var from := f.torso.global_position
		Knockback.push_only(f, Knockback.body_mass(f) * 3.0, Vector3(1, 0, 0), from, "earth")
		blow_on(f, f.torso)
		await Kit.steps(self, 40)
		t.check((f.torso.global_position - from).slide(UP).length() < 0.45, "a push of 3 m/s moves him %.2f m" % (f.torso.global_position - from).slide(UP).length())
		t.check(told.has("twisted"), "it twists him instead")
		t.check(await until(2 * HZ, func(): return told.has("tore_free")), "then he tears free, clods and all")
		await Kit.steps(self, HZ / 2)
		t.eq(f.state, "stand", "and walks off on his feet with them")
	await Kit.close(self, m)


func test_driven_snow_packs_on_him_and_blows_shots_back() -> void:
	var m := await plain()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.snow_drive, "bolt", f.torso.global_position)
	if t.check(c != null, "the driven blizzard is drawn"):
		var told: Dictionary = c.told
		var p := stone_at(m, m.wizard(0).f.torso.global_position)
		var slow := 99.0
		for i in HZ:
			await get_tree().physics_frame
			if p.in_flight() and p.contacts == 0:
				slow = minf(slow, -p.vel.x)
		t.check(told.has("blown_shot") and slow < 9.0, "a stone against it loses its way: %.1f m/s of 14" % slow)
		t.check(c.snow.packed(f) > 0.5, "he is deep in it: %.2f" % c.snow.packed(f))
		t.check(told.has("snowed_in"), "and his legs are done: %s" % [told.keys()])
		pairs_of(m).touch("fire", "burn", f.torso.global_position, 6.0, Vector3.ZERO)
		t.check(c.snow.packed(f) == 0.0, "fire takes it off him")
	await Kit.close(self, m)


func test_the_whirl_takes_him_round_turns_shots_and_shuts_the_view() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.snow_whirl, "bolt", f.torso.global_position)
	if t.check(c != null, "the turning blizzard is drawn"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("taken_round")), "it takes him")
		var mid: Vector3 = c.whirls[0].at
		var a0 := atan2(f.torso.global_position.z - mid.z, f.torso.global_position.x - mid.x)
		var turned := 0.0
		for i in roundi(1.1 * HZ):
			await get_tree().physics_frame
			var a := atan2(f.torso.global_position.z - mid.z, f.torso.global_position.x - mid.x)
			turned += wrapf(a - a0, -PI, PI)
			a0 = a
		t.check(absf(turned) > 1.0, "round: %.1f rad" % turned)
		t.check(pairs_of(m).obscures(m.wizard(0).f.torso.global_position, mid + Vector3(2.5, 1.0, 0)), "nobody sees through it")
		t.check(await until(HZ, func(): return told.has("flung")), "and lets him go sideways: %s" % [told.keys()])
		var q := SpellPhysics.bolt({"cast": 992, "school": "earth", "from": mid + Vector3(3.0, 1.0, 0.3), "to": mid + Vector3(-3.0, 1.0, 0.3), "size": "medium",
			"charge": 1.0, "caster": f, "draw": false, "speed": 14.0, "J": 24.0})
		await Kit.steps(self, 30)
		t.check(told.has("bent_shot") and absf(atan2(q.vel.z, -q.vel.x)) > 0.3, "a shot comes out another way: %.2f rad" % atan2(q.vel.z, -q.vel.x))
		pairs_of(m).touch("air", "wind", mid + UP, 6.0, Vector3.ZERO)
		t.check(told.has("scattered"), "wind undoes it")
	await Kit.close(self, m)
