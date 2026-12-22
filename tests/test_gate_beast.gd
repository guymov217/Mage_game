extends "res://tests/duel_a_kit.gd"
## Paid drawings through the lab's controller. Only the opposing
## projectile used to test the aperture is a controlled physics fixture.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Gate := preload("res://scripts/duel/gate_beast.gd")
const Look := preload("res://scripts/duel/gate_beast_art.gd")


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("two_bars").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["claws", "two_bars"]})
	t.check(await Kit.fight(self, m), "lab open")
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.wizard(1).f.teleport(Vector3(6, 0, -1.5), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	_face(m, Vector3.BACK)
	return m


func _draw(m: DuelMatch, order: Array) -> bool:
	var cs: Caster = m.casters[0]
	var path := Pen.new(12).draw({"symbols":order, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true})
	await draw(m.court, path)
	if not t.check(cs.charge != null, "charged " + str(order)):
		return false
	var ev := cs.last_event
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form],
		[GlyphBank.school_of(order[0]), GlyphBank.school_of(order[1]), "bolt"], "ordered real Bolt")
	return t.check(Gate.matches(ev) and ev.mana_before > ev.mana_after, "paid once from caster")


func _hits(m: DuelMatch) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(_ev, f, _part, _res): hits.append(f.slot))
	return hits


func _face(m: DuelMatch, way: Vector3) -> void:
	var yaw := atan2(way.x, way.z)
	m.wizard(1).face_yaw = yaw
	if is_instance_valid(m.cams[1]):
		m.cams[1].yaw = yaw


func _summon(m: DuelMatch, box: bool) -> Gate:
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	if not await _draw(m, ["claws", "two_bars"] if box else ["two_bars", "claws"]):
		return null
	if not t.check(cs.fire({"point":m.wizard(1).f.torso.global_position}), "wand release"):
		return null
	var b := lab.beast
	if not t.check(b != null and b.stage == ("run" if box else "warn") and b.exit_live, "ordered beast and open exit"):
		return null
	var ticket: int = b.fired.cast
	lab.launch(cs.last_event)
	t.check(b.fired.cast == ticket and b.attempts == 0, "replaying the event cannot spend it twice")
	return b


func _incoming(b: Gate, id: int, school: String) -> SolidPieces.Piece:
	var at: Vector3 = b.mouth + b.axis * 1.65
	return SpellPhysics.bolt({"cast":id, "school":school, "from":at, "to":b.mouth,
		"size":0, "J":float(b.last.budget) * 0.54, "speed":12.0, "caster":b.foe})


func test_gullet_redirects_the_original_bolt_or_loses_to_a_counter() -> void:
	for mode in ["gulp", "arcane"]:
		var m := await _room()
		var b := await _summon(m, true)
		if b != null:
			var hits := _hits(m)
			var p := _incoming(b, 7501, "water" if mode == "gulp" else "arcane")
			var launch_J := p.mass_kg * p.vel.length()
			await Kit.steps(self, 20)
			if mode == "gulp":
				t.check(b.last.returned == p.get_instance_id() and p.has_meta(&"space_crossed"), "same piece transferred once")
				t.check(p.cast == 7501 and p.caster == b.foe and is_equal_approx(p.mass_kg * p.vel.length(), launch_J),
					"same momentum, ownership and spell id")
				t.check(p.pos.distance_to(b.gate) < 1.1 and b.last.via == "gulp" and b.attempts == 0, "sole ticket spent behind the shooter")
				await Kit.steps(self, 100)
				t.eq(hits, [1], "one returning hit, no free bite")
			else:
				t.check(b.last.result == "dispelled" and not p.has_meta(&"space_crossed") and p.in_flight(), "Arcane closes the mouth and passes")
			t.check(not b.solid.blade_walls.has(b), "mouth unregistered")
		await Kit.close(self, m)


func test_box_fallback_and_blink_are_one_real_bite() -> void:
	for mode in ["box", "flank", "retry"]:
		var m := await _room()
		var b := await _summon(m, mode == "box")
		if b != null:
			var hits := _hits(m)
			var lab: Trial = m.court.get_node("PartyMagic").lab
			if mode == "retry":
				var step: Vector3 = b.forward.cross(Vector3.UP) * 1.10
				b.foe.teleport(b.foe.torso.global_position + step)
			await Kit.steps(self, 42)
			t.check(hits.is_empty() and b.bite == null, "time to read the telegraph")
			await Kit.steps(self, 180)
			t.eq(hits, [1], "one actual bite, never two")
			t.eq(b.last.via, "bite" if mode == "box" else "flank", "correct reaction")
			t.eq(b.attempts, 2 if mode == "retry" else 1, "second gate only on a clean miss")
			t.check(lab.contact.last.is_empty() and not lab.ready_at.has(0), "no generic reply or self control")
			if lab.last_body != null:
				t.check(lab.last_body.p0 <= float(b.last.budget) + 0.001, "bite is inside the original budget")
		await Kit.close(self, m)


func test_turning_ward_or_new_cover_stops_the_exit() -> void:
	for wall in [false, true]:
		var m := await _room()
		var b := await _summon(m, false)
		if b != null:
			var hits := _hits(m)
			var ci: CasterInput = m.inputs[1]
			if wall:
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var slab := BoxShape3D.new()
				slab.size = Vector3(0.31, 2.65, 0.31)
				shape.shape = slab
				body.add_child(shape)
				body.collision_layer = VoxelPart.LAYER_WORLD
				m.court.add_child(body)
				body.global_position = b.gate.lerp(b.mark, 0.39)
			else:
				_face(m, -b.forward)
				ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 125)
			t.check(hits.is_empty() and b.stage.is_empty() and b.last.via == "", "no bite behind protection")
			t.eq(b.last.result, "wall" if wall else "ward", "actual counter")
			if not wall:
				ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_one_surface_for_both_creatures_and_the_flash() -> void:
	var fx := Look.new()
	add_child(fx)
	for phase in ["run", "warn", "bite", "flash"]:
		fx.draw_beast(phase == "run", phase, 0.47, 0.17, Vector3.UP, Vector3.FORWARD, Vector3.UP * 2,
			true, Vector3.BACK, Tuning.value("lab.gate_beast"))
		t.eq(fx.pen.get_surface_count(), 1, "one mesh for " + phase)
	fx.queue_free()
