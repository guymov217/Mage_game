class_name DuelEntry
extends RefCounted
## The duel's way in from the command line (docs/tech/duel_core.md package C), kept out of main.gd so the hub's and the
## title's edits to main.gd merge cleanly (main.gd has ONE line for it):
##   -- --duel-bot [tier] [seed]   an offline best of three in the courtyard against the bot (tier 1..bot.levels, default
##                                 bot.default_tier: Student, the tier a new player meets first; seed default 1)
##   --duel-map courtyard|library|lake|alchemy_lab|greenhouse|graveyard|bell_market chooses a bot or private host map.
##   --duel-party short social rounds without bans (bot or host). --duel-friends 3|4 on a dedicated server.
##   --duel-friends 4|6 --duel-teams opens a private team room. All guests use --duel-queue.
##   --duel-bot 2 --duel-teams [--duel-friends 6] selects offline pairs or trios.
##   --duel-bot 2 --duel-party --duel-friends 4 is an offline free-for-all.
##   Bot parties and pairs are friends' rooms: the academy's book is open in them (friends_magic.gd).
##   --duel-bot 2 --duel-party --school-lab opens the offline two-glyph picker.
##   --duel-open --duel-friends 4..8 on a bot or server enables respawning deathmatch.
##   --duel-server --duel-tournament 8|16 --duel-friends N [--cup-tier 1..5]
##   --duel-coop 1|2|3 alone, or with --duel-server and --duel-friends 2..4.
##   --duel-draft adds a blind ban per player when hosting or training against the bot.
##   --headless -- --duel-server [port] [--duel-lan]   non-playing authority, default 27643
##   -- --duel-queue [address] [port]   casual, party, ranked duels or pairs
##   --duel-evaluate-maps on both league ends uses an isolated map trial.
##   -- --duel-host [port] [--duel-lan]   loopback by default, explicit LAN opt-in
##   -- --duel-join [address] [port]      connect to the host
##   -- --duel-steam-host                 friends room when the Steam extension is available
##   -- --duel-steam-join NUMBER          room displayed by the Steam host
## Returns whether it started a duel (main.gd then builds nothing else).


static func maybe_start(main: Node, args: PackedStringArray) -> bool:
	if args.has("--duel-watch"):
		var i := args.find("--duel-watch")
		const Address = preload("res://scripts/duel/duel_pair.gd")
		var client: Node = load("res://scripts/duel/league/gallery_client.gd").new()
		main.add_child(client)
		var fallback := OS.get_environment("ORDAN_DUEL_ADDRESS").strip_edges()
		client.call("watch", Address._arg(args,i+1,"127.0.0.1" if fallback.is_empty() else fallback), int(Address._arg(args,i+2,"27643")))
		return true
	if args.has("--duel-gallery") and (not args.has("--duel-server") or not args.has("--duel-friends") or args.has("--duel-tournament")):
		printerr("Spectators require a private friends server.")
		main.get_tree().quit(1)
		return true
	if args.has("--duel-evaluate-maps"):
		var valid := args.has("--duel-server") != args.has("--duel-queue")
		for flag in ["--duel-tournament", "--duel-coop", "--duel-friends", "--duel-open", "--duel-teams",
				"--duel-party", "--duel-map", "--duel-bot", "--duel-join", "--duel-host", "--duel-steam-join",
				"--duel-steam-host", "--duel-draft", "--cup-weekend", "--cup-rehearsal"]:
			if args.has(flag):
				valid = false
		if not valid:
			printerr("Map evaluation requires a dedicated league server or a league guest.")
			main.get_tree().quit(1)
			return true
	if args.has("--duel-tournament"):
		_tournament(main, args)
		return true
	var level := args.find("--duel-coop")
	if level >= 0:
		var conflict := false
		for flag in ["--duel-bot", "--duel-party", "--duel-teams", "--duel-open", "--duel-draft", "--duel-host",
				"--duel-join", "--duel-steam-host", "--duel-steam-join", "--duel-queue", "--duel-ranked"]:
			conflict = conflict or args.has(flag)
		if conflict or level + 1 >= args.size() or args[level + 1] not in ["1", "2", "3"] \
				or (args.has("--duel-friends") and not args.has("--duel-server")):
			printerr("Choose --duel-coop 1, 2 or 3 alone or on a private server.")
			main.get_tree().quit(1)
			return true
	if args.has("--duel-server") or args.has("--duel-queue"):
		_league(main, args)
		return true
	var arena := DuelMatch.Arenas.from_args(args)
	if arena.is_empty():
		printerr("Unknown duel map. Choose from ", DuelMatch.Arenas.SOCIAL)
		main.get_tree().quit(1)
		return true
	if level >= 0:
		if arena not in DuelMatch.Arenas.CASUAL:
			printerr("Select a co-op arena from ", DuelMatch.Arenas.CASUAL)
			main.get_tree().quit(1)
			return true
		_bot_start(main, {"arena": arena, "mode": "coop", "coop": true, "difficulty": int(args[level + 1]),
			"players": 1, "seed": randi(), "foe": "coop"})
		return true
	if args.has("--duel-host") or args.has("--duel-join") or args.has("--duel-steam-host") or args.has("--duel-steam-join"):
		return load("res://scripts/duel/duel_pair.gd").launch(main, args)
	var i := args.find("--duel-bot")
	if i < 0:
		return false
	var tier := Tuning.i("bot.default_tier")
	var seed_ := 1
	if args.size() > i + 1 and String(args[i + 1]).is_valid_int():
		tier = clampi(int(args[i + 1]), 1, Tuning.i("bot.levels"))
	if args.size() > i + 2 and String(args[i + 2]).is_valid_int():
		seed_ = int(args[i + 2])
	var opts := {"arena": arena, "mode": "bot", "bot_tier": tier, "seed": seed_, "foe": "bot",
		"headless": DisplayServer.get_name() == "headless"}
	opts.open_arena = args.has("--duel-open")
	opts.party = args.has("--duel-party") or opts.open_arena
	opts.school_lab = args.has("--school-lab")
	opts.practice = true   # (FightKind: one bot, offline, straight from the desktop)
	if opts.open_arena or args.has("--duel-teams") or (opts.party and args.has("--duel-friends")):
		var count := args.find("--duel-friends")
		opts.players = 8 if opts.open_arena else 4
		opts.teams = args.has("--duel-teams")
		if opts.teams and opts.open_arena:
			main.get_tree().quit(1)
			return true
		if count >= 0:
			var sizes := ["4", "6"] if opts.teams else ["3", "4"]
			if opts.open_arena:
				sizes = ["4", "5", "6", "7", "8"]
			if count + 1 >= args.size() or args[count + 1] not in sizes:
				printerr("Choose 4 to 8 for deathmatch, 4 or 6 for teams, 3 or 4 for a party.")
				main.get_tree().quit(1)
				return true
			opts.players = args[count + 1].to_int()
		opts.training = true
		opts.full_magic = not opts.open_arena and opts.players <= 4   # (a room of friends: scripts/duel/friends_magic.gd)
		opts.arena = arena if arena in DuelMatch.Arenas.GROUP else "lake"
		_bot_start(main, opts)
		return true
	opts.full_magic = opts.party and not opts.school_lab
	if args.has("--duel-draft") and not opts.party:
		_bot_selection(main, opts)
	else:
		_bot_start(main, opts)
	return true


static func _tournament(main: Node, args: PackedStringArray) -> void:
	const CupServer = preload("res://scripts/duel/league/cup_server.gd")
	const Pair = preload("res://scripts/duel/duel_pair.gd")
	var count := args.find("--duel-friends")
	var tier := args.find("--cup-tier")
	var port := args.find("--duel-server")
	var total := Pair._arg(args, args.find("--duel-tournament") + 1, "")
	var seats := Pair._arg(args, count + 1, "") if count >= 0 else "1"
	var level := Pair._arg(args, tier + 1, "") if tier >= 0 else "2"
	var valid := port >= 0 and total in ["8", "16"] and seats.is_valid_int() and seats.length() <= 2 and level in ["1","2","3","4","5"]
	for flag in ["--duel-queue", "--duel-open", "--duel-teams", "--duel-coop", "--duel-party", "--duel-bot", "--duel-ranked", "--duel-map"]:
		if args.has(flag):
			valid = false
	if valid:
		var server := CupServer.new()
		main.add_child(server)
		if server.open_server({"port": int(Pair._arg(args, port + 1, str(CupServer.PORT))), "size": int(total),
				"humans": int(seats), "bot_tier": int(level),
				"weekend": args.has("--cup-weekend"), "rehearsal": args.has("--cup-rehearsal"), "loopback": not args.has("--duel-lan")}):
			return
	printerr("Tournament requires a dedicated server, 8 or 16 seats, 1 to capacity human players and an available port.")
	main.get_tree().quit(1)


static func _league(main: Node, args: PackedStringArray) -> void:
	const Server = preload("res://scripts/duel/league/league_server.gd")
	const Pair = preload("res://scripts/duel/duel_pair.gd")
	var default_port := "27644" if args.has("--duel-evaluate-maps") else str(Server.PORT)
	var i := args.find("--duel-server")
	if i >= 0:
		var server := Server.new()
		main.add_child(server)
		var port := int(Pair._arg(args, i + 1, default_port))
		var n := args.find("--duel-friends")
		var capacity := Pair._arg(args, n + 1, "").to_int() if n >= 0 else 2
		var map_id := DuelMatch.Arenas.from_args(args) if args.has("--duel-map") else "lake"
		if not server.open_server({"port": port, "players": capacity, "teams": args.has("--duel-teams"), "open_arena": args.has("--duel-open"),
				"coop": args.has("--duel-coop"), "difficulty": int(args[args.find("--duel-coop") + 1]) if args.has("--duel-coop") else 2,
				"gallery": args.has("--duel-gallery"), "friends_arena": map_id, "loopback": not args.has("--duel-lan"), "evaluate_maps": args.has("--duel-evaluate-maps")}):
			printerr("Ordan server failed. Check --headless, port and ledger.")
			main.get_tree().quit(1)
		return
	i = args.find("--duel-queue")
	var address := OS.get_environment("ORDAN_DUEL_ADDRESS").strip_edges()
	var client: Variant = load("res://scripts/duel/league/league_client.gd").new()
	main.add_child(client)
	client.open_client({"address": Pair._arg(args, i + 1, "127.0.0.1" if address.is_empty() else address),
		"port": int(Pair._arg(args, i + 2, default_port)), "evaluate_maps": args.has("--duel-evaluate-maps")})


static func _bot_selection(main: Node, opts: Dictionary) -> void:
	const Rules = preload("res://scripts/duel/duel_draft.gd")
	var rules := Rules.new()
	var schools := Rules.allowed([])
	var rng := RandomNumberGenerator.new()
	rng.seed = opts.seed
	rules.pick(1, schools[rng.randi_range(0, schools.size() - 1)])
	var view: Variant = load("res://scripts/duel/draft_view.gd").open(main, 0, opts.arena)
	view.offer_arenas(DuelMatch.Arenas.CASUAL)
	var pick: String = await view.chosen
	opts.arena = view.arena
	rules.pick(0, pick)
	opts.bans = rules.reveal()
	view.show_result(opts.bans)
	await main.get_tree().create_timer(0.001 * preload("res://scripts/duel/draft_room.gd").REVEAL_MS).timeout
	if is_instance_valid(main) and main.is_inside_tree():
		view.queue_free()
		_bot_start(main, opts)


static func _bot_start(main: Node, opts: Dictionary) -> void:
	const Travel = preload("res://scripts/ordan/hub/travel_screen.gd")
	var sheet: Travel
	if DisplayServer.get_name() != "headless" and not opts.get("headless",false) and not opts.get("probe",false):
		Loc.apply()
		sheet = Travel.new()
		await sheet.enter(main,Travel.for_match(opts))
		if not is_instance_valid(main) or not main.is_inside_tree():
			return
	opts.wands = [preload("res://scripts/duel/wand_parts.gd").saved(Save)]
	opts.full_replay = DisplayServer.get_name() != "headless"
	var duel := DuelMatch.start(main, opts)
	duel.match_ended.connect(duel.review_standalone, CONNECT_ONE_SHOT)
	if sheet:
		sheet.leave()
	if duel.opts.training or duel.opts.coop:
		if not duel.headless():
			duel.match_ended.connect(_training_result.bind(main, duel, opts), CONNECT_ONE_SHOT)
		return
	if not OS.get_environment("ORDAN_DUEL_RESULTS").is_empty():
		const Report = preload("res://scripts/duel/duel_report.gd")
		var report := Report.new()
		duel.set_meta("playtest_report", report)
		report.attach(duel, "bot", Report.session_id())


static func _training_result(winner: int, score: Array, main: Node, duel: DuelMatch, opts: Dictionary) -> void:
	await main.get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	if not is_instance_valid(main) or not is_instance_valid(duel):
		return
	duel.queue_free()
	await main.get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hall: Variant = load("res://scripts/duel/league/queue_view.gd").open(main)
	if opts.get("coop", false):
		hall.show_coop_result(winner == 0, score[0], opts.difficulty)
	else:
		hall.show_standings(score, 0, winner, "", opts.teams, opts.get("open_arena", false))
	hall.leave_requested.connect(main.get_tree().quit, CONNECT_ONE_SHOT)
	hall.party_requested.connect(func():
		hall.queue_free()
		var next := opts.duplicate()
		next.seed = randi()
		await main.get_tree().physics_frame
		_bot_start(main, next)
	, CONNECT_ONE_SHOT)
