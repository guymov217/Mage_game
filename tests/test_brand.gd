extends "res://tests/pair_kit.gd"
## Metal then Fire, drawn: the slug strikes blunt, stays and burns beat by beat at one spot; knocking it off or water saves the rest.
const MF := ["horseshoe", "M"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func _branded(m: DuelMatch) -> Node:
	var f := m.wizard(1).f
	var c := await cast_pair(m, MF, "bolt", f.torso.global_position)
	if not t.check(c != null, "a drawn horseshoe then M Bolt is Brand"):
		return null
	var ok: bool = await until(2 * HZ, func(): return c.told.has("lodged") or c.told.has("ward"))
	t.check(ok, "it arrives: %s" % [c.told.keys()])
	return c


func test_the_slug_lodges_and_sinks_beat_by_beat() -> void:
	var m := await lab_match(MF)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await _branded(m)
	if c != null and t.check(c.told.has("lodged"), "it stays in him"):
		await Kit.steps(self, 6)
		var after_hit := _voxels(f)
		t.check(f.slow_timer > 0.0, "its weight drags")
		var told: Dictionary = c.told
		t.check(await until(4 * HZ, func(): return told.has("cooled")), "it burns out by itself: %s" % [told.keys()])
		t.eq(int(told.get("seared", 0)), int(c.cfg.beats) if is_instance_valid(c) else 4, "after every beat")
		await Kit.steps(self, 10)
		t.check(_voxels(f) < after_hit, "the beats took more than the blow: %d to %d" % [after_hit, _voxels(f)])
	await Kit.close(self, m)


func test_a_solid_blow_or_lightning_knocks_it_off() -> void:
	for school in ["earth", "lightning"]:
		var m := await lab_match(MF)
		await lane(m, 7.0)
		var c := await _branded(m)
		if c != null and c.told.has("lodged"):
			var s: Dictionary = c.slugs[0]
			await Kit.steps(self, 8)
			t.check(not c.told.has("knocked"), "its own blow does not shake it off")
			var h := HitEvent.new()
			h.school = school
			h.kind = "blunt"
			h.caster_id = 1
			h.point = s.at
			h.velocity = Vector3.LEFT * 12.0
			h.mass_kg = 1.6 if school == "earth" else 0.3
			m.court.hits.push(h, s.f, s.part, h.mass_kg * 12.0)
			await Kit.steps(self, 12)
			t.check(c.told.has("knocked"), "%s knocks it off" % school)
			var beats: int = c.told.get("seared", 0)
			await Kit.steps(self, HZ)
			t.eq(int(c.told.get("seared", 0)), beats, "and the rest of the burn is saved")
		await Kit.close(self, m)


func test_water_quenches_it() -> void:
	var m := await lab_match(MF)
	await lane(m, 7.0)
	var c := await _branded(m)
	if c != null and c.told.has("lodged"):
		await Kit.steps(self, 8)
		pairs_of(m).touch("water", "", c.slugs[0].at)
		t.check(c.told.has("quenched"), "water quenches it")
	await Kit.close(self, m)


func test_a_ward_stops_it() -> void:
	var m := await lab_match(MF)
	await lane(m, 7.0)
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self, 20)
	var c := await _branded(m)
	t.check(c != null and c.told.has("ward") and not c.told.has("lodged"), "a facing Ward throws it back cold")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_brands() -> void:
	for form: String in Pairs.forms_of(MF):
		var m := await lab_match(MF)
		await lane(m, 1.8 if form == "imbue" else (3.6 if form in ["burst", "nova"] else 6.0))
		var f := m.wizard(1).f
		var foot := f.torso.global_position
		foot.y = 0.0
		var c := await cast_pair(m, MF, form, f.torso.global_position if form in ["bolt", "beam", "burst"] else foot)
		if t.check(c != null and c.spec.form == form, "%s is a live cast" % form):
			if form == "wall":
				f.teleport(c.rack[2].foot + Vector3(0.1, 0, 0), true)
			t.check(await until(5 * HZ, func(): return c.told.has("lodged")), "%s brands him: %s" % [form, c.told.keys()])
		await Kit.close(self, m)
