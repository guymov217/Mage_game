extends SceneTree
## Runner for the independent verifier's suites (tests/casting/verify_grammar_*.gd that extend OrdanTest).
## tests/run_suites.gd only collects files named test_*.gd, so these run separately:
##   godot --headless --path . --script res://tests/casting/verify_grammar_run.gd [-- filter]
## A FAIL here is a finding: the implementation disagrees with docs/DESIGN.md (each check names the doc rule).
## Deterministic: seed(1234) before every test, like tests/run_suites.gd.

const DIR := "res://tests/casting"


func _init() -> void:
	var filt := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filt = args[0]
	var files: Array[String] = []
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			if f.begins_with("verify_grammar_") and f.ends_with(".gd") and f != "verify_grammar_run.gd":
				files.append(DIR + "/" + f)
	files.sort()
	var total := 0
	var failed := 0
	for path in files:
		var scr: Script = load(path)
		if scr == null:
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
			if filt != "" and mname.find(filt) < 0 and path.get_file().find(filt) < 0:
				continue
			seed(1234)
			suite.begin(mname)
			suite.call(mname)
			total += 1
			if suite.failures.is_empty():
				print("  ok   %s.%s" % [path.get_file().get_basename(), mname])
			else:
				failed += 1
				print("  FAIL %s.%s" % [path.get_file().get_basename(), mname])
				for f in suite.failures:
					print("       - ", f)
		for line in suite.report_lines:
			print("  | ", line)
	print("%d verify tests, %d failed" % [total, failed])
	quit(1 if failed > 0 or total == 0 else 0)
