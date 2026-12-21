extends "res://tests/duel_a_kit.gd"
## Real loopback clients use the private lobby, bow, spectate and move again.
## Only this isolated referee shortens countdowns and supplies knockouts.
const Kit := preload("res://tests/coop_kit.gd")
const BOSSES := {5: "forgotten_lecturer", 10: "moth_mother"}
const LAKE_BOSSES := {5: "forgotten_lecturer", 10: "devouring_cloud"}

var actor: Variant
var role := ""
var server := false
var count := 0
var difficulty := 0
var arena := ""
var scratch := ""
var deadline := 0
var finished := false
var session := 0
var layouts := []
var seats := []
var outcomes := []
var waves := []
var bosses := {}
var out_seen := false
var returned := false
var moved := false
var move_end := -1.0
var bow := false
var knockouts := false
var earliest_kill := 0.0
var last_serial := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if i + 1 >= args.size():
		_finish(false, "use tools/league_probe.py --friends N --coop LEVEL")
		return
	role = args[i]
	server = role == "server"
	var port := int(args[i + 1])
	count = OS.get_environment("ORDAN_FRIENDS_PROBE").to_int()
	difficulty = OS.get_environment("ORDAN_PROBE_COOP").to_int()
	arena = OS.get_environment("ORDAN_PROBE_ARENA")
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if role not in ["server", "alice", "bob", "cara", "dan"] or not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-") \
			or not user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id() \
			or count not in [2, 3, 4] or difficulty not in [1, 2, 3] or arena not in DuelMatch.Arenas.CASUAL:
		_finish(false, "expected isolated co-op test profiles")
		return
	deadline = Time.get_ticks_msec() + 300000
	if server:
		actor = preload("res://scripts/duel/league/league_server.gd").new()
		add_child(actor)
		if not actor.open_server({"probe": true, "port": port, "players": count, "friends_arena": arena,
				"coop": true, "difficulty": difficulty}):
			_finish(false, "private server startup")
			return
		print("LEAGUE_READY")
	else:
		actor = preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.received.connect(_received)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


func _physics_process(_dt: float) -> void:
	if finished or actor == null:
		return
	if Time.get_ticks_msec() >= deadline or actor.state in ["error", "draft", "lobby"]:
		_finish(false, "timeout or wrong state " + str(actor.state))
		return
	if server and actor.state == "idle" and session == 2:
		if DirAccess.get_files_at(scratch).size() >= count:
			_finish(actor.store.server_id.is_empty() and actor.ids.is_empty() and moved, "private referee")
		return
	if not server and actor.state == "result":
		_result()
		return
	if actor.state != "play" or (not server and actor.waiting):
		return
	var m: DuelMatch = actor.m
	if not is_instance_valid(m) or m._building:
		return
	if server:
		_observe(m)
		if not finished and m.phase == "fight":
			_drive(m)
	elif m.phase == "bow" and not bow:
		bow = true
		actor.commands.press(R)
		actor.commands.unpress(R)
	elif session == 1 and actor.local_seat == 0 and returned and m.phase == "fight":
		if move_end < 0.0:
			actor.commands.move(Vector2.RIGHT)
			move_end = m.clock + 0.2
		elif m.clock >= move_end:
			actor.commands.move(Vector2.ZERO)


## A short-lived boss or terminal pose can arrive between physics ticks.
func _received(_frame: Dictionary) -> void:
	if not finished:
		_observe(actor.m)


func _observe(m: DuelMatch) -> void:
	var rules: Variant = m.coop_rules
	if rules == null or not actor.coop or not m.opts.coop or actor.difficulty != difficulty or m.opts.difficulty != difficulty \
			or actor.players != count or m.court.wizards.size() != count or m.score.size() != count or m.opts.arena != arena \
			or actor.ranked or actor.teams or actor.open_arena or actor.party or m.opts.party or m.opts.has("bans") \
			or m.bot != null or m.round_i != 1 or m.phase == "final_test" or m.court.has_node("PartyRules"):
		_finish(false, "wrong match mode")
		return
	if session != actor._session:
		session = actor._session
		if session != layouts.size() + 1 or session not in [1, 2] or m.life[0] != 0 or rules.cleared != 0 or m.is_out(0):
			_finish(false, "unclean session")
			return
		layouts.append(DuelMatch.Arenas.layout(m.court))
		seats.append(-1 if server else actor.local_seat)
		bow = false
		knockouts = false
		print("COOP ", role, " session ", session, " seat ", seats.back(), " layout ", layouts.back())
	for value in m.score:
		if value != rules.cleared:
			_finish(false, "divergent wave counters")
			return
	if rules.stage in ["won", "lost"] and outcomes.size() < session:
		if rules.stage != ("won" if session == 1 else "lost"):
			_finish(false, "unexpected shared verdict")
			return
		outcomes.append(rules.cleared)
	if session != 1:
		return
	if m.is_out(0) and not m.is_out(1) and m.life[0] == 0:
		out_seen = true
	if out_seen and not m.is_out(0) and m.life[0] == 1 and rules.cleared >= 1:
		returned = true
	if rules.stage != "battle":
		return
	for enemy: Creature in rules.beasts.active:
		if not enemy.pos().is_finite() or (not server and not enemy.torso.freeze):
			_finish(false, "invalid creature replica")
			return
		if not waves.has(rules.wave):
			waves.append(rules.wave)
			print("COOP ", role, " wave ", rules.wave, " ", enemy.cid)
		if enemy.boss:
			if enemy.cid == "devouring_cloud" and (rules.wave != 10 or arena != "lake" or not enemy.memory.get("charge") is int or enemy.memory.charge not in [0, 1, 2, 3]):
				_finish(false, "invalid storm replica")
				return
			bosses[rules.wave] = enemy.cid


func _drive(m: DuelMatch) -> void:
	var rules: Variant = m.coop_rules
	Kit.accelerate(m)
	if session == 2:
		if not knockouts and rules.stage == "battle" and not rules.beasts.active.is_empty():
			knockouts = true
			for s in count:
				m.court.rules._out(m.wizard(s), "ko")
		return
	if not knockouts:
		knockouts = true
		m.court.rules._out(m.wizard(0), "ko")
		earliest_kill = m.clock + 0.5
	if returned and not moved:
		# A stale but well-formed command with a high sequence must neither
		# move the new body nor lock out its genuine low-sequence inputs.
		var before: int = actor._commands[0]._last
		var stale := {"seq": before + 1000, "round": 1, "move": Vector2.LEFT, "ops": PackedVector3Array()}
		actor._message("duel_in", {"op": "input", "session": session, "body": stale, "life": 0}, actor.seats[0])
		if actor._commands[0]._last != before:
			_finish(false, "accepted prior-life input")
			return
		moved = m.inputs[0].move_axis.x > 0.5
	if rules.stage != "battle" or rules.beasts.active.is_empty():
		return
	# Leave several normal snapshots on the wire for every spawn.
	for enemy: Creature in rules.beasts.active:
		if enemy.serial > last_serial:
			last_serial = enemy.serial
			earliest_kill = maxf(earliest_kill, m.clock + (0.4 if enemy.boss else 0.2))
	if m.clock >= earliest_kill:
		Kit.defeat(m)


func _result() -> void:
	var verdict: Dictionary = actor.last_result
	if not verdict.coop or verdict.difficulty != difficulty or verdict.forfeit or not actor.profile.is_empty() \
			or verdict.winner != (0 if session == 1 else -1) or outcomes.size() != session \
			or verdict.score.size() != count or verdict.score.count(outcomes.back()) != count:
		_finish(false, "bad standings")
		return
	if session == 1:
		actor.join(false, true)
		return
	var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
	if marker == null:
		_finish(false, "failed to record verdict")
		return
	marker.close()
	_finish(true, "shared verdicts")


func _finish(ok: bool, reason: String) -> void:
	if finished:
		return
	finished = true
	ok = ok and waves == range(1, 11) and bosses == (LAKE_BOSSES if arena == "lake" else BOSSES) and outcomes == [10, 0] and returned and out_seen
	print("LEAGUE_RESULT ", JSON.stringify({"passed": ok, "reason": reason, "role": role, "arena": arena,
		"layouts": layouts, "seats": seats, "difficulty": difficulty, "waves": waves, "bosses": bosses,
		"out_seen": out_seen, "returned": returned, "moved": moved, "outcomes": outcomes}))
	if is_instance_valid(actor):
		if server:
			actor.queue_free()
		else:
			actor.close()
		await frames(6)
	get_tree().quit(0 if ok else 1)
