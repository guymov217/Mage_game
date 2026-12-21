extends Node
## Offline-only Space lesson. Tests use the same recognition tail as the
## school picker, the normal Lab Bolt and the real solid sweep.
const Doors := preload("res://scripts/duel/school_portals.gd")
const Art := preload("res://scripts/duel/school_portal_art.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
	"round_s":120.0, "final_test_at_s":110.0, "school_symbols":["two_bars"]}
const A := Vector3(6, 0, 2.15)
const B := Vector3(6, 0,-2.65)
var t


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("two_bars").normalized() * box.size.length() * 0.65, 10)
		return out


func _shot(m: DuelMatch, target: Vector3, axis: Vector3, shortcut := false) -> void:
	var caster: Caster = m.casters[0]
	var symbols := ["two_bars", "two_bars"] if shortcut else ["two_bars"]
	var stroke := Pen.new(12).draw({"symbols":symbols, "ending":"bolt", "noise":0.0,
			"size":0.23, "speed":1.2, "comma_s":0.55, "events":true})
	var read := caster.recognizer.recognize(stroke, caster.read_opts())
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var ev := CastEvent.new()
	ev.caster = m.wizard(0)
	ev.slot = 0
	ev.spec = Grammar.compose(read, ctx)
	t.check(ev.spec.subject == "space" and ev.spec.form == "bolt" and ev.spec.mana_cost > 0, "recognised school and cost")
	ev.lock_point = target
	ev.tip = target + Vector3.UP * 1.06 - axis * 0.76
	ev.aim_dir = ev.tip.direction_to(target)
	(m.court.get_node("DuelSpells") as DuelSpells).execute(ev)
	await Kit.steps(self, 32)


func _room() -> DuelMatch:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "two-seat local fight")
	await Kit.steps(self, 47)
	return m


func _link(m: DuelMatch) -> Doors:
	var lab = m.court.get_node("PartyMagic").lab
	await _shot(m, A, Vector3.FORWARD)
	if not t.check(lab.portals != null and lab.portals.gates.size() == 1, "first floor hit marks one gate"):
		return null
	await _shot(m, B, Vector3.RIGHT)
	if not t.check(lab.portals.gates.size() == 2, "second floor hit links the two"):
		return null
	return lab.portals


func test_turn_in_both_directions_and_reject_rim() -> void:
	var doors := [{"at":A,"n":Vector3.BACK},{"at":B,"n":Vector3.RIGHT}]
	var start := A + Vector3(0.17, 1.17, 0.43)
	var v := Vector3(0.0, 1.2, -18.0)
	var cut := Doors.trace(doors, start, v * 0.04, Vector2(0.17,0.38))
	t.check(not cut.is_empty(), "the segment crosses the threshold")
	var out: Vector3 = cut.rotation * v
	t.check(out.is_equal_approx(Vector3(18,1.2,0)) and is_equal_approx(v.length(), out.length()), "turn 90 degrees without gaining energy")
	var back := Doors.trace(doors, cut.exit + Vector3.RIGHT * 0.4, Vector3.LEFT, Vector2.ONE * 0.23)
	t.check(back.slot == 1 and (back.rotation * -out).is_equal_approx(-v), "reverse is the inverse")
	t.check(Doors.trace(doors, start, Vector3.RIGHT, Vector2.ZERO).is_empty(), "parallel travel does not trigger")
	t.check(Doors.trace(doors, start, Vector3.FORWARD, Vector2(1.15,0.25)).is_empty(), "too wide")
	t.check(Doors.trace(doors, start, Vector3.FORWARD, Vector2(0.25,1.8)).is_empty(), "too tall")
	var frame := Art.new()
	add_child(frame)
	frame.build(A, Vector3.BACK, Doors.WIDTH, Doors.HEIGHT, 0)
	frame.pose(0.5, false, 5.0)
	t.check(frame._sparks.light_count > 90, "visible unlinked bars")
	frame.pulse(true)
	frame.pose(0.63, true, 1.0)
	t.check(frame._sparks.light_count > 120, "linked threshold and blocked pulse")
	frame.free()


func test_link_swept_bolt_block_and_arcane() -> void:
	var m := await _room()
	var portals := await _link(m)
	if portals == null:
		await Kit.close(self, m)
		return
	var sp := m.court.solid
	var entry: Vector3 = portals.gates[0].at + Vector3(0, 1.35, 0.48)
	var exit: Vector3 = portals.gates[1].at
	var shot := sp.spawn({"pos":entry, "vel":Vector3.FORWARD * 24.0, "form":"bolt", "school":"fire",
			"cast":790, "mass_kg":0.2, "g":0.0, "draw_fly":false})
	await Kit.steps(self, 6)
	t.check(shot.vel.x > 23.9 and shot.pos.distance_to(exit + Vector3.UP * 1.35) < 1.32, "a fire shot bends around cover")
	t.check(portals.passed == 1 and shot.hits == 0 and sp.of_cast(790).size() == 1, "same projectile and hit budget")
	t.check(portals.cross_piece(shot, Vector3.LEFT * 3.0).is_empty(), "shot cannot loop into the entrance")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 2.48, 1.68)
	shape.shape = box
	wall.add_child(shape)
	wall.position = exit + Vector3(0.07, 1.25, 0)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	await Kit.steps(self, 3)
	var second := sp.spawn({"pos":entry, "vel":Vector3.FORWARD * 24.0, "form":"bolt", "school":"air",
			"cast":791, "mass_kg":0.2, "g":0.0, "draw_fly":false})
	await Kit.steps(self, 6)
	t.check(portals.denied > 0 and second.pos.z > 0.0 and not second.has_meta(&"space_crossed"), "new cover keeps the bolt local")
	sp.spawn({"pos":entry, "vel":Vector3.FORWARD * 24.0, "form":"bolt", "school":"arcane",
			"cast":792, "mass_kg":0.2, "g":0.0, "draw_fly":false})
	await Kit.steps(self, 6)
	t.check(portals.gates.is_empty() and not sp.blade_walls.has(portals), "Arcane unlinks and unregisters")
	await Kit.close(self, m)


func test_barrel_turns_once_without_a_clone() -> void:
	var m := await _room()
	var portals := await _link(m)
	if portals == null:
		await Kit.close(self, m)
		return
	var barrel := Breakable.Piece.new()
	var hit := CollisionShape3D.new()
	var wood := CylinderShape3D.new()
	wood.height = 0.72
	wood.radius = 0.24
	hit.shape = wood
	barrel.add_child(hit)
	barrel.collision_layer = Breakable.LAYER_RUBBLE
	barrel.collision_mask = VoxelPart.LAYER_WORLD
	barrel.position = portals.gates[0].at + Vector3(0, 1.05, 0.36)
	barrel.gravity_scale = 0.0
	barrel.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	barrel.linear_damp = 0.0
	var identity := barrel.get_instance_id()
	m.court.add_child(barrel)
	Breakable.pieces.append(barrel)
	barrel.linear_velocity = Vector3.FORWARD * 6.0
	await Kit.steps(self, 14)
	t.check(portals.passed == 1 and barrel.linear_velocity.is_equal_approx(Vector3.RIGHT * 6.0), "rolling matter retains speed")
	t.check(barrel.get_instance_id() == identity and Breakable.pieces.count(barrel) == 1, "one marked body emerges")
	barrel.linear_velocity = Vector3.LEFT * 6.0
	await Kit.steps(self, 23)
	t.eq(portals.passed, 1, "no immediate return loop")
	await Kit.close(self, m)


func test_double_glyph_opens_around_player_then_expires() -> void:
	var m := await _room()
	var lab = m.court.get_node("PartyMagic").lab
	var f := m.wizard(0).f
	var old := f.torso.global_position
	await _shot(m, B, Vector3.FORWARD, true)
	if not t.check(lab.portals != null and lab.portals.gates.size() == 2, "double glyph opens both doors"):
		await Kit.close(self, m)
		return
	var portals: Doors = lab.portals
	t.check(f.torso.global_position.distance_to(old) < 0.38, "wind-up precedes the automatic passage")
	await Kit.steps(self, 72)
	t.check(portals.passed == 1 and f.torso.global_position.z < B.z, "the live wizard emerges beyond the far door")
	t.check(f.alive and f.torso.linear_velocity.length() < 4.0, "no extra impulse")
	portals._until = m.clock + 0.02
	await Kit.steps(self, 5)
	t.check(portals.gates.is_empty() and not portals.is_physics_processing(), "expiration removes the hook and idle work")
	await Kit.close(self, m)


func test_lake_gates_fail_when_the_ice_under_a_jamb_thaws() -> void:
	var options := LAB.duplicate()
	options.arena = "lake"
	var m := Kit.start(self, options)
	t.check(await Kit.fight(self, m), "lake fight")
	await Kit.steps(self, 47)
	var first := Vector3(-1.65, 0.0, 0.45)
	var second := Vector3(2.48, 0.0, 0.45)
	await _shot(m, first, Vector3.RIGHT)
	await _shot(m, second, Vector3.RIGHT)
	var portals: Doors = m.court.get_node("PartyMagic").lab.portals
	if t.check(portals != null and portals.gates.size() == 2, "a pair on two real floes"):
		var ice = m.court.get_node("LakeIce")
		var at: Vector3 = portals.gates[0].at
		var cell: Vector2i = ice.cell_at(at + Vector3.FORWARD * Doors.WIDTH)
		t.check(ice.melt(cell), "one jamb loses support")
		await Kit.steps(self, 3)
		t.check(portals.gates.is_empty() and portals not in m.court.solid.blade_walls, "the whole pair closes")
		t.check(not portals.mark(at, Vector3.RIGHT, false, m.wizard(0).f), "water cannot support the jamb")
		t.check(ice.freeze(cell), "refreeze")
		await Kit.steps(self, 3)
		t.check(portals.mark(at, Vector3.RIGHT, false, m.wizard(0).f), "a new first gate can stand here")
	await Kit.close(self, m)
