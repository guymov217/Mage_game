extends "res://tests/duel_a_kit.gd"
## Actual glyphs through the recognizer, wand, projectile and persistent
## field executors. Exercise the moving multimeshes even under headless.
const Instruments := preload("res://scripts/creatures/ink_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("mana_leech" if assignment == "bones" else "lantern_eater")
	var d := CreatureDirector.open(self, idx, true, false, AcademySession.saved_look(), assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var m = d.mystery
	var art := Instruments.new()
	m.add_child(art)
	art.build(m.bones, m.targets)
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


func test_bird_needs_two_spells_in_order() -> void:
	var d := await _open("bones")
	var m = d.mystery
	t.check(d.yard.name == "InkVault" and d.active.is_empty(), "the nest occupies a quiet vault")
	_cast(d, m.focus(), "heart")
	await frames(112)
	t.eq(m.phase, 0, "life alone cannot animate the skeleton")
	_cast(d, m.focus(), "star")
	await frames(170)
	t.check(m.phase == 1 and m.focus().y > 1.8, "a real necromancy shot assembles the bones")
	t.check(m._art._bird.position.is_equal_approx(m.focus()) and not m._art._chest.visible, "the ribcage follows the swept target")
	_cast(d, m.focus(), "heart")
	await frames(166)
	t.check(m.completed >= 0 and m._art._chest.visible and m._art._feathers[0].visible, "a life shot grows plumage")
	await frames(220)
	t.check(d.victory and m.focus().x > 4.5 and m.lesson().is_empty(), "the bird flies free before the panel")
	done(d.yard)
	await frames(2)


func test_sluice_needs_a_physical_column_and_a_bloom() -> void:
	var d := await _open("sluice")
	var m = d.mystery
	_cast(d, m.LOTUS, "heart")
	await frames(112)
	t.eq(m.phase, 0, "the dry lotus stays dormant")
	_cast(d, m.SEAL + Vector3.FORWARD * 2.11, "square", "raise")
	await frames(164)
	t.check(m.phase == 0 and not d.projectiles._fields.is_empty(), "a real raised pillar off the plate cannot help")
	_cast(d, m.SEAL, "square", "raise")
	await frames(24)
	t.eq(m.phase, 0, "the initial cast cannot skip the physical rise")
	await frames(168)
	t.check(m.phase == 1 and m.focus() == m.LOTUS and m._art._gate.position.y > 1.5, "raised stone opens the sluice and reveals the next goal")
	_cast(d, m.LOTUS, "heart")
	await frames(255)
	t.check(m.completed >= 0 and m._art._pool.position.y < 0.18 and not d.finished, "the lotus drains the ink before victory")
	await frames(151)
	t.check(d.finished and d.victory, "the vault is drained")
	done(d.yard)
	await frames(2)
