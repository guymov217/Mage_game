extends "res://tests/pair_kit.gd"
## Sound then Ice, drawn: the front pushes and crusts, one beat later the crust bursts; fire in between saves the second half.
const SI := ["three_arcs", "triangle"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func _crusted(m: DuelMatch) -> Node:
	var c := await cast_pair(m, SI, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(c != null, "drawn arcs then triangle is Splinter"):
		return null
	t.check(await until(2 * HZ, func(): return c.told.has("crusted") or c.told.has("ward")), "the front reaches him: %s" % [c.told.keys()])
	return c


func test_the_crust_bursts_a_beat_after_the_front() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await _crusted(m)
	if c != null and c.told.has("crusted"):
		await Kit.steps(self, 8)
		var between := _voxels(f)
		t.check(not c.told.has("splintered"), "there is a beat between")
		t.check(c.crust.size() > 10, "the lane is frosted: %d plates" % c.crust.size())
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("splintered")), "then it bursts")
		await Kit.steps(self, 12)
		t.check(_voxels(f) < between, "and the splinters take voxels: %d to %d" % [between, _voxels(f)])
		t.check(float(c._spent.get(f.get_instance_id(), 0.0)) <= c.budget + 0.01, "inside one budget")
	await Kit.close(self, m)


func test_fire_between_the_beats_saves_him() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await _crusted(m)
	if c != null and c.told.has("crusted"):
		var told: Dictionary = c.told
		pairs_of(m).touch("fire", "", f.torso.global_position)
		await Kit.steps(self, HZ)
		t.check(told.has("melted") and not told.has("splintered"), "a melted crust does not burst: %s" % [told.keys()])
	await Kit.close(self, m)


func test_a_ward_stops_the_front_and_air_scatters_it() -> void:
	var m := await lab_match(SI)
	await lane(m, 7.0)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	var c := await _crusted(m)
	t.check(c != null and c.told.has("ward") and not c.told.has("crusted"), "a facing Ward keeps the crust off him")
	await Kit.close(self, m)
	m = await lab_match(SI)
	await lane(m, 9.0)
	var d := await cast_pair(m, SI, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(d != null and d.fronts.size() == 1, "a front is rolling"):
		await Kit.steps(self, 10)
		var w: Dictionary = d.fronts[0]
		pairs_of(m).touch("air", "", (w.at as Vector3) + (w.dir as Vector3) * float(w.r))
		t.check(d.told.has("scattered") and d.fronts.is_empty(), "air breaks it up")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_crusts() -> void:
	for form: String in Pairs.forms_of(SI):
		var m := await lab_match(SI)
		await lane(m, 3.0 if form in ["burst", "nova"] else 6.0)
		var f := m.wizard(1).f
		var foot := f.torso.global_position
		foot.y = 0.0
		var c := await cast_pair(m, SI, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot, 0.16 if form == "imbue" else 0.23)
		if t.check(c != null and c.spec.form == form, "%s is a live cast" % form):
			var told: Dictionary = c.told
			if form == "imbue":
				m.wizard(1).f.teleport(m.wizard(0).f.torso.global_position * Vector3(1, 0, 1) + Vector3(1.5, 0, 0), true)
				var h := HitEvent.new()
				h.school = "earth"
				h.kind = "blunt"
				h.caster_id = 1
				h.point = m.wizard(0).f.torso.global_position
				h.velocity = Vector3.LEFT * 8.0
				h.mass_kg = 1.0
				m.court.hits.push(h, m.wizard(0).f, m.wizard(0).f.torso, 8.0)
			t.check(await until(4 * HZ, func(): return told.has("crusted")), "%s crusts him: %s" % [form, told.keys()])
		await Kit.close(self, m)


func test_a_shard_never_fills_the_players_eye() -> void:
	var eye := Camera3D.new()
	add_child(eye)
	var ice := preload("res://scripts/duel/pairs/crystal.gd")
	var out := ice.clear_eye([VoxelShape.cube(Vector3(0, 0, 0.4), 0.2, Color.WHITE, 0.0), VoxelShape.cube(Vector3(0, 0, 1.0), 0.2, Color.WHITE, 0.0), VoxelShape.cube(Vector3(0, 0, 3.0), 0.2, Color.WHITE, 0.0)], eye)
	t.check(out[0][1] <= 0.0 and out[1][1] > 0.0 and out[1][1] < 0.2 and is_equal_approx(out[2][1], 0.2), "gone at arm's length, smaller near, whole beyond: %s" % [out.map(func(c): return c[1])])
	eye.queue_free()
