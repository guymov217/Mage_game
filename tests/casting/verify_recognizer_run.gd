extends SceneTree
## Runner for the independent recognizer verification (tests/casting/verify_recognizer_suite.gd). Kept apart from
## tests/run_suites.gd (which only collects test_*.gd) so the verifier's measurements do not change the builder's runs.
##   godot --headless --path . --script res://tests/casting/verify_recognizer_run.gd [-- method_filter]
## Exit code 0 when every check passes.

const SUITE := "res://tests/casting/verify_recognizer_suite.gd"


func _init() -> void:
	var filt := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filt = args[0]
	var scr: Script = load(SUITE)
	var suite: OrdanTest = scr.new()
	var total := 0
	var failed := 0
	var t0 := Time.get_ticks_msec()
	for m in scr.get_script_method_list():
		var mname: String = m["name"]
		if not mname.begins_with("test_") or (filt != "" and mname.find(filt) < 0):
			continue
		seed(4242)
		suite.begin(mname)
		suite.report_lines.clear()
		var ts := Time.get_ticks_msec()
		suite.call(mname)
		total += 1
		if suite.failures.is_empty():
			print("  ok   %s (%d ms)" % [mname, Time.get_ticks_msec() - ts])
		else:
			failed += 1
			print("  FAIL %s (%d ms)" % [mname, Time.get_ticks_msec() - ts])
			for f in suite.failures:
				print("       - ", f)
		for line in suite.report_lines:
			print("  | ", line)
	print("%d verify tests, %d failed (%d ms)" % [total, failed, Time.get_ticks_msec() - t0])
	quit(1 if failed > 0 or total == 0 else 0)
