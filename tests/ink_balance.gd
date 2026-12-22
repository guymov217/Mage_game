extends Node
## A single local policy, a single real round. The external launcher
## controls isolation, resumable evidence and reporting.
const Kit := preload("res://tests/ink_balance_kit.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if args.size() != i + 3 or DisplayServer.get_name() != "headless" \
			or OS.get_environment("ORDAN_QA_CAPTURE") != "script" or Engine.physics_ticks_per_second != Kit.HZ:
		printerr("Expected tools/ink_balance.py with a fresh private profile")
		get_tree().quit(2)
		return
	for field in range(i, i + 3):
		if not args[field].is_valid_int():
			get_tree().quit(2)
			return
	await get_tree().physics_frame
	var row := await Kit.play(self, int(args[i]), int(args[i+1]), int(args[i+2]))
	print("ORDAN_INK_BALANCE ", JSON.stringify(row, "", true, true))
	get_tree().quit(0 if row.get("complete", false) else 1)
