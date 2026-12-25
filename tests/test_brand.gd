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


## The hornet is drawn larger far from the eye. At the blow, and at a wall, it is back at its own size and its nose only touches.
func test_the_hornet_touches_what_it_strikes() -> void:
	var m := await lab_match(MF)
	await lane(m, 11.0)
	var f := m.wizard(1).f
	var foot := f.torso.global_position
	foot.y = 0.0
	var c := await cast_pair(m, MF, "raise", foot)
	if t.check(c != null and await until(2 * HZ, func(): return not c.hornet.is_empty()), "a hornet rises"):
		var own := float(c.cfg.hornet_k)
		var largest := 0.0
		var stings: int = c.hornet.left
		for k in 5 * HZ:
			await get_tree().physics_frame
			if not is_instance_valid(c) or c.hornet.is_empty():
				break
			var size: float = c.hornet_size()
			largest = maxf(largest, size)
			var room: float = (c.hornet.at as Vector3).distance_to(f.torso.global_position) - f.torso.half_ext.x
			if size > own + 0.01 and size * float(c.cfg.hornet_long_m) > room + 0.12:
				t.check(false, "drawn %.2f with %.2f m of room" % [size, room])
				break
			if int(c.hornet.left) < stings:
				print("HORNET strikes at %.2f, %.2f m from his skin, nose %.2f m; largest in flight %.2f" % [size, room, size * float(c.cfg.hornet_nose_m), largest])
				t.check(size < own * 1.15, "at the blow it is its own size: %.2f" % size)
				t.check(absf(room - size * float(c.cfg.hornet_nose_m)) < 0.2, "and its nose is at his skin: %.2f m" % (room - size * float(c.cfg.hornet_nose_m)))
				break
		t.check(is_instance_valid(c) and int(c.hornet.get("left", 0)) < stings, "it struck")
		t.check(largest > own * 1.4, "it was larger on its way: %.2f" % largest)
	await Kit.close(self, m)


func test_the_hornet_turns_at_a_wall() -> void:
	var m := await lab_match(MF)
	await lane(m, 11.0)
	var f := m.wizard(1).f
	var foot := f.torso.global_position
	foot.y = 0.0
	var c := await cast_pair(m, MF, "raise", foot)
	if t.check(c != null and await until(2 * HZ, func(): return not c.hornet.is_empty()), "a hornet rises"):
		var pane := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = Vector3(8, 8, 0.2)
		pane.add_child(box)
		pane.collision_layer = VoxelPart.LAYER_WORLD
		m.court.add_child(pane)
		var side := signf(m.wizard(0).f.torso.global_position.z - f.torso.global_position.z)
		pane.global_position = f.torso.global_position + Vector3(0, 0, 3.0 * side)
		c.hornet.at = f.torso.global_position + Vector3(0, 0, 6.0 * side)
		c.hornet.vel = Vector3.ZERO
		c.hornet.next = c.age + 99.0
		c.hornet.dive = true
		await Kit.steps(self, 2)
		var near := INF
		for k in 2 * HZ:
			await get_tree().physics_frame
			var gap: float = (c.hornet.at.z - pane.global_position.z) * side - 0.1
			var nose: float = -SolidPieces.basis_fwd(c.hornet.vel).z.z * side * -1.0
			near = minf(near, gap - maxf(0.0, nose) * c.hornet_size() * float(c.cfg.hornet_nose_m))
		print("HORNET at the wall: nose comes within %.2f m" % near)
		t.check(near > -0.15, "its nose does not show through: %.2f m" % near)
		t.check(near < 0.5, "and it did reach the wall: %.2f m" % near)
	await Kit.close(self, m)
