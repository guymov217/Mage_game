extends "res://tests/duel_a_kit.gd"
## Run via tools/league_probe.py. The two clients can send pen input, a
## draft choice, a queue request and a forfeit. Only this isolated test
## server scripts the ordinary round verdicts, after both real releases.
const PLAYERS := ["alice", "bob"]
const SCHOOLS := ["water", "earth"]
var role := ""
var scratch := ""
var ledger := ""
var actor: Variant
var done_testing := false
var deadline := 0
var played := 0
var current_round := 0
var last_state := ""

# Server only. The opaque handles never appear in logs.
var handles := []
var last_match := 0
var released := [false, false]
var casts := [0, 0]
var verdicts := 0
var round_decided := false

# Client only.
var joined := 0
var picked := 0
var completed := 0
var join_at := 0
var drawn := false
var fired := false
var forfeited := false
var sent := 0
var frame_count := 0
var outcomes := []


func _isolated() -> bool:
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	if not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-"):
		return false
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	var expected := scratch.path_join(role) + "/"
	return user.to_lower().begins_with(expected.to_lower()) and DisplayServer.get_name() == "headless" \
		and Save.path == "user://test_save_%d.json" % OS.get_process_id()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if i < 2 or args.size() != i + 2 or args[i] not in ["server", "alice", "bob"]:
		_finish(false, "use tools/league_probe.py")
		return
	role = args[i]
	var port := int(args[i + 1])
	if port < 1024 or port > 65535 or not _isolated():
		_finish(false, "expected isolated headless test profiles")
		return
	var kind := "server" if role == "server" else "client"
	var path := "res://scripts/duel/league/league_%s.gd" % kind
	if not ResourceLoader.exists(path):
		_finish(false, "missing league " + kind)
		return
	var script: Script = load(path)
	if script == null or not script.can_instantiate():
		_finish(false, "could not load league " + kind)
		return
	actor = script.new()
	add_child(actor)
	deadline = Time.get_ticks_msec() + (460000 if role == "server" else 315000)
	if role == "server":
		ledger = "user://league_probe_%d.json" % OS.get_process_id()
		if not actor.open_server({"probe": true, "port": port, "path": ledger}) or not _seed_players():
			_finish(false, "server setup")
			return
		print("LEAGUE_READY")
	else:
		var handle := FileAccess.get_file_as_string(scratch.path_join(role + ".handle"))
		if handle.length() != 32 or not handle.is_valid_hex_number(false):
			_finish(false, "missing test handle")
			return
		var server_id := FileAccess.get_file_as_string(scratch.path_join("server.id"))
		if server_id.length() != 32 or not server_id.is_valid_hex_number(false):
			_finish(false, "missing server identity")
			return
		Save.set_value("league_server_" + server_id, handle)
		Save.set_value("first_lesson_done", true)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


func _seed_players() -> bool:
	var store: Variant = actor.store
	var server_file := FileAccess.open(scratch.path_join("server.id"), FileAccess.WRITE)
	if server_file == null:
		return false
	server_file.store_string(store.server_id)
	server_file.close()
	var dummy: String = store.issue()
	if dummy.is_empty():
		return false
	for player: String in PLAYERS:
		var handle: String = store.issue()
		if handle.is_empty():
			return false
		handles.append(handle)
		for i in 9:
			if not store.settle("seed-%s-%d" % [player, i], [handle, dummy], 0, false):
				return false
		var p: Dictionary = store.profile(handle)
		if p.games != 9 or p.wins != 9 or p.lesson or p.eligible:
			return false
		var file := FileAccess.open(scratch.path_join(player + ".handle"), FileAccess.WRITE)
		if file == null:
			return false
		file.store_string(handle)
		file.close()
	return true


func _physics_process(_dt: float) -> void:
	if done_testing or actor == null:
		return
	if Time.get_ticks_msec() >= deadline:
		_finish(false, "timeout in " + last_state)
		return
	var state: String = actor.state
	if state != last_state:
		last_state = state
		print("LEAGUE_STATE ", role, " ", state, " matches ", played)
	if state == "error":
		_finish(false, "network error")
	elif role == "server":
		_server()
	else:
		_client()


func _server() -> void:
	if played == 3 and FileAccess.file_exists(scratch.path_join("alice.done")) and FileAccess.file_exists(scratch.path_join("bob.done")):
		_verify_store()
		return
	var m: DuelMatch = actor.m
	if actor.state != "play" or not is_instance_valid(m) or m._building:
		return
	if last_match != m.get_instance_id():
		last_match = m.get_instance_id()
		played += 1
		current_round = 0
		if played > 3 or actor.ids.size() != 2 or not actor.ids.has(handles[0]) or not actor.ids.has(handles[1]):
			_finish(false, "different opponents")
			return
		if verdicts != (played - 1) * 2:
			_finish(false, "missing scripted round")
			return
	if current_round != m.round_i:
		current_round = m.round_i
		round_decided = false
		released = [false, false]
		for seat in 2:
			var cs: Caster = m.casters[seat]
			if not _draft_ok(cs.schools_banned):
				_finish(false, "draft missing on server")
				return
			cs.cast.connect(_cast)
		print("LEAGUE_ROUND ", played, " ", current_round)
	if played < 3 and m.phase == "fight" and not round_decided:
		if released[0] and released[1] and m.clock >= 2.8:
			var win: int = actor.ids.find(handles[played - 1])
			round_decided = true
			verdicts += 1
			m.court.rules.round_over.emit(win, 1 - win, "body")
		elif m.clock > 15.0:
			_finish(false, "missing ordinary releases " + str(released))


func _cast(ev: CastEvent) -> void:
	if ev.slot not in [0, 1] or played >= 3 or released[ev.slot] or ev.stroke == null or ev.stroke.size() < 3 \
			or ev.spec.subject != "fire" or ev.spec.form != "bolt" or ev.spec.backfire or ev.charged_at < 0.0 or ev.auto_fired:
		_finish(false, "unexpected cast")
		return
	released[ev.slot] = true
	var who := handles.find(actor.ids[ev.slot])
	casts[who] += 1
	print("LEAGUE_CAST ", PLAYERS[who], " ", played, " ", current_round)


func _draft_ok(bans: Array) -> bool:
	return bans.size() == 2 and bans.has(SCHOOLS[0]) and bans.has(SCHOOLS[1])


func _verify_store() -> void:
	var saved: Variant = actor.store.get_script().new()
	if not saved.open(ledger) or saved.server_id != actor.store.server_id or casts != [4, 4] or verdicts != 4:
		_finish(false, "server ledger or ordinary verdicts")
		return
	var reports := {}
	for i in 2:
		var p: Dictionary = saved.profile(handles[i])
		if not _profile_ok(p, PLAYERS[i], 3) or p != actor.store.profile(handles[i]):
			_finish(false, "durable server profile")
			return
		reports[PLAYERS[i]] = _safe_profile(p)
	_finish(true, "verified", {"profiles": reports, "casts": casts, "verdicts": verdicts})


func _profile_ok(p: Dictionary, player: String, stage: int) -> bool:
	var has_win := stage >= 2 or (stage == 1 and player == "alice")
	if p.is_empty() or not p.lesson or p.eligible != has_win or p.wins != (10 if has_win else 9):
		return false
	if p.games != 9 + mini(2, stage) or p.season.is_empty() or p.rank != "Initiate":
		return false
	if stage < 3:
		return p.placements == 0 and p.rating == 1500.0 and p.rd == 350.0
	return p.placements == 1 and p.rd < 350.0 and (p.rating < 1500.0 if player == "alice" else p.rating > 1500.0)


func _safe_profile(p: Dictionary) -> Dictionary:
	return {"rating": p.rating, "rd": p.rd, "placements": p.placements, "games": p.games,
		"wins": p.wins, "season": p.season, "eligible": p.eligible}


func _client() -> void:
	if actor.state == "result" and completed < played:
		_result()
		return
	if actor.state in ["lobby", "result"] and joined == completed and Time.get_ticks_msec() >= join_at:
		if not _profile_ok(actor.profile, role, completed):
			_finish(false, "pre-queue eligibility")
			return
		joined += 1
		actor.join(joined == 3)
		return
	if actor.state == "draft" and picked < joined:
		if actor.ranked != (joined == 3) or joined != played + 1:
			_finish(false, "queue mismatch")
			return
		picked = joined
		actor.pick(SCHOOLS[PLAYERS.find(role)])
		return
	if actor.state != "play" or actor.waiting or not is_instance_valid(actor.m) or actor.m._building:
		return
	var m: DuelMatch = actor.m
	if played != joined:
		if picked != joined or actor.local_seat not in [0, 1] or not _draft_ok(actor.bans):
			_finish(false, "client draft")
			return
		played = joined
		current_round = 0
	frame_count = maxi(frame_count, int(actor.frames))
	if current_round != m.round_i and m.phase == "bow":
		current_round = m.round_i
		drawn = false
		fired = false
		actor.commands.press(R)
		actor.commands.unpress(R)
		print("LEAGUE_BOW ", played, " ", current_round)
	if m.phase != "fight" or current_round != m.round_i:
		return
	if played == 3:
		if role == "alice" and not forfeited and m.clock > 1.2:
			forfeited = true
			print("LEAGUE_FORFEIT during ranked fight")
			actor.forfeit()
		return
	if not drawn and m.clock > 0.25:
		drawn = true
		actor.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
	elif drawn and actor.commands.charged and not fired:
		fired = true
		sent += 1
		# Clear the opponent. The verdict should come from the scripted
		# round end, not a chance critical hit on either body.
		actor.commands.aim(m.cams[actor.local_seat].yaw, 0.60)
		actor.commands.press(R)
		actor.commands.unpress(R)


func _result() -> void:
	var verdict: Dictionary = actor.last_result
	var won := 1 if (played == 1) == (role == "alice") else 0
	if verdict.is_empty() or verdict.ranked != (played == 3) or verdict.won != won or not _profile_ok(actor.profile, role, played):
		_finish(false, "incorrect result or profile")
		return
	if played < 3:
		var expected := [2, 0] if won == 1 else [0, 2]
		if verdict.score != expected or verdict.delta != 0 or sent != 2 * played or verdict.reason != "":
			_finish(false, "ordinary score, casts or delta")
			return
	else:
		var reason := "You left" if role == "alice" else "Opponent left"
		if forfeited != (role == "alice") or verdict.reason != reason or (verdict.delta > 0.0) != (won == 1) \
				or absf(actor.profile.rating - 1500.0 - verdict.delta) > 0.01:
			_finish(false, "forfeit reason or rating delta")
			return
	outcomes.append(won)
	completed = played
	print("LEAGUE_VERDICT ", played, " ", won, " ", verdict.score, " delta ", verdict.delta)
	if completed < 3:
		join_at = Time.get_ticks_msec() + 550
		return
	# Keep the server alive until both clients have seen the third result.
	var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
	if marker == null:
		_finish(false, "cannot acknowledge test completion")
		return
	marker.close()
	_finish(true, "verified", {"profile": _safe_profile(actor.profile), "outcomes": outcomes,
		"frames": frame_count, "casts": sent})


func _finish(ok: bool, reason: String, fields := {}) -> void:
	if done_testing:
		return
	done_testing = true
	var report := {"role": role, "passed": ok, "reason": reason, "matches": played}
	report.merge(fields)
	print("LEAGUE_RESULT ", JSON.stringify(report))
	if is_instance_valid(actor):
		if actor.has_method("close"):
			actor.close()
		else:
			actor.queue_free()
		await frames(6)
	get_tree().quit(0 if ok else 1)
