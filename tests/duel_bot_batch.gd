extends Node
## --headless --fixed-fps 120 -- --probe duel_bot_batch <tier> <first seed> [--reverse] [--pairs]
## Run one of five four-seed blocks per pairing. Tier 0 measures the default
## against the scripted beginner. --pairs gives both seats a book that also holds the eight unique pairs. A result line contains no scene references.
const Duel := preload("res://tests/duel_bot_kit.gd")
const Wide := preload("res://tests/pair_duel_kit.gd")
const BLOCK := 4
const SAMPLES := 20


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var wide := args.has("--pairs")
	if wide:
		args.remove_at(args.find("--pairs"))
	var i := args.find("--probe") + 2
	var reverse := args.size() == i + 3 and args[i + 2] == "--reverse"
	if (not reverse and args.size() != i + 2) or not args[i].is_valid_int() or not args[i + 1].is_valid_int():
		_usage()
		return
	var tier := int(args[i])
	var first := int(args[i + 1])
	if (tier != 0 and (tier < 2 or tier > Tuning.i("bot.levels"))) \
			or first < 1 or first > SAMPLES - BLOCK + 1 or (first - 1) % BLOCK != 0:
		_usage()
		return
	var beginner := tier == 0
	var a := Tuning.i("bot.default_tier") if beginner else tier
	var b := a if beginner else a - 1
	var cap := Tuning.f("duel.round_s")
	var header := {"tier": a, "foe_tier": b, "beginner": beginner,
		"start": first, "hz": Engine.physics_ticks_per_second, "seconds": cap}
	if reverse:
		header["reverse"] = true
	if wide:
		header["pairs"] = true
	print("START ", JSON.stringify(header))
	var failed := false
	for sd in range(first, first + BLOCK):
		var r := await Duel.play(self, a, b, sd, cap, beginner, reverse, Wide.wide() if wide else [])
		r.erase("history")
		r["seed"] = sd
		print("RESULT ", JSON.stringify(r))
		if not r.ended:
			failed = true
	get_tree().quit(1 if failed else 0)


func _usage() -> void:
	printerr("duel_bot_batch expects a tier (0 or 2 to %d) and first seed (1, 5, 9, 13 or 17), optionally --reverse and --pairs" % Tuning.i("bot.levels"))
	get_tree().quit(2)
