extends Node
## --headless --fixed-fps 120 -- --probe duel_bot_batch <tier> <first seed> [--reverse] [--pairs]
## Run one of five four-seed blocks per pairing. Tier 0 measures the default
## against the scripted beginner. --pairs gives both seats a wide book.
## --count=N runs consecutive seeds in one process. --only-pairs=a+b,c+d
## or --skip-pairs=a+b,c+d limits which pairs both bots may plan.
## --skip-pairs=all disables pair plans. Both seats keep the same glyphs.
## The full registry resolves actual strokes and their delegated effects.
const Duel := preload("res://tests/duel_bot_kit.gd")
const Wide := preload("res://tests/pair_duel_kit.gd")
const Pairs := preload("res://scripts/duel/pairs/unique_pairs.gd")
const Sense := preload("res://scripts/duel/pairs/bot_sense.gd")
const BLOCK := 4
const SAMPLES := 20


## The second duel used to release Hook as a plain attack in a Size-only
## trial. An allowed reverse order must not authorize the forward order.
func _menu_regression() -> bool:
	var original := {"symbols": ["barb", "C"], "ending": "bolt", "size": 2}
	var single := {"symbols": ["barb"], "ending": "bolt", "size": 2}
	var limited := Sense.menu_fallback(original, ["telekinesis+blades"])
	return limited == single and Sense.menu_fallback(original, []) == single \
		and original.symbols == ["barb", "C"] and Sense.menu_fallback(single, []) == single \
		and Sense.menu_fallback({}, []) == {} \
		and Sense.menu_fallback(original, ["blades+telekinesis"]) == original


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var count := BLOCK
	var subset := ""
	var keep := false
	for option: String in args.duplicate():
		if option.begins_with("--count="):
			count = option.get_slice("=", 1).to_int()
			args.remove_at(args.find(option))
		elif option.begins_with("--only-pairs=") or option.begins_with("--skip-pairs="):
			if not subset.is_empty() or option.get_slice("=", 1).is_empty():
				_usage()
				return
			keep = option.begins_with("--only-pairs=")
			subset = option.get_slice("=", 1)
			args.remove_at(args.find(option))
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
			or first < 1 or count < 1 or first + count - 1 > SAMPLES or ((first - 1) % BLOCK != 0 \
			and not (wide and keep and count == 1 and OS.get_environment("ORDAN_MENU_TRACE") == "1")):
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
	if not subset.is_empty():
		var glyphs := Wide.wide() if wide else GlyphBank.mvp_symbols()
		var choices := Pairs.in_book(glyphs, Tuning.arr("duel.forms"))
		var selected: Array = choices if subset == "all" else Array(subset.split(","))
		if not selected.all(func(id): return id in choices):
			_usage()
			return
		if not _menu_regression():
			printerr("Bot fallback ignored the ordered menu")
			get_tree().quit(2)
			return
		# Only restrict decisions. A roll needs the other actors on impact.
		var active := choices.filter(func(id): return (id in selected) == keep)
		if active.size() != (selected.size() if keep else choices.size() - selected.size()):
			_usage()
			return
		header["active_pairs"] = active
	header["count"] = count
	print("START ", JSON.stringify(header))
	var failed := false
	for sd in range(first, first + count):
		var r := await Duel.play(self, a, b, sd, cap, beginner, reverse, Wide.wide() if wide else [], header.get("active_pairs"))
		# Decisions, announced casts and landed hits are three different things.
		var planned := [{}, {}]
		for slot in 2:
			for entry: Dictionary in r.history[slot]:
				if entry.what == "pair":
					if header.has("active_pairs") and entry.pair not in header.active_pairs:
						printerr("Pair plan outside selection: ", entry.pair, " slot ", slot, " seed ", sd)
						failed = true
					planned[slot][entry.pair] = int(planned[slot].get(entry.pair, 0)) + 1
			# Inspect actual paid spells as well as the bot's stated intent.
			# Preserve every out-of-menu result for investigation.
			if header.has("active_pairs"):
				for key: String in r.pairs[slot]:
					if key.get_slice(" ", 0) not in header.active_pairs:
						printerr("Pair release outside selection: ", key, " slot ", slot, " seed ", sd)
						failed = true
		r["planned"] = planned
		r.erase("history")
		r["seed"] = sd
		print("RESULT ", JSON.stringify(r))
		if not r.ended:
			failed = true
	get_tree().quit(1 if failed else 0)


func _usage() -> void:
	printerr("duel_bot_batch expects a tier (0 or 2 to %d) and first seed (1, 5, 9, 13 or 17), optionally --count=N, --reverse and --pairs, with optional --only-pairs=LIST / --skip-pairs=LIST" % Tuning.i("bot.levels"))
	get_tree().quit(2)
