extends Node
## Ordan's entry point (scenes/main.tscn; docs/style/title_and_maker.md 1.4).
##   (no args)          the boot flow: the title over the academy (the first run: the language, the title, the maker)
##   -- --duel          the Duelling Courtyard directly (a robed wizard stands, a click fells a column), the saved look
##   -- --spell-practice  all forms with a wooden screen. V cycles Imbue target and R renews the yard.
##   -- --title         the title, even on a first-run save (a fresh test save: probes)
##   -- --maker         the robing room with the maker open, the default look (a fresh test save: probes)
##   -- --first-run     the whole first-run flow on a throwaway save (user://first_run_save_<pid>.json, never the player's)
##   -- --demo          local preview: language, title, maker, first lesson, training duel and a replayable ending
##   ORDAN_MAP=library  the Great Library instead (also scenes/library.tscn)
##   -- --trials [id]   single-player Academy trials. B switches between the trials and the home room (the courtyard,
##                      or the ORDAN_MAP room)
##   -- --test a,b,c    the physics gate: tests/runner.gd runs res://tests/test_*.gd whose names contain a, b or c
##   -- --probe name    res://tests/<name>.gd as a scene (shots, determinism hashes); quits 2 if it does not load
##   ORDAN_MAP=destruction_room   the destruction test room (docs/tech/destruction.md section 17) instead of the courtyard
##   -- --hub           the academy hub (AcademySession: walk to the great hall to find a duel)
## Never builds Wrecksmith's Arena, Match, Hud or menus.

const TrialIndex = preload("res://scripts/creatures/trial_index.gd")
const TrialView = preload("res://scripts/creatures/trial_view.gd")
# The "B · Academy trials" prompt at the top right of the courtyard (UI layout, not gameplay).
const TRIAL_PROMPT_FONT := 21
const TRIAL_PROMPT_OUTLINE := 5
const TRIAL_PROMPT_BOX := Rect2(-460, 24, 432, 36)   # offsets from the top-right corner
var _spell_practice := false
var _court: Courtyard
var _map: Node3D                # the ORDAN_MAP room (DestructionRoom or GreatLibrary) when it is the home room
var _trial: CreatureDirector
const Travel := preload("res://scripts/ordan/hub/travel_screen.gd")
var _changing := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("ORDAN_QA_CAPTURE") in ["person","agent","script"] and not args.has("--test"):
		add_child(load("res://scripts/qa/play_coverage.gd").new())
	# Save makes this same choice before loading any file. No second mode
	# (including --duel-queue or a configured arena) can redirect the demo.
	if args.has("--demo"):
		_academy(DisplayServer.get_name() == "headless", "demo")
		return
	if args.has("--test"):
		var runner_scr: Script = load("res://tests/runner.gd")
		if runner_scr == null:
			printerr("main: tests/runner.gd did not load")
			get_tree().quit(2)
			return
		var runner: Node = runner_scr.new()
		add_child(runner)
		var i := args.find("--test")
		runner.call("run", args[i + 1] if args.size() > i + 1 else "")
		return
	if args.has("--probe"):
		var j := args.find("--probe")
		var pname: String = args[j + 1] if args.size() > j + 1 else ""
		var scr: Script = load("res://tests/%s.gd" % pname) if pname != "" else null
		if scr == null or not scr.can_instantiate():
			printerr("main: probe '%s' did not load" % pname)
			get_tree().quit(2)
			return
		add_child(scr.new())
		return
	if DuelEntry.maybe_start(self, args): return   # (-- --duel-bot [tier] [seed]: scripts/duel/duel_entry.gd)
	var headless := DisplayServer.get_name() == "headless"
	for mode in ["lesson", "lab", "grimoire"]:
		if args.has("--" + mode):
			_academy(headless, mode)
			return
	if args.has("--hub"):
		_academy(headless, "hub")
		return
	if args.has("--title"):
		_academy(headless, "title")
		return
	if args.has("--maker"):
		_academy(headless, "maker")
		return
	if args.has("--first-run"):
		_academy(headless, "first_run")
		return
	_spell_practice = args.has("--spell-practice")
	var trial_flag := args.find("--trials")
	if trial_flag >= 0:
		var id := args[trial_flag + 1] if trial_flag + 1 < args.size() else "ink_drops"
		var idx := CreatureDirector.index_of("foldling_crane" if id == "ink_and_paper" else id)
		if idx == -1:
			push_error("Unknown trial " + id)
			get_tree().quit(2)
			return
		_open(idx, id == "ink_and_paper")
	elif _spell_practice or args.has("--duel") or OS.get_environment("ORDAN_MAP") in ["library", "destruction_room"]:
		_open(-1)
	else:
		_academy(headless, "boot")


func _academy(silent: bool, mode: String) -> void:
	var sheet: Travel
	if not silent:
		Loc.apply()
		var destination: String = {"maker":"maker","lab":"practice","lesson":"lesson","demo":"lesson"}.get(mode,"academy")
		sheet = Travel.new()
		await sheet.enter(self,destination)
	if mode == "demo":
		var demo: AcademySession = load("res://scripts/ordan/hub/local_demo.gd").new()
		demo.name = "AcademySession"
		demo.headless = silent
		add_child(demo)
	else:
		AcademySession.start(self,silent,mode)
	if sheet:
		sheet.leave(Tuning.f("hub.fade_s") if mode in ["hub","lesson","lab"] else Tuning.f("title.hub_fade_s"))


func _open(index: int, mixed := false) -> void:
	_changing = true
	var sheet: Travel
	if DisplayServer.get_name() != "headless":
		Loc.apply()
		var destination := "practice" if _spell_practice else "duel"
		if index >= 0:
			destination = "trials"
		elif not _spell_practice and OS.get_environment("ORDAN_MAP") == "library":
			destination = "library"
		sheet = Travel.new()
		await sheet.enter(self,destination)
	# Dispose the previous court before attaching the new world's Combat,
	# Matter and HitQueue singletons. No queued missile or wound crosses rooms.
	_trial = null
	if is_instance_valid(_court):
		_court.free()
	if is_instance_valid(_map):
		_map.free()
	_court = null
	_map = null
	var headless := DisplayServer.get_name() == "headless"
	if index >= 0:
		_trial = CreatureDirector.open(self,index,headless,mixed)
		_court = _trial.yard
	elif not _spell_practice and OS.get_environment("ORDAN_MAP") == "destruction_room":
		_map = DestructionRoom.open(self, headless)
	elif not _spell_practice and OS.get_environment("ORDAN_MAP") == "library":   # the Great Library (scripts/ordan/maps/library.gd); the courtyard stays the default
		_map = GreatLibrary.open(self, headless)
	else:
		_court = Courtyard.open(self, headless, _spell_practice)
		if _spell_practice:
			preload("res://scripts/ordan/spell_practice.gd").attach(_court)
		DuelSpells.attach(_court)   # (the duel's executor: every cast plays as its physical spell and its look)
		if not headless:
			load("res://scripts/ordan/book/cast_record.gd").attach(_court, [_court.casting])
			var prompt := Label.new()
			prompt.text = "B   ·   " + str(TrialView.strings().get("Academy trials","Academy trials"))
			prompt.add_theme_font_override("font",OrdanFonts.name_font())
			prompt.add_theme_font_size_override("font_size",TRIAL_PROMPT_FONT)
			prompt.add_theme_constant_override("outline_size",TRIAL_PROMPT_OUTLINE)
			prompt.add_theme_color_override("font_color",TrialView.GOLD)
			prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_court.hud.add_child(prompt)
			prompt.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			prompt.offset_left = TRIAL_PROMPT_BOX.position.x
			prompt.offset_right = TRIAL_PROMPT_BOX.end.x
			prompt.offset_top = TRIAL_PROMPT_BOX.position.y
			prompt.offset_bottom = TRIAL_PROMPT_BOX.end.y
	if sheet:
		sheet.leave()
	_changing = false


func _unhandled_key_input(ev: InputEvent) -> void:
	if _changing or not (is_instance_valid(_court) or is_instance_valid(_map)) or not ev is InputEventKey or not ev.pressed or ev.echo:
		return
	var next := -1
	var mixed := false
	if _spell_practice and _trial == null and is_instance_valid(_court) and not _court.caster.drawing and (ev.keycode == KEY_R or ev.physical_keycode == KEY_R):
		next = -1
	elif ev.keycode == KEY_B or ev.physical_keycode == KEY_B:
		next = 0 if _trial == null else -1
	elif _trial != null:
		var step := 0
		match ev.keycode:
			KEY_TAB:
				if _trial.drawing():
					return
				var book := TrialIndex.new()
				book.director = _trial
				book.chosen.connect(_open, CONNECT_DEFERRED)
				add_child(book)
				get_viewport().set_input_as_handled()
				return
			KEY_PAGEUP: step = -1
			KEY_PAGEDOWN: step = 1
			KEY_HOME: mixed = _trial.mixed
			KEY_ENTER, KEY_KP_ENTER:
				if not _trial.finished:
					return
				mixed = _trial.mixed if not _trial.victory else (not _trial.mixed and _trial.room == CreatureDirector.index_of("foldling_crane"))
				step = int(_trial.victory and not mixed)
			_: return
		next = wrapi(_trial.room+step,0,CreatureDirector.encounters().size())
	else:
		return
	_changing = true
	get_viewport().set_input_as_handled()
	_open.call_deferred(next, mixed)
