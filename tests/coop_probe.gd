extends "res://tests/duel_a_kit.gd"
## Real loopback clients use the private lobby, bow, spectate and move again.
## Only this isolated referee shortens countdowns and supplies knockouts.
const Kit := preload("res://tests/coop_kit.gd")
const BOSSES := {5: "forgotten_lecturer", 10: "moth_mother"}
const LAKE_BOSSES := {5: "forgotten_lecturer", 10: "devouring_cloud"}
const LIBRARY_BOSSES := {5: "forgotten_lecturer", 10: "open_tome"}
var printed_page := false
var page_cells := 0
var page_frame := []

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
const MOVE_METRES := 0.12
var move_origin := Vector3.ZERO
var move_right := Vector3.ZERO
var travel := 0.0
var press_seq := -1
var release_seq := -1
var released := false
var move_deadline := 0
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
			_finish(actor.store.server_id.is_empty() and actor.ids.is_empty() and moved and released, "private referee")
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
		_watch_return(m)
		if finished:
			return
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
			if enemy.cid == "open_tome":
				var mem := enemy.memory
				if rules.wave != 10 or arena != "library" or not mem.get("page") is int or mem.page not in [0,1,2] \
						or not mem.get("quill") is Vector3 or not mem.quill.is_normalized() \
						or not mem.get("singe_until") is float or not mem.get("rebinding") is bool:
					_finish(false, "invalid Library boss state")
					return
				_check_page(m, enemy)
				if finished:
					return
			bosses[rules.wave] = enemy.cid


## Guest movement uses the actual key path and the ordinary 30 Hz sender.
## Waiting on a replicated position, rather than a short timer on the guest's
## snapshot clock, keeps both input edges observable under frame batching.
func _return_key(m: DuelMatch, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = down
	if not actor.commands.input(key, m.inputs[0]):
		_finish(false, "return key was not accepted")
		return
	if down:
		press_seq = int(actor.commands._seq) + 1
	else:
		release_seq = int(actor.commands._seq) + 1
		released = true
	print("COOP ", role, " return key ", down, " life ", m.life[0], " next input ", int(actor.commands._seq) + 1)


func _watch_return(m: DuelMatch) -> void:
	if not returned:
		returned = true
		move_origin = m.wizard(0).f.torso.global_position
		move_right = m.inputs[0].cam.flat_right()
		move_deadline = Time.get_ticks_msec() + 20000
	if released or (not server and actor.local_seat != 0):
		return
	if Time.get_ticks_msec() >= move_deadline:
		_finish(false, "no returned movement or release (press %d, distance %.3f)" % [press_seq, travel])
		return
	var pos := m.wizard(0).f.torso.global_position
	if server:
		# A stale packet must neither move the replacement body nor
		# consume the new sequence. Keep checking until a real press.
		var seq := int(actor._commands[0]._last)
		var axis: Vector2 = m.inputs[0].move_axis
		if press_seq < 0:
			var stale := {"seq": seq + 1000, "round": 1, "move": Vector2.LEFT, "ops": PackedVector3Array()}
			actor._message("duel_in", {"op": "input", "session": session, "body": stale, "life": 0}, actor.seats[0])
			if actor._commands[0]._last != seq or m.inputs[0].move_axis != axis:
				_finish(false, "accepted prior-life input")
				return
			if seq <= 0 or axis.x <= 0.5:
				return
			press_seq = seq
			move_origin = pos
			print("COOP host return press ", seq, " life ", m.life[0])
		travel = maxf(travel, move_right.dot(pos - move_origin))
		moved = moved or (axis.x > 0.5 and travel >= MOVE_METRES)
		if moved and seq > press_seq and axis.is_zero_approx():
			release_seq = seq
			released = true
			print("COOP host return release ", seq, " displacement ", travel)
		return
	# Called after DuelPair installed the replacement command stream and
	# applied the pose, even when several snapshots arrive on one frame.
	if press_seq < 0:
		_return_key(m, true)
		return
	travel = maxf(travel, move_right.dot(pos - move_origin))
	if travel >= MOVE_METRES * 1.5 and actor.commands._seq >= press_seq + 1:
		moved = true
		_return_key(m, false)


## Headless guests normally skip presentation. Give each a real BeastView
## and its normal mark mesh once, driven entirely by the received boss.
func _check_page(m: DuelMatch, a: Creature) -> void:
	var mem := a.memory
	if printed_page or mem.page != 0 or mem.warn_until <= m.clock or mem.target_slot != 1:
		return
	page_frame = [roundi(mem.aim.x * 100), roundi(mem.aim.z * 100),
		roundi(mem.quill.x * 1000), roundi(mem.quill.z * 1000), mem.phase]
	if not server:
		var hud: Variant = preload("res://scripts/duel/coop_view.gd").attach(m)
		var view: Variant = preload("res://scripts/duel/beast_view.gd").attach(m)
		var marks := preload("res://scripts/duel/beast_marks.gd").new()
		m.court.add_child(marks)
		view._marks = marks
		hud._process(0.0)
		view._process(0.0)
		# Four dark corners surround the luminous page. A bare arrival
		# portal and a wizard HUD without the boss cannot pass this check.
		page_cells = marks.count
		var tip: String = view._tips.get(a.cid, "")
		if not marks.visible or page_cells < 100 or marks.matter_count < 4 or marks.light_count < 96 \
				or not hud.visible or hud._wave != 10 or hud._boss_hp <= 0.0 or hud._tome_name.is_empty() \
				or hud._tome_hint.is_empty() or tip.is_empty() \
				or (actor.local_seat == 1 and (not view.targeting or view.cid != a.cid or view.due <= 0.0)):
			_finish(false, "Library page presentation missing")
			return
	printed_page = true
	print("COOP ", role, " committed page ", page_frame, " cells ", page_cells)


func _drive(m: DuelMatch) -> void:
	var rules: Variant = m.coop_rules
	# Keep the first intermission quiet until the host has accepted
	# both command edges and seen real motion on the replacement body.
	if session == 1 and returned and not released and rules.stage == "rest":
		rules.due = maxf(float(rules.due), m.clock + 0.25)
		return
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
	if rules.stage != "battle" or rules.beasts.active.is_empty():
		return
	# Leave several normal snapshots on the wire for every spawn.
	for enemy: Creature in rules.beasts.active:
		if enemy.serial > last_serial:
			last_serial = enemy.serial
			if enemy.cid == "open_tome":
				# Exercise the real first locked page through ENet before
				# the probe's ordinary scripted wave clear.
				var flight: float = rules.beasts._lock_attack(enemy, m.wizard(1).f.torso.global_position)
				enemy.memory.started = m.clock
				enemy.memory.warn_until = m.clock + float(enemy.cfg.windup) + flight
				enemy.memory.target_slot = 1
				earliest_kill = maxf(earliest_kill, m.clock + 0.65)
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
	var expected := LAKE_BOSSES if arena == "lake" else (LIBRARY_BOSSES if arena == "library" else BOSSES)
	ok = ok and waves == range(1, 11) and bosses == expected and outcomes == [10, 0] and returned and out_seen
	ok = ok and (arena != "library" or printed_page)
	if server or (not seats.is_empty() and seats[0] == 0):
		ok = ok and moved and released and press_seq > 0 and release_seq > press_seq and travel >= MOVE_METRES
	print("LEAGUE_RESULT ", JSON.stringify({"passed": ok, "reason": reason, "role": role, "arena": arena,
		"layouts": layouts, "seats": seats, "difficulty": difficulty, "waves": waves, "bosses": bosses,
		"out_seen": out_seen, "returned": returned, "moved": moved, "outcomes": outcomes,
		"released": released, "press_seq": press_seq, "release_seq": release_seq, "travel": travel,
		"page_frame": page_frame, "page_cells": page_cells, "printed_page": printed_page}))
	if is_instance_valid(actor):
		if server:
			actor.queue_free()
		else:
			actor.close()
		await frames(6)
	get_tree().quit(0 if ok else 1)
