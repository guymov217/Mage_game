extends "res://tests/duel_a_kit.gd"
## StrokeSynth -> real recognizer -> charged wand -> swept bolt/beam.
const Instruments := preload("res://scripts/creatures/observatory_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("mirror_shard")
	var d := CreatureDirector.open(self, idx, true, false, AcademySession.saved_look(), assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	await frames(18)
	return d


func _aim(d: CreatureDirector, point: Vector3) -> void:
	var camera := d.yard.magister
	var sight := point - camera.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if d.wizard.wand_side() == "L" else 1.0)
	var horizontal := Vector2(sight.x, sight.z).length()
	camera.yaw = atan2(sight.x, sight.z) + asin(side / horizontal)
	camera.pitch = atan2(sight.y, sqrt(horizontal * horizontal - side * side))
	camera.place(0.0)


func _fire(d: CreatureDirector, point: Vector3, symbols: Array, form: String) -> void:
	_aim(d, point)
	var sample := StrokeSynth.new(7181).draw({"symbols": symbols, "ending": form, "noise": 0.15,
			"size": 0.31, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	d.caster._on_released(sample, point)
	if d.yard.caster.charged():
		d.caster.fire({"point": point, "normal": Vector3.UP})


func test_ice_before_lightning_and_the_payoff() -> void:
	var d := await _open("frost")
	var m = d.mystery
	t.check(d.yard.name == "Observatory" and m.frost and d.active.is_empty(), "observatory mechanism instead of a monster")
	_fire(d, m.FORK, ["Z"], "bolt")
	await frames(111)
	_fire(d, m.FOUNTAIN, ["M"], "bolt")
	await frames(111)
	t.eq(m.phase, 0, "touching the fork first and heating the fountain cannot start the clock")
	_fire(d, m.FOUNTAIN, ["triangle"], "bolt")
	await frames(111)
	t.check(m.phase == 1 and m.focus() == m.FORK, "a real Ice Bolt freezes the jets")
	_fire(d, m.FORK, ["Z"], "bolt")
	await frames(111)
	t.check(m.completed >= 0 and not d.finished and m.lesson().is_empty(), "power reaches the clock before the victory panel")
	await frames(230)
	t.check(d.victory, "the dial completes")
	done(d.yard)
	await frames(2)


func test_lens_beams_require_time_then_steam_needs_two_glyphs() -> void:
	var d := await _open("prism")
	var m = d.mystery
	_fire(d, m.LENS_L, ["Z"], "bolt")
	await frames(111)
	t.eq(m.progress, [0, 0], "one Lightning Bolt cannot replace a Beam")
	_fire(d, m.LENS_L, ["Z"], "beam")
	await frames(23)
	t.check(m.progress[0] == 1 and m.phase == 0, "first charge lights just one socket")
	await frames(78)
	t.eq(m.phase, 1, "aligned first lens keeps its charge")
	_aim(d, m.LENS_R)
	await frames(176)
	t.check(m.phase == 2 and m.lesson().get("combo", false), "same live beam swings across the two lenses")
	_fire(d, m.JAR, ["M"], "bolt")
	await frames(110)
	_fire(d, m.JAR, ["wave"], "bolt")
	await frames(110)
	t.eq(m.completed, -1.0, "separate fire and water shots cannot crack the jar")
	_fire(d, m.JAR, ["M", "wave"], "bolt")
	await frames(350)
	t.check(d.finished and d.victory, "a real two-glyph Steam Bolt opens the seal")
	done(d.yard)
	await frames(2)


func test_apparatus_shows_every_animation_on_the_trial_clock() -> void:
	for task in ["frost", "prism"]:
		var d := await _open(task)
		var m = d.mystery
		var art := Instruments.new()
		m.add_child(art)
		art.build(m.frost, m.targets)
		for phase in m.targets.size() + 1:
			var completed := float(phase) if phase == m.targets.size() else -1.0
			var pulses: Array[int] = [mini(phase * 2, 3), clampi(phase * 2 - 2, 0, 3)]
			art.pose(phase + 0.87, phase, pulses, float(phase), completed)
			t.check(art._fx.count > 38 and art._fx.light_count > 3, "visible voxel effects for " + task)
		done(d.yard)
		await frames(2)
