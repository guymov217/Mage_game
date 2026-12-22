extends "res://tests/duel_a_kit.gd"
## Test the journal and physical receivers. The two live actors are retired
## after checking their initial state to isolate the puzzles from boss AI.
const Class := preload("res://scripts/ordan/hub/ink_seminar.gd")
const Mechanism := preload("res://scripts/ordan/hub/koi_route.gd")
const Art := preload("res://scripts/ordan/hub/koi_art.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const Clock := preload("res://tests/duel_c_kit.gd")


func _key(code: Key) -> void:
	for state in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = state
		get_viewport().push_input(ev)
	await frames(1)


func _records() -> Array:
	var out := [Exam.complete(),Exam.graduated(),Journal.saved_seals()]
	for id: String in Class.BOOK+[Class.KEY,Class.MASTER]:
		out.append(Save.get_value(id,null))
	return out


func _settle(s: AcademySession) -> void:
	for i in 500:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"session did not settle")


func test_journal_n_restarts_only_the_current_room_and_leaves_progress_alone() -> void:
	var place: Variant = Save.get_value("hub_place","court")
	var before := _records()
	var session := AcademySession.start(self,true)
	await _key(KEY_F4)
	t.check(session.overlay is Journal,"journal is reachable")
	await _key(KEY_N)
	await _settle(session)
	var route := session.scene as Class
	if t.check(route!=null,"N opens the koi rescue"):
		for i in 3:
			var d := route.trial
			t.check(d.yard.name=="InkVault" and d.activity==Class.TASK[i],"chapter five room")
			t.check(not d.has_meta("story_beat") and d.get_meta("course_step")==i+1,"isolated course")
			if i==1:
				var instance := d.get_instance_id()
				d._finish(false)
				await _key(KEY_ENTER)
				await frames(6)
				t.check(route.index==1 and route.trial.get_instance_id()!=instance,"retry a loss at the same chapter")
				await _key(KEY_HOME)
				await frames(6)
				t.check(route.index==1 and not route.trial.finished,"Home recreates just this lesson")
			route.trial._finish(true)
			await _key(KEY_ENTER)
			await frames(6)
		await _settle(session)
		t.check(session.in_hub and session.scene is AcademyHub,"return from third room")
	t.eq(_records(),before,"no seals, campaign, Master, exam or course progress")
	session.queue_free()
	await frames(3)
	Save.set_value("hub_place",place)
	Breakable.quiet = false
	Physique.forced = ""


func _open(i: int) -> Class:
	var route := Class.new()
	add_child(route)
	route.prepare(true)
	route.index = i
	route.open_prepared()
	var d := route.trial
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	await Clock.steps(self,14)
	return route


func _end(route: Class) -> void:
	done(route.trial.yard)
	route.queue_free()
	await frames(3)


func _aim(d: CreatureDirector, point: Vector3) -> void:
	var camera := d.yard.magister
	var sight := point-camera.pivot()-Vector3.UP*Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m")*(-1.0 if d.wizard.wand_side()=="L" else 1.0)
	var span := Vector2(sight.x,sight.z).length()
	camera.yaw = atan2(sight.x,sight.z)+asin(clampf(side/maxf(span,0.01),-1.0,1.0))
	camera.pitch = atan2(sight.y,sqrt(maxf(0.0,span*span-side*side)))
	camera.place(0.0)


func _shoot(d: CreatureDirector, point: Vector3, school: String) -> void:
	_aim(d,point)
	var path := stroke(d.glyph(school),"bolt",0.225,0.12,7181)
	d.caster._on_released(path,point)
	t.check(d.yard.caster.charged() and d.caster.fire(d.caster.aim_at()),"aimed "+school+" bolt")
	await Clock.steps(self,104)


func _paint(m: Mechanism) -> void:
	m.art = Art.new()
	m.add_child(m.art)
	m.art.build(m)
	t.check(m.art.moving.count>80 and m.art.fittings.count>200,"voxel koi, mirrors and pearl gate")


func _arrived(d: CreatureDirector, limit: int) -> bool:
	for frame in limit:
		if d.finished:
			break
		await get_tree().physics_frame
	return d.victory


func test_bank_shot_needs_real_contacts_and_samples_the_mirror_on_arrival() -> void:
	var route := await _open(0)
	var d := route.trial
	var m: Mechanism = d.mystery
	_paint(m)
	t.check(d.active.is_empty() and m.focus()==m.FIRST,"the mirror starts facing away from the gate")
	var fake := SpellSpec.new()
	fake.subject = "earth"
	fake.form = "bolt"
	m.hit(1,fake)
	await _shoot(d,m.FIRST,"ice")
	t.check(not m.aligned[0],"invented contact and wrong element rejected")
	await _shoot(d,m.SOURCE,"light")
	await Clock.steps(self,113)
	t.check(m.retries==1 and not m.running and not d.finished,"unturned mirror sends koi away")
	await _shoot(d,m.FIRST,"earth")
	t.check(m.aligned[0] and m.focus()==m.SOURCE,"Earth changes the suggested target")
	t.check(Vector3.RIGHT.bounce(m.normal(0)).is_equal_approx(Vector3.BACK),"right-angle deflection")
	await _shoot(d,m.SOURCE,"light")
	t.check(m.running and m.leg==0 and m.fish.x>m.SOURCE.x,"travel instead of instant success")
	t.check(await _arrived(d,552),"first pearl arch")
	t.check(m._sockets[0].collision_layer==0,"completed puzzle has no live sockets")
	await _end(route)


func test_lantern_eater_has_the_room_then_two_turns_release_the_second_fish() -> void:
	var route := await _open(1)
	var d := route.trial
	var m: Mechanism = d.mystery
	t.check(d.active.size()==1 and d.active[0].cid=="lantern_eater" and m._sockets.is_empty(),"no mirror can shield a real eater")
	t.check(m.lesson().is_empty(),"no early instructions")
	d.defeat(d.active[0])
	await Clock.steps(self,46)
	t.check(m._sockets.is_empty() and not d.finished,"show the fall before opening the puzzle")
	await Clock.steps(self,170)
	_paint(m)
	t.check(m._sockets.size()==3 and d.fallen.is_empty() and not d.finished,"open path through the remains")
	await _shoot(d,m.focus(),"earth")
	t.check(m.focus()==m.to_global(m.SECOND),"second mirror indicated")
	await _shoot(d,m.focus(),"earth")
	t.check(m.aligned==[true,true] and m.lesson().school=="light","both turns secured before launch")
	t.check(Vector3.BACK.bounce(m.normal(1)).is_equal_approx(Vector3.LEFT),"second turn goes back towards caster")
	await _shoot(d,m.focus(),"light")
	t.check(await _arrived(d,701),"the eater alone is insufficient")
	await _end(route)


func test_whale_requires_the_spring_mirror_to_move_while_the_fish_is_swimming() -> void:
	var route := await _open(2)
	var d := route.trial
	var m: Mechanism = d.mystery
	var whale := d.active[0]
	t.check(whale.memory.get("vault",false) and whale.memory.goal==3 and whale.memory.pools.size()==3,"real campaign whale opening")
	t.check(m._sockets.is_empty() and m.ready_at<0.0 and not d.challenge,"nothing extra during the fight")
	d.defeat(whale,false)
	await Clock.steps(self,8)
	_paint(m)
	await _shoot(d,m.to_global(m.FIRST),"earth")
	await _shoot(d,m.to_global(m.SECOND),"earth")
	t.check(m.aligned==[true,false] and m.focus()==m.to_global(m.SOURCE),"spring locked until launch")
	await _shoot(d,m.focus(),"light")
	var first_speed := m.course_speed
	t.check(m.running and m.lesson().school=="earth" and m.focus()==m.to_global(m.SECOND),"moving shot indicated immediately")
	await Clock.steps(self,551)
	t.check(m.retries==1 and m.aligned==[true,false] and d.active.is_empty() and not d.finished,"missing the window keeps the other turn and the whale defeat")
	await _shoot(d,m.focus(),"light")
	t.check(m.course_speed<first_speed,"a longer window for the retry")
	await Clock.steps(self,285)
	t.check(m.running and m.leg==1 and not m.escaped,"fish between the mirrors")
	await _shoot(d,m.focus(),"earth")
	t.check(m.aligned[1],"real Earth Bolt turns the second mirror before arrival")
	t.check(await _arrived(d,848),"complete the moving bank shot")
	await _end(route)
