extends "res://tests/campaign_hand.gd"
## No hand-set attack, impulse or impact. The judge, the player's
## camera and the swept shot must all agree on the moving desk.
const Lecturer := preload("res://scripts/creatures/lecturer_boss.gd")


func _open(mode := "story") -> CreatureDirector:
	set_meta(&"slate_attempt",0)
	var d := CreatureDirector.open(self,CreatureDirector.index_of("forgotten_lecturer"),true,false,
		AcademySession.saved_look(),"expert" if mode=="master" else "")
	if mode=="story":
		d.set_meta("story_beat",33)
		d.set_meta("course_step",34)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	await _rest(d,1.51)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _shot(d: CreatureDirector, school: String, aim: Callable) -> CastEvent:
	var before := d.caster.events.size()
	await act(d,{"school":school,"aim":aim,"size":0.26,"noise":0.0,"speed":1.36,"delay":0.03})
	if not t.eq(d.caster.events.size(),before+1,"released one "+school):
		return null
	var ev: CastEvent = d.caster.events.back()
	t.check(ev.spec.subject==school and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after
		and not ev.spec.backfire and ev.spec.quality==RecognitionResult.Quality.CLEAN,"clean paid "+school)
	return ev


## The books can be hit from the entrance. An answer on the slate or
## the teacher is judged only from the marked seat, even during a pause.
func _take_seat(d: CreatureDirector) -> void:
	var a := d.active[0]
	var seat: Vector3 = a.memory.seat
	t.check(seat.is_finite() and not Lecturer.seated(a,d.player()),"first seat away from the entrance")
	await act(d,{"toward":seat,"stop":0.55})
	t.check(a.memory.move=="lesson" and Lecturer.seated(a,d.player()),"walked into the chalk ring before answering")


func _desk(d: CreatureDirector) -> bool:
	var a := d.active[0]
	var m := a.memory
	if not t.check(Lecturer.desk_offer(a) and m.subject=="fire" and d.glyph("animation")=="T","opening Fire, optional T"):
		return false
	var center := func(): return a.torso.to_global(Lecturer.DESK_SHIFT+Vector3(1.24,-0.60,-0.08))
	var ev := await _shot(d,"animation",center)
	if ev==null:
		return false
	var hit: Dictionary = d.projectiles.raycast(ev.tip,ev.tip+ev.aim_dir*13.0)
	print("ORDAN_BOOKS ",JSON.stringify({"part":hit.get("part","miss"),"tip":_xyz(ev.tip),"point":_xyz(ev.lock_point),
		"desk":_xyz(a.part_target("desk")),"center":_xyz(center.call()),"move":m.move,"mana":ev.mana_before-ev.mana_after}))
	t.check(m.desk_cast==ev and m.desk_at<0.0 and m.move=="lesson","no push or stall on release")
	for i in Engine.physics_ticks_per_second*2:
		if m.desk_at>=0.0 or m.move!="lesson":
			break
		await get_tree().physics_frame
	print("ORDAN_DESK_HIT ",JSON.stringify({"part":a.last_part,"serial":a.last_spell_id,"at":a.age,"left":a.telegraph,
		"stall":m.desk_until-a.age,"registered":m.desk_cast==ev,"teacher":_xyz(a.pos())}))
	return t.check(m.desk_at>=0.0 and m.move=="lesson" and a.last_part=="desk"
		and d.projectiles.event_for(a.last_spell_id)==ev,"the paid cast actually reached the desk")


func test_paid_books_shove_only_the_teacher_then_resume_the_same_chalk() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var left := a.telegraph
	var start := a.age
	var duration := float(m.wind)
	if await _desk(d):
		var at := float(m.desk_at)
		var paused := a.telegraph
		var stand := Lecturer.board(a)
		var books := a.part_target("desk")
		var teacher := a.pos()
		await _rest(d,0.60)
		var along := (a.pos()-teacher).dot(m.desk_away)
		var drift := stand.distance_to(Lecturer.board(a))
		var book_drift := a.part_target("desk").distance_to(books)
		var cells := Lecturer.Art.cells(a)
		print("ORDAN_DESK_PUSH ",JSON.stringify({"away":along,"frame_drift":drift,"book_drift":book_drift,"cells":cells.size(),
			"left":a.telegraph,"at_hit":paused,"age":a.age}))
		t.check(along>0.60 and along<=1.21 and drift<0.02 and book_drift<0.04,
			"the real teacher recoils while the slate and stack stay put")
		t.check(absf(paused-a.telegraph)<0.025 and cells.size()<1300 and not Lecturer.desk_offer(a),
			"frozen writing and bounded page animation")
		await _rest(d,1.72)
		var gained := a.telegraph-left+(a.age-start)
		print("ORDAN_DESK_TIME ",JSON.stringify({"gain":gained,"at":at,"returned":a.pos().distance_to(teacher)}))
		t.check(absf(gained-Lecturer.DESK_PAUSE)<0.036 and a.telegraph<paused and a.pos().distance_to(teacher)<0.30,
			"one bounded pause including impact, then the chalk and teacher return")
		t.check(m.move=="lesson" and m.lesson=="fire" and m.wind==duration and m.claimed.is_empty()
			and m.refund==0.0 and m.correct==0 and m.stage==0 and not d.victory,"Fire still owed at full price")
	await _close(d)


func test_an_answer_during_the_push_still_needs_the_right_glyph() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var first := int(m.lesson_id)
	await _take_seat(d)
	if await _desk(d):
		var ev := await _shot(d,"fire",func(): return Lecturer.aim(a))
		t.check(ev!=null and a.age<m.desk_until and m.stage==1 and m.correct==1 and m.claimed==["fire"]
			and absf(float(m.refund)-(ev.mana_before-ev.mana_after))<0.01,"only the correctly copied glyph is refunded")
		for i in 8*Engine.physics_ticks_per_second:
			if d.finished or m.move=="lesson":
				break
			await get_tree().physics_frame
		# The five-act exam opens with two single-glyph lessons. At the
		# second one a fresh desk would still be eligible without the hit.
		t.check(m.move=="lesson" and m.lesson_id==first+1 and m.stage==1 and m.phase=="lecture"
			and m.payload=="" and m.desk_cast!=null and not Lecturer.desk_offer(a),"no repeated desk next lesson")
	await _close(d)


func test_animation_aimed_at_the_board_is_still_a_mistake() -> void:
	var d := await _open()
	var a := d.active[0]
	await _take_seat(d)
	await _shot(d,"animation",func(): return Lecturer.board(a))
	var m := a.memory
	t.check(m.move=="red_correction" and m.desk_cast==null and m.desk_at<0.0 and m.stage==0,
		"aim matters, a wrong school on the board still comes back")
	await _close(d)


func test_wall_after_release_blocks_both_the_push_and_the_pause() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var centre := func(): return a.torso.to_global(Lecturer.DESK_SHIFT+Vector3(1.24,-0.60,-0.08))
	var ev := await _shot(d,"animation",centre)
	if ev!=null and t.check(m.desk_cast==ev and m.desk_at<0.0,"books targeted before the wall"):
		var wall := StaticBody3D.new()
		var slab := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0,2.0,0.24)
		slab.shape = shape
		wall.add_child(slab)
		wall.collision_layer = VoxelPart.LAYER_WORLD
		d.yard.add_child(wall)
		wall.global_position = ev.tip.lerp(centre.call(),0.65)
		var left := a.telegraph
		await _rest(d,0.72)
		var hit: Dictionary = d.projectiles.raycast(ev.tip,centre.call())
		t.check(hit.get("collider")==wall,"real cover in front of the stack")
		t.check(m.desk_cast==null and m.desk_at<0.0 and Lecturer.desk_offer(a),"a miss does not consume the one aid")
		t.check(a.telegraph<left-0.65 and not m.has("slate_frame") and m.refund==0.0,"no pause, pin or refund through cover")
	await _close(d)


func test_no_extra_desk_in_normal_or_master_trials() -> void:
	for mode in ["trials","master"]:
		var d := await _open(mode)
		var a := d.active[0]
		t.check(a.memory.move=="lesson" and not a.memory.has("desk_shift") and not Lecturer.desk_offer(a),
			mode+" unchanged")
		await _close(d)
