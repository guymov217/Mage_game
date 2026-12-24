extends "res://tests/campaign_hand.gd"
## Input-only route through the journal, combat, letter rails and return.
## This is a scripted controller with access to live positions. It cannot
## evaluate human readability, difficulty, or enjoyment.
const Classroom := preload("res://scripts/ordan/hub/library_seminar.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Relay := preload("res://scripts/ordan/hub/library_relay.gd")
const LIMIT := 160
const RETRIES := 1
var early := Early.new()
var session: AcademySession
var results := []
var start_marks := []
var _deadline := -1
var _stage := ""
var _walked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var home := OS.get_environment("ORDAN_CAMPAIGN_HOME").replace("\\","/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME").replace("\\","/").simplify_path()
	var profile := OS.get_user_data_dir().replace("\\","/").simplify_path()
	if not home.is_absolute_path() or home!=config or not home.get_file().begins_with("campaign-seminar-") \
			or not profile.begins_with(home+"/") or Save.path!="user://test_save_%d.json"%OS.get_process_id() \
			or not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty() or DisplayServer.get_name()!="headless" \
			or Engine.physics_ticks_per_second!=120 or OS.get_cmdline_user_args()!=PackedStringArray(["--probe","seminar_route"]):
		printerr("Use the isolated seminar_route launcher.")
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
	for k: String in Classroom.BOOK+[Classroom.KEY,Classroom.MASTER,Journal.KEY,Exam.STAMP]:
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
	var passed := ok and unchanged and _walked
	print("SEMINAR_RESULT ",JSON.stringify({"source":"scripted_controller","passed":passed,
		"marks_unchanged":unchanged,"reason":reason,"walked":_walked,"casts":casts,"stages":results}))
	get_tree().quit(0 if passed else 1)


func _relay_action(r: Relay) -> Dictionary:
	if r.moving or r.reveal>=0.0:
		return {"wait":0.066}
	var gap := (r.feet()-r.d.player()).slide(Vector3.UP).length()
	if gap>0.48 and (not r.aligned() or gap>1.1):
		return {"toward":r.feet(),"stop":0.21,"timeout":3.3}
	var point := r.tile.position
	if r.jammed or (r.tide() and r.phase!=1):
		return {"school":"fire","aim":point,"size":0.25,"mana":25.0,"delay":0.51}
	if r.tide() and (r.gate_closed() or r.gate_time()>r.PERIOD-1.45):
		return {"wait":0.10}
	if r.stage==1:
		return {"school":"air","form":"burst","aim":point,"size":0.37,"mana":25.0,"delay":0.43}
	return {"school":"earth","aim":point,"size":0.26,"mana":26.0,"delay":0.49}


func _ready_room(last: int) -> bool:
	if session._busy or session.state!="course" or not session.scene is Classroom:
		return false
	var course := session.scene as Classroom
	return not course._changing and is_instance_valid(course.trial) and course.trial.get_instance_id()!=last


func _play() -> void:
	start_marks = _marks()
	_watch("journal")
	session = AcademySession.start(self,true)
	await frames(6)
	if not session.in_hub or not session.scene is AcademyHub:
		_finish_run(false,"No Academy hub")
		return
	hit_key(KEY_F4)
	await frames(2)
	if not session.overlay is Journal:
		_finish_run(false,"Journal did not open")
		return
	print("SEMINAR_START ",JSON.stringify({"source":"scripted_controller","keys":["F4","Left","M"]}))
	hit_key(KEY_LEFT)
	hit_key(KEY_M)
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
		var r := d.mystery as Relay
		if route.index!=room or d.get_meta("seminar_stage",-1)!=room or d.activity!="seminar" or r==null \
				or d.active.is_empty() or d.mixed!=(room==2) or r.tile!=null or d.has_meta("story_beat"):
			_finish_run(false,"Unexpected room")
			return
		current_beat = room
		previous = d.get_instance_id()
		var start := d.clock
		var before := casts
		var n := 0
		var last_phase := -1
		var cleared_at := -1.0
		var combat_casts := 0
		var foes := {}
		for a: Creature in d.active:
			foes[a.cid] = int(foes.get(a.cid,0))+1
		print("SEMINAR_ROOM ",JSON.stringify({"room":room,"attempt":attempt,"foes":foes}))
		attach(d)
		_watch("room %d" % room,LIMIT)
		while not stopped and not d.finished:
			var action := {"wait":0.08}
			if r.tile==null:
				var foe := Early.nearest(d)
				if foe:
					action = early._library(d,foe,n)
			else:
				if cleared_at<0.0:
					cleared_at = d.clock-start
					combat_casts = casts-before
				if last_phase!=r.phase:
					last_phase = r.phase
					print("SEMINAR_BEND ",JSON.stringify({"room":room,"stop":r.phase,"steps":r.track.size()-1,
						"clock":snappedf(d.clock,0.01),"jammed":r.jammed,"bars":r.tide(),"at":_xyz(r.tile.position)}))
				action = _relay_action(r)
			var p := d.player()
			await act(d,action)
			if action.has("toward") and (d.player()-p).slide(Vector3.UP).length()>0.5:
				_walked = true
			n += 1
		if stopped:
			return
		release_controls()
		var summary := {"room":room,"attempt":attempt,"won":d.victory,"foes":foes,"walks":walks,
			"gestures":gestures,"casts":casts-before,"combat_casts":combat_casts,"bends":r.phase,
			"combat_s":snappedf(cleared_at,0.01),"elapsed_s":snappedf(d.clock-start,0.01)}
		results.append(summary)
		print("SEMINAR_STEP ",JSON.stringify(summary))
		if _marks()!=start_marks:
			_finish_run(false,"Practice changed progress")
			return
		if d.victory:
			if r.completed<0.0 or r.phase!=r.track.size()-1 or cleared_at<=0.0 or combat_casts<1 or casts-before<=combat_casts:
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
		_finish_run(true,"Returned to courtyard")
