extends "res://tests/duel_a_kit.gd"
## Actual glyphs through the recognizer, wand, projectile and persistent
## field executors. Exercise the moving multimeshes even under headless.
const Instruments := preload("res://scripts/creatures/moth_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("glyph_moth" if assignment == "eyes" else "moth_mother")
	var d := CreatureDirector.open(self, idx, true, false, AcademySession.saved_look(), assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var m = d.mystery
	var art := Instruments.new()
	m.add_child(art)
	art.build(m.eyes, m.targets)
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


func test_sleeping_eye_reads_the_moth_not_the_nearest_lamp() -> void:
	var d := await _open("eyes")
	var m = d.mystery
	t.check(d.yard.name == "MothHall" and d.active.is_empty(), "a lesson in the reading hall")
	_cast(d, m.LAMP_M, "crescent")
	await frames(108)
	t.eq(m.phase, 0, "a lamp cannot start the sequence")
	_cast(d, m.EYE, "eye")
	await frames(134)
	t.check(m.phase == 1 and m.selected > 0 and m._art._guide.visible, "a Psychic Bolt opens the iris and calls the guide")
	var first: int = m.selected
	_cast(d, m.targets[1 + first % 3], "crescent")
	await frames(102)
	t.check(m.phase == 1 and m.selected == first, "a shot at the wrong lamp leaves the guide in place")
	_cast(d, m.focus(), "crescent")
	await frames(130)
	t.check(m.phase == 2 and m.selected != first and not m._art._core[first-1].visible, "a Shadow Bolt darkens the marked lamp")
	_cast(d, m.focus(), "crescent")
	await frames(126)
	t.check(m.completed >= 0.0 and not d.finished and m.progress.count(1) == 3, "the eye and two different lamps count once each")
	await frames(284)
	t.check(d.victory and m.lesson().is_empty(), "the moth returns to the eye")
	done(d.yard)
	await frames(2)


func _carry(d: CreatureDirector, destination: Vector3) -> void:
	# Move through CasterInput on foot. Stop short of the stone plinth so
	# the sleeve, not a collision with the basket, transfers the flame.
	var input := d.yard.caster
	var cam := d.yard.magister
	input.human = false
	for i in 407:
		var delta := destination - Vector3.RIGHT * 0.84 - d.player()
		delta.y = 0.0
		if delta.length() < 0.14:
			break
		var dir := delta.normalized()
		input.move_axis = Vector2(dir.dot(cam.flat_right()), dir.dot(cam.flat_forward()))
		await get_tree().physics_frame
	input.move_axis = Vector2.ZERO
	await frames(48)


func _mantle(d: CreatureDirector) -> void:
	# Same seed and returned hook as the duel's mantle regression.
	d.caster._on_released(stroke("M", "imbue", 0.25, 0.12), d.player())
	await frames(54)
	t.check(not d.yard.caster.charged() and d.last_cast != null and d.last_cast.spec.form == "imbue", "a hook coats the wearer on release")


func test_light_both_braziers_by_carrying_the_real_mantle() -> void:
	var d := await _open("loom")
	var m = d.mystery
	_cast(d, m.FIRE_R, "M")
	await frames(116)
	await _mantle(d)
	t.check(m.phase == 0 and m._mantle.is_finite(), "neither a distant Bolt nor a remote Imbue lights a brazier")
	await _carry(d, m.FIRE_R)
	t.check(m.phase == 1 and m.focus() == m.FIRE_L, "right first works")
	await _mantle(d)
	t.eq(m.progress, [0,1], "a new mantle does not count the same cup twice")
	await _carry(d, m.FIRE_L)
	t.check(m.completed >= 0 and m.progress == [1,1], "another approach, another live flame")
	await frames(204)
	t.check(m._art._cloth.scale.y > 0.94 and m._art._guide.visible, "the embroidered moth separates from the loom")
	await frames(158)
	t.check(d.finished and d.victory, "the loom releases the moth")
	done(d.yard)
	await frames(2)


func test_the_illustrated_hook_equips_real_fire_in_the_loom() -> void:
	const Coach := preload("res://scripts/creatures/trial_view.gd")
	var d := await _open("loom")
	var line := Coach.icon_line(GlyphShapes.build(d.glyph("fire")))
	var end := Coach.mantle_nib(line,Coach.M_END)
	t.eq(end,line[-1],"the pause starts at the lower-right corner")
	t.eq(Coach.mantle_nib(line,Coach.M_LIFT),end,"the mouse stays still for the entire stop")
	t.check(is_equal_approx(Coach.M_LIFT-Coach.M_END,0.20) and Coach.M_PAUSE<Tuning.f("casting.comma_pause_s"),"shorter than a comma")
	t.check(Coach.mantle_span(line)>0.0 and Coach.mantle_span(line.slice(0,floori(line.size()*0.55)))==0.0,"live guide waits for both peaks")
	var top := Coach.mantle_nib(line,Coach.M_LIFT+0.20)
	var tip := Coach.mantle_nib(line,Coach.M_RELEASE)
	t.check(top.y<end.y and top.x>end.x and tip.y>end.y,"the hook bends right then passes the base of M")
	t.check(tip.is_equal_approx(Coach._hook_point(end,Coach.mantle_span(line),0.45)),"the player's guide matches the illustrated hook")
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var start := pen.pen
	var span := get_viewport().get_visible_rect().size.y*0.22/42.0
	while pen.drawing and pen.stroke_time() < Coach.M_RELEASE:
		await get_tree().physics_frame
		if pen.drawing:
			var point := start + (Coach.mantle_nib(line,pen.stroke_time())-line[0])*span
			if not point.is_equal_approx(pen.pen):
				pen.pen_to(point)   # a still mouse produces no motion packets
	pen.release()
	await frames(36)
	t.check(d.last_cast != null and d.last_cast.spec.subject=="fire" and d.last_cast.spec.form=="imbue" and not pen.charged(),"shown shape makes a Fire Mantle on release")
	t.check(d.last_cast!=null and d.last_cast.spec.payload=="" and d.mystery._mantle.is_finite(),"one school attached to the wearer, no Snare")
	await _carry(d,d.mystery.FIRE_L)
	t.eq(d.mystery.phase,1,"the illustrated motion lights a real brazier")
	done(d.yard)
	await frames(2)
