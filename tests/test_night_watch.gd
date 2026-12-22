extends "res://tests/duel_a_kit.gd"
## The west door, one real wall and three guided casts through ordinary
## recognition and physics. The final test isolates the greenhouse reveal.
const Class := preload("res://scripts/ordan/hub/night_watch.gd")
const Mechanism := preload("res://scripts/ordan/hub/night_bindery.gd")
const Art := preload("res://scripts/ordan/hub/night_watch_art.gd")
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
	for id: String in Class.BOOK+[Class.KEY,Class.MASTER,"first_lesson_done",Exam.STAMP]:
		out.append(Save.get_value(id,null))
	return out


func _settle(s: AcademySession) -> void:
	for i in 500:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"session did not settle")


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


func _paint(m: Mechanism) -> void:
	m.art = Art.new()
	m.add_child(m.art)
	m.art.build(m)
	t.check(m.art.fixed.count>60 and m.art.moving.count>40,"physical landmarks and active effect")


func _cast(d: CreatureDirector, at: Vector3, glyph: String, form := "bolt", pair := []) -> void:
	_aim(d,at)
	var path := stroke(glyph,form,0.31,0.15,7181)
	if not pair.is_empty():
		path = stroke(glyph,form,0.23,0.16,17,{"symbols":pair,"speed":1.2,"comma_s":0.55})
	d.caster._on_released(path,at)
	if form!="burst":
		t.check(d.yard.caster.charged() and d.caster.fire(d.caster.aim_at()),"ordinary aimed "+form)
	await Clock.steps(self,108)


func test_library_door_enters_at_zero_progress_and_retries_only_the_current_room() -> void:
	var place: Variant = Save.get_value("hub_place","court")
	var old := _records()
	Save.set_value("first_lesson_done",false)
	for key in Class.BOOK:
		Save.set_value(key,0)
	var before := _records()
	var s := AcademySession.start(self,true)
	var h := s.scene as AcademyHub
	await Clock.steps(self,15)
	h.wizard.f.teleport(Vector3(-18.28,0.03,-7.11),true)
	await Clock.steps(self,34)
	var door: HubSpot
	for sp: HubSpot in h.spots:
		if sp.verb=="Nera's night watch":
			door = sp
	if t.check(is_instance_valid(door),"the closed library door now opens"):
		for turn in 5:
			var v := h.magister.global_position.direction_to(door.global_position)
			h.magister.yaw = atan2(v.x,v.z)
			h.magister.pitch = asin(v.y)
			h.magister.place(0.0)
		await frames(4)
		t.check(s.focus==door,"door reachable behind the working lectern")
		await _key(KEY_E)
		await _settle(s)
		var route := s.scene as Class
		if t.check(route!=null,"fresh profile enters by E"):
			for i in 3:
				var d := route.trial
				t.check(d.yard.name=="LibraryDuel" and d.activity==Class.TASK[i],"actual Great Library")
				t.check(not d.has_meta("story_beat") and d.get_meta("course_step")==i+1,"outside campaign")
				if i==2:
					var instance := d.get_instance_id()
					d._finish(false)
					await _key(KEY_ENTER)
					await frames(7)
					t.check(route.index==2 and route.trial.get_instance_id()!=instance,"retry without repeating puzzles")
				route.trial._finish(true)
				await _key(KEY_ENTER)
				await frames(7)
			await _settle(s)
			t.check(s.in_hub and s.scene is AcademyHub,"back in courtyard session")
	t.eq(_records(),before,"no trial, first lesson, exam, seal or bookmark credit")
	s.queue_free()
	await frames(3)
	for i in Class.BOOK.size():
		Save.set_value(Class.BOOK[i],old[i+3])
	Save.set_value("first_lesson_done",old[-2])
	Save.set_value("hub_place",place)
	Physique.forced = ""
	Breakable.quiet = false


func test_flood_uses_live_wall_panels_and_a_second_aimed_water_shot() -> void:
	var route := await _open(0)
	var d := route.trial
	var m: Mechanism = d.mystery
	_paint(m)
	t.check(m.river and m.lesson().wall and d.active.is_empty(),"quiet floor target")
	await _cast(d,m.PRESS,"wave")
	t.check(m.phase==0,"cannot skip the sluice")
	await _cast(d,Vector3(-0.87,0,4.1),"square","wall")
	t.check(m.holding<0.0 and m.phase==0,"earth on the wrong side does not drain the stream")
	await _cast(d,m.GRATE,"square","wall")
	t.check(m.phase==1 and is_instance_valid(m._panel) and m.focus()==m.PRESS,"an intact panel actually crosses the stream")
	await _cast(d,m.PRESS,"wave")
	t.check(m.completed>=0.0,"water cools the press")
	await Clock.steps(self,300)
	t.check(d.victory,"the saved page unfolds")
	await _end(route)


func test_steam_order_and_burst_from_the_launch_mark() -> void:
	var route := await _open(1)
	var d := route.trial
	var m: Mechanism = d.mystery
	_paint(m)
	t.check(m.lesson().combo and m.focus()==m.BOILER,"steam starts from the kettle")
	await _cast(d,m.BOILER,"wave","bolt",["wave","M"])
	t.check(m.phase==0,"wrong order leaves the paper folded")
	await _cast(d,m.BOILER,"M","bolt",["M","wave"])
	t.check(m.phase==1 and not m.airborne() and m._plate.collision_layer==0,"receiver off during lift")
	await Clock.steps(self,166)
	t.check(m.airborne() and m.focus().distance_to(m.FEET)<0.15,"footprints guide approach")
	await _cast(d,m.WING,"spiral","burst")
	t.check(m.phase==1,"distant air cannot move the bird")
	d.wizard.f.teleport(m.FEET+Vector3.UP*0.035,true)
	d.yard.magister.yaw = PI*0.5
	d.wizard.face_yaw = PI*0.5
	await Clock.steps(self,42)
	t.check(m.close() and m.lesson().school=="air" and m.focus()==m.WING,"next instruction at the mark")
	await _cast(d,m.WING,"spiral","burst")
	t.check(m.completed>=0.0 and m._plate.collision_layer==0,"one real close sweep sends the folded map")
	await Clock.steps(self,300)
	t.check(d.victory,"through the arch")
	await _end(route)


func test_last_room_preserves_eight_drops_two_foldlings_and_reveals_the_greenhouse() -> void:
	var route := await _open(2)
	var d := route.trial
	var m: Mechanism = d.mystery
	var drops := 0
	var paper := 0
	for actor: Creature in d.active:
		if actor.cid=="ink_drops":
			drops += 1
		if actor.cid=="foldling_crane":
			paper += 1
	t.check(d.mixed and drops==8 and paper==2,"chapter one live encounter")
	t.check(m.exam and not m._plate and m.focus().is_finite() and not m.art,"combat has guidance and no extra obstacles")
	for actor: Creature in d.active.duplicate():
		d.defeat(actor,false)
	await Clock.steps(self,15)
	t.check(m.completed>=0.0 and not d.finished,"a separate reveal after all creatures leave")
	_paint(m)
	await Clock.steps(self,445)
	t.check(d.victory,"return only after the conservatory has grown")
	await _end(route)
