extends Node
## A small test runner: every `test_*` method of every script in res://tests/test_*.gd runs in
## turn (they may await physics frames); the process exits 0 when all pass.

var failures := 0
var passed := 0
var current := ""

## A dependency may fail while the suite itself still instantiates.
## And an awaited method returns normally to its caller on a script
## exception. Catch both without counting unrelated engine diagnostics
## (e.g. JSON.parse_string while testing a truncated save).
class ScriptWatch:
	extends Logger
	var _lock := Mutex.new()
	var _first := ""

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var message := code + " " + rationale
		if error_type != Logger.ERROR_TYPE_SCRIPT and not (message.contains("Compile Error") \
				or message.contains("Parse Error:") or message.contains("Compilation failed")):
			return
		_lock.lock()
		if _first.is_empty():
			_first = "%s:%d %s" % [file, line, message.strip_edges()]
		_lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> String:
		_lock.lock()
		var value := _first
		_first = ""
		_lock.unlock()
		return value


func _priority_files(files: Array, first: Array[String]) -> Array:
	var priority := []
	for item: String in first:
		var filename := item.get_slice(".", 0) + ".gd"
		if filename in files and filename not in priority:
			priority.append(filename)
	for filename: String in files:
		if filename not in priority:
			priority.append(filename)
	return priority


## Use a stable partition. Unselected cases still run with the same
## name, seed, physics world reset and assertion path as a normal pass.
func _priority_methods(methods: Array, suite_name: String, first: Array[String]) -> Array:
	var priority := []
	var rest := []
	for entry in methods:
		var key := suite_name + "." + str(entry.name)
		if key in first:
			priority.append(entry)
		else:
			rest.append(entry)
	return priority + rest


func run(only: String) -> void:
	# Mixed replays enter through --test so the private test save and
	# creature rewards behave exactly as in the ordinary test process.
	var cli := OS.get_cmdline_user_args()
	if cli.has("--replay-draws"):
		if only.is_empty() or cli.size() < 6 or cli[0] != "--test" or cli[1] != only or cli[2] != "--replay-draws":
			printerr("Expected --test suite.gd --replay-draws ID FORM SEED ...")
			get_tree().quit(2)
			return
		var probe_script: Script = load("res://tests/pair_first_once.gd")
		if probe_script == null or not probe_script.can_instantiate():
			get_tree().quit(2)
			return
		var probe: Node = probe_script.new()
		add_child(probe)
		await get_tree().process_frame
		var stop := cli.size() - int(cli[-1] == "--diag-cases-only")
		var status: int = await probe.call("replay", cli.slice(3, stop))
		probe.queue_free()
		await get_tree().process_frame
		if status == 2:
			get_tree().quit(2)
			return
		failures += status
	# Opt in to locating a native crash between two completed test lines.
	var trace_tests := OS.get_environment("ORDAN_TEST_TRACE") == "1"
	var watch := ScriptWatch.new()
	OS.add_logger(watch)
	var dir := DirAccess.open("res://tests")
	var files := []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var first: Array[String] = []
	for item: String in OS.get_environment("ORDAN_TEST_FIRST").split(",", false):
		if item.begins_with("test_") and item.contains(".test_") and item not in first:
			first.append(item)
	# A partial run requires an explicit CLI switch as well as the exact
	# named suites. Inheriting ORDAN_TEST_FIRST alone never skips a test.
	var partial := OS.get_cmdline_user_args().has("--diag-cases-only")
	var selected: Array[String] = []
	if partial:
		for key in first:
			var filename := key.get_slice(".", 0) + ".gd"
			if filename not in selected:
				selected.append(filename)
		if first.is_empty() or ",".join(first) != OS.get_environment("ORDAN_TEST_FIRST") or ",".join(selected) != only:
			print("FAIL invalid diagnostic method list")
			OS.remove_logger(watch)
			get_tree().quit(2)
			return
		print("DIAG_METHODS_ONLY")
	if not first.is_empty():
		files = _priority_files(files, first)
	for f in files:
		if partial and f not in selected:
			continue
		if only != "" and not (only.split(",") as Array).any(func(o): return f.contains(o)):
			continue
		# (The build cache, Fighter._listed, is static and outlives a suite: a man built from what an earlier suite's men left
		# in it is built in another order of work than one built cold, and a suite's outcome hung on which suites ran before it
		# in the same process (test_skin_shells after test_blade_cuts). Each suite starts it empty, as when it runs alone; within
		# a suite it fills as it always did, as in a match.)
		Fighter._listed.clear()
		# A parse failure must fail the batch, not leave an unattended process
		# stuck inside .new() until the wall timeout.
		var suite_script: Script = load("res://tests/" + f)
		var error := watch.take()
		if suite_script == null or not suite_script.can_instantiate() or not error.is_empty():
			failures += 1
			print("FAIL %s did not compile  %s" % [f, error])
			continue
		var suite = suite_script.new()
		if suite != null:
			suite.set("t", self)
			add_child(suite)
		error = watch.take()
		if suite == null or not error.is_empty():
			failures += 1
			print("FAIL %s setup  %s" % [f, error])
			if suite != null:
				suite.queue_free()
				await get_tree().process_frame
			continue
		var methods: Array = suite.get_method_list()
		if not first.is_empty():
			methods = _priority_methods(methods, f.get_basename(), first)
		for m in methods:
			var n: String = m.name
			if not n.begins_with("test_"):
				continue
			current = "%s.%s" % [f.get_basename(), n]
			if partial and current not in first:
				continue
			if current in first:
				first.erase(current)
			if trace_tests:
				print("[test] ", current, " reset save")
			Save.reset()
			# And in a physics world of its own: in the one world they all shared, the physics
			# handed out its bodies' places as the tests before had left them, and with them the
			# order it worked them in, and a test's fight came out one way after one set of tests
			# and another way after a different set (a change to one beast's test failed another
			# beast's, and a fight between two men, further on).
			# Keep the old scenario alive until the viewport has detached it.
			# In Godot 4.7 the setter can otherwise release the last reference early.
			if trace_tests:
				print("[test] ", current, " replace world")
			var previous_world := get_tree().root.world_3d
			get_tree().root.world_3d = World3D.new()
			if trace_tests:
				print("[test] ", current, " release previous world")
			previous_world = null
			# Each test draws the same random numbers every run (Godot seeds its generator afresh
			# at start-up): a blow's chips, a bot's whims and a wound's wander are the same each
			# time, so a test passes or fails the same way, and a failure can be run again.
			seed(hash(current))
			var before := failures
			if trace_tests:
				print("[test] ", current, " call")
			var start := Time.get_ticks_msec()
			await suite.call(n)
			var elapsed := Time.get_ticks_msec() - start
			if trace_tests:
				print("[test] ", current, " cleanup")
			# What a test left behind (a world it did not free, its fighters, debris) goes before
			# the next one starts: left standing where the next one builds, its bodies struck
			# the next test's and made its results hang on which tests ran before it.
			for c in suite.get_children():
				c.queue_free()
			await get_tree().process_frame
			await get_tree().physics_frame
			error = watch.take()
			if not error.is_empty():
				failures += 1
				print("   - %s: %s" % [current, error])
			var ok := failures == before
			if ok:
				passed += 1
			if partial and ok:
				print("DIAG_OK %s (%d ms)" % [current, elapsed])
			else:
				print("%s %s (%d ms)" % ["ok  " if ok else "FAIL", current, elapsed])
		suite.queue_free()
		await get_tree().process_frame
		error = watch.take()
		if not error.is_empty():
			failures += 1
			print("FAIL %s cleanup  %s" % [f, error])
	if not first.is_empty():
		failures += 1
		print("FAIL missing priority cases ", first)
	OS.remove_logger(watch)
	if partial:
		print("DIAG_TOTAL ok=%d failures=%d" % [passed, failures])
	else:
		print("\n%d passed, %d failed" % [passed, failures])
	get_tree().quit(1 if failures else 0)

func check(cond: bool, what: String) -> bool:
	if not cond:
		failures += 1
		print("   - %s: %s" % [current, what])
	return cond

func eq(a, b, what: String) -> bool:
	return check(a == b, "%s (got %s, want %s)" % [what, str(a), str(b)])
