extends "res://tests/duel_a_kit.gd"
## Draw both orders through the same local caster. Observe the real floor, feet and hit queue.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Tides := preload("res://scripts/duel/school_tides.gd")
const Surf := preload("res://scripts/duel/school_tide_art.gd")
const LAND := Vector3(7.18, 0.0, -1.5)


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("anchor").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["wave", "anchor"]})
	t.check(await Kit.fight(self, m), "lab open")
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.wizard(1).f.teleport(Vector3(6, 0, -1.5), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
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
	return t.check(Tides.matches(ev) and ev.mana_before > ev.mana_after, "paid once from caster")


func _hits(m: DuelMatch) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(_ev, f, _part, _res): hits.append(f.slot))
	return hits


func test_paid_orders_push_across_and_in_or_straight_out() -> void:
	for drop in [false, true]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		var board := m.court.add_wood_screen(LAND + Vector3.FORWARD * 1.55, 0.0)
		if await _draw(m, ["anchor", "wave"] if drop else ["wave", "anchor"]):
			var hits := _hits(m)
			var start := f.torso.global_position
			var grip := float(f.mods.accel)
			t.check(m.casters[0].fire({"point":LAND}), "paid ground release")
			var tide := lab.tide
			if not t.check(tide != null, "ordered lab pair"):
				await Kit.close(self, m)
				continue
			if drop:
				await Kit.steps(self, 51)
				t.check(tide.stage == "mark" and tide.jet == null and tide.last.via == "", "readable warning")
				m.court.matter.contact_prop(board, board.global_position + Vector3.UP * 0.25, "fire")
				t.check(m.court.matter.prop_state(board).burning, "low timber alight ahead of the wave")
			await Kit.steps(self, 115)
			var r := tide.last
			var first: Vector3 = r.first
			var turn: Vector3 = r.turn
			var moved := (f.torso.global_position - start).slide(Vector3.UP)
			print("   tide ", r, " motion ", moved)
			t.check(hits.is_empty() and lab.contact.last.is_empty(), "floor cast earns no damage or generic follow-up")
			t.check(not lab.ready_at.has(0) and not RuneTrap.claim_control(f, 0.15), "one CC ticket, no self-control")
			t.check(r.spent > 0.0 and r.spent <= r.budget + 0.0001 and moved.length() > 0.20, "bounded physical motion")
			t.check(is_equal_approx(float(f.mods.accel), grip), "grip restored even before the puddle drains")
			if drop:
				t.check(r.via == "wave" and first.x < -0.1 and turn.is_zero_approx(), "breaker shoves out once at the boots")
				t.check(r.quenched == 1 and not m.court.matter.prop_state(board).burning, "front put out actual fire")
			else:
				t.check(r.via == "swirl" and first.z < -0.1 and turn.x > 0.02, "tangent then inward")
			await Kit.steps(self, 190)
			t.check(tide.stage.is_empty() and r.result == "drained" and tide.turning == 0.0, "water drains")
		await Kit.close(self, m)


func test_deluge_has_one_vertical_body_or_an_avoidable_miss() -> void:
	for mode in ["slam", "roof", "jump"]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		if await _draw(m, ["anchor", "wave"]):
			var hits := _hits(m)
			var target := LAND if mode == "jump" else f.torso.global_position
			t.check(m.casters[0].fire({"point":target}), "marked drop")
			var tide := lab.tide
			if not t.check(tide != null and tide.stage == "mark", "no instant horizontal shot"):
				await Kit.close(self, m)
				continue
			await Kit.steps(self, 55)
			if mode == "roof":
				var roof := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var slab := BoxShape3D.new()
				slab.size = Vector3(2.3, 0.10, 2.3)
				shape.shape = slab
				roof.add_child(shape)
				roof.collision_layer = VoxelPart.LAYER_WORLD
				m.court.add_child(roof)
				roof.global_position = tide.at + Vector3.UP * 2.42
			elif mode == "jump":
				await Kit.steps(self, 16)
				t.check(m.wizard(1).jump(), "real jump as water falls")
			await Kit.steps(self, 136)
			if mode == "slam":
				t.eq(hits, [1], "one swept vertical blow, no second ring hit")
				t.check(tide.spent and tide.last.via != "wave" and lab.last_body.school == "water", "wave excludes the direct victim")
			else:
				t.check(hits.is_empty() and tide.last.via.is_empty() and not lab.ready_at.has(1), "avoided by " + mode)
				if mode == "roof":
					t.check(tide.stage == "" and tide.last.result == "covered", "ceiling checked again after telegraph")
				else:
					t.check(tide.soaked and tide.stage == "field", "landing in the puddle wets boots without a late push")
		await Kit.close(self, m)


func test_surf_geometry_includes_both_field_shapes_and_the_airborne_globe() -> void:
	var fx := Surf.new()
	add_child(fx)
	var cfg: Dictionary = Tuning.value("lab.tides")
	for row in [[false, "field"], [true, "mark"], [true, "flight"], [true, "field"]]:
		fx.paint(row[0], row[1], 0.25, 1.8, 2.75, cfg)
		t.eq(fx.pen.get_surface_count(), 1, "one surface for " + str(row))
	fx.queue_free()
