extends AcademySession
## The private --demo route. The live academy is only the backdrop for
## language, title and robes. The lab and duel use their real input paths.
const Page := preload("res://scripts/ordan/hub/demo_page.gd")
var _games := 0


func _ready() -> void:
	# A direct scene insertion must not turn a regular profile into a demo.
	if not Save.path.is_empty() and not Save._scratch:
		push_error("Start the local demo with -- --demo")
		queue_free()
		return
	boot = "first_run"
	super._ready()
	boot = "demo"
	set_process(false) # No walk-up prompts or hub progress on the title backdrop.


func _hub_bare() -> AcademyHub:
	# Disregard ORDAN_DUEL_ADDRESS before the title builds its first arch.
	_league_address = ""
	return super._hub_bare()


func _on_title(id: String) -> void:
	if _busy:
		return
	match id:
		"quit":
			get_tree().quit()
		"start", "continue":
			_title_to_maker()
		"settings":
			super._on_title(id)


func _on_applied(look: Dictionary) -> void:
	Save.set_value("look", look)
	maker = null
	overlay = null
	enter_lab(true)


func leave_lab() -> void:
	if state == "lab":
		_depart("academy")


func _to_duel(mode: String) -> void:
	# Enter, as shown on the lesson slate. Never hold a stuck learner
	# hostage to an exercise. Skipping does not grant lesson completion.
	if state == "lab" and mode == "training":
		_depart("duel")


func back_to_academy() -> void:
	# Confirmed forfeit. The full game's dais is not an exit here.
	_depart("academy")


func quit_to_title() -> void:
	_depart("academy")


func _depart(destination: String) -> void:
	if _busy or ui.book != null or state not in ["lab", "duel", "demo_end"]:
		return
	_busy = true
	var fade_s := Tuning.f("hub.fade_s")
	ui.close_pause()
	_resume_world()
	if scene is DuelMatch:
		var duel := scene as DuelMatch
		if not duel.decided:
			duel.forfeit(0)
		duel.fade_music(fade_s)
	else:
		scene.call("suspend", true)
	# The normal Academy travel page points to walk-up classes. The preview
	# only returns to its title here, so preview the lesson instead.
	await ui.cover("lesson" if destination == "academy" else destination, fade_s)
	_drop_scene()
	# Retire the previous room's physics and spell hooks before rebuilding.
	await get_tree().process_frame
	match destination:
		"lesson":
			_busy = false
			enter_lab(true) # Includes the reveal.
			return
		"academy":
			first_run = true
			open_title(false)
		"duel":
			_games += 1
			var duel := DuelMatch.start(self, {"mode":"bot", "foe":"bot", "bot_tier":Tuning.i("bot.default_tier"),
				"full_replay":false, "headless":headless, "seed":_games})
			duel.process_mode = Node.PROCESS_MODE_PAUSABLE
			duel.match_ended.connect(_on_match_ended.bind(duel), CONNECT_ONE_SHOT)
			scene = duel
			duel_mode = "training"
			in_hub = false
			state = "duel"
			move_child(input, -1)
			move_child(ui, -1)
	await ui.reveal(fade_s).finished
	_busy = false


func _on_match_ended(winner: int, score: Array, duel: DuelMatch) -> void:
	if _busy:
		return # a confirmed exit already owns the fade
	await get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	if _busy or not is_instance_valid(duel) or scene != duel:
		return
	state = "demo_end"
	input.release_controls()
	if not get_tree().paused:
		_paused_world = true
		get_tree().paused = true
	if not ui.pause_action.is_connected(_on_pause):
		ui.pause_action.connect(_on_pause)
	var heading := "Draw" if winner < 0 else ("Victory" if winner == 0 else "Defeat")
	ui.open_pause([["again","Play again"], ["learn","First lesson"],
		["title","Quit to the title"], ["exit","Quit"]], "demo", heading)
	Page.new().mount(ui.pause, score)
	if not headless:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func pause_back() -> void:
	if state == "demo_end":
		_depart("academy")
	else:
		super.pause_back()


func _on_pause(id: String) -> void:
	if _busy:
		return
	if state != "demo_end":
		super._on_pause(id)
		return
	Sfx.ui("tick", 0.3)
	match id:
		"again": _depart("duel")
		"learn": _depart("lesson")
		"title": _depart("academy")
		"exit": get_tree().quit()
