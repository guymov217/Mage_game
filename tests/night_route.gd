extends "res://tests/campaign_hand.gd"
## Input-only route through the west door, bindery, mixed fight and return.
## This is a scripted controller with access to live positions. It cannot
## evaluate human readability, difficulty, or enjoyment.
const Classroom := preload("res://scripts/ordan/hub/night_watch.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Workbench := preload("res://scripts/ordan/hub/night_bindery.gd")
const LIMIT := 160
const RETRIES := 1
var early := Early.new()
var session: AcademySession
var results := []
var start_marks := []
var _deadline := -1
var _stage := ""
var _walked := false
var _entered := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var home := OS.get_environment("ORDAN_CAMPAIGN_HOME").replace("\\","/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME").replace("\\","/").simplify_path()
	var profile := OS.get_user_data_dir().replace("\\","/").simplify_path()
	if not home.is_absolute_path() or home!=config or not home.get_file().begins_with("campaign-night-") \
			or not profile.begins_with(home+"/") or Save.path!="user://test_save_%d.json"%OS.get_process_id() \
			or not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty() or DisplayServer.get_name()!="headless" \
			or Engine.physics_ticks_per_second!=120 or OS.get_cmdline_user_args()!=PackedStringArray(["--probe","night_route"]):
		printerr("Use the isolated night_route launcher.")
		get_tree().quit(2)
		return
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(Save.PATH+suffix):
			printerr("A fresh disposable profile is required.")
			get_tree().quit(2)
			return
	call_deferred("_play")


func _marks() -> Array:
	var values := []
	for k: String in Classroom.BOOK+[Classroom.KEY,Classroom.MASTER,Journal.KEY,Exam.STAMP,"first_lesson_done"]:
		values.append(Save.get_value(k,null))
	return values


func _watch(what: String, seconds := 30) -> void:
	_stage = what
	_deadline = Engine.get_physics_frames()+seconds*Engine.physics_ticks_per_second


func _physics_process(_dt: float) -> void:
	if not stopped and _deadline>=0 and Engine.get_physics_frames()>=_deadline:
		_finish_run(false,"Timeout in "+_stage)


func _finish_run(ok: bool, reason: String) -> void:
	if stopped:
		return
	stopped = true
	release_controls()
	var unchanged := _marks()==start_marks
	var passed := ok and unchanged and _walked and _entered
	print("NIGHT_RESULT ",JSON.stringify({"source":"scripted_controller","passed":passed,
		"marks_unchanged":unchanged,"reason":reason,"door":_entered,"walked":_walked,"casts":casts,"stages":results}))
	get_tree().quit(0 if passed else 1)


func _to_door(h: AcademyHub) -> bool:
	h.caster.frame_clock = true
	h.magister.frame_clock = true
	hit_key(KEY_SHIFT)
	var start := h.player_pos()
	# North first to pass the Waystand, then west above the lamp post.
	# Pass south of the lectern, between the book and candelabrum.
	for corner: Vector2 in [Vector2(0,-9.68),Vector2(-9.95,-9.68),Vector2(-11.29,-8.51),
			Vector2(-14.34,-8.51),Vector2(-15.68,-7.07),Vector2(-18.21,-7.07)]:
		var target := Vector3(corner.x,0,corner.y)
		for i in 7*Engine.physics_ticks_per_second:
			if stopped:
				return false
			var v := (target-h.player_pos()).slide(Vector3.UP)
			if v.length()<=0.21:
				break
			v = v.normalized()
			_move(Vector2(v.dot(h.magister.flat_right()),v.dot(h.magister.flat_forward())))
			await get_tree().physics_frame
		_move(Vector2.ZERO)
		await frames(12)
		print("NIGHT_WALK ",JSON.stringify({"toward":_xyz(target),"position":_xyz(h.player_pos())}))
		if (target-h.player_pos()).slide(Vector3.UP).length()>0.72:
			return false
	if start.distance_to(h.player_pos())<17.0:
		return false
	for door: HubSpot in h.spots:
		if door.verb!="Nera's night watch":
			continue
		for i in 120:
			if stopped:
				return false
			_point(h.caster,door.global_position)
			await get_tree().physics_frame
			if i>=12 and session.focus==door:
				hit_key(KEY_E)
				return true
	return false


func _solve(m: Workbench, n: int) -> Dictionary:
	if m.completed>=0.0:
		return {"wait":0.09}
	if m.exam:
		var foe := Early.nearest(m.d)
		if foe:
			return early._library(m.d,foe,n)
		return {"wait":0.09}
	if m.river:
		if m.phase==0:
			if m.holding>=0.0:
				return {"wait":0.10}
			return {"school":"earth","form":"wall","size":0.30,"mana":34.0,"aim":m.GRATE,"delay":0.95}
		return {"school":"water","size":0.30,"aim":m.PRESS,"delay":0.58}
	if m.phase==0:
		var steam := Early._steam_parameters()
		steam.merge({"school":"fire","payload":"water","aim":m.BOILER,"delay":0.58})
		return steam
	if not m.airborne():
		return {"wait":0.09}
	if not m.close() or (m.FEET-m.d.player()).slide(Vector3.UP).length()>0.56:
		return {"toward":m.FEET,"stop":0.20,"timeout":3.3}
	return {"school":"air","form":"burst","size":0.37,"mana":25.0,"aim":m.WING,"delay":0.50}


func _ready_room(last: int) -> bool:
	if session._busy or session.state!="course" or not session.scene is Classroom:
		return false
	var course := session.scene as Classroom
	return not course._changing and is_instance_valid(course.trial) and course.trial.get_instance_id()!=last


func _play() -> void:
	start_marks = _marks()
	_watch("library door",55)
	session = AcademySession.start(self,true)
	await frames(8)
	if not session.in_hub or not session.scene is AcademyHub:
		_finish_run(false,"No Academy hub")
		return
	_entered = await _to_door(session.scene as AcademyHub)
	if not _entered:
		_finish_run(false,"Unable to reach the library door")
		return
	var room := 0
	var previous := 0
	var attempt := 1
	while not stopped and room<3:
		_watch("opening room %d" % room)
		while not stopped and not _ready_room(previous):
			await get_tree().physics_frame
		if stopped:
			return
		var route := session.scene as Classroom
		var d := route.trial
		var m := d.mystery as Workbench
		var foes := {}
		for a: Creature in d.active:
			foes[a.cid] = int(foes.get(a.cid,0))+1
		print("NIGHT_ROOM ",JSON.stringify({"room":room,"attempt":attempt,"foes":foes}))
		var expected := {"ink_drops":8,"foldling_crane":2} if room==2 else {}
		if route.index!=room or d.activity!=Classroom.TASK[room] or d.has_meta("story_beat") \
				or m==null or m.exam!=(room==2) or d.mixed!=(room==2) or foes!=expected:
			_finish_run(false,"Unexpected room")
			return
		current_beat = room
		previous = d.get_instance_id()
		var start := d.clock
		var before := casts
		var n := 0
		attach(d)
		_watch("room %d" % room,LIMIT)
		while not stopped and not d.finished:
			var plan := _solve(m,n)
			var p := d.player()
			await act(d,plan)
			if room==1 and plan.has("toward") and (d.player()-p).slide(Vector3.UP).length()>1.0:
				_walked = true
			n += 1
		if stopped:
			return
		release_controls()
		var summary := {"room":room,"attempt":attempt,"won":d.victory,"foes":foes,"walks":walks,
			"gestures":gestures,"casts":casts-before,"phase":m.phase,
			"solved_s":snappedf(m.completed-start,0.01),"elapsed_s":snappedf(d.clock-start,0.01)}
		results.append(summary)
		print("NIGHT_STEP ",JSON.stringify(summary))
		if _marks()!=start_marks:
			_finish_run(false,"Watch changed progress")
			return
		if d.victory:
			if m.completed<0.0 or casts<=before or (room==2 and not d.active.is_empty()) \
					or (room<2 and (m.phase!=2 or casts-before<2)):
				_finish_run(false,"Incomplete victory")
				return
			room += 1
			attempt = 1
		else:
			attempt += 1
			if attempt>RETRIES+1:
				_finish_run(false,"Repeat defeat")
				return
		await frames(2)
		hit_key(KEY_ENTER)
	_watch("return")
	while not stopped and (session._busy or not session.in_hub or not session.scene is AcademyHub):
		await get_tree().physics_frame
	if not stopped:
		_finish_run(true,"Returned to the Academy")
