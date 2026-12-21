extends Node
## Offline School Lab. One real two-crescent sweep for the dispatch boundary,
## then controlled samples at exact points for visibility, expiry and counters.
const Perception := preload("res://scripts/duel/double_perception.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const MIDPOINT := Vector3(6, 0, 0.75)
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
	"round_s":120.0, "final_test_at_s":110.0, "school_symbols":["crescent", "crescent"]}
var t


class Pen extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Picker.flick("crescent").normalized() * box.size.length() * 0.65, 10)
		return out


func _room(half_gap := 2.25) -> DuelMatch:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "offline lab entered")
	m.wizard(0).f.teleport(MIDPOINT + Vector3.BACK * half_gap, true)
	m.wizard(1).f.teleport(MIDPOINT + Vector3.FORWARD * half_gap, true)
	await Kit.steps(self, 47)
	return m


func _mount(lab) -> Perception:
	if lab.perception == null:
		lab.perception = Perception.new()
		lab.add_child(lab.perception)
	return lab.perception


func _sample(f: Fighter) -> Dictionary:
	var p := f.torso.global_position
	return {"slot":0, "pos":p, "head":p + Vector3.UP * 0.33, "arm":p + Vector3.RIGHT * 0.27,
		"vel":Vector3.RIGHT, "orb":{"tip":p + Vector3.FORWARD}, "drawing":true,
		"colors":[Color.RED, Color.BLUE], "pair":"fire+water"}


func _wall(m: DuelMatch) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 4, 0.22)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = Vector3(6, 1.2, 0.2)
	return wall


func test_swept_shadow_hides_only_enemy_ink_and_single_light_counters_it() -> void:
	# The radius is measured from actual floor contact to each moving torso.
	# Leave room for both fighters to settle and for the sweep to travel.
	var m := await _room(1.45)
	var lab = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	var stroke := Pen.new(12).draw({"symbols":["crescent", "crescent"], "ending":"bolt", "noise":0.0,
		"size":0.23, "speed":1.2, "comma_s":0.55, "events":true})
	var read := cs.recognizer.recognize(stroke, cs.read_opts())
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var ev := CastEvent.new()
	ev.caster = m.wizard(0)
	ev.slot = 0
	ev.spec = Grammar.compose(read, ctx)
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form], ["shadow", "shadow", "bolt"], "real double crescent")
	ev.lock_point = MIDPOINT
	ev.tip = ev.lock_point + Vector3(0.74, 1.05, 0)
	ev.aim_dir = ev.tip.direction_to(ev.lock_point)
	(m.court.get_node("DuelSpells") as DuelSpells).execute(ev)
	await Kit.steps(self, 18)
	if not t.check(lab.perception != null and lab.perception.kind == "shadow", "first floor sweep raises a dome"):
		await Kit.close(self, m)
		return
	var a := m.wizard(0)
	var b := m.wizard(1)
	var at: Vector3 = lab.perception._origin
	for w: Wizard in [a, b]:
		var dist := at.distance_to(w.f.torso.global_position)
		t.check(dist < float(lab.cfg.radius_m), "seat %d inside dome at %.2f m" % [w.slot, dist])
	t.check(m.court.can_read_trace(a, a) and m.court.can_read_trace(b, b), "own ink remains readable")
	t.check(not m.court.can_read_trace(a, b) and not m.court.can_read_trace(b, a), "reciprocal veil")
	var state := _sample(a.f)
	var quiet: Dictionary = lab.perceived(state)
	t.check(quiet.pos == state.pos and quiet.orb == state.orb and not quiet.drawing and quiet.colors.is_empty() \
		and not quiet.has("pair") and state.drawing, "moving body and charged danger stay visible")
	lab._perception("light", a.f, b.f.torso.global_position, Vector3.RIGHT, 1.0)
	t.check(m.court.can_read_trace(a, b) and lab.perceived(state) == state, "single light reveals both")
	var deadline: float = lab.trick_after
	lab.perception.resolve(lab, "illusion", a.f, b.f, b.f.torso, b.f.torso.global_position, Vector3.FORWARD, 1.0, false)
	t.check(lab.perception.kind == "" and lab.trick_after == deadline, "cleansing cannot refund cooldown")
	await Kit.close(self, m)


func test_three_illusions_shift_one_observation_without_spawning_a_weapon() -> void:
	var m := await _room()
	var lab = m.court.get_node("PartyMagic").lab
	var cue := _mount(lab)
	var caster := m.wizard(0).f
	var foe := m.wizard(1).f
	var count := m.court.solid.pieces.size()
	var impulse := cue.resolve(lab, "illusion", caster, foe, foe.torso, foe.torso.global_position, Vector3.FORWARD, 1.0, false)
	t.check(impulse.is_zero_approx() and cue.echoes.size() == 3 and m.court.solid.pieces.size() == count, "three insubstantial copies")
	var state := _sample(caster)
	var copy: Dictionary = lab.perceived(state)
	t.check(copy.pos in cue.echoes and copy.pos != state.pos and copy.drawing and copy.orb.is_empty(), "visible moving trick with no real orb")
	t.check((copy.arm - copy.pos).is_equal_approx(state.arm - state.pos) and not state.orb.is_empty(), "arm depth follows the false body only")
	var light_at := foe.torso.global_position
	cue.resolve(lab, "light", caster, null, null, light_at, Vector3.FORWARD, 0.32, false)
	t.check(cue.kind == "light" and cue.echoes.is_empty() and lab.perceived(state) == state, "stage light clears all copies")
	await Kit.steps(self, 63)
	t.check(cue.kind == "" and not cue.is_physics_processing(), "no lingering field")
	await Kit.close(self, m)


func test_psychic_echo_countersteps_and_the_next_blow_breaks_it() -> void:
	var m := await _room()
	var lab = m.court.get_node("PartyMagic").lab
	var cue := _mount(lab)
	var caster := m.wizard(0).f
	var foe := m.wizard(1).f
	cue.resolve(lab, "psychic", caster, foe, foe.torso, foe.torso.global_position, Vector3.FORWARD, 1.0, true)
	var state := _sample(caster)
	var first: Dictionary = lab.perceived(state)
	caster.teleport(caster.torso.global_position + Vector3.RIGHT * 0.19)
	cue._project()
	var second: Dictionary = lab.perceived(_sample(caster))
	t.check(cue.echoes.size() == 1 and is_equal_approx(second.pos.x, first.pos.x - 0.19) \
		and second.vel == -state.vel and second.drawing, "counterstep follows real movement, copy preserves drawing")
	await Kit.steps(self, 4)
	foe.hit_taken.emit(foe, {"dmg":0.1, "part_name":"torso"})
	t.check(cue.kind == "" and cue.echoes.is_empty() and not foe.hit_taken.is_connected(cue._release), "following hit breaks the link")
	await Kit.close(self, m)


func test_cover_range_and_offline_authority_reject_unreachable_targets() -> void:
	var m := await _room()
	var lab = m.court.get_node("PartyMagic").lab
	var cue := _mount(lab)
	var caster := m.wizard(0).f
	var foe := m.wizard(1).f
	var p := foe.torso.global_position
	var wall := _wall(m)
	await Kit.steps(self, 3)
	cue.resolve(lab, "illusion", caster, null, null, Vector3(6, 1, 0.75), Vector3.FORWARD, 1.0, false)
	t.check(cue.kind == "", "solid wall blocks a nearby sweep")
	cue.resolve(lab, "psychic", caster, foe, foe.torso, p, Vector3.FORWARD, 1.0, false)
	t.check(cue.kind == "" and lab.trick_after < m.clock, "eye contact required")
	wall.free()
	await Kit.steps(self, 2)
	cue.resolve(lab, "illusion", caster, null, null, caster.torso.global_position, Vector3.FORWARD, 1.0, false)
	t.check(cue.kind == "", "the quartet must reach the intended opponent")
	m.opts.school_lab = false
	cue.resolve(lab, "psychic", caster, foe, foe.torso, p, Vector3.FORWARD, 1.0, false)
	t.check(cue.kind == "" and cue.perceived(_sample(caster)) == null, "ordinary duels pass through")
	m.opts.school_lab = true
	cue.resolve(lab, "psychic", caster, foe, foe.torso, foe.torso.global_position, Vector3.FORWARD, 1.0, false)
	t.check(cue.kind == "psychic", "open lane permits the trick")
	_wall(m)
	await Kit.steps(self, 9)
	t.check(cue.kind == "", "new cover severs the sightline")
	await Kit.close(self, m)


func test_true_depth_tableau_uses_one_mesh_for_the_whole_effect() -> void:
	var art := Perception.Tableau.new()
	add_child(art)
	art.prepare(Vector3.FORWARD)
	for id: String in Perception.SCHOOLS:
		art.begin_pose(Vector3.ZERO, 0.5, id)
		if id in ["psychic", "illusion"]:
			for i in (3 if id == "illusion" else 1):
				art.figure(Vector3(i, 1.1, 0), null, 0.4, i)
		else:
			art.field(0.4, 3.0, 0.0, id == "shadow")
			if id == "light":
				art.crown(Vector3.UP, 0.4)
		art.pen.surface_end()
		t.check(art.pen.get_surface_count() == 1 and art.stroke_count > 40 and art.stroke_count < 500 \
			and not art.material.no_depth_test and art.get_child_count() == 0, "world-space visual only " + id)
	art.free()
