extends "res://tests/duel_a_kit.gd"
## Run in five separate headless processes using tools/doubles_probe.py.
## All four guests take real seats and bow over ENet. The referee applies
## two scripted team eliminations to exercise round rebuild and settlement.
const PEOPLE := ["alice", "bob", "cara", "dan"]
const Ledger := preload("res://scripts/duel/league/league_store.gd")
var actor: Variant
var role := ""
var scratch := ""
var finished := false
var started := false
var deadline := 0
var profiles := []
var last_round := 0
var moved := false
var frames_seen := 0
var last_seat := -1


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	if i < 2 or args.size() != i + 2:
		_end(false, "use tools/doubles_probe.py")
		return
	role = args[i]
	var port := int(args[i + 1])
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if (role != "server" and role not in PEOPLE) or port < 1024 or port > 65535 \
			or not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-") \
			or not user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		_end(false, "expected isolated test profiles")
		return
	deadline = Time.get_ticks_msec() + 240000
	if role == "server":
		actor = preload("res://scripts/duel/league/league_server.gd").new()
		add_child(actor)
		if not actor.open_server({"probe": true, "port": port, "path": "user://test_ledger.json"}) or not _qualify():
			_end(false, "setup")
			return
		print("DOUBLES_READY")
	else:
		var key := FileAccess.get_file_as_string(scratch.path_join("league.id"))
		var handle := FileAccess.get_file_as_string(scratch.path_join(role + ".handle"))
		if not Ledger.valid_id(key) or not Ledger.valid_id(handle):
			_end(false, "missing credentials")
			return
		Save.set_value("league_server_" + key, handle)
		Save.set_value("first_lesson_done", true)
		actor = preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.received.connect(_received)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


func _record(name_: String, value: String) -> bool:
	var file := FileAccess.open(scratch.path_join(name_), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(value)
	file.close()
	return true


func _qualify() -> bool:
	var other: String = actor.store.issue()
	for name_: String in PEOPLE:
		var key: String = actor.store.issue()
		profiles.append(key)
		for j in Ledger.WIN_REQUIREMENT:
			if not actor.store.settle("%s-%d" % [name_, j], [key, other], 0, false):
				return false
		if not _record(name_ + ".handle", key):
			return false
	return _record("league.id", actor.store.server_id)


func _received(_frame: Dictionary) -> void:
	frames_seen += 1


func _physics_process(_dt: float) -> void:
	if finished or actor == null:
		return
	if Time.get_ticks_msec() >= deadline or actor.state in ["error", "draft"]:
		_end(false, "bad state " + str(actor.state))
		return
	if role == "server" and actor.state == "idle" and last_round == 2:
		for name_: String in PEOPLE:
			if not FileAccess.file_exists(scratch.path_join(name_ + ".done")):
				return
		var disk := Ledger.new()
		if not disk.open("user://test_ledger.json"):
			_end(false, "reopen")
			return
		var up := 0
		for key: String in profiles:
			var team := disk.doubles_profile(key)
			if team.placements != 1 or disk.profile(key).placements != 0 or disk.profile(key).rating != 1500.0:
				_end(false, "split ratings")
				return
			up += int(team.rating > 1500.0)
		_end(up == 2, "disk")
		return
	if role != "server":
		if actor.state == "lobby":
			if started or not actor.profile.eligible:
				_end(false, "rank gate")
				return
			started = true
			actor.join(true, false, true)
			return
		if actor.state == "result":
			var win := last_seat < 2
			var p: Dictionary = actor.profile
			var r: Dictionary = actor.last_result
			var ok: bool = last_round == 2 and last_seat >= 0 and frames_seen >= 3 and r.won == int(win) \
				and r.score == ([2, 0] if win else [0, 2]) and p.placements == 0 and p.doubles.placements == 1 \
				and (p.doubles.rating > 1500.0 if win else p.doubles.rating < 1500.0)
			_end(ok and _record(role + ".done", "checked"), "result")
			return
	if actor.state != "play" or (role != "server" and actor.waiting):
		return
	var m: DuelMatch = actor.m
	if not is_instance_valid(m) or m._building:
		return
	if not actor.doubles or not m.opts.teams or not m.opts.ranked or m.opts.party or m.casters.size() != 4 or m.opts.arena != "library":
		_end(false, "mode")
		return
	if m.round_i != last_round:
		if m.round_i != last_round + 1 or m.round_i > 2:
			_end(false, "round")
			return
		last_round = m.round_i
		moved = false
		if role != "server":
			last_seat = actor.local_seat
			actor.commands.press(R)
			actor.commands.unpress(R)
	if m.phase == "fight" and not moved:
		if role == "server":
			if m.clock >= 1.0:
				moved = true
				m.court.rules._out(m.wizard(2), "ko")
				m.court.rules._out(m.wizard(3), "ko")
		else:
			actor.commands.move(Vector2.RIGHT * 0.25)
			moved = true


func _end(ok: bool, note: String) -> void:
	if finished:
		return
	finished = true
	print("DOUBLES ", role, " ok=", ok, " seat=", last_seat, " rounds=", last_round, " frames=", frames_seen, " ", note)
	if is_instance_valid(actor):
		if actor.has_method("close"):
			actor.close()
		else:
			actor.queue_free()
		await frames(5)
	get_tree().quit(0 if ok else 1)
