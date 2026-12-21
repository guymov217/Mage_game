extends "res://tests/duel_a_kit.gd"
## tools/cup_probe.py launches one headless referee and independent guests.
## Only this isolated referee scripts eliminations. Map vetoes, school bans,
## bracket advancement, bot input and final results follow normal game code.
const Draw := preload("res://scripts/duel/league/cup_draw.gd")
const Draft := preload("res://scripts/duel/duel_draft.gd")
const ROLES := ["alice", "bob", "cara", "dan"]
const PICKS := ["water", "earth"]

var actor: Variant
var role := ""
var scratch := ""
var humans := 0
var capacity := 0
var deadline := 0
var finished := false
var me := -1
var points := 0
var rounds := []
var vetoes := []
var drafts := []
var watched := []
var bot_drew := false
var knockouts := 0
var final_tree := {}
var last_step := ""
var last_state := ""


func _isolated() -> bool:
	scratch = OS.get_environment("ORDAN_CUP_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	return scratch.is_absolute_path() and scratch.get_file().begins_with("run-") \
		and user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
		and DisplayServer.get_name() == "headless" and Save.path == "user://test_save_%d.json" % OS.get_process_id()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if i < 2 or args.size() != i + 2 or args[i - 1] != "cup_probe":
		_finish(false, "use tools/cup_probe.py")
		return
	role = args[i]
	humans = OS.get_environment("ORDAN_CUP_HUMANS").to_int()
	capacity = OS.get_environment("ORDAN_CUP_SIZE").to_int()
	var port := int(args[i + 1])
	if humans not in [1, 2, 3, 4] or capacity not in [8, 16] or port < 1024 or port > 65535 \
			or (role != "server" and role not in ROLES.slice(0, humans)) or not _isolated():
		_finish(false, "expected isolated cup test profiles")
		return
	deadline = Time.get_ticks_msec() + 720000
	if role == "server":
		actor = preload("res://scripts/duel/league/cup_server.gd").new()
		add_child(actor)
		if not actor.open_server({"probe": true, "port": port, "size": capacity, "humans": humans,
				"bot_tier": 2, "loopback": true}):
			_finish(false, "private cup startup")
			return
		print("CUP_READY")
	else:
		actor = preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.received.connect(_frame)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


func _physics_process(_dt: float) -> void:
	if finished or actor == null:
		return
	if actor.state != last_state:
		last_state = actor.state
		print("CUP_STATE ", role, " ", last_state)
	if Time.get_ticks_msec() >= deadline or last_state == "error":
		_finish(false, "timeout or network error in " + last_state)
		return
	if role == "server":
		_referee()
	else:
		_guest()


func _referee() -> void:
	if final_tree.is_empty() and actor.cup_phase == "complete":
		final_tree = actor.draw.snapshot()
	if not final_tree.is_empty():
		# Do not tear down ENet while the last champion packet is in flight.
		for key: String in ROLES.slice(0, humans):
			if not FileAccess.file_exists(scratch.path_join(key + ".done")):
				return
		_finish(bot_drew and actor.store.server_id.is_empty() and Draw.valid_snapshot(final_tree), "private referee")
		return
	var m: DuelMatch = actor.m
	if actor.state != "play" or not is_instance_valid(m) or m._building:
		return
	var pair: Array = actor.draw.pair()
	var index: int = actor.draw.index
	if pair.size() != 2 or mini(pair[0], pair[1]) >= humans or not _round(m, index, pair, actor._layout):
		_finish(false, "wrong referee court or draw")
		return
	var bot_slot: int = 0 if pair[0] >= humans else (1 if pair[1] >= humans else -1)
	if bot_slot >= 0:
		if not is_instance_valid(m.bot) or m.bot.wizard != m.wizard(bot_slot):
			_finish(false, "missing bot or wrong bot seat")
			return
		if not bot_drew and m.bot.input.strokes_begun > 0:
			bot_drew = true
			print("CUP_BOT_DRAW ", index, " ", m.round_i, " ", m.clock)
	elif is_instance_valid(m.bot):
		_finish(false, "bot in a human duel")
		return
	if m.phase != "fight" or m.clock < 0.35 or m.court.rules.over or m.is_out(0) or m.is_out(1):
		return
	if bot_slot >= 0 and not bot_drew and m.clock < 10.0:
		return
	# The lower entrant ID always wins the test. A human therefore
	# advances against a bot and entrant zero must win the cup.
	m.court.rules._out(m.wizard(1 if pair[0] < pair[1] else 0), "ko")
	knockouts += 1


func _guest() -> void:
	var d: Dictionary = actor.cup
	if d.is_empty():
		return
	if not actor.profile.is_empty() or d.tree["size"] != capacity or d.tree.humans != humans \
			or d.me < 0 or d.me >= humans or (me != -1 and me != d.me):
		_finish(false, "incorrect seat or league profile")
		return
	me = d.me
	if d.phase == "complete":
		final_tree = d.tree
		points = d.points
		if not Draw.valid_snapshot(final_tree) or final_tree.champion != 0:
			_finish(false, "invalid final bracket")
			return
		var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
		if marker == null:
			_finish(false, "could not record verdict")
			return
		marker.close()
		_finish(true, "complete")
		return
	var index: int = d.tree.index
	if index >= capacity - 1:
		return
	var row: Dictionary = d.tree.bouts[index]
	var slot: int = 0 if row.a == me else (1 if row.b == me else -1)
	if slot < 0:
		if d.phase == "play" and d.score.max() > 0 and index not in watched:
			watched.append(index)
		return
	if d.phase == "veto" and not d.picked and index not in vetoes:
		vetoes.append(index)
		actor.veto("library")
	if actor.state == "draft" and index not in drafts:
		if actor.local_seat != slot or index not in vetoes:
			_finish(false, "draft skipped veto or assigned the wrong seat")
			return
		drafts.append(index)
		actor.pick(PICKS[slot])


## A state frame can arrive and be replaced between two guest physics ticks.
func _frame(_data: Dictionary) -> void:
	if finished or actor.cup.is_empty():
		return
	var tree: Dictionary = actor.cup.tree
	var index: int = tree.index
	if index not in drafts or index >= capacity - 1:
		_finish(false, "court without draft")
		return
	var row: Dictionary = tree.bouts[index]
	var pair := [row.a, row.b]
	var slot: int = actor.local_seat
	var m: DuelMatch = actor.m
	if slot not in [0, 1] or pair[slot] != me or not _round(m, index, pair, actor.initial_layout):
		_finish(false, "unexpected replica court")
		return


func _round(m: DuelMatch, index: int, pair: Array, layout: int) -> bool:
	var key := "%d/%d" % [index, m.round_i]
	if last_step == key:
		return true
	last_step = key
	var target := 3 if index == capacity - 2 else 2
	var bans: Array = m.opts.get("bans", [])
	if m.rounds_to_win() != target or m.max_rounds() != 2 * target - 1 \
			or m.opts.arena not in DuelMatch.Arenas.RANKED or not Draft.valid(bans) \
			or m.opts.party or m.opts.teams or m.opts.open_arena or m.opts.coop or m.court.wizards.size() != 2:
		return false
	for slot in 2:
		if (pair[slot] < humans and bans[slot] != PICKS[slot]) or m.casters[slot].schools_banned != bans:
			return false
	rounds.append([index, m.round_i, m.opts.arena, bans, layout])
	print("CUP_ROUND ", role, " ", rounds.back())
	if role != "server" and m.phase == "bow":
		actor.commands.press(R)
		actor.commands.unpress(R)
	return true


func _finish(ok: bool, why: String) -> void:
	if finished:
		return
	finished = true
	print("CUP_RESULT ", JSON.stringify({"passed": ok, "reason": why, "role": role, "me": me, "points": points,
		"tree": final_tree, "rounds": rounds, "vetoes": vetoes, "drafts": drafts, "watched": watched,
		"bot_drew": bot_drew, "knockouts": knockouts}))
	if is_instance_valid(actor):
		if role == "server":
			actor.queue_free()
		else:
			actor.close()
		await frames(6)
	get_tree().quit(0 if ok else 1)
