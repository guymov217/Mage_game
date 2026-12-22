extends "res://tests/duel_a_kit.gd"
## Real lab drawings, mana, swept pieces, court steam and cover.
const Kit := preload("res://tests/duel_c_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Wire := preload("res://scripts/duel/shadow_wire.gd")
const LAND := Vector3(6.95, 0.0, -1.5)


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("crescent").normalized() * box.size.length() * 0.65, 10)
		return out


func _room() -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["Z", "crescent"]})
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
	return t.check(Wire.eligible(m, ev) and ev.mana_before > ev.mana_after, "paid once from caster")


func _hits(m: DuelMatch) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(_ev, f, _part, _res): hits.append(f.slot))
	return hits


func test_direct_body_gets_only_one_contact_in_either_order() -> void:
	for forward in [true, false]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		if await _draw(m, ["Z", "crescent"] if forward else ["crescent", "Z"]):
			var hits := _hits(m)
			t.check(m.casters[0].fire({"point":f.torso.global_position}), "released")
			await Kit.steps(self, 52)
			var w := lab.wire
			if t.check(w != null and not w.last.is_empty(), "ordered effect"):
				t.eq(hits, [1], "one swept blow, no new hit and no self hit")
				t.check(lab.contact.pending.is_empty() and lab.contact.last.is_empty(), "no generic reply")
				t.check(not lab.ready_at.has(0) and lab.mirrors.is_empty(), "no self CC or blind")
				if forward:
					t.check(w.last.via == "direct" and w.spent and w.line.size() > 2, "spent conductor")
					t.check(w.last.impulse.length() <= float(lab.cfg.dv_mps) + 0.0001, "bounded kick")
				else:
					t.check(w.last.via == "limp" and w.last.seconds <= float(lab.cfg.echo_s) and w.line.is_empty(),
						"short brake in clear air, no line")
		await Kit.close(self, m)


func test_cross_once_then_expire_and_ward_intercepts_the_release() -> void:
	for ward in [false, true]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		if await _draw(m, ["Z", "crescent"]):
			var hits := _hits(m)
			var ci: CasterInput = m.inputs[1]
			if ward:
				ci.press(1 - ci.wand_hand())
				await Kit.steps(self, 3)
			m.casters[0].fire({"point":f.torso.global_position if ward else LAND})
			await Kit.steps(self, 65)
			var w := lab.wire
			if ward:
				t.check(lab.last_body.ward_hit and w != null and w.line.is_empty() and w.last.is_empty(), "no line behind Ward")
				ci.unpress(1 - ci.wand_hand())
			elif t.check(w != null and w.line.size() > 3 and not w.spent, "miss leaves live physical path"):
				t.check(w.last.is_empty() and m.court.matter.clouds.is_empty(), "no blind and no automatic splash")
				var pt := w.line[roundi(float(w.line.size()) * 0.45)]
				f.teleport(Vector3(pt.x, 0.0, pt.z), true)
				await Kit.steps(self, 12)
				t.check(w.spent and w.last.get("via") == "cross" and hits.is_empty(), "entry costs one jolt, zero hits")
				t.check(not lab.ready_at.has(0), "owner cannot trip own thread")
				await Kit.steps(self, ceili(float(w.cfg.life_s) * Engine.physics_ticks_per_second) + 1)
				t.check(w.line.is_empty() and hits.is_empty() and w.flights.is_empty(), "timeout without repeated damage")
		await Kit.close(self, m)


func _wall(m: DuelMatch) -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.10, 2.8, 2.3)
	shape.shape = slab
	block.add_child(shape)
	block.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(block)
	block.global_position = Vector3(6.47, 1.4, -1.5)


func test_only_shared_real_steam_conducts_and_stone_stops_it() -> void:
	for mode in ["steam", "wet", "stone"]:
		var m := await _room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var f := m.wizard(1).f
		if mode == "stone":
			_wall(m)
		if await _draw(m, ["crescent", "Z"]):
			var hits := _hits(m)
			var matter := m.court.matter
			if mode != "wet":
				matter.surface._cloud(matter, 303, (LAND + f.torso.global_position) * 0.5)
			else:
				matter.wet_part(f.torso, 1.0)
			m.casters[0].fire({"point":LAND})
			await Kit.steps(self, 65)
			var w := lab.wire
			if t.check(w != null and lab.last_body.contacts > 0, "ground contact"):
				t.check(hits.is_empty() and w.line.is_empty() and not lab.ready_at.has(0), "no extra blow or thread")
				if mode == "steam":
					t.check(w.last.get("via") == "cloud" and matter.read(f.torso).charge > 0.0, "real steam link")
				else:
					t.check(w.last.is_empty() and not lab.ready_at.has(1), "no link through " + mode)
		await Kit.close(self, m)


func test_only_a_new_paid_lightning_cast_can_reuse_a_grounded_wire() -> void:
	var m := await _room()
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var cs: Caster = m.casters[0]
	if await _draw(m, ["Z", "crescent"]):
		var hits := _hits(m)
		cs.fire({"point":LAND})
		await Kit.steps(self, 65)
		var w := lab.wire
		if t.check(w != null and w.line.size() > 3 and not w.spent, "unspent thread"):
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 3)
			var pt := w.line[roundi(float(w.line.size()) * 0.45)]
			f.teleport(Vector3(pt.x, 0.0, pt.z), true)
			await Kit.steps(self, 12)
			ci.unpress(1 - ci.wand_hand())
			await Kit.steps(self, 4)
			t.check(w.spent and w.last.is_empty() and not lab.ready_at.has(1), "Ward spends the crossing, no delayed jolt")
			var path := Pen.new(12).draw({"symbol":"Z", "ending":"bolt", "noise":0.0, "size":0.23,
				"speed":1.2, "events":true})
			await draw(m.court, path)
			if t.check(cs.charge != null and Wire.paid(m, cs.last_event) and cs.last_event.spec.payload == "", "new paid single"):
				t.check(not w._crossing().is_empty() and w.last.is_empty(), "still touching, no free second reaction")
				t.check(cs.fire({"point":Vector3(pt.x + 1.45, 0.0, pt.z)}), "aim beside the conductor")
				await Kit.steps(self, 60)
				t.check(w.last.get("via") == "link" and w.line.is_empty() and hits.is_empty(), "one link replaces the wet splash")
	await Kit.close(self, m)
