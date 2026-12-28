extends "res://tests/pair_first_draw.gd"
## For quick feedback only. Never emit a TRIAL row or advance the full gate.
## Reuse one startup for multiple requests. Each _attempt opens a new match.


func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--test"):
		_diagnostic.call_deferred()


func _diagnostic() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5 or args[0] != "--probe" or args[1] != "pair_first_once":
		get_tree().quit(2)
		return
	var status := await replay(args.slice(2))
	get_tree().quit(status)


func replay(args: PackedStringArray) -> int:
	if args.is_empty() or args.size() % 3 != 0:
		printerr("Expected BOOK_ID FORM SEED [BOOK_ID FORM SEED ...]")
		return 2
	var valid := true
	for i in range(0, args.size(), 3):
		var id: String = args[i]
		var form: String = args[i + 1]
		var sample := ["12", "24", "36"].find(args[i + 2])
		if sample < 0 or not BOOK.has(id) or form not in Pairs.forms_of(BOOK[id]):
			printerr("Expected a BOOK id, registered form and seed 12, 24 or 36")
			return 2
		var result: Dictionary = await _attempt(id, form, sample)
		print("DIAG_ONLY ", JSON.stringify(result))
		if result.id != id or result.form != form or result.seed != int(args[i + 2]) \
				or not result.exact or not result.paid or not result.launched:
			valid = false
	return 0 if valid else 1
