extends "res://tests/campaign_hand.gd"
## First exercise the real room, mouse, gesture, paid release and swept board
## impact. The fixtures below isolate competing marks and late callbacks.
const Lecturer := preload("res://scripts/creatures/lecturer_boss.gd")


func _open(hard := true) -> CreatureDirector:
	set_meta(&"slate_attempt",0)
	var d := CreatureDirector.open(self,CreatureDirector.index_of("forgotten_lecturer"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for frame in 5:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func test_draw_time_at_live_master_slate() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(d.glyph("time")=="hourglass" and d.caster.symbols.has("hourglass"),"room grants Time")
	for i in 4*Engine.physics_ticks_per_second:
		if m.move=="lesson" and a.age-m.start>=0.72:
			break
		await get_tree().physics_frame
	if not t.check(m.hard and m.move=="lesson" and m.subject=="earth","first Master lesson"):
		await _close(d)
		return
	var start := d.clock
	var duration := float(m.wind)
	var left := a.telegraph
	# Leave room for the physical bolt above the pointer and desk.
	var focus := func(): return Lecturer.Art.board_basis(a)*Vector3(-0.09,0.42,0.0)
	await act(d,{"aim":focus,"school":"time","size":0.27,"noise":0.0,"delay":0.05})
	if not t.eq(d.caster.events.size(),1,"one mouse release"):
		await _close(d)
		return
	var ev: CastEvent = d.caster.events[0]
	t.check(ev.spec.subject=="time" and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after,"paid hourglass")
	t.check(m.hourglass==ev and m.rewind_at<0.0 and m.move=="lesson","flight alone gains no seconds")
	for frame in 2*Engine.physics_ticks_per_second:
		if m.rewind_at>=0.0 or m.move!="lesson":
			break
		await get_tree().physics_frame
	if m.rewind_at<0.0:
		print("MASTER_TIME_TRACE ",JSON.stringify({"part":a.last_part,"cast":a.last_spell_id,
			"registered":d.projectiles.event_for(a.last_spell_id)==ev,"move":m.move,"left":a.telegraph,
			"flights":d.projectiles._shots.size(),"tip":_xyz(ev.tip),"point":_xyz(ev.lock_point),
			"direction":_xyz(ev.aim_dir),"arc":ev.spec.arc,"homing":ev.spec.homing,
			"speed":ev.spec.speed_mps,"radius":ev.spec.radius_m,"cast_clock":ev.time,"now":d.clock}))
	t.check(a.last_part=="slate" and d.projectiles.event_for(a.last_spell_id)==ev,"original bolt touched physical slate")
	t.check(m.move=="lesson" and m.rewind_at>=0.0 and m.rewind_s>0.0 and m.rewind_s<=1.5,"chalk rewound")
	t.check(d.clock>start and is_equal_approx(m.wind,duration) and a.telegraph<=duration,"other clocks unaffected")
	var actual := a.telegraph-left+(d.clock-start)
	t.check(absf(actual-float(m.rewind_s))<0.018 and actual<=1.501,
		"actual time gained %.4f matches rewind %.4f including contact" % [actual,m.rewind_s])
	t.check(m.stage==0 and m.correct==0 and m.refund==0.0 and m.claimed.is_empty(),"still owe Earth")
	var paint := Lecturer.Art.cells(a)
	t.check(paint.size()<1300 and _has_hourglass(a,paint),"hourglass above the board in the existing batch")
	await _close(d)


func _has_hourglass(a: Creature, cells: Array) -> bool:
	var face := Lecturer.Art.board_basis(a).affine_inverse()
	var caps := 0
	for cell: Array in cells:
		var box: Transform3D = cell[0]
		var p: Vector3 = face*box.origin
		if absf(p.x-1.09)<0.01 and p.y>1.55 and box.basis.x.length()>0.55:
			caps += 1
	return caps==2


func _bolt(a: Creature, school := "time") -> CastEvent:
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = school
	ev.mana_before = 90.0
	ev.mana_after = 65.0
	ev.tip = a.director.hand()
	ev.lock_point = Lecturer.board(a)
	ev.aim_dir = ev.tip.direction_to(ev.lock_point)
	return ev


func test_shared_exam_clock_and_late_contact() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	m.stage = 2
	m.sheet = 2
	m.late_at = a.age+5.0
	var deadline := float(m.late_at)
	Lecturer._lesson(a)
	Lecturer.judged(d,_bolt(a,m.subject))
	t.check(m.stage==3 and m.correct==1 and m.claimed.size()==1,"first half of the exam")
	var answer := str(m.alternate)
	var refund := float(m.refund)
	var shot := _bolt(a)
	t.check(Lecturer.judged(d,shot)==shot and m.hourglass==shot,"admit Time with one glyph left")
	# Inject a duplicate, a wrong part and an old callback. No real flights
	# are advanced in this test; the live contact is covered above.
	d.projectiles._events[81] = shot
	a.telegraph = 0.31
	a.last_part = "slate"
	a.last_spell_id = 82
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,0.31),"unrelated impact ignored")
	a.last_spell_id = 81
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,1.81) and m.late_at==deadline,"full rewind without delaying pop quiz")
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,1.81) and m.claimed.size()==1 and m.lesson==answer \
			and m.stage==3 and m.correct==1 and m.refund==refund,"no double credit or lost claims")
	t.check(Lecturer.judged(d,_bolt(a))==null and m.move=="red_correction","second attempt is a mistake")
	Lecturer._lesson(a)
	a.telegraph = float(m.wind)-0.19
	var before := a.telegraph
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(a.telegraph==before and m.hourglass==null,"cannot rewind the next assignment")
	var early := _bolt(a)
	Lecturer.judged(d,early)
	a.last_spell_id = 83
	d.projectiles._events[83] = early
	a.last_part = "easel"
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(a.telegraph==before and m.rewind_at<0.0,"wood is not chalk")
	a.last_part = "slate"
	Lecturer.hit(a,"time",Lecturer.board(a),"")
	t.check(is_equal_approx(a.telegraph,m.wind) and is_equal_approx(m.rewind_s,0.19),"only reclaim elapsed writing")
	await _close(d)


func test_copy_priority_and_wrong_aim() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	Lecturer._lesson(a)
	var body := _bolt(a)
	body.lock_point = Lecturer.aim(a)
	body.aim_dir = body.tip.direction_to(body.lock_point)
	t.check(Lecturer.judged(d,body)==null and m.move=="red_correction","aiming at teacher is a wrong copy")
	Lecturer._lesson(a)
	var unpaid := _bolt(a)
	unpaid.mana_after = unpaid.mana_before
	t.check(Lecturer.judged(d,unpaid)==null and m.hourglass==null,"no unpaid bypass")
	m.stage = 2
	m.sheet = 7
	m.last = []
	Lecturer._lesson(a)
	t.eq(m.subject,"time","Time assigned")
	var shot := _bolt(a)
	var copied := Lecturer.judged(d,shot)
	t.check(copied!=null and copied!=shot and m.stage==3 and m.claimed.has("time") and m.hourglass==null,"copy wins")
	Lecturer._break_board(a)
	var loose := _bolt(a)
	t.check(Lecturer.judged(d,loose)==loose and m.hourglass==null and not _has_hourglass(a,Lecturer.Art.cells(a)),"no slate")
	await _close(d)
	var story_room := await _open(false)
	var teacher := story_room.active[0]
	teacher.memory.plain = true   # (the seats of his story lesson: test_living_bosses)
	Lecturer._lesson(teacher)
	t.check(Lecturer.judged(story_room,_bolt(teacher))==null and teacher.memory.move=="red_correction","normal room unchanged")
	await _close(story_room)
