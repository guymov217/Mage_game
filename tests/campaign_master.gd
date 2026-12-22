extends "res://tests/campaign_hand.gd"
## Opt-in, scripted Master combat regression. See campaign_master.md.
## Pick a room directly, read live enemy poses, then play via viewport events.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const LIMIT := 64
const TURN_LIMIT := 380
var _early := Early.new()
var _late := Late.new()
var _deadline := -1
var _cancels := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[0] != "--probe" or args[1] != "campaign_master" \
			or args[2] != "--rooms" or not _isolated():
		printerr("Use tests/campaign_master.py with a private probe profile.")
		get_tree().quit(2)
		return
	var rooms: Array[int] = []
	for key in args[3].split(","):
		var number := int(key)
		if str(number) != key or number < 1 or number > Course.route().size() or number in rooms:
			printerr("Invalid or repeated Master room ",key)
			get_tree().quit(2)
			return
		rooms.append(number)
	_run(rooms)


func _isolated() -> bool:
	var home := OS.get_environment("ORDAN_CAMPAIGN_HOME").replace("\\","/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME")
	var user := OS.get_user_data_dir().replace("\\","/").simplify_path()
	return DisplayServer.get_name() == "headless" and Engine.physics_ticks_per_second == 120 \
			and Save.path == "user://test_save_%d.json" % OS.get_process_id() \
			and home.is_absolute_path() and home.get_file().begins_with("campaign-master-") \
			and home == config.replace("\\","/").simplify_path() and user.begins_with(home + "/") \
			and OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty()


func _physics_process(_dt: float) -> void:
	# Also bound a held stroke or a stopped room clock inside act().
	if _deadline >= 0 and Engine.get_physics_frames() >= _deadline:
		stopped = true


func _run(rooms: Array[int]) -> void:
	var failures: Array[int] = []
	for number in rooms:
		Save.reset()
		Fighter._listed.clear()
		# As in runner.gd, retain the old world until the viewport detaches.
		var previous := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous = null
		seed(hash("campaign_master_%d" % number))
		var room := Course.new()
		add_child(room)
		room.prepare(true,false,-1,"expert")
		room.index = number - 1
		room.open_prepared()
		# The final beat for each room is the fight, after any puzzle.
		current_beat = Course.ROOMS.rfind(room.index)
		var id: String = Course.route()[room.index]
		print("MASTER_OPEN ",JSON.stringify({"index":number,"id":id,"beat":current_beat,
				"source":"scripted_controller","difficulty":room.trial.difficulty}))
		var result: Dictionary = await _play(room.trial,id)
		result.index = number
		result.id = id
		if not result.won:
			failures.append(number)
		release_controls()
		room.queue_free()
		await frames(4)
		Physique.forced = ""
		print("MASTER_RESULT ",JSON.stringify(result))
	print("MASTER_SUMMARY ",JSON.stringify({"rooms":rooms,"failed":failures}))
	get_tree().quit(0 if failures.is_empty() else 1)


func _play(d: CreatureDirector, id: String) -> Dictionary:
	if current_beat < 0 or Course.TASKS[current_beat] != "" or d.activity != "expert" \
			or d.difficulty != "hard" or d.challenge == null or d.active.is_empty():
		return {"won":false,"reason":"Missing Master fight, opponents or hazards"}
	_late = Late.new() # Discard the previous Double's remembered answer.
	stopped = false
	_cancels = 0
	var before := casts
	var n := 0
	var reason := ""
	attach(d)
	_deadline = Engine.get_physics_frames() + Engine.physics_ticks_per_second * LIMIT
	while not stopped and not d.finished and n < TURN_LIMIT:
		if id == "wandering_echo":
			await _echo(d)
		else:
			var plan := _plan(d,id,n)
			if plan.is_empty() or plan.has("error"):
				reason = plan.get("error","Empty input plan")
				break
			await act(d,plan)
		n += 1
	_deadline = -1
	if reason.is_empty():
		if stopped:
			reason = "Physics timeout"
		elif not d.finished:
			reason = "Turn limit"
		elif not d.victory:
			reason = "Defeat"
		elif casts == before and _cancels == 0:
			reason = "No confirmed cast or cancellation"
	var result := {"won":reason.is_empty(),"reason":reason,"turns":n,"casts":casts-before,
			"gestures":gestures,"walks":walks,"cancels":_cancels,"seconds":snappedf(d.clock,0.01)}
	if not reason.is_empty():
		result.mana = snappedf(d.caster.pool.mana,0.1)
		result.status = d.status
		result.position = _xyz(d.player())
		result.enemies = []
		for a: Creature in d.active:
			result.enemies.append({"id":a.cid,"position":_xyz(a.pos()),"stage":a.memory.get("stage",-1),
					"move":a.memory.get("move",a.memory.get("state",""))})
	return result


func _plan(d: CreatureDirector, id: String, n: int) -> Dictionary:
	# Summoned adds can be closer than the required boss.
	if id in ["ink_whale","moth_mother"]:
		for boss: Creature in d.active:
			if boss.cid != id:
				continue
			if id == "ink_whale":
				return _late._whale(d,boss)
			if boss.age < boss.memory.guard_until:
				return {"wait":0.11}
			return {"school":"water" if d.Boss.Mother.opening(boss) else "earth","size":0.26,
					"aim":func(): return d.Boss.Mother.aim(boss),"delay":0.40}
		return {"wait":0.10}
	var plan := _early.next(current_beat,d,n,d.clock) if current_beat < 16 \
			else _late.next(current_beat,d,n,d.clock)
	if not plan.has("school"):
		return plan
	match id:
		"devouring_cloud":
			plan.merge({"delay":0.10,"speed":1.45,"noise":0.0},true)
		"mirror_double":
			# Use short Bursts for the three samples. Aim a Bolt at the answer.
			plan.merge({"delay":0.10,"speed":1.58,"noise":0.0},true)
			if plan.aim is Vector3:
				plan.merge({"size":0.21,"form":"burst","mana":14},true)
		"forgotten_lecturer":
			# In Master the spare glyph can change the expected lesson.
			var m := d.active[0].memory
			plan.merge({"school":m.lesson,"payload":m.payload if m.phase=="seminar" else "",
					"delay":0.08,"speed":1.45,"noise":0.0},true)
	return plan


func _echo(d: CreatureDirector) -> void:
	var a := Early.nearest(d)
	if a == null:
		await act(d,{"wait":0.10})
	elif d.player().distance_to(a.pos()) > 6.6:
		await act(d,{"toward":a.pos(),"timeout":0.45,"stop":4.0})
	else:
		# Erase a partial stroke with the middle button in earshot.
		_button(MOUSE_BUTTON_LEFT,true)
		await frames(8)
		_motion(Vector2(46,-100))
		await frames(7)
		_button(MOUSE_BUTTON_MIDDLE,true)
		await frames(5)
		release_controls()
		await frames(15)
		var reason: String = d.caster.last_cancel.get("reason","")
		if reason == "button":
			_cancels += 1
		print("MASTER_CANCEL ",JSON.stringify({"reason":reason,"remaining":d.active.size()}))
