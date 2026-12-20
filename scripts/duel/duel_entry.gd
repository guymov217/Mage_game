class_name DuelEntry
extends RefCounted
## The duel's way in from the command line (docs/tech/duel_core.md package C), kept out of main.gd so the hub's and the
## title's edits to main.gd merge cleanly (main.gd has ONE line for it):
##   -- --duel-bot [tier] [seed]   an offline best of three in the courtyard against the bot (tier 1..bot.levels, default
##                                 bot.default_tier: Student, the tier a new player meets first; seed default 1)
## Returns whether it started a duel (main.gd then builds nothing else).


static func maybe_start(main: Node, args: PackedStringArray) -> bool:
	var i := args.find("--duel-bot")
	if i < 0:
		return false
	var tier := Tuning.i("bot.default_tier")
	var seed_ := 1
	if args.size() > i + 1 and String(args[i + 1]).is_valid_int():
		tier = clampi(int(args[i + 1]), 1, Tuning.i("bot.levels"))
	if args.size() > i + 2 and String(args[i + 2]).is_valid_int():
		seed_ = int(args[i + 2])
	DuelMatch.start(main, {"mode": "bot", "bot_tier": tier, "seed": seed_, "foe": "bot",
		"headless": DisplayServer.get_name() == "headless"})
	return true
