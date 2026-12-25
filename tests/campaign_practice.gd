extends "res://tests/campaign_input.gd"
## Independent isolated profile and device policy, shared story solutions.
## Drive the actual lesson, settings and exam via viewport events. Read-only
## knowledge of live targets/timers is still automation. No Save writes.
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Mouse := preload("res://scripts/ordan/mouse_sensitivity.gd")
const ExamHand := preload("res://tests/campaign_practice_exam.gd")
const STYLES := {
	"careful":{"swap":false,"aim":75,"draw":75,"rate":0.96,"scale":1.03,"noise":0.72,
		"degrees":270.0,"settle":0.86,"rhythm":1.08,"seed":3371},
	"brisk":{"swap":true,"aim":125,"draw":125,"rate":1.08,"scale":0.97,"noise":1.12,
		"degrees":355.0,"settle":0.96,"rhythm":0.95,"seed":6043}}
var style: Dictionary
var _mode := ""
var _restart_id := 0
var _home_confirmed := false
var _drawing_samples := false
var _sequence := 0


func _isolated() -> bool:
	_mode = OS.get_environment("ORDAN_CAMPAIGN_STYLE")
	if DisplayServer.get_name() != "headless" or not STYLES.has(_mode) or not super._isolated() or not persistent:
		return false
	style = STYLES[_mode]
	return true


func _start() -> void:
	late._end = ExamHand.new()
	print("CAMPAIGN_DEVICE ", JSON.stringify({"style":_mode,"settings":style,"initial":initial,"profile":profile}))
	if initial == 0:
		_watch("first lesson",120)
		campaign = AcademySession.start(self,true)
		await frames(6)
		if not await _tutorial():
			_close(false,"Settings or lesson did not complete")
			return
		# Drop the whole practice session before starting the inherited
		# story controller. Only game-written preferences may carry over.
		campaign.queue_free()
		await frames(4)
		campaign = null
	if not _saved_style():
		_close(false,"Lesson or control preferences missing on disk")
		return
	await super._start()


func _saved_style() -> bool:
	if not FileAccess.file_exists(Save.PATH) or not Save.get_value("first_lesson_done",false):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
	if not data is Dictionary or data.get("first_lesson_done") != true:
		return false
	for prefs: Variant in [Save.get_value("settings",{}),data.get("settings",{})]:
		if not prefs is Dictionary or prefs.get("swap_buttons",false) != style.swap \
				or Mouse.percent(prefs,Mouse.AIM) != style.aim or Mouse.percent(prefs,Mouse.DRAW) != style.draw:
			return false
	return true


func controls(ci: CasterInput) -> bool:
	return ci.human and ci.swap_buttons == style.swap \
		and ci.mouse_delta(Vector2.ONE * 100.0,false).is_equal_approx(Vector2.ONE * float(style.aim)) \
		and ci.mouse_delta(Vector2.ONE * 100.0,true).is_equal_approx(Vector2.ONE * float(style.draw))


func _ready_for(expected: int, previous: int) -> bool:
	if not super._ready_for(expected,previous):
		return false
	if expected == FINAL:
		return true
	var d := (campaign.scene as Course).trial
	if not controls(d.yard.caster):
		_close(false, "Campaign lost the saved controls")
		return false
	# Start over in the first room without even firing. Prove this is
	# a new trial, and that the retry did not earn the first bookmark.
	if expected == 0 and not _home_confirmed:
		if _restart_id == 0:
			_restart_id = d.get_instance_id()
			hit_key(KEY_HOME)
			return false
		if _restart_id == d.get_instance_id():
			return false
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Save.PATH))
		if _resume_beat() != 0 or not data is Dictionary or int(data.get(Course.BOOK[0],0)) != 0:
			_close(false,"Home awarded progress")
			return false
		_home_confirmed = true
		print("CAMPAIGN_RESTART ",JSON.stringify({"beat":0,"key":"Home","replacement":true,"next":0}))
	return true


# A dummy renderer has no pointing device. Focus the actual menu control
# by its label id, then activate through the same key as a player.
func _menu_choice(id: String, key: Key) -> bool:
	var ui := campaign.ui
	if not ui.paused or not is_instance_valid(ui.pause):
		return false
	for button: Node in ui.pause.find_children("*","Button",true,false):
		if button.get_meta("id","") == id:
			(button as Button).grab_focus()
			if ui.focused_id() != id:
				return false
			hit_key(key)
			return true
	return false


func _settings() -> bool:
	hit_key(KEY_ESCAPE)
	if not _menu_choice("settings",KEY_E):
		return false
	if style.swap and not _menu_choice("buttons",KEY_E):
		return false
	for key: String in [Mouse.AIM,Mouse.DRAW]:
		var percent := int(style.aim if key == Mouse.AIM else style.draw)
		if not _menu_choice(key,KEY_LEFT if percent < 100 else KEY_RIGHT):
			return false
	hit_key(KEY_ESCAPE)
	hit_key(KEY_ESCAPE)
	return not campaign.ui.paused and not get_tree().paused and controls(campaign.scene.caster)


func _tutorial() -> bool:
	if not campaign.in_hub or not _settings():
		return false
	hit_key(KEY_L)
	while not stopped and (campaign._busy or campaign.state != "lab"):
		await get_tree().physics_frame
	if stopped or not campaign.scene is Lab:
		return false
	if not await play_lesson():
		return false
	if stopped or not _saved_style():
		return false
	hit_key(KEY_ESCAPE)
	while not stopped and (campaign._busy or not campaign.in_hub):
		await get_tree().physics_frame
	return not stopped and campaign.scene is AcademyHub


## The first lesson, start to end, by the player's own keys and strokes (tests/guide_walk.gd plays it too).
func play_lesson() -> bool:
	var lab := campaign.scene as Lab
	var c := lab.court
	var ci := c.caster
	if not lab.lesson or lab.lesson_step != 0 or not controls(ci):
		return false
	ci.frame_clock = true
	ci.cam.frame_clock = true
	await frames(54)
	var primary := draw_button()
	var secondary := MOUSE_BUTTON_LEFT if style.swap else MOUSE_BUTTON_RIGHT
	var attempts := 0
	while not stopped and lab.lesson_step < Lab.LESSON.size():
		var step := lab.lesson_step
		var count := lab.spells.casts
		attempts += 1
		if attempts > 5:
			return false
		var actual := ""
		if step == 4:
			_button(secondary,true)
			await frames(5)
			if not lab.ward.up:
				return false
			_button(secondary,false)
			actual = "ward"
		elif step == 5:
			_key(KEY_W,true)
			hit_key(KEY_SHIFT)
			_key(KEY_W,false)
			await frames(75)
			if lab.dodge.dashes.is_empty():
				return false
			actual = "dodge"
		else:
			var order: Array = lab.lesson_glyphs()
			var form := str(Lab.LESSON[step][2]) if step < 4 else "bolt"
			var opts := {"symbols":order,"ending":form,"size":0.23,"noise":0.20,"speed":1.30,
				"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size,"hand":ci.wand_hand()}
			if step >= 6:
				opts.merge({"speed":1.2,"comma_s":0.55,"noise":0.25},true)
			var path := StrokeSynth.new(2 if step >= 6 else hash(str(order[0])+form) & 0xffff).draw(varied(opts))
			await send_path(ci,path)
			if ci.charged():
				hit_key(KEY_1 if step != 2 else KEY_3)
				await frames(6)
				_button(primary,true)
				_button(primary,false)
			await frames(4)
			if c.casting.last_event and lab.spells.casts > count:
				var ev := c.casting.last_event
				actual = ev.spec.subject + ">" + ev.spec.payload + "/" + ev.spec.form
		print("CAMPAIGN_LESSON ",JSON.stringify({"step":step,"next":lab.lesson_step,
			"attempt":attempts,"actual":actual,"releases":lab.spells.casts-count}))
		if lab.lesson_step == step+1:
			attempts = 0
		elif lab.lesson_step != step:
			return false
		await frames(78 if step != 4 else 5)
	release_controls()
	return not stopped


func draw_button() -> MouseButton:
	return MOUSE_BUTTON_RIGHT if style.swap else MOUSE_BUTTON_LEFT


func _motion(delta: Vector2) -> void:
	# Move the physical mouse farther at low sensitivity. The real
	# CasterInput still applies each saved gain independently.
	if _drawing_samples:
		super._motion(delta * (100.0 / float(style.draw)))
	else:
		var px := float(style.degrees) / Tuning.f("camera.sensitivity_deg_per_px") / Engine.physics_ticks_per_second
		super._motion(delta.limit_length(px) * float(style.settle) * (100.0 / float(style.aim)))


func varied(base: Dictionary) -> Dictionary:
	var opts := base.duplicate()
	opts.size = float(opts.get("size",0.29)) * float(style.scale)
	opts.speed = float(opts.get("speed",1.38)) * float(style.rate)
	opts.noise = float(opts.get("noise",0.15)) * float(style.noise)
	return opts


func act(d: CreatureDirector, plan: Dictionary) -> void:
	if not plan.has("school"):
		await super.act(d,plan)
		return
	var opts := varied(plan)
	opts.delay = float(opts.get("delay",0.42)) * float(style.rhythm)
	# Explicit tutorial/lesson seeds carry a particular ending (such as
	# Imbue). Other Bolts use a reproducible series of new pen samples.
	if not opts.has("seed") and opts.get("form","bolt") == "bolt" and opts.get("payload","") == "":
		opts.seed = hash([style.seed,current_beat,_sequence]) & 0xffff
	await super.act(d,opts)


func _trace(d: CreatureDirector, plan: Dictionary, button: MouseButton) -> void:
	_sequence += 1
	print("CAMPAIGN_PEN ",JSON.stringify({"beat":current_beat,"style":_mode,"button":button,
		"size":plan.size,"speed":plan.speed,"noise":plan.noise,"seed":plan.get("seed",7181)}))
	_drawing_samples = true
	await super._trace(d,plan,button)
	_drawing_samples = false


# Same mouse path for the first lesson and the final exam. Never press a
# controller directly, snap a camera, restore a pool or alter a bookmark.
func send_path(ci: CasterInput, path: Stroke) -> void:
	var end := maxf(path.released_at,path.times[-1])
	var stretch := maxf(1.0,(Tuning.f("casting.cast_time_min_s")+0.01)/maxf(end,0.001))
	var cursor := 1
	_button(draw_button(),true)
	_drawing_samples = true
	while not stopped and is_instance_valid(ci) and ci.drawing:
		await get_tree().physics_frame
		if not is_instance_valid(ci):
			break
		var time := ci.stroke_time()/stretch
		while ci.drawing and cursor < path.size() and path.times[cursor] <= time+1e-6:
			_motion(path.points[cursor]-path.points[cursor-1])
			cursor += 1
		if time >= end and cursor == path.size():
			break
	_drawing_samples = false
	_button(draw_button(),false)
	await frames(3)
