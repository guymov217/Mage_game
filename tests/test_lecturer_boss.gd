extends Node
## Test the live campaign avatar and the actual posed slate. Nothing in
## the wand tests calls impact() or passes a synthetic point to fire().
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Lecturer := Boss.Lecturer
var t


func _open(hard := false) -> CreatureDirector:
	set_meta(&"slate_attempt",0)
	var d := CreatureDirector.open(self,CreatureDirector.index_of("forgotten_lecturer"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 4:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (his three plain lessons; the parts of his fight: test_boss_acts)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _release(a: Creature, school: String, payload := "") -> CastEvent:
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = school
	ev.spec.payload = payload
	ev.spec.speed_mps = 14.0
	ev.spec.radius_m = 0.11
	ev.spec.power = 1.0
	ev.mana_before = 80.0
	ev.mana_after = 60.0
	ev.tip = a.director.hand()
	ev.lock_point = Lecturer.aim(a)
	ev.aim_dir = ev.tip.direction_to(ev.lock_point)
	return ev


func test_marks_refund_and_unaimed_casts() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("lecture"),"Lecture Hall installed"):
		await _close(d)
		return
	Lecturer._lesson(a)
	t.check(m.subject=="fire" and is_equal_approx(a.telegraph,5.0),"single opening")
	var aside := _release(a,"water")
	aside.aim_dir = Vector3.UP
	t.check(Lecturer.judged(d,aside)==aside,"a release at another target passes")
	var wall := _release(a,"earth")
	wall.spec.form = "wall"
	t.check(Lecturer.judged(d,wall)==wall and m.move=="lesson","cover is not an answer")
	for i in 2:
		a.telegraph = 3.0-i
		t.check(Lecturer.Art.cells(a).size()>95,"animated chalk from the recognizer")
	d.caster.pool.mana = 60.0
	var right := _release(a,"fire")
	var shot := Lecturer.judged(d,right)
	t.check(shot!=null and shot!=right and is_equal_approx(shot.spec.power,1.5),"one real empowered release")
	t.check(is_equal_approx(right.spec.power,1.0) and is_equal_approx(d.caster.pool.mana,80.0),"receipt and refund")
	t.check(Lecturer.judged(d,right)==null and m.stage==1,"never double marks an event")
	Lecturer._lesson(a)
	t.check(m.subject=="water" and m.payload=="earth" and is_equal_approx(a.telegraph,6.0),"seminar")
	var wrong := _release(a,"earth","water")
	d._dispatch(wrong)
	t.check(d.projectiles._casts.is_empty() and m.move=="red_correction","caught before launch")
	if m.move=="red_correction":
		t.check(Lecturer.Art.cells(a).size()>100,"the actual mistake in red")
		a.telegraph = 0.0
		Boss.fire(a)
		t.check(d.projectiles._shots.size()==1 and d.projectiles._shots[0].school=="earth","returns mistake")
		a.age += 0.43
		Boss.tick(a,0.0)
		t.eq(d.projectiles._shots.size(),1,"no double blast")
		a.age += 0.04
		Boss.tick(a,0.0)
		t.check(d.projectiles._shots.size()==2 and d.projectiles._shots.back().school=="water","then his own")
	await _close(d)


func test_slate_counters_and_break() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	Lecturer._lesson(a)
	a.last_part = "slate"
	Lecturer.hit(a,"water",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,6.5),"water bought 1.5 seconds")
	a.telegraph = 4.8
	Lecturer.hit(a,"air",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,6.5),"blow away half-written chalk")
	Lecturer.hit(a,"earth",Lecturer.board(a),"")
	t.check(not m.memory_mode and m.slate_hits==1,"first crack")
	Lecturer.hit(a,"earth",Lecturer.board(a),"")
	t.check(m.memory_mode and not a.active_part("slate") and is_equal_approx(a.telegraph,4.0),"slate removed")
	var wrong := _release(a,"water")
	t.check(Lecturer.judged(d,wrong)==wrong and m.move=="lesson","no correction without a board")
	t.check(Lecturer.Art.cells(a).size()>110,"free-floating chalk still legible")
	await _close(d)


func test_master_two_examination_answers() -> void:
	var d := await _open(true)
	if d.challenge:
		d.challenge.stop()
	var a := d.active[0]
	var m := a.memory
	t.eq(m.goal,4,"Master")
	m.stage = 2
	m.late_at = a.age
	Lecturer._lesson(a)
	t.check(m.pop and is_equal_approx(a.telegraph,2.6),"pop quiz has a floor")
	var tiles := Lecturer.Art.cells(a)
	t.check(tiles.size()>220 and tiles.size()<1300,"two distinct chalk signs in one batch")
	var answer := _release(a,m.alternate)
	Lecturer.judged(d,answer)
	t.check(m.stage==3 and m.lesson==m.subject and m.alternate in m.claimed,"steal the airborne glyph first")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(d.projectiles._shots.size()==1 and d.projectiles._shots[0].school==m.subject,"only unclaimed glyph fires")
	m.stage = 2
	Lecturer._lesson(a)
	Lecturer.judged(d,_release(a,m.subject))
	Lecturer.judged(d,_release(a,m.alternate))
	t.check(m.stage==4 and m.move=="stolen","two marks on a single clock")
	a.age = m.closing+0.01
	Boss.tick(a,0.0)
	t.check(not a.alive,"the final lesson settles even without a projectile")
	await _close(d)


func _aim(d: CreatureDirector, p: Vector3) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(p)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _draw(d: CreatureDirector, a: Creature, symbols: Array) -> bool:
	var pen := d.yard.caster
	var s := StrokeSynth.new(5823).draw({"symbols":symbols,"ending":"bolt","comma_s":0.56,
		"noise":0.0,"size":0.25,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	var index := 1
	pen.begin(pen.wand_hand())
	while pen.drawing and pen.stroke_time() < s.released_at:
		await get_tree().physics_frame
		while pen.drawing and index < s.size() and pen.stroke_time() >= s.times[index]:
			pen.pen_to(s.crosshair+s.points[index]-s.points[0])
			index += 1
	pen.release()
	_aim(d,Lecturer.aim(a))
	if not t.check(d.caster.fire(),"real "+str(symbols)):
		return false
	t.eq(d.caster.events.back().spec.form,"bolt","recognized form")
	for i in 3:
		await get_tree().physics_frame
	return true


func test_three_real_lessons() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("lecture"),"chapter variant"):
		await _close(d)
		return
	var answers := [["M"],["wave","square"],["triangle"]]
	for step in 3:
		d.guard_button = MOUSE_BUTTON_RIGHT
		for i in 930:
			if d.finished or m.move=="lesson":
				break
			await get_tree().physics_frame
		d.guard_button = 0
		await get_tree().physics_frame
		if not t.check(m.move=="lesson","lesson "+str(step+1)):
			break
		if not await _draw(d,a,answers[step]):
			break
		if not t.eq(m.stage,step+1,"stolen "+d.last_cast.spec.subject+"/"+d.last_cast.spec.payload+" at "+str(a.age)):
			break
	for i in 350:
		if d.finished:
			break
		await get_tree().physics_frame
	t.check(d.finished and d.victory and m.correct==3 and m.refund>0.0,"three real releases won")
	await _close(d)


func _wait_for_reply(a: Creature) -> void:
	for frame in 480:
		if not a.alive or a.memory.move not in ["last_chalk","last_flight"]:
			break
		await get_tree().physics_frame


func test_story_exam_unanswered_glyph_hits_and_retries() -> void:
	var d := await _open()
	d.set_meta(&"story_beat",Lecturer.STORY_BEAT)
	var a := d.active[0]
	var m := a.memory
	m.stage = 2
	m.correct = 2
	Lecturer._lesson(a)
	var school: String = m.alternate
	var first := _release(a,m.subject)
	d._dispatch(first)
	if not t.check(m.move=="last_chalk" and m.stage==2 and m.lesson==school,"last mark waits for the unclaimed spell"):
		await _close(d)
		return
	t.check(a.telegraph>=1.0 and m.target.is_equal_approx(d.player()),"readable fixed warning")
	var tiles := Lecturer.Art.cells(a)
	t.check(tiles.size()>220 and tiles.size()<1300,"the warning fits the existing chalk batch")
	var origin: Vector3 = m.origin
	var target: Vector3 = m.target
	for frame in 270:
		if m.move!="last_chalk":
			break
		await get_tree().physics_frame
	if t.check(m.move=="last_flight" and m.has("reply"),"actual flight before victory"):
		t.check(m.reply.school==school and m.reply.v.normalized().dot(origin.direction_to(target))>0.999,"the second glyph flew down the marked line")
		t.check(m.reply.power<0.82,"lighter than the penalty for no answer")
	await _wait_for_reply(a)
	t.check(not d.finished and m.stage==2 and m.correct==2 and m.retry_exam,"standing still retains only the earlier marks")
	for frame in 310:
		if d.finished or m.move=="lesson":
			break
		await get_tree().physics_frame
	t.check(m.move=="lesson" and m.phase=="examination" and m.claimed.is_empty(),"retry only the exam")
	await _close(d)


func test_story_exam_ward_blocks_the_slate() -> void:
	var d := await _open()
	d.set_meta(&"story_beat",Lecturer.STORY_BEAT)
	var a := d.active[0]
	var m := a.memory
	m.stage = 2
	m.correct = 2
	Lecturer._lesson(a)
	_aim(d,Lecturer.aim(a))
	d._dispatch(_release(a,m.alternate))
	t.check(m.move=="last_chalk" and m.lesson==m.subject,"taking the airborne glyph leaves the board")
	d.guard_button = MOUSE_BUTTON_RIGHT
	var durability := d.ward_strength
	await _wait_for_reply(a)
	t.check(d.ward_strength<durability,"frontal Ward actually intercepted the bolt")
	t.check(d.finished and d.victory and m.stage==3 and m.correct==3,"Ward earns exactly the final mark")
	await _close(d)


func test_story_copies_keep_the_teacher_readable() -> void:
	var d := await _open()
	d.set_meta(&"story_beat",Lecturer.STORY_BEAT)
	var a := d.active[0]
	var m := a.memory
	for symbols: Array in [["M"],["wave","square"]]:
		d.guard_button = MOUSE_BUTTON_RIGHT
		for frame in 930:
			if d.finished or m.move=="lesson":
				break
			await get_tree().physics_frame
		d.guard_button = 0
		await get_tree().physics_frame
		if m.move!="lesson" or not await _draw(d,a,symbols):
			break
	d.guard_button = MOUSE_BUTTON_RIGHT
	for frame in 930:
		if d.finished or m.move=="lesson":
			break
		await get_tree().physics_frame
	t.check(m.phase=="examination" and m.stage==2,"exam reached through the live wand")
	for part: String in ["mantle","head","mortarboard","beard"]:
		var count := int(a._stock.get(part,0))
		t.check(count>0 and int(a._remaining.get(part,0))>=ceili(count*0.75),"copied blows keep "+part)
	a.last_spell_id = 0
	t.check(not a._quest_parts().has("head"),"ordinary physical blows retain normal damage")
	await _close(d)
