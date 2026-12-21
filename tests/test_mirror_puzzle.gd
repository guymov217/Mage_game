extends "res://tests/duel_a_kit.gd"
## Real casts through the Academy recognizer and the projectile sweep.
const Instruments := preload("res://scripts/creatures/mirror_instruments.gd")


func _open(assignment: String) -> CreatureDirector:
	var idx := CreatureDirector.index_of("wandering_echo" if assignment == "pulse" else "alchemy_toad")
	var d := CreatureDirector.open(self,idx,true,false,AcademySession.saved_look(),assignment)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var m = d.mystery
	var art := Instruments.new()
	m.add_child(art)
	art.build(m.pulse,m.targets,m.PIVOT)
	m._art = art
	await frames(18)
	return d


func _bolt(d: CreatureDirector, point: Vector3, symbol: String) -> void:
	var camera := d.yard.magister
	var sight := point - camera.pivot() - Vector3.UP * Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m") * (-1.0 if d.wizard.wand_side() == "L" else 1.0)
	var horizontal := Vector2(sight.x, sight.z).length()
	camera.yaw = atan2(sight.x,sight.z) + asin(side / horizontal)
	camera.pitch = atan2(sight.y,sqrt(horizontal * horizontal - side * side))
	camera.place(0.0)
	d.caster._on_released(stroke(symbol,"bolt",0.31,0.15,7181),point)
	if d.yard.caster.charged():
		d.caster.fire(d.caster.aim_at())
	await frames(121)


func test_erase_both_images_before_spending_blood() -> void:
	var d := await _open("pulse")
	var m = d.mystery
	t.check(d.yard.name == "MirrorHall" and d.active.is_empty(), "the mirrors replace the echo")
	await _bolt(d,m.HEART,"infinity")
	t.eq(m.phase,0,"the live heart is not a reflection")
	await _bolt(d,m.GLASS_R,"infinity")
	t.check(m.phase == 1 and m.focus() == m.GLASS_L and not m._art._hearts[2].visible,"start on the right")
	await _bolt(d,m.GLASS_R,"infinity")
	t.eq(m.phase,1,"a broken reflection cannot count twice")
	await _bolt(d,m.GLASS_L,"infinity")
	t.check(m.phase == 2 and m.focus() == m.HEART and m._art._gates[0].position.z < -0.7,"both shutters retract")
	await _bolt(d,m.focus(),"drop")
	t.check(d.last_cast != null and d.last_cast.blood_debt > 0 and m.completed >= 0 and not d.finished,"the pulse costs actual blood")
	await frames(282)
	t.check(d.victory and m.lesson().is_empty(),"the heart awakens")
	done(d.yard)
	await frames(2)


func test_reverse_the_three_live_chimes() -> void:
	var d := await _open("chimes")
	var m = d.mystery
	var start: Vector3 = m.focus()
	await frames(45)
	t.check(m.focus().distance_to(start) > 0.17 and m._areas[0].position == m.focus(),"a moving physical target")
	await _bolt(d,m.targets[1],"hourglass")
	t.eq(m.phase,0,"time must strike the pendulum")
	await _bolt(d,m.focus(),"hourglass")
	if t.check(m.phase == 1 and m.order.size() == 3,"a Time Bolt records the last three notes"):
		t.eq(m._areas[0].collision_layer,0,"the spent pendulum cannot intercept a bell shot")
		var first: int = m.order[0]
		t.check(m.order[1] == 1 + posmod(first-2,3) and first == m.sounding,"play the last note first")
		await _bolt(d,m.targets[m.order[2]],"infinity")
		t.check(m.selected == first and m.phase == 1,"a wrong chime leaves a stable prompt")
		await frames(201)
		t.eq(m.selected,first,"no timer penalizes a slow drawer")
		for slot: int in m.order:
			# The deliberate wrong notes still spend mana. Let it recharge
			# normally while checking that the next note stays lit.
			for i in 720:
				if d.caster.pool.mana >= 40.0:
					break
				await get_tree().physics_frame
			t.eq(m.selected,slot,"follow the chimes backwards")
			await _bolt(d,m.focus(),"infinity")
		t.check(m.completed >= 0 and m.progress.count(1) == 4 and not d.finished,"all three notes are gone")
		await frames(289)
		t.check(d.victory and m._art._fx.count > 50,"the missing hour rises from the pendulum")
	done(d.yard)
	await frames(2)
