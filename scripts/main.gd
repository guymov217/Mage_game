extends Node
## Ordan's entry point (scenes/main.tscn).
##   (no args)          the Academy courtyard (build step 1: a robed wizard stands, a click fells a column);
##                      ORDAN_MAP=library: the Great Library instead (also scenes/library.tscn)
##   -- --test a,b,c    the physics gate: tests/runner.gd runs res://tests/test_*.gd whose names contain a, b or c
##   -- --probe name    res://tests/<name>.gd as a scene (shots, determinism hashes); quits 2 if it does not load
##   ORDAN_MAP=destruction_room   the destruction test room (docs/tech/destruction.md section 17) instead of the courtyard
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
	if args.has("--hub"):
		AcademySession.start(self, DisplayServer.get_name() == "headless")
		return
	if OS.get_environment("ORDAN_MAP") == "destruction_room":
		DestructionRoom.open(self, DisplayServer.get_name() == "headless")
		return
	if OS.get_environment("ORDAN_MAP") == "library":   # the Great Library (scripts/ordan/maps/library.gd); the courtyard stays the default
		GreatLibrary.open(self, DisplayServer.get_name() == "headless")
		return
	Courtyard.open(self, DisplayServer.get_name() == "headless")
