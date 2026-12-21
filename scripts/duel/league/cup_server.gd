extends "res://scripts/duel/league/league_server.gd"
## One private draw or scheduled weekend fixture per host. Entrants keep their draw ID throughout,
## while only the two current contestants receive the arena and input stream.
const Draw := preload("res://scripts/duel/league/cup_draw.gd")
const Weekend := preload("res://scripts/duel/league/cup_weekend.gd")
const GRACE := 180000
const ROUND_GRACE := 120000
const LETTERS := "ABCDEFGHIJKLMNOP"
var draw := Draw.new()
var cup_phase := "register"
var _people := [] # entrant -> peer, 0 while absent. Bots have no connection.
var _tokens := []
var _room_id := ""
var _tier := 2
var _timer := 0
var _last_tick := -1
var _veto := ["", ""]
var _bank := [0, 0]
var _previous_rounds := 0
var _round_due := 0
var _no_show := {}
var _last_score := [-1, -1]
var _rejoining := false
var _weekend: Weekend
var _open_for_return := false
var _write_failed := false


func _private_room() -> bool:
	return true


func open_server(options: Dictionary) -> bool:
	var scheduled: bool = options.get("weekend", false)
	var practice: bool = options.get("rehearsal", false)
	if practice and not scheduled:
		return false
	if scheduled and not practice and options.get("size") != options.get("humans"):
		return false
	if not options.get("size") is int or not options.get("humans") is int \
			or not options.get("bot_tier", 2) is int or options.get("bot_tier", 2) not in [1, 2, 3, 4, 5] \
			or not draw.setup(options["size"], options.humans, randi()):
		return false
	_people.resize(draw.humans)
	_people.fill(0)
	_tokens.resize(draw.humans)
	_tokens.fill("")
	_tier = options.get("bot_tier", 2)
	_room_id = _token()
	get_node("/root/Net").duel_cup = draw.humans > 8
	# Bind before touching the account ledger. A private game never opens it.
	if not super.open_server({"port": options.get("port", PORT), "loopback": options.get("loopback", true),
			"probe": options.get("probe", false)}):
		return false
	state = "cup"
	arena = ""
	if scheduled:
		var ledger_path: String = options.get("path", "user://league_%d.json" % int(options.get("port", PORT)))
		if not _schedule(ledger_path, practice, _utc()):
			net.leave()
			return false
		print("WEEKEND ", "rehearsal" if practice else "fixture", " at ", Weekend.label(_weekend.start))
	return true


static func _utc() -> int:
	return int(Time.get_unix_time_from_system())


func _schedule(path: String, practice: bool, utc: int) -> bool:
	_weekend = Weekend.new()
	if not practice and not store.open(path):
		return false
	if not _weekend.open(store, draw, utc, practice):
		return false
	_room_id = _weekend.room
	_open_for_return = false
	_week_tick(Time.get_ticks_msec(), utc)
	return not _write_failed


func _save_error() -> void:
	# Never advance past an unsaved result. The last durable draw is
	# recoverable by restarting the same host.
	_write_failed = true
	for peer in profiles:
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Result could not be saved"})
	printerr("WEEKEND could not save the event. Check available storage before restarting.")


func _week_tick(now: int, utc: int) -> void:
	if not _weekend.checked.is_empty():
		_lock_roster()
		return
	if utc < _weekend.start:
		if _timer == 0 or absi(_timer - now - (_weekend.start - utc) * 1000) > 1500:
			_timer = now + (_weekend.start - utc) * 1000
		return
	var present := []
	for id in draw.humans:
		present.append(_present(id))
	if not _weekend.check_in(present, utc):
		if utc >= _weekend.start + Weekend.GRACE:
			_save_error()
		elif not _open_for_return:
			_open_for_return = true
			_timer = now + (_weekend.start + Weekend.GRACE - utc) * 1000
			_broadcast()
		return
	_lock_roster()


func _next_fixture(utc: int) -> void:
	# Keep a dedicated authority usable across weeks. Leave the completed
	# bracket visible until everyone leaves and check-in has closed.
	if _weekend == null or _weekend.rehearsal or not profiles.is_empty() or not _pending.is_empty() \
			or utc < _weekend.start + Weekend.GRACE:
		return
	_weekend = Weekend.new()
	if not _weekend.open(store, draw, utc):
		_save_error()
		return
	_room_id = _weekend.room
	_open_for_return = false
	_timer = 0
	_last_tick = -1
	_session = 0
	_no_show.clear()
	_bank = [0, 0]
	_veto = ["", ""]
	arena = ""
	cup_phase = "register"
	_week_tick(Time.get_ticks_msec(), utc)
	print("WEEKEND next fixture at ", Weekend.label(_weekend.start))


func _lock_roster() -> void:
	for i in _weekend.checked.size():
		if not _weekend.checked[i]:
			_no_show[i] = true
	_next_bout()


static func _token() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _joined(peer: int, _info: Dictionary) -> void:
	_pending[peer] = Time.get_ticks_msec() + WAIT
	var hello := {"op": "cup_hall", "v": PROTOCOL, "room": _room_id,
		"humans": draw.humans, "size": draw.size}
	if _weekend != null:
		hello.weekend = {"start": _weekend.start, "rehearsal": _weekend.rehearsal, "authority": store.server_id}
	net.send_to(peer, "duel_out", hello)


func _identify(peer: int, data: Dictionary) -> void:
	if not _pending.has(peer) or data.get("v") != PROTOCOL or data.get("room") != _room_id \
			or not data.get("ticket") is String or data.ticket.length() > 32:
		return
	_pending.erase(peer)
	if _weekend != null:
		_enroll(peer, data, _utc())
		return
	var id := -1
	if not data.ticket.is_empty():
		id = _tokens.find(data.ticket)
	if id < 0 and cup_phase == "register":
		id = _people.find(0)
	if id < 0 or _people[id] != 0:
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Server busy"})
		return
	_people[id] = peer
	_tokens[id] = _token()
	profiles[peer] = {"id": id, "look": LookData.from_wire(data.get("look"))}
	net.send_to(peer, "duel_out", {"op": "cup_ticket", "room": _room_id, "ticket": _tokens[id], "me": id})
	var now := Time.get_ticks_msec()
	if cup_phase == "register":
		if _timer == 0:
			_timer = now + GRACE
		if not _people.has(0):
			_timer = now + (120 if _probe else 2600)
	_broadcast()


func _enroll(peer: int, data: Dictionary, utc: int) -> void:
	var reason := "Server busy"
	var practice := _weekend.rehearsal
	# Rehearsals use only a room ticket. The official event reserves a
	# durable seat for the account, even when it leaves before Saturday.
	var handle: Variant = data.get("handle")
	if not handle is String or (handle != "" and not Store.valid_id(handle)) or not is_same(data.get("weekend"), _weekend.start):
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Server unavailable"})
		return
	if practice:
		handle = data.ticket
	elif handle != "" and not store.known(handle):
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Server unavailable"})
		return
	if handle == "" and _weekend.can_book(utc):
		handle = _token() if practice else store.issue()
		if handle == "":
			reason = "Result could not be saved"
	var id := _weekend.reserve(handle, utc)
	if id < 0 or _people[id] != 0:
		if id >= 0:
			reason = "Profile already connected"
		elif handle != "" and _weekend.can_book(utc):
			reason = "Result could not be saved"
		net.send_to(peer, "duel_out", {"op": "error", "reason": reason})
		return
	_people[id] = peer
	profiles[peer] = {"id": id, "look": LookData.from_wire(data.get("look"))}
	net.send_to(peer, "duel_out", {"op": "cup_ticket", "room": _room_id,
		"ticket": handle if practice else _token(), "me": id, "handle": "" if practice else handle})
	_broadcast()


func _is_bot(id: int) -> bool:
	return id >= draw.humans


func _present(id: int) -> bool:
	return id >= 0 and (_is_bot(id) or _people[id] > 0)


func _name_for(id: int) -> String:
	return ("Bot " if _is_bot(id) else "Wizard ") + LETTERS[id]


func _points() -> Array:
	return m.score.duplicate() if is_instance_valid(m) else _bank.duplicate()


func _broadcast() -> void:
	var now := Time.get_ticks_msec()
	var left := maxi(0, _timer - now)
	_last_tick = ceili(left / 1000.0)
	var roster := []
	var labels := []
	for id in draw.size:
		labels.append(_name_for(id))
		if id < draw.humans:
			roster.append(_present(id))
	var snapshot := draw.snapshot()
	var active := draw.pair()
	for id in draw.humans:
		if not _present(id):
			continue
		var seat := active.find(id)
		# Keep the bracket in sync for the audience without painting over
		# the two players' school picker or the current fight.
		if seat >= 0 and cup_phase in ["draft", "play"]:
			continue
		var packet := {"op": "cup", "tree": snapshot, "me": id, "room": _room_id,
			"present": roster, "names": labels, "phase": cup_phase, "ms": left, "score": _points(),
			"picked": seat >= 0 and _veto[seat] != "", "arena": arena, "points": draw.points(id), "session": _session}
		if _weekend != null:
			packet.weekend = {"start": _weekend.start, "rehearsal": _weekend.rehearsal,
				"booked": _weekend.registered.size(), "check_in": _open_for_return, "award": _weekend.award(id)}
		net.send_to(_people[id], "duel_out", packet)


func _stage(next: String, ms := 0) -> void:
	cup_phase = next
	_timer = Time.get_ticks_msec() + ms if ms > 0 else 0
	_broadcast()


func _next_bout() -> void:
	if draw.done():
		_stage("complete")
		return
	_bank = [0, 0]
	_previous_rounds = 0
	_last_score = [-1, -1]
	_veto = ["", ""]
	arena = ""
	_rules = Rules.new()
	_round_due = 0
	_rejoining = false
	_session += 1
	var pair := draw.pair()
	if Draw.BYE in pair:
		_record(maxi(pair[0], pair[1]), "absent")
		return
	if _is_bot(pair[0]) and _is_bot(pair[1]):
		var winner := draw.bot_winner()
		var goal := (draw.best_of() + 1) >> 1
		arena = draw.choose_map("", "")
		_bank[pair.find(winner)] = goal
		_bank[1 - pair.find(winner)] = hash([_room_id, draw.index]) % goal
		_record(winner, "simulated")
		return
	for seat in 2:
		var id: int = pair[seat]
		if _no_show.has(id):
			_record(Draw.BYE if _no_show.has(pair[1 - seat]) else pair[1 - seat], "absent")
			return
		if _is_bot(id):
			_veto[seat] = "library" if _probe else Arenas.RANKED[hash([_room_id, id, draw.index]) % Arenas.RANKED.size()]
	if not _present(pair[0]) or not _present(pair[1]):
		_stage("paused", GRACE)
	else:
		_stage("veto", GRACE)


func _draft() -> void:
	var pair := draw.pair()
	if arena == "":
		arena = draw.choose_map(_veto[0], _veto[1])
	seats = []
	_looks = []
	_in_flight = [[], []]
	_last_send = [0, 0]
	_rtt = [0.0, 0.0]
	_started = false
	_rules = Rules.new()
	_gone.clear()
	for s in 2:
		var id: int = pair[s]
		var bot := _is_bot(id)
		var peer := -1 - id if bot else int(_people[id])
		seats.append(peer)
		_looks.append(LookData.default_look() if bot else profiles[peer].look)
		if bot:
			var schools := Rules.allowed([])
			_rules.pick(s, schools[hash([_room_id, draw.index, id]) % schools.size()])
		else:
			loading(net, peer, true)
	state = "draft"
	_deadline = Time.get_ticks_msec() + GRACE
	_stage("draft")
	for s in 2:
		_send(s, {"op": "draft", "party": false, "teams": false, "open_arena": false, "coop": false, "ranked": false,
			"seat": s, "arena": arena, "cup": true, "best_of": draw.best_of(), "bank": _bank.duplicate(), "offset": _previous_rounds})


func _start() -> void:
	var opts := {"mode": "net", "players": 2, "foe": "dummy", "dedicated": true, "cup": true, "seed": randi(),
		"arena": arena, "room_looks": _looks, "ranked": false, "bans": _rules.reveal(), "probe": _probe,
		"max_rounds": draw.best_of(), "rounds_to_win": (draw.best_of() + 1) >> 1, "cup_score": _bank.duplicate()}
	if _probe:
		opts.merge({"clear_lane": true, "round_s": 18.0, "final_test_at_s": 14.0, "between_s": 0.16})
	m = DuelMatch.start(self, opts)
	m.phase_changed.connect(_phase)
	_phase("bow", 1)


func _phase(phase: String, round_i: int) -> void:
	super._phase(phase, round_i)
	if phase == "bow":
		_deadline = Time.get_ticks_msec() + GRACE
		for s in 2:
			if seats[s] < 0:
				m.bot = DuelBot.drive(m.court, m.casters[s], _tier, DuelMatch.round_seed(m.opts.seed, round_i))
				_ready_seats[s] = true
	if phase == "over" and m.score != _last_score:
		_last_score = _points()
		_broadcast()


func _check_ready() -> void:
	super._check_ready()
	if state == "play" and cup_phase != "play":
		_stage("play")


func _send(slot: int, data: Dictionary, reliable := true) -> void:
	if seats[slot] < 0:
		return
	if data.op == "build":
		data.names = [_name_for(draw.pair()[0]), _name_for(draw.pair()[1])]
		data.cup = true
		data.best_of = draw.best_of()
	super._send(slot, data, reliable)


func _reserve(slot: int, force: bool, now: int) -> bool:
	return seats[slot] > 0 and super._reserve(slot, force, now)


func _release() -> void:
	for peer: int in seats:
		if peer > 0:
			loading(net, peer, false)
	seats.clear()
	_commands.clear()
	_pose.clear()
	_world = null
	_deadline = 0
	state = "cup"
	if is_instance_valid(m):
		_bank = _points()
		_previous_rounds += m.rounds.size()
		m.process_mode = Node.PROCESS_MODE_DISABLED
		m.queue_free()
		m = null


func _record(winner: int, reason: String) -> void:
	_release()
	if not draw.record(winner, reason, arena, _bank):
		push_error("Invalid private tournament result at bout %d" % draw.index)
		return
	if _weekend != null and not _weekend.advance(draw):
		_save_error()
		return
	print("CUP bout=", draw.index, " winner=", winner, " score=", _bank, " reason=", reason)
	_stage("result", 200 if _probe else (1400 if reason == "simulated" else 4600))


func _finish(winner: int, leaver := -1) -> void:
	# The ordinary league referee calls this on a final frame and on
	# incompatible builds. No league store, season or rating is touched.
	if winner in [0, 1]:
		_record(draw.pair()[winner], "played" if leaver == -1 else "forfeit")
	else:
		_missing(_ready_seats.has(0), _ready_seats.has(1))


func _missing(first: bool, second: bool) -> void:
	var pair := draw.pair()
	var winner: int = pair[0] if first else (pair[1] if second else Draw.BYE)
	_record(winner, "absent")


func _left(peer: int) -> void:
	_pending.erase(peer)
	if not profiles.has(peer):
		return
	var id: int = profiles[peer].id
	profiles.erase(peer)
	_people[id] = 0
	if cup_phase == "register" and _weekend == null:
		_tokens[id] = ""
		_timer = Time.get_ticks_msec() + GRACE if profiles.size() > 0 else 0
	elif id in draw.pair() and cup_phase in ["veto", "draft", "play"]:
		if m != null and m.decided:
			_finish(m.winner)
			return
		if is_instance_valid(m):
			_round_due = Time.get_ticks_msec() + ROUND_GRACE
		_release()
		_rejoining = true
		_stage("paused", GRACE)
		return
	_broadcast()


func _message(kind: String, data: Variant, peer: int) -> void:
	if kind == "duel_leave":
		_left(peer)
		return
	if _write_failed:
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Result could not be saved"})
		return
	if kind != "duel_in" or not data is Dictionary:
		return
	if data.get("op") == "cup_join":
		_identify(peer, data)
		return
	if not profiles.has(peer) or not is_same(data.get("session"), _session):
		return
	var id: int = profiles[peer].id
	var seat := draw.pair().find(id)
	if seat < 0:
		return
	if data.get("op") == "veto":
		if cup_phase != "veto" or _veto[seat] != "" or not Arenas.valid(data.get("arena"), true):
			return
		_veto[seat] = data.arena
		_broadcast()
		if not _veto.has(""):
			_draft()
		return
	if state not in ["draft", "reveal", "build", "play"] or seats[seat] != peer:
		return
	if data.get("op") == "forfeit":
		if is_instance_valid(m) and m.decided:
			_finish(m.winner)
		else:
			_record(draw.pair()[1 - seat], "forfeit")
		return
	if data.get("op") in ["ready", "pick", "pong", "input"]:
		super._message(kind, data, peer)
		if _probe and state == "reveal":
			_deadline = Time.get_ticks_msec() + 80


func _resume_cup(now: int) -> void:
	var pair := draw.pair()
	var a := _present(pair[0])
	var b := _present(pair[1])
	if now >= _timer:
		_missing(a, b)
		return
	if _round_due > 0 and now >= _round_due and a != b:
		_round_due = 0
		var seat := 0 if a else 1
		_bank[seat] += 1
		_previous_rounds += 1
		if _bank[seat] == (draw.best_of() + 1) >> 1:
			_record(pair[seat], "played")
			return
		_broadcast()
	if not a or not b or is_instance_valid(DuelMatch.current):
		return
	if _rejoining:
		_session += 1
		_rejoining = false
	if arena.is_empty():
		_stage("veto", GRACE)
	else:
		_draft()


func _physics_process(dt: float) -> void:
	if net == null:
		return
	var now := Time.get_ticks_msec()
	if _write_failed:
		super._physics_process(dt)
		return
	if state == "draft" and now >= _deadline:
		_missing(_rules._picks[0] != "", _rules._picks[1] != "")
	elif state == "build" and now >= _deadline:
		_missing(_ready_seats.has(0), _ready_seats.has(1))
	elif state == "cup":
		match cup_phase:
			"register":
				if _weekend != null:
					_week_tick(now, _utc())
				elif _timer > 0 and now >= _timer:
					for id in draw.humans:
						if not _present(id):
							_no_show[id] = true
					_next_bout()
			"result":
				if now >= _timer and not is_instance_valid(DuelMatch.current):
					_next_bout()
			"veto":
				if now >= _timer:
					_missing(_veto[0] != "", _veto[1] != "")
			"paused":
				_resume_cup(now)
			"complete":
				_next_fixture(_utc())
		if _timer > 0 and _last_tick != ceili(maxi(0, _timer - now) / 1000.0):
			_broadcast()
	super._physics_process(dt)
