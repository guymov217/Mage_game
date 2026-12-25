extends "res://tests/duel_a_kit.gd"
## Route tests exercise the journal, ordinary retries, final return and
## save isolation. Physics tests remove enemies as a fixture, then require
## real recognised releases and swept spell contacts to solve each press.
const Seminar := preload("res://scripts/ordan/hub/library_seminar.gd")
const Relay := preload("res://scripts/ordan/hub/library_relay.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")


func _press_key(code: Key) -> void:
	for state in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = state
		get_viewport().push_input(event)
	await frames(1)


func _progress() -> Array:
	var items := [Exam.complete(),Exam.graduated(),Journal.saved_seals()]
	for key: String in Seminar.BOOK+[Seminar.KEY,Seminar.MASTER]:
		items.append(Save.get_value(key,null))
	return items


func _settle(s: AcademySession) -> void:
	for i in 520:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"session did not finish transition")


func test_journal_retry_and_return_preserve_records() -> void:
	var place: Variant = Save.get_value("hub_place","court")
	var before := _progress()
	var session := AcademySession.start(self,true)
	await _press_key(KEY_F4)
	t.check(session.overlay is Journal,"journal is reachable")
	await _press_key(KEY_LEFT)
	await _press_key(KEY_M)
	await _settle(session)
	var course := session.scene as Seminar
	if t.check(course!=null,"journal M opens only the optional route"):
		t.check(course.trial.yard.name=="LibraryDuel" and course.trial.activity=="seminar","real library")
		var old := course.trial.get_instance_id()
		await _press_key(KEY_HOME)
		await frames(6)
		t.check(course.index==0 and course.trial.get_instance_id()!=old,"Home rebuilds just this room")
		for i in 3:
			var d := course.trial
			t.eq(d.get_meta("seminar_stage",-1),i,"three independent encounters")
			t.check(d.mixed==(i==2) and not d.active.is_empty(),"chapter pairing")
			t.check(d.mystery.tile==null and not d.has_meta("story_beat"),"fight before puzzle, separate story")
			# Navigation only. The other tests solve the real mechanisms.
			d._finish(true)
			await _press_key(KEY_ENTER)
			await frames(6)
		await _settle(session)
		t.check(session.in_hub and session.scene is AcademyHub,"last press returns to the courtyard")
	t.eq(_progress(),before,"no chapter, course, Master, seal or exam progress")
	session.queue_free()
	await frames(2)
	Save.set_value("hub_place",place)
	Breakable.quiet = false
	Physique.forced = ""


func _room(i: int) -> Seminar:
	var route := Seminar.new()
	add_child(route)
	route.prepare(true)
	route.index = i
	route.open_prepared()
	var d := route.trial
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	t.check(not d.active.is_empty() and d.mystery.tile==null,"no spell blocker during combat")
	for a: Creature in d.active.duplicate():
		d.defeat(a,false)
	await frames(15)
	var r: Relay = d.mystery
	t.check(not d.finished and r.tile!=null,"final enemy unlocks the printing press")
	r.art = Relay.Art.new()
	r.add_child(r.art)
	r.art.build(r)
	return route


func _stand(r: Relay, opposite := false) -> void:
	var axis := r.axis() * (-1.0 if opposite else 1.0)
	var spot := r.feet() if not opposite else r.tile.position.slide(Vector3.UP)-axis*2.5
	r.d.wizard.f.teleport(spot+Vector3.UP*1.12,true)
	r.d.yard.magister.yaw = atan2(axis.x,axis.z)
	r.d.wizard.face_yaw = r.d.yard.magister.yaw
	await frames(48)


func _cast(r: Relay, school: String, delta := Vector3.ZERO) -> void:
	var d := r.d
	var point := r.tile.position+delta
	var camera := d.yard.magister
	var sight := point-camera.pivot()-Vector3.UP*Tuning.f("camera.height_m")
	var side := Tuning.f("camera.side_m")*(-1.0 if d.wizard.wand_side()=="L" else 1.0)
	var reach := Vector2(sight.x,sight.z).length()
	camera.yaw = atan2(sight.x,sight.z)+asin(clampf(side/maxf(reach,0.01),-1.0,1.0))
	camera.pitch = atan2(sight.y,sqrt(maxf(0.0,reach*reach-side*side)))
	camera.place(0.0)
	var form := "burst" if school=="air" else "bolt"
	d.caster._on_released(stroke(d.glyph(school),form,0.31,0.15,7181),point)
	if d.yard.caster.charged():
		d.caster.fire(d.caster.aim_at())


func _cleanup(route: Seminar) -> void:
	done(route.trial.yard)
	route.queue_free()
	await frames(3)


func test_dry_align_and_turn() -> void:
	var route := await _room(0)
	var r: Relay = route.trial.mystery
	t.eq(r.lesson().school,"fire","first letter is covered in ink")
	_cast(r,"fire",Vector3.BACK*1.85)
	await frames(89)
	t.check(r.jammed,"a recognisable miss cannot dry the letter")
	_cast(r,"fire")
	await frames(89)
	t.check(not r.jammed and r.lesson().school=="earth","drying reveals the Earth lesson")
	await _stand(r,true)
	_cast(r,"earth")
	await frames(115)
	t.check(r.phase==0 and r.rebound>=0.0,"an impact from the wrong side cannot turn the ratchet")
	for step in 2:
		await _stand(r)
		_cast(r,"earth")
		await frames(145)
		t.eq(r.phase,step+1,"exactly one bend per contact")
	t.check(r.reveal>=0.0 and not route.trial.finished,"show opening before victory")
	await frames(255)
	t.check(route.trial.victory and r.completed>=0.0,"first press opens")
	await _cleanup(route)


func test_paper_wings_require_a_close_burst() -> void:
	var route := await _room(1)
	var r: Relay = route.trial.mystery
	t.check(r.art.wings.size()==2 and not r.lesson().bolt,"paper wings teach Air Burst")
	# Large glyphs extend a cone. Move to the rear margin so even a full
	# Burst cannot touch the tile, rather than assuming a fixed spawn gap.
	r.d.wizard.f.teleport(Vector3(-8.74,1.12,r.track[0].z),true)
	await frames(42)
	t.check(r.d.hand().distance_to(r.tile.position)>5.0,"safely outside cone reach")
	_cast(r,"air")
	await frames(102)
	t.eq(r.phase,0,"an out-of-range cone cannot help")
	for step in 3:
		await _stand(r)
		if step==1:
			t.check(r.jammed,"the middle joint is glued")
			_cast(r,"fire")
			await frames(94)
		_cast(r,"air")
		await frames(124)
		t.eq(r.phase,step+1,"winged letter reaches its next stop")
	await frames(284)
	t.check(route.trial.victory,"foldling press restored")
	await _cleanup(route)


func test_ink_bars_return_to_last_mark_and_can_be_dried() -> void:
	var route := await _room(2)
	var r: Relay = route.trial.mystery
	for step in 5:
		await _stand(r)
		if step==1:
			t.check(r.gate_closed(),"gate rises after first turn")
			_cast(r,"earth")
			await frames(155)
			t.check(r.phase==1 and r.tile.position.is_equal_approx(r.track[1]),"the shutter only undoes its own leg")
			await frames(285)
			t.check(not r.gate_closed(),"a safe crossing follows")
		elif step in [2,3,4]:
			t.check(r.jammed or r.gate_closed(),"next lock is visible")
			_cast(r,"fire")
			await frames(114)
			t.check(r.cleared and not r.gate_closed(),"Fire keeps this crossing open")
		_cast(r,"earth")
		await frames(139)
		t.eq(r.phase,step+1,"letter arrives at the next notch")
	await frames(250)
	t.check(route.trial.victory and r.art.whale.visible,"last page foreshadows the ink whale")
	await _cleanup(route)
