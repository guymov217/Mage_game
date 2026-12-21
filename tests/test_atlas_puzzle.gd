extends "res://tests/duel_a_kit.gd"
## Actual glyphs through the recognizer, wand, projectile and persistent
## field executors. Exercise the moving multimeshes even under headless.
const Instruments := preload("res://scripts/creatures/atlas_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("rune_snake")
	var d := CreatureDirector.open(self, idx, true, false, AcademySession.saved_look(), assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var m = d.mystery
	var art := Instruments.new()
	m.add_child(art)
	art.build(m.lift, m.targets)
	m._art = art
	await frames(18)
	return d


func _cast(d: CreatureDirector, point: Vector3, symbol: String, form := "bolt") -> void:
	var camera := d.yard.magister
	var sight := point - camera.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if d.wizard.wand_side() == "L" else 1.0)
	var horizontal := Vector2(sight.x, sight.z).length()
	camera.yaw = atan2(sight.x, sight.z) + asin(side / horizontal)
	camera.pitch = atan2(sight.y, sqrt(horizontal * horizontal - side * side))
	camera.place(0.0)
	d.caster._on_released(stroke(symbol, form, 0.31, 0.15, 7181), point)
	if d.yard.caster.charged():
		d.caster.fire(d.caster.aim_at())


func test_type_follows_the_real_bolt_target() -> void:
	var d := await _open("lift")
	var m = d.mystery
	t.check(d.yard.name == "AtlasHall" and d.active.is_empty(), "a quiet room in the atlas")
	_cast(d, m.BASE, "C")
	await frames(101)
	t.eq(m.phase, 0, "Telekinesis alone cannot free the letter")
	_cast(d, m.BASE, "omega")
	await frames(165)
	t.check(m.phase == 1 and m.focus().is_equal_approx(m.FLOATING), "Levitation raises the visible target and its area")
	t.check(m._art._letter.position.is_equal_approx(m.focus()), "graphics and physics agree")
	_cast(d, m.BASE, "C")
	await frames(101)
	t.eq(m.phase, 1, "the old socket is empty")
	_cast(d, m.focus(), "C")
	await frames(190)
	t.check(m.completed >= 0.0 and m.focus().is_equal_approx(m.SOCKET), "letter docks in its gilded frame")
	await frames(174)
	t.check(d.victory and m.lesson().is_empty(), "victory follows the animation")
	done(d.yard)
	await frames(2)


func test_order_and_floor_contact_of_the_seal() -> void:
	var d := await _open("seal")
	var m = d.mystery
	_cast(d, m.SEAL, "M", "rune")
	await frames(29)
	t.check(not d.projectiles._fields.is_empty(), "a real Fire Rune reached the floor")
	_cast(d, m.RIGHT, "barb")
	await frames(97)
	t.check(m.progress == [0,1] and m.focus() == m.LEFT, "either ribbon can be cut first")
	_cast(d, m.RIGHT, "barb")
	await frames(97)
	t.eq(m.phase, 0, "striking a cut ribbon twice cannot open the book")
	_cast(d, m.LEFT, "barb")
	await frames(120)
	t.check(m.phase == 1 and m.lesson().get("rune", false), "both cut, the earlier rune stays inert")
	t.check(not m._art._strips[0].visible and m._art._fx.light_count > 12, "the open compass glows")
	_cast(d, m.SEAL + Vector3.BACK * 1.84, "M", "rune")
	await frames(45)
	t.eq(m.completed, -1.0, "a Rune off the compass misses")
	_cast(d, m.SEAL, "M", "rune")
	await frames(170)
	t.check(m.completed >= 0.0 and m._art._covers[1].rotation.y > 2.0, "a fresh Fire Rune opens the covers")
	await frames(162)
	t.check(d.finished and d.victory, "unlocking the atlas completes the room")
	done(d.yard)
	await frames(2)
