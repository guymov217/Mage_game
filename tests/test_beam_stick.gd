extends "res://tests/duel_a_kit.gd"
## All trigger edges pass through the academy's live input handler.
## Feed stick velocities at the same seam as the polled hardware, so no
## physical controller, synthetic OS key state or InputMap edits are needed.
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Contest := preload("res://scripts/duel/beam_contest.gd")


func _axis(value: float,side := JOY_AXIS_TRIGGER_RIGHT) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = side
	e.axis_value = value
	e.device = 0
	get_viewport().push_input(e,true)


func _joy(id: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = id
	e.pressed = true
	get_viewport().push_input(e,true)


func _clear(s: AcademySession,kept: Dictionary) -> void:
	s.queue_free()
	await frames(4)
	for key in kept:
		Save.set_value(key,kept[key])
	Physique.forced = ""


func test_first_tower_stamp_and_ray_invitation_without_a_mouse() -> void:
	if not t.check(Save._scratch,"isolated academy"):
		return
	var kept := {}
	for key: String in [Tower.RECORD,"settings","hub_place",Ink.STUDY]:
		kept[key] = Save.get_value(key,"court" if key=="hub_place" else {})
	Save.set_value(Tower.RECORD,{})
	Save.set_value("settings",{"camera_motion":"off","arrive":"court"})
	var s := AcademySession.start(self,true)
	for door: HubSpot in s.scene.spots:
		if door.get_meta("tower","")=="meta":
			s.focus = door
			break
	_joy(JOY_BUTTON_A)
	var task := s.overlay as Tower
	if not t.check(task!=null and not task.is_processing(),"motion-off tower opened with A"):
		await _clear(s,kept)
		return
	var glyph := task.question
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	t.check(not task.leaving,"no shortcut around the first stamp")
	_axis(0.8)
	task._stick(Vector2(0.05,0.05),0.4)
	_axis(0.45)
	_axis(0.95)
	t.check(task.drawing and task.stroke.size()==1,"dead zone and trigger hysteresis")
	_joy(JOY_BUTTON_RIGHT_STICK)
	_axis(0)
	t.check(not task.drawing and Tower.record().is_empty(),"R3 cancels without signing")
	_axis(1,JOY_AXIS_TRIGGER_LEFT)
	var path := Ink._unit(Ink.pattern(glyph))
	for i in range(1,path.size()):
		var delta := path[i]-path[i-1]
		task._stick(delta.normalized(),delta.length()*0.44)
	_axis(0)
	t.check(task.drawing,"wrong trigger release ignored")
	_axis(0,JOY_AXIS_TRIGGER_LEFT)
	t.check(task.passed and Tower.record().keys()==[glyph],"the real glyph earns its own stamp")
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	for i in 840:
		if not s._busy and s.state=="duel":
			break
		await get_tree().physics_frame
	var m := s.scene as DuelMatch
	if t.check(m!=null and m.court.has_node("DuelSpells/BeamContest"),"RB starts Ray practice"):
		t.check(not m.court.has_node("RivalLesson") and m.opts.tower_return=="tower_meta","one tutor, correct exit")
		t.eq(Save.get_value(Ink.STUDY,{}),kept[Ink.STUDY],"invitation grants no copied glyph")
	await _clear(s,kept)


func _ray(input: HubInput,ci: CasterInput) -> void:
	var pattern := stroke("M","beam",0.23,0.0,12,{"speed":1.2,"beam_hold_s":Tuning.f("casting.beam_hold_s")+0.12})
	var end := maxf(pattern.released_at,pattern.times[-1])
	var i := 1
	_axis(1)
	if not t.check(ci.drawing,"RT starts a stroke"):
		return
	var frame := 0
	while i<pattern.size() or frame/120.0<end:
		frame += 1
		while i<pattern.size() and pattern.times[i]<=frame/120.0:
			var delta := pattern.points[i]-pattern.points[i-1]
			input._stick(ci,delta.normalized(),delta.length()/(1.15*pattern.screen_size.y))
			i += 1
		await frames(1)
	t.eq(ci.hold_k,1.0,"the stick holds the flick until the ring closes")
	_axis(0)
	await frames(1)


func test_right_stick_writes_then_winds_a_live_ray_without_turning() -> void:
	if not t.check(Save._scratch,"isolated duel"):
		return
	var kept := {"settings":Save.get_value("settings",{}),"hub_place":Save.get_value("hub_place","court")}
	Save.set_value("settings",{"arrive":"court","swap_buttons":true})
	var s := AcademySession.start(self,true)
	await s._enter_academy_duel("training",{"mode":"bot","foe":"bot","bot_tier":2,"arena":"courtyard",
		"rival_lesson":"arcane","beam_lesson":true,"round_s":45.0,"final_test_at_s":35.0})
	var m := s.scene as DuelMatch
	if not t.check(m!=null and await Kit.fight(self,m),"Ray teacher ready"):
		await _clear(s,kept)
		return
	var contest := m.court.get_node("DuelSpells/BeamContest") as Contest
	var ci: CasterInput = m.inputs[0]
	var cs: Caster = m.casters[0]
	ci.frame_clock = true
	ci.cam.frame_clock = true
	ci.human = true
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT if ci.swap_buttons else MOUSE_BUTTON_LEFT
	mouse.pressed = true
	ci.press(ci.mouse_hand(mouse))
	t.check(ci.drawing and ci.stroke.hand==R,"mouse owns the wand before pausing")
	_joy(JOY_BUTTON_START)
	t.check(s.ui.paused and not ci.drawing,"Start cancels the mouse stroke")
	mouse.pressed = false
	get_viewport().push_input(mouse,true)
	if s.ui.paused:
		_joy(JOY_BUTTON_START)
	_axis(1)
	_axis(0.8)
	t.check(not s.ui.paused and ci.drawing and ci.stroke.hand==R,"RT draws after releasing the mouse in the pause menu despite mouse swap")
	s.input.release_controls()
	_axis(0.87)
	t.check(not ci.drawing and not ci.fire_held,"held trigger cannot redraw through a pause")
	_axis(0)
	await frames(45)
	await _ray(s.input,ci)
	if not t.check(cs.charge!=null and cs.charge.form=="beam","right stick produced a charged Fire Ray"):
		await _clear(s,kept)
		return
	# A held button alone does not prove a paid, eligible teacher Ray.
	var ready := false
	for i in 360:
		var aimed := BotAim.turn(ci,m.wizard(1).tip(),Vector2.ZERO,360.0,1.0/120.0)
		ready = aimed and m.inputs[1].fire_held and is_instance_valid(contest.channel[1]) and m.casters[1].beam_held()
		if ready or cs.charge==null:
			break
		await frames(1)
	t.check(not m.bot.history.any(func(item: Dictionary): return item.what == "pair"), "the tutor only demonstrates Rays")
	if not t.check(ready and cs.charge!=null,"teacher fires a real Ray while the player's charge is live"):
		print("Ray teacher actions ",m.bot.history)
		await _clear(s,kept)
		return
	_axis(1)
	for i in 110:
		if contest.center.is_finite():
			break
		await frames(1)
	if t.check(contest.center.is_finite() and ci.fire_held,"RT starts the collision"):
		var before: float = ci.cam.yaw
		for i in 130:
			if not contest.center.is_finite():
				break
			s.input._stick(ci,Vector2.RIGHT.rotated(i*TAU/41.0),1.0/120.0)
			await frames(1)
		t.check(absf(angle_difference(before,ci.cam.yaw))<0.01,"no double camera input")
		t.check(contest.winner==0 and contest.shove>0.0 and contest.strokes[0]>=2,"real pad loops win")
	_axis(0)
	t.check(not ci.fire_held and not ci.beam_circle.is_valid(),"trigger release clears control")
	await _clear(s,kept)
