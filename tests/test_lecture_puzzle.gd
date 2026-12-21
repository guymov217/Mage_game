extends "res://tests/duel_a_kit.gd"
## Real moving graphics and real locked Bolt contacts, including a comma.
const Instruments := preload("res://scripts/creatures/lecture_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("living_bell" if assignment=="pipes" else "forgotten_lecturer")
	var d := CreatureDirector.open(self,idx,true,false,AcademySession.saved_look(),assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var m = d.mystery
	var art := Instruments.new()
	m.add_child(art)
	art.build(m.pipes,m.targets)
	m._art = art
	await frames(18)
	return d


func _bolt(d: CreatureDirector, point: Vector3, symbols: Array) -> void:
	# Wrong casts consume mana too. Refill with the Ward down, as in play.
	for i in 820:
		if d.caster.pool.mana >= 44.0:
			break
		await get_tree().physics_frame
	t.check(d.caster.pool.mana >= 44.0,"puzzles allow mana recovery after a mistake")
	var camera := d.yard.magister
	var sight := point - camera.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if d.wizard.wand_side() == "L" else 1.0)
	var horizontal := Vector2(sight.x,sight.z).length()
	camera.yaw = atan2(sight.x,sight.z) + asin(side/horizontal)
	camera.pitch = atan2(sight.y,sqrt(horizontal*horizontal-side*side))
	camera.place(0.0)
	var st := StrokeSynth.new(7181).draw({"symbols":symbols,"ending":"bolt","events":true,
		"noise":0.15,"size":0.31,"hz":120,"screen":get_viewport().get_visible_rect().size})
	d.caster._on_released(st,point)
	if d.yard.caster.charged():
		d.caster.fire(d.caster.aim_at())
		var spell: SpellSpec = d.caster.events.back().spec
		t.eq(spell.form,"bolt","the lesson tests the requested impact for "+str(symbols))
	await frames(119)


func test_sound_wakes_the_instrument_before_freezing() -> void:
	var d := await _open("pipes")
	var m = d.mystery
	t.check(d.yard.name=="LectureHall" and d.active.is_empty(),"a safe rehearsal")
	await _bolt(d,m.BALL,["triangle"])
	t.eq(m.phase,0,"the mute organ comes first")
	await _bolt(d,m.ORGAN,["three_arcs"])
	t.check(m.focus()==m.BALL and m.phase==1,"a Sound Bolt sets the ball in motion")
	await _bolt(d,m.BALL,["square"])
	t.eq(m.phase,1,"unfrozen brass does not break")
	await _bolt(d,m.BALL,["triangle"])
	t.check(m.phase==2 and m._art._rime.visible,"ice grips the ball")
	await _bolt(d,m.BALL,["square"])
	t.check(not m._art._ball.visible and m.completed>=0 and not d.finished,"the frozen striker shatters")
	await frames(287)
	t.check(d.victory and m.lesson().is_empty(),"the practice organ falls silent")
	done(d.yard)
	await frames(2)


func test_water_before_earth_as_one_spell() -> void:
	var d := await _open("quill")
	var m = d.mystery
	await _bolt(d,m.QUILL,["T"])
	t.check(m.phase==1 and m.focus()==m.SCORE and m.lesson().get("combo",false),"Animation wakes the quill")
	await _bolt(d,m.SCORE,["wave"])
	await _bolt(d,m.SCORE,["square"])
	t.eq(m.phase,1,"separate Bolts do not complete the score")
	await _bolt(d,m.SCORE,["square","wave"])
	t.eq(m.phase,1,"a reversed phrase cannot count")
	await _bolt(d,m.SCORE,["wave","square"])
	t.check(m.completed>=0 and m._art._bird.visible and not d.finished,"a single ordered spell releases the paper owl")
	await frames(286)
	t.check(d.victory and m._art._wings.size()==2,"the page comes to life")
	done(d.yard)
	await frames(2)
