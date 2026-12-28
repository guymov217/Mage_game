extends "res://tests/pair_first_draw.gd"
## For quick feedback only. Never emit a TRIAL row or advance the full gate.
## Reuse one startup for multiple requests. Each _attempt opens a new match.


func _ready() -> void:
	_diagnostic.call_deferred()


func _diagnostic() -> void:
	var args := OS.get_cmdline_user_args()
	var suites := ""
	if args.size() > 3 and args[-2] == "--then-suites":
		suites = args[-1]
		args = args.slice(0, args.size() - 2)
		for file in suites.split(","):
			if not file.is_valid_filename() or not file.begins_with("test_") or not file.ends_with(".gd") \
					or not FileAccess.file_exists("res://tests/" + file):
				printerr("Expected a list of installed test suites")
				get_tree().quit(2)
				return
	if args.size() < 5 or (args.size() - 2) % 3 != 0 or args[0] != "--probe" or args[1] != "pair_first_once":
		printerr("Usage: --probe pair_first_once BOOK_ID FORM SEED [BOOK_ID FORM SEED ...] [--then-suites test_name.gd,...]")
		get_tree().quit(2)
		return
	var valid := true
	for i in range(2, args.size(), 3):
		var id: String = args[i]
		var form: String = args[i + 1]
		var sample := ["12", "24", "36"].find(args[i + 2])
		if sample < 0 or not BOOK.has(id) or form not in Pairs.forms_of(BOOK[id]):
			printerr("Expected a BOOK id, registered form and seed 12, 24 or 36")
			get_tree().quit(2)
			return
		var result: Dictionary = await _attempt(id, form, sample)
		print("DIAG_ONLY ", JSON.stringify(result))
		if result.id != id or result.form != form or result.seed != int(args[i + 2]) \
				or not result.exact or not result.paid or not result.launched:
			valid = false
	if suites.is_empty():
		get_tree().quit(0 if valid else 1)
		return
	# _attempt already awaited Kit.close. The normal suite runner resets
	# the save, seed and World3D for each method. Keep this a diagnostic.
	var runner_script: Script = load("res://tests/runner.gd")
	if runner_script == null or not runner_script.can_instantiate():
		printerr("Could not start the requested test suites")
		get_tree().quit(2)
		return
	var runner: Node = runner_script.new()
	add_child(runner)
	if not valid:
		runner.set("failures", 1)
	runner.call("run", suites)
