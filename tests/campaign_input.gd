extends "res://tests/campaign_hand.gd"
## Instrumentation only. Uses action policies with privileged knowledge of
## live positions and clocks. This is NOT evidence from a player or an agent.
## See campaign_input.md for the isolated launcher and fresh/resume rules.

const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const Legs := preload("res://tests/living_legs.gd")
const Eyes := preload("res://tests/living_eyes.gd")
## The seven bosses of the story beat a man who stands still: there he fights on the body and with the eyes of living_bosses.gd.
## So do the eight ordinary fights that go on (living_fights.md).
const BOSSES := [6,10,15,20,24,29,33]
const FIRST_LATE := 16
const FINAL := 34
var early := Early.new()
var late := Late.new()
var legs := Legs.new()
var eyes := Eyes.new()
var persistent := false
var checkpoint_after := -1
var through := 15
var retry_limit := 1
var seconds_per_beat := 100
var profile := ""
var campaign: AcademySession
var wins := []
var failures := []
var initial := -1
var _deadline := -1
var _stage := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _isolated():
		printerr("Campaign replay requires a dedicated empty campaign-* APPDATA and ORDAN_CAMPAIGN_HOME. Use --resume only with a saved scene run.")
		get_tree().quit(2)
		return
	# The persistent scene bypasses main.gd. Probe entry already has its observer.
	if persistent and OS.get_environment("ORDAN_QA_CAPTURE") == "script":
		add_child(load("res://scripts/qa/play_coverage.gd").new())
	call_deferred("_start")


func _isolated() -> bool:
	var args := OS.get_cmdline_user_args()
	persistent = not args.has("--probe")
	var home := OS.get_environment("ORDAN_CAMPAIGN_HOME").replace("\\", "/").simplify_path()
	var config := OS.get_environment("APPDATA" if OS.get_name()=="Windows" else "XDG_DATA_HOME").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	profile = home.get_file()
	if not home.is_absolute_path() or home != config or not profile.begins_with("campaign-") \
			or not user.begins_with(home + "/") or not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty():
		return false
	var expected := Save.PATH if persistent else "user://test_save_%d.json" % OS.get_process_id()
	if Save.path != expected or Engine.physics_ticks_per_second != 120:
		return false
	var resume := args.has("--resume")
	var options := {"--through":15,"--checkpoint-after":-1,"--retries":1,"--beat-seconds":100}
	var i := 0
	while i < args.size():
		var flag := args[i]
		if flag == "--resume":
			i += 1
			continue
		if i+1 >= args.size():
			return false
		if flag == "--probe" and args[i+1] == "campaign_input":
			i += 2
			continue
		if not options.has(flag) or not args[i+1].is_valid_int():
			return false
		options[flag] = int(args[i+1])
		i += 2
	through = options["--through"]
	checkpoint_after = options["--checkpoint-after"]
	retry_limit = options["--retries"]
	seconds_per_beat = options["--beat-seconds"]
	if through < 0 or through > FINAL or checkpoint_after < -1 or checkpoint_after >= FINAL \
			or checkpoint_after > through or retry_limit < 0 or retry_limit > 5 \
			or seconds_per_beat < 15 or seconds_per_beat > 600:
		return false
	if not persistent and (resume or checkpoint_after >= 0):
		return false
	# Save._ready() owns normal loading. No seeding bookmarks, copying or
	# switching save paths, changing equipment or writing probe flags.
	if resume:
		if not FileAccess.file_exists(Save.PATH) or Exam.graduated():
			return false
		initial = _resume_beat()
		if initial == 0:
			return false
	else:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(Save.PATH + suffix):
				return false
		initial = 0
	return initial <= through and (checkpoint_after < 0 or initial <= checkpoint_after)


func _resume_beat() -> int:
	if Exam.complete():
		return FINAL
	var chapter := Course.resume_chapter()
	return int(Course.STARTS[chapter]) + Course.bookmark(chapter)


func _watch(what: String, seconds: int) -> void:
	_stage = what
	_deadline = Engine.get_physics_frames() + seconds * Engine.physics_ticks_per_second


func _physics_process(_dt: float) -> void:
	if not stopped and _deadline >= 0 and Engine.get_physics_frames() >= _deadline:
		_close(false, "Timeout in " + _stage)


func _close(ok: bool, reason: String) -> void:
	if stopped:
		return
	stopped = true
	print("CAMPAIGN_RESULT ", JSON.stringify({"source":"scripted_controller", "passed":ok, "reason":reason,
		"profile":profile, "persistent":persistent, "initial":initial, "won":wins, "losses":failures,
		"through":through, "next":null if Exam.graduated() else _resume_beat(),
		"graduated":Exam.graduated(), "casts":casts}))
	get_tree().quit(0 if ok else 1)


func _ready_for(expected: int, previous: int) -> bool:
	if campaign._busy or not is_instance_valid(campaign.scene):
		return false
	if expected == FINAL:
		return campaign.state == "duel" and campaign.scene is DuelMatch and campaign.scene.rector
	if campaign.state != "course" or not campaign.scene is Course:
		return false
	var course := campaign.scene as Course
	return not course._changing and is_instance_valid(course.trial) and course.trial.get_instance_id() != previous


func _disk_bookmark(beat: int) -> bool:
	if not persistent:
		return true
	var save: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	var chapter := Course.STARTS.bsearch(beat, false)-1
	return save is Dictionary and int(save.get(Course.BOOK[chapter],-1)) == beat-int(Course.STARTS[chapter])+1


func _disk_stamp() -> bool:
	if not persistent:
		return true
	var save: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	return save is Dictionary and save.get(Exam.STAMP,"") == "seal"


func _start() -> void:
	_watch("hub", 30)
	campaign = AcademySession.start(self, DisplayServer.get_name() == "headless")
	await frames(6)
	if not campaign.in_hub or not campaign.scene is AcademyHub:
		_close(false,"No Academy hub")
		return
	print("CAMPAIGN_START ",JSON.stringify({"source":"scripted_controller","profile":profile,
		"persistent":persistent,"initial":initial,"through":through,"checkpoint_after":checkpoint_after}))
	hit_key(KEY_F5)
	var expected := initial
	var previous := 0
	var tries := 0
	while not stopped:
		_watch("loading %d" % expected, 30)
		while not stopped and not _ready_for(expected,previous):
			await get_tree().physics_frame
		if stopped:
			return
		var course := campaign.scene as Course
		if expected < FINAL and (course.beat != expected or course.trial.get_meta("story_beat",-1) != expected or course.mode != "story"):
			_close(false,"Expected story beat %d, received %d" % [expected, course.beat])
			return
		if expected > through or (checkpoint_after >= 0 and expected > checkpoint_after):
			_close(true,"checkpoint" if checkpoint_after >= 0 else "range completed")
			return
		if expected == FINAL:
			current_beat = FINAL
			_watch("Rector",360)
			var passed := await late.rector(self,campaign)
			if passed and Exam.graduated() and _disk_stamp():
				wins.append(FINAL)
				_close(true,"graduated")
			else:
				failures.append(FINAL)
				_close(false,"Rector did not award the seal")
			return
		var d := course.trial
		previous = d.get_instance_id()
		current_beat = expected
		_watch("beat %d" % expected, seconds_per_beat)
		print("CAMPAIGN_ROOM ",JSON.stringify({"beat":expected,"room":d.yard.name,"trial":d.activity,
			"encounter":Course.route()[course.index],"attempt":tries+1}))
		var start := d.clock
		var before := casts
		var n := 0
		attach(d)
		var boss := expected in BOSSES or (d.activity == "" and expected in legs.Course.values().map(func(n) -> int: return int(n)))
		if boss:
			legs.dice.seed = hash([expected,tries])
			legs.begin(self,d,true)
			eyes.begin(self,d)
		await read_opening(d)
		while not stopped and not d.finished:
			var action: Dictionary
			if boss and legs.busy():
				await _rest(d,0.02)
				continue
			if boss:
				action = legs.plan(d)
			if not action.is_empty():
				pass
			elif expected < FIRST_LATE:
				action = early.next(expected,d,n,d.clock-start)
			else:
				action = late.next(expected,d,n,d.clock-start)
			if action.has("error"):
				_close(false,action.error)
				return
			if boss and (action.has("move") or action.has("toward")):
				action = {"wait":0.08}   # (his legs carry him where he wants to be)
			await act(d,action)
			n += 1
		if boss:
			legs.end()
			eyes.end()
		if stopped:
			return
		release_controls()
		print("CAMPAIGN_STEP ",JSON.stringify({"beat":expected,"won":d.victory,"turns":n,
			"gestures":gestures,"walks":walks,"casts":casts-before,
			"seconds":snappedf(d.clock-start,0.001),"attempt":tries+1,"next":_resume_beat()}))
		if d.victory:
			if _resume_beat() != expected+1 or not _disk_bookmark(expected):
				_close(false,"Missing game-written checkpoint for %d" % expected)
				return
			wins.append(expected)
			tries = 0
			expected += 1
		else:
			failures.append(expected)
			tries += 1
			if tries > retry_limit or _resume_beat() != expected:
				_close(false,"Lost at beat %d" % expected)
				return
		# A normal victory advances. On a real loss the same key retries.
		await frames(2)
		hit_key(KEY_ENTER)


# ------------------------------------------------------------------------------------- against a boss (living_bosses.gd)

func stride(axis: Vector2) -> void:
	super._move(axis)


## His legs are their own while they move.
func _move(axis: Vector2) -> void:
	if not legs.on:
		super(axis)


## He draws with his eyes on the fight, and looks at his mark only to send the spell.
func _ready_aim(d: CreatureDirector, plan: Dictionary) -> void:
	if not legs.on:
		await super(d,plan)


func _wait_look(ci: CasterInput, plan: Dictionary) -> void:
	if not legs.on:
		super(ci,plan)


func _align(d: CreatureDirector, raw: Variant, limit: int) -> void:
	if not legs.on:
		await super(d,raw,limit)
		return
	eyes.aiming = true
	await super(d,raw,72)
	eyes.until = d.clock+0.12
	eyes.aiming = false


func _point(ci: CasterInput, at: Vector3) -> bool:
	if not legs.on:
		return super(ci,at)
	return eyes.turn(ci,at,320.0) if at.is_finite() else false


## How whole he is, 0..1: his blood and the worst of his trunk and head.
static func vigour(f: Fighter) -> float:
	return 0.0 if not f.alive else clampf(minf(f.blood/100.0,minf(f.torso.hp,f.head.hp)/100.0),0.0,1.0)
