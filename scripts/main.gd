extends Node
## Ordan's entry point (scenes/main.tscn; docs/style/title_and_maker.md 1.4).
##   (no args)          the boot flow: the title over the academy (the first run: the language, the title, the maker)
##   -- --duel          the Duelling Courtyard directly (a robed wizard stands, a click fells a column), the saved look
##   -- --title         the title, even on a first-run save (a fresh test save: probes)
##   -- --maker         the robing room with the maker open, the default look (a fresh test save: probes)
##   -- --first-run     the whole first-run flow on a throwaway save (user://first_run_save_<pid>.json, never the player's)
##   -- --test a,b,c    the physics gate: tests/runner.gd runs res://tests/test_*.gd whose names contain a, b or c
##   -- --probe name    res://tests/<name>.gd as a scene (shots, determinism hashes); quits 2 if it does not load
##   -- --hub           the academy hub (AcademySession: walk to the great hall to find a duel)
## Never builds Wrecksmith's Arena, Match, Hud or menus.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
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
	var headless := DisplayServer.get_name() == "headless"
	if args.has("--duel"):
		Courtyard.open(self, headless)
		return
	if args.has("--hub"):
		AcademySession.start(self, headless)
		return
	if args.has("--title"):
		AcademySession.start(self, headless, "title")
		return
	if args.has("--maker"):
		AcademySession.start(self, headless, "maker")
		return
	if args.has("--first-run"):
		AcademySession.start(self, headless, "first_run")
		return
	AcademySession.start(self, headless, "boot")
