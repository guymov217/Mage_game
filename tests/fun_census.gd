extends Node
## The meter of the fun plan: seeded party rounds between bots, one JSON line per round (`FUN {...}`), a last `FUN_DONE`.
## Not a gate suite and not a proof that anything is funny: it says how often a thing happens, how often somebody else had it before his eyes, and for how long nobody steers.
##   -- --probe fun_census MAP SEATS TIER ROUNDS SEED [throwers]
## SEATS 2..4. `throwers`: every seat knows telekinesis alone, an upper bound (nobody plays so).

const Meter := preload("res://tests/fun_meter.gd")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	args = args.slice(args.find("--probe") + 2)
	if args.size() < 5 or args[0] not in DuelMatch.Arenas.SOCIAL or not int(args[1]) in [2, 3, 4]:
		printerr("fun_census MAP SEATS TIER ROUNDS SEED [throwers]")
		get_tree().quit(2)
		return
	var seats := int(args[1])
	var tier := int(args[2])
	var rounds := int(args[3])
	var sd := int(args[4])
	var only := "C" if args.size() > 5 and args[5] == "throwers" else ""
	seed(sd)
	await get_tree().physics_frame
	var o := {"headless": true, "probe": true, "mode": "bot", "foe": "bot", "bot_tier": tier, "seed": sd, "arena": args[0], "party": true,
		"players": seats, "training": seats > 2, "rounds_to_win": rounds + 1, "max_rounds": rounds, "between_s": 0.1, "land_wait": true}
	var m := DuelMatch.start(self, o)
	if m.opts.arena != args[0] or m.opts.players != seats or not m.opts.party:
		printerr("the match fell back to ", m.opts)
		get_tree().quit(2)
		return
	var meter := Meter.attach(m)
	var seen := 0
	var told := 0
	var wall := Time.get_ticks_msec()
	for step in int((m.round_s() + 12.0) * rounds * Engine.physics_ticks_per_second):
		if m.phase == "match_over" and meter.rows.size() >= m.round_i:
			break
		if not m._building and seen != m.round_i:
			seen = m.round_i
			DuelBot.drive(m.court, m.casters[0], tier, DuelMatch.round_seed(sd, seen))
			if only != "":
				for cs: Caster in m.casters:
					cs.symbols = [only]
		await get_tree().physics_frame
		while told < meter.rows.size():
			print("FUN ", JSON.stringify({"map": args[0], "players": seats, "tier": tier, "seed": sd, "throwers": only != ""}.merged(meter.rows[told])))
			told += 1
	print("FUN_DONE ", JSON.stringify({"map": args[0], "rounds": meter.rows.size(), "asked": rounds, "over": m.phase == "match_over", "wall_s": (Time.get_ticks_msec() - wall) / 1000.0}))
	get_tree().quit(0 if meter.rows.size() == rounds else 1)
