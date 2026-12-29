extends SceneTree
## Ordan's headless suite runner for pure-logic suites (casting, grammar, data).
##   godot --headless --path . --script res://tests/run_suites.gd                 # every tests/**/test_*.gd that extends OrdanTest
##   godot --headless --path . --script res://tests/run_suites.gd -- recognizer   # suites whose file name contains "recognizer" (or one of a,b,c)
## Exit code 0 when everything passes. Deterministic: each suite gets seed(1234) before every test.

const ROOTS := ["res://tests/casting", "res://tests/data", "res://tests/destruction"]


## Counts script compile / parse errors during autoload startup and suite execution (integration fix round 1: a suite whose dependencies failed to
## compile still ran its methods and the run said "0 failed"). Any such error fails the run.
class CompileWatch:
	extends Logger
	var errors: Array[String] = []
	var _m := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var text := code + " " + rationale
		if text.contains("Compile Error") or text.contains("Parse Error") or text.contains("Compilation failed"):
			_m.lock()
			errors.append("%s:%d %s" % [file, line, text.strip_edges()])
			_m.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _init() -> void:
	var watch := CompileWatch.new()
	OS.add_logger(watch)
	# Save._ready runs before the first idle turn. Keep the profile in
	# memory and start loading suites only after the autoloads are ready.
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred(watch)


func _run(watch: CompileWatch) -> void:
	var filt := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filt = args[0]
	var files: Array[String] = []
	for root in ROOTS:
		_collect(root, files)
	files.sort()
	var total := 0
	var failed := 0
	for singleton in ["Data", "Save", "Net", "Sfx"]:
		var node := root.get_node_or_null(singleton)
		if node == null or not node.is_node_ready() or node.get_script() == null:
			print("AUTOLOAD FAIL ", singleton)
			failed += 1
	var t0 := Time.get_ticks_msec()
	for path in files:
		if filt != "" and not Array(filt.split(",", false)).any(func(part: String) -> bool: return path.get_file().contains(part)):
			continue
		var scr: Script = load(path)
		if scr == null or not scr.can_instantiate():
			print("LOAD FAIL ", path)
			failed += 1
			continue
		var inst: Object = scr.new()
		if not (inst is OrdanTest):
			continue
		var suite: OrdanTest = inst
		for m in scr.get_script_method_list():
			var mname: String = m["name"]
			if not mname.begins_with("test_"):
				continue
			seed(1234)
			suite.begin(mname)
			var ts := Time.get_ticks_msec()
			suite.call(mname)
			total += 1
			if suite.failures.is_empty():
				print("  ok   %s.%s (%d ms)" % [path.get_file().get_basename(), mname, Time.get_ticks_msec() - ts])
			else:
				failed += 1
				print("  FAIL %s.%s" % [path.get_file().get_basename(), mname])
				for f in suite.failures:
					print("       - ", f)
		for line in suite.report_lines:
			print("  | ", line)
	OS.remove_logger(watch)
	for e in watch.errors:
		print("  COMPILE ERROR ", e)
	if not watch.errors.is_empty():
		failed += 1   # (a script that failed to compile: the run fails, whatever its suites said)
	print("%d tests, %d failed (%d ms)%s" % [total, failed, Time.get_ticks_msec() - t0,
		"; %d compile errors" % watch.errors.size() if not watch.errors.is_empty() else ""])
	quit(1 if failed > 0 or total == 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for f in d.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path + "/" + f)
	for sub in d.get_directories():
		_collect(dir_path + "/" + sub, out)
