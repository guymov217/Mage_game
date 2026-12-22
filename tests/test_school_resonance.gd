extends "res://tests/duel_a_kit.gd"
## Real paid gestures. The last contact on the Sound lane must come
## back from the same wall, on the same cast, after the advertised delay.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Pulse := preload("res://scripts/duel/school_resonance.gd")
const ToneArt := preload("res://scripts/duel/school_resonance_art.gd")
const LAND := Vector3(7.40, 0.0, -1.5)


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("hourglass").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["three_arcs", "hourglass"]})
	t.check(await Kit.fight(self, m), "lab open")
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.wizard(1).f.teleport(Vector3(6, 0, -1.5), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	return m


func _draw(m: DuelMatch, order: Array, size := 0.23) -> bool:
	var cs: Caster = m.casters[0]
	var path := Pen.new(12).draw({"symbols":order, "ending":"bolt", "noise":0.0, "size":size,
		"speed":1.2, "comma_s":0.55, "events":true})
	await draw(m.court, path)
	if not t.check(cs.charge != null, "charged " + str(order)):
		return false
	var ev := cs.last_event
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form],
		[GlyphBank.school_of(order[0]), GlyphBank.school_of(order[1]), "bolt"], "ordered real Bolt")
	return t.check(Pulse.matches(ev) and ev.mana_before > ev.mana_after, "paid once from caster")


func _wall(m: DuelMatch, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = size
	collider.shape = slab
	body.add_child(collider)
	body.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(body)
	body.global_position = pos
	return body


func _launch(m: DuelMatch, bubble: bool, hits: Array) -> Pulse:
	if not await _draw(m, ["hourglass", "three_arcs"] if bubble else ["three_arcs", "hourglass"]):
		return null
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	m.court.hits.landed.connect(func(ev, f, _part, _res):
		hits.append({"slot":f.slot, "J":ev.velocity.length() * ev.mass_kg, "v":ev.velocity, "time":m.clock}))
	if not t.check(cs.fire({"point":LAND if bubble else m.wizard(1).f.torso.global_position}), "real release"):
		return null
	var pulse := lab.resonance
	if not t.check(pulse != null and pulse.shot != null, "one live carrier"):
		return null
	var original := lab.last_body
	lab.launch(cs.last_event)
	t.check(lab.last_body == original and pulse.shot == original, "replaying a paid event cannot launch it again")
	for i in 75:
		await Kit.steps(self, 1)
		if pulse.stage != "out":
			break
	await Kit.steps(self, 3)
	return pulse


func test_echo_clears_the_whole_sweep_on_return() -> void:
	await _check_return(0.39, RecognitionResult.Size.MEDIUM)
	await _check_return(0.80, RecognitionResult.Size.LARGE)


func _check_return(scale_factor: float, expected: int) -> void:
	var m := await _room()
	var wall := _wall(m, Vector3(6,1.25,-3.38), Vector3(3.3,2.5,0.12))
	var cs: Caster = m.casters[0]
	if await _draw(m, ["three_arcs", "hourglass"], scale_factor):
		t.eq(cs.last_event.spec.size_class, expected, "paid size")
		t.check(cs.fire({"point":m.wizard(1).f.torso.global_position}), "aim at chest")
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var pulse := lab.resonance
		if t.check(pulse != null, "live pulse"):
			for i in 230:
				await Kit.steps(self, 1)
				if pulse.stage == "back" or pulse.stage.is_empty():
					break
			if t.check(pulse.stage == "back" and pulse.shot != null, "wall reflected the paid shot"):
				var p := pulse.shot
				var clearance := p.pos.z - (wall.global_position.z + 0.06)
				t.check(clearance > SolidPieces.reach(p, Vector3.BACK), "the whole sweep starts clear of the wall")
				await Kit.steps(self, 50)
				t.eq(pulse.last.result, "returned", "the returning bolt reached the wizard")
	await Kit.close(self, m)


func test_the_original_reflector_controls_a_single_paid_return() -> void:
	for mode in ["return", "removed", "close"]:
		var m := await _room()
		var z := -2.22 if mode == "close" else -3.75
		var wall := _wall(m, Vector3(6.0, 1.25, z), Vector3(3.3, 2.5, 0.12))
		var hits := []
		var spell := await _launch(m, false, hits)
		if spell != null:
			t.check(hits.size() == 1 and hits[0].slot == 1, "direct body hit")
			if mode != "close":
				t.check(spell.stage == "wall" and spell.shot == null and spell.wall.collider == wall, "real reflector")
			if mode == "removed":
				wall.queue_free()
			await Kit.steps(self, 90)
			t.eq(hits.size(), 1, "the telegraph cannot land early")
			await Kit.steps(self, 90)
			var r := spell.last
			print("   wall ", mode, " ", r, " ", hits)
			t.check(spell.stage.is_empty() and r.lead + r.reply <= r.budget + 0.0001, "bounded resolution")
			if mode == "return":
				if t.check(hits.size() == 2 and r.result == "returned", "one physical return"):
					t.check(hits[0].v.dot(hits[1].v) < 0.0 and hits[1].time - hits[0].time >= float(spell.cfg.delay_s), "reversed after one second")
					t.check(hits[0].J + hits[1].J <= r.budget + 0.001, "both contacts share paid momentum")
			else:
				t.check(hits.size() == 1 and r.reply == 0.0 and r.result == ("changed" if mode == "removed" else "open"),
					"no reflected force when the wall is " + mode)
		await Kit.close(self, m)


func test_a_real_slow_pressure_front_can_be_jumped_or_cut_off() -> void:
	for mode in ["ground", "jump", "cover", "air", "ward"]:
		var m := await _room()
		var f := m.wizard(1).f
		var pace := float(f.mods.speed)
		var hits := []
		var spell := await _launch(m, true, hits)
		if spell != null and t.check(spell.stage == "shell", "paid time bubble"):
			t.check(hits.is_empty() and spell.slowed and float(f.mods.speed) < pace, "slow before pressure")
			var ci: CasterInput = m.inputs[1]
			if mode == "ward":
				var way := spell.origin - f.torso.global_position
				var yaw := atan2(way.x, way.z)
				m.wizard(1).face_yaw = yaw
				if is_instance_valid(m.cams[1]):
					m.cams[1].yaw = yaw
				ci.press(1 - ci.wand_hand())
			elif mode == "cover":
				_wall(m, spell.origin.lerp(f.torso.global_position, 0.5), Vector3(0.12, 2.45, 1.45))
			elif mode == "air":
				SpellPhysics.bolt({"cast":7901, "school":"air", "from":spell.origin + Vector3.UP,
					"to":spell.origin, "size":0, "J":6.0, "speed":20.0, "caster":f})
			await Kit.steps(self, 43)
			if mode == "jump":
				t.check(m.wizard(1).jump(), "jump before the front")
			await Kit.steps(self, 150)
			var r := spell.last
			print("   sphere ", mode, " ", r, " ", hits)
			t.check(spell.stage.is_empty() and is_equal_approx(float(f.mods.speed), pace), "pace restored")
			if mode == "ground":
				t.check(hits.size() == 1 and hits[0].slot == 1 and r.has("radius") and r.fast, "one swept contact then boom")
				t.check(r.lead + r.reply <= r.budget + 0.0001, "no extra impulse")
			else:
				t.check(hits.is_empty() and not r.has("radius"), "front missed by " + mode)
				if mode == "ward":
					t.check(r.get("ward", false), "the facing Ward really took the front")
					ci.unpress(1 - ci.wand_hand())
				if mode == "air":
					t.eq(r.result, "dispelled", "real Air Bolt cancels the wave")
		await Kit.close(self, m)


func test_pressure_mesh_tracks_both_orders_and_the_release() -> void:
	var art := ToneArt.new()
	add_child(art)
	var cfg: Dictionary = Tuning.value("lab.resonance")
	var limits := PackedFloat32Array()
	limits.resize(ToneArt.N)
	limits.fill(float(cfg.outer_m))
	art.packet(Vector3.UP, Vector3.FORWARD, 0.08, false, false)
	t.eq(art.pen.get_surface_count(), 1, "three ridges, one surface")
	art.fork(Vector3.UP, Vector3.BACK, 0.7)
	t.eq(art.pen.get_surface_count(), 1, "wall timer")
	art.bubble(Vector3.UP, 1.4, 0.69, false, limits, cfg)
	t.eq(art.pen.get_surface_count(), 1, "glass shell")
	art.bubble(Vector3.UP, 2.7, 1.11, true, limits, cfg)
	t.eq(art.pen.get_surface_count(), 1, "escaping wave")
	limits.fill(0.64)
	art.bubble(Vector3.UP, 3.05, 1.14, true, limits, cfg)
	t.eq(art.pen.get_surface_count(), 1, "the clock cracks even where cover hides every sector of the front")
	art.queue_free()
