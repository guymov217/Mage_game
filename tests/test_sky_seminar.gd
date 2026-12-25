extends "res://tests/duel_a_kit.gd"
## A real journal route, both puzzle instruments, the Ward and a normal
## two-opening boss. Only route navigation and isolated chimes use fixtures.
const Class := preload("res://scripts/ordan/hub/sky_seminar.gd")
const Mechanism := preload("res://scripts/ordan/hub/sky_instruments.gd")
const Art := preload("res://scripts/ordan/hub/sky_music_art.gd")
const Wind := preload("res://scripts/ordan/hub/sky_gust.gd")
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


func test_journal_v_is_independent_from_the_story_and_other_masterclass() -> void:
	var place: Variant = Save.get_value("hub_place","court")
	var before := _records()
	var session := AcademySession.start(self,true)
	await _key(KEY_F4)
	t.check(session.overlay is Journal,"journal is reachable")
	await _key(KEY_V)
	await _settle(session)
	var route := session.scene as Class
	if t.check(route!=null,"V opens the storm route"):
		for i in 3:
			var d := route.trial
			t.check(d.yard.name=="Observatory" and d.activity==Class.TASK[i],"chapter three room")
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


func _cast(d: CreatureDirector, point: Vector3, school: String) -> void:
	_aim(d,point)
	var end := "burst" if school=="air" else "bolt"
	var path := stroke(d.glyph(school),end,0.31 if school=="air" else 0.225,0.15,7181)
	d.caster._on_released(path,point)
	if d.yard.caster.charged():
		d.caster.fire(d.caster.aim_at())
	await Clock.steps(self,107)


func test_both_air_bursts_and_ice_contacts_must_be_in_tune() -> void:
	var route := await _open(0)
	var d := route.trial
	var m: Mechanism = d.mystery
	m.art = Art.new()
	m.add_child(m.art)
	m.art.build(m)
	t.check(d.active.is_empty() and m.tuning,"undisturbed harps")
	await _cast(d,m.HARP[0],"air")
	t.check(not m.spinning,"distant gust cannot turn a vane")
	for j in 2:
		var p: Vector3 = m.HARP[j]
		d.wizard.f.teleport(m.feet()+Vector3.UP*1.12,true)
		d.yard.magister.yaw = atan2(m.axis().x,m.axis().z)
		d.wizard.face_yaw = d.yard.magister.yaw
		await Clock.steps(self,38)
		t.check(m.close() and m.focus()==p,"footprints align the player")
		await _cast(d,p,"air")
		t.check(m.spinning and m.lesson().school=="ice","close sweep starts one wheel")
		await _cast(d,p,"ice")
		t.check(m.spinning and m.round_i==j,"early ice does not lock the hand")
		for i in 710:
			if m.gold(d.clock):
				break
			await get_tree().physics_frame
		t.check(m.gold(d.clock),"wide gold arc reached")
		await _cast(d,p,"ice")
		t.check(not m.spinning and m.round_i==j+1,"timed contact locks this harp")
	t.check(m.art.moving.count>20,"visible needles and a paper flourish")
	await Clock.steps(self,288)
	t.check(d.victory,"second harp releases the signal")
	await _end(route)


func test_chimes_cannot_block_mirrors_and_wrong_note_repeats_only_that_bar() -> void:
	var route := await _open(1)
	var d := route.trial
	var m: Mechanism = d.mystery
	t.check(d.active.size()==2 and m.ready_at<0.0 and m._sockets.is_empty(),"the two real mirrors have the stage")
	for actor: Creature in d.active.duplicate():
		d.defeat(actor,false)
	await Clock.steps(self,14)
	m.art = Art.new()
	m.add_child(m.art)
	m.art.build(m)
	t.check(m.art.bells.size()==3 and m.sounding()==0,"first cue after the second defeat")
	await _cast(d,m.BELLS[0],"ice")
	t.check(m.note_i==0,"wrong school earns no note")
	for lane in [0,2]:
		await _cast(d,m.BELLS[lane],"lightning")
	t.check(m.round_i==1 and m.note_i==0,"first phrase complete")
	await _cast(d,m.BELLS[1],"lightning")
	t.check(m.note_i==1,"first chime of the second phrase")
	await _cast(d,m.BELLS[0],"lightning")
	t.check(m.round_i==1 and m.note_i==0 and m.replay>0.0,"repeat this bar, not the fight")
	for lane in [1,2,0]:
		await _cast(d,m.BELLS[lane],"lightning")
	t.check(m.round_i==2 and m.completed>0.0,"second phrase releases the kite signal")
	await Clock.steps(self,290)
	t.check(d.victory,"full signal")
	await _end(route)


func test_gust_telegraph_commits_to_a_position_and_only_pushes_once() -> void:
	var route := await _open(2)
	var d := route.trial
	var gust: Wind = d.challenge
	await Clock.steps(self,68)
	t.check(gust.phase=="tell" and not gust.warning().is_empty(),"gust is announced")
	var fixed := gust.mark
	var before := d.player()
	await Clock.steps(self,186)
	t.check(gust.turn==1 and gust.landed and not gust.blocked and gust.mark==fixed,"one contact on the old mark")
	t.check((d.player()-before).dot(gust.drift)>0.025,"actual transverse movement")
	t.check(Art.kite().size()>75 and Art.squall(fixed,gust.drift,2.26,0.91,true,0.3,false).size()>80,"kite and lane silhouettes")
	await _end(route)


func test_ward_blocks_wind_and_real_steam_still_opens_the_boss() -> void:
	var route := await _open(2)
	var d := route.trial
	var gust: Wind = d.challenge
	t.eq(d.active[0].memory.break_goal,2,"no extra breaks in the rescue")
	for count in 2:
		d.guard_button = MOUSE_BUTTON_RIGHT
		for i in 1200:
			await get_tree().physics_frame
			if d.finished or d.active[0].memory.hungry:
				break
		if not t.check(not d.finished and d.active[0].memory.hungry,"natural hunger"):
			break
		if count==0:
			t.check(gust.blocked and not gust.landed,"a real raised Ward blocks this gust")
		t.eq(gust.phase,"rest","opening protected from wind")
		d.guard_button = 0
		await get_tree().physics_frame
		var point := d.active[0].pos()
		_aim(d,point)
		var path := stroke("M","bolt",0.23,0.16,17,{"symbols":["M","wave"],"speed":1.2,"comma_s":0.55})
		d.caster._on_released(path,point)
		t.check(d.caster.fire(d.caster.aim_at()),"real two-glyph charge fires")
		var boss := d.active[0]
		for i in 145:
			await get_tree().physics_frame
			if d.finished or not is_instance_valid(boss) or boss.memory.breaks>count:
				break
		t.eq(boss.memory.breaks if is_instance_valid(boss) else count+1,count+1,"real steam opens it once")
	# (The second break kills it at once; the lesson is won when it has finished dying.)
	for i in 600:
		if d.finished:
			break
		await get_tree().physics_frame
	t.check(d.victory and gust.phase=="off","defeating both phases stops the gust")
	await _end(route)
