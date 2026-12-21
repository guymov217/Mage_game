extends Node
## One headless authority, one live Courtyard (DuelMatch.current is global).
## Lobby traffic is not an input channel. The authority alone chooses teams,
## gets the two builds past the barrier, measures latency and writes results.
const Store = preload("res://scripts/duel/league/league_store.gd")
const Queue = preload("res://scripts/duel/league/match_queue.gd")
const Rules = preload("res://scripts/duel/duel_draft.gd")
const Pair = preload("res://scripts/duel/duel_pair.gd")
const PROTOCOL := 1
const PORT := 27643
const WAIT := 60000
var net: Variant
var store := Store.new()
var line := Queue.new()
var profiles := {}  # peer -> {handle, look}. Never send this dictionary.
var seats := []
var ids := []
var ranked := false
var state := "idle"
var m: DuelMatch
var _session := 0
var _match_id := ""
var _ready_seats := {}
var _commands := []
var _pose := []
var _world: Variant
var _rules: Rules
var _seq := 0
var _in_flight := [[], []]
var _last_send := [0, 0]
var _clock := 0.0
var _phase_sent := ""
var _deadline := 0
var _probe := false
var _started := false
var _ping := [-1, -1]
var _rtt := [0.0, 0.0]
var _next_ping := 0
var _launcher_pid := 0
var _check_launcher := 0
var _pending := {}
var _joined_at := {}


func open_server(options: Dictionary) -> bool:
	var port := int(options.get("port", PORT))
	_probe = options.get("probe", false)
	_launcher_pid = OS.get_environment("ORDAN_DUEL_LAUNCHER_PID").to_int()
	if port < 1024 or port > 65535 or DisplayServer.get_name() != "headless":
		return false
	net = get_node("/root/Net")
	net.duel_room = true
	net.duel_server = true
	# Bind first. A second instance on this port must not touch the ledger.
	var password := OS.get_environment("ORDAN_DUEL_PASSWORD")
	if password.length() > 32 or net.host_enet(port, password, options.get("loopback", true)) != OK:
		return false
	if not store.open(options.get("path", "user://league_%d.json" % port)):
		net.leave()
		return false
	net.peer_joined.connect(_joined)
	net.peer_left.connect(_left)
	net.message.connect(_message)
	print("LEAGUE listening port=", port, " local_only=", options.get("loopback", true))
	return true


func _joined(peer: int, _info: Dictionary) -> void:
	_pending[peer] = Time.get_ticks_msec() + WAIT
	net.send_to(peer, "duel_out", {"op": "hall", "v": PROTOCOL, "server_id": store.server_id})


func _identify(peer: int, d: Dictionary) -> void:
	if not _pending.has(peer) or d.get("v") != PROTOCOL or not d.get("handle") is String:
		return
	_pending.erase(peer)
	var handle: String = d.handle
	if not store.known(handle):
		handle = store.issue()
	for p: Dictionary in profiles.values():
		if p.handle == handle:
			net.send_to(peer, "duel_out", {"op": "error", "reason": "Profile already connected"})
			return
	if handle.is_empty() or (d.get("lesson") == true and not store.lesson(handle)):
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Result could not be saved"})
		return
	profiles[peer] = {"handle": handle, "look": LookData.from_wire(d.get("look"))}
	_lobby(peer)


func _lobby(peer: int) -> void:
	var handle: String = profiles[peer].handle
	net.send_to(peer, "duel_out", {"op": "lobby", "handle": handle, "profile": store.profile(handle)})


func _positions() -> void:
	for peer: int in line.entries:
		net.send_to(peer, "duel_out", {"op": "queued", "ranked": line.entries[peer].ranked,
			"position": line.position(peer)})


func _left(peer: int) -> void:
	_pending.erase(peer)
	_joined_at.erase(peer)
	profiles.erase(peer)
	if line.entries.erase(peer):
		_positions()
	var seat := seats.find(peer)
	if seat >= 0:
		_depart(seat)


func _depart(seat: int) -> void:
	if m != null and m.decided:
		_finish(m.winner)
	elif _started:
		_finish(1 - seat, seat)
	else:
		_finish(-2)


func _message(kind: String, data: Variant, peer: int) -> void:
	if kind == "duel_leave":
		_left(peer)
		return
	if kind != "duel_in" or not data is Dictionary or not data.get("op") is String:
		return
	if data.op == "identity":
		_identify(peer, data)
		return
	if not profiles.has(peer):
		return
	var slot := seats.find(peer)
	if slot < 0:
		if data.op == "cancel":
			if line.entries.erase(peer):
				_positions()
			_lobby(peer)
		elif data.op == "join" and data.get("ranked") is bool and not line.entries.has(peer):
			var p := store.profile(profiles[peer].handle)
			# Prevent repeated join/cancel from spamming other players' UI.
			var now := Time.get_ticks_msec()
			if now - int(_joined_at.get(peer, -1000)) >= 250 and line.add(peer, data.ranked, p):
				_joined_at[peer] = now
				_positions()
			else:
				_lobby(peer)
		return
	if data.op == "cancel" and state == "draft":
		_finish(-2)
		return
	if data.get("session") != _session:
		return
	match data.op:
		"forfeit":
			_depart(slot)
		"pick":
			if state == "draft" and data.get("school") is String and _rules.pick(slot, data.school) and _rules.ready():
				state = "reveal"
				_deadline = Time.get_ticks_msec() + Pair.DraftRoom.REVEAL_MS
				_both({"op": "reveal", "bans": _rules.reveal()})
		"ready":
			if state == "build" and not m._building and data.get("round") == m.round_i:
				_ready_seats[slot] = true
				if _ready_seats.size() == 2:
					state = "play"
					_deadline = 0
					m.process_mode = Node.PROCESS_MODE_INHERIT
					_send_frames(true)
		"pong":
			if state == "play" and not m._building and _ping[slot] >= 0 and data.get("token") == _ping[slot]:
				var ms := clampf(Time.get_ticks_msec() - _ping[slot], 0.0, 500.0)
				_ping[slot] = -1
				_rtt[slot] = ms if _rtt[slot] <= 0.0 else lerpf(_rtt[slot], ms, 0.2)
				DuelWard.of(m.wizard(slot)).set_host_rtt_ms(_rtt[slot])
		"input":
			if state == "play" and not m._building and m.phase in ["bow", "fight", "final_test"] and data.get("body") is Dictionary:
				if _commands[slot].apply(m, data.body, slot) and data.get("seen") is int:
					_acknowledge(slot, data.seen)


func _send(slot: int, data: Dictionary, reliable := true) -> void:
	if profiles.has(seats[slot]):
		data.session = _session
		net.send_to(seats[slot], "duel_out", data, reliable)


func _both(data: Dictionary) -> void:
	for s in 2:
		_send(s, data)


func _pair() -> void:
	var result := line.take()
	if result.is_empty():
		return
	seats = result.slice(0, 2)
	ranked = result[2]
	ids = [profiles[seats[0]].handle, profiles[seats[1]].handle]
	_session += 1
	_match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	_rules = Rules.new()
	_started = false
	_rtt = [0.0, 0.0]
	state = "draft"
	_deadline = Time.get_ticks_msec() + WAIT
	_positions()
	for s in 2:
		_send(s, {"op": "draft", "seat": s, "ranked": ranked})


func _start() -> void:
	var looks := [profiles[seats[0]].look, profiles[seats[1]].look]
	var opts := {"dedicated": true, "mode": "net", "foe": "dummy", "seed": randi(),
		"ranked": ranked, "room_looks": looks, "bans": _rules.reveal()}
	if _probe:
		opts.merge({"probe": true, "clear_lane": true, "round_s": 18.0, "final_test_at_s": 14.0, "between_s": 0.5})
	m = DuelMatch.start(self, opts)
	m.phase_changed.connect(_phase)
	_phase("bow", 1)


func _phase(phase: String, round_i: int) -> void:
	if phase == "fight":
		_started = true
	if phase != "bow":
		return
	state = "build"
	_deadline = Time.get_ticks_msec() + WAIT
	m.process_mode = Node.PROCESS_MODE_DISABLED
	_commands = [Pair.Commands.new(), Pair.Commands.new()]
	_pose = [Pair.Pose.new(), Pair.Pose.new()]
	_world = Pair.World.new()
	_world.bind(m, true)
	_ready_seats.clear()
	_clock = 0.0
	_ping = [-1, -1]
	_next_ping = 0
	_phase_sent = ""
	m.court.get_node("CastRecord").connect("resolved", _journal.bind(round_i))
	for s in 2:
		m.casters[s].cast.connect(_notice.bind(false, s, round_i))
		m.casters[s].refused.connect(_notice.bind(true, s, round_i))
		DuelWard.of(m.wizard(s)).set_host_rtt_ms(_rtt[s])
	var looks: Array = m.opts.room_looks
	_both({"op": "build", "round": round_i, "seed": m.opts.seed, "bans": _rules.reveal(),
		"names": ["Wizard A", "Wizard B"], "looks": [LookData.to_wire(looks[0]), LookData.to_wire(looks[1])]})


func _journal(data: Dictionary, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		_both({"op": "journal", "event": data, "round": round_i})


func _notice(event: CastEvent, refused: bool, slot: int, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		var notice := OrdanHud.duel_notice(event, refused)
		if not notice.is_empty():
			_send(slot, {"op": "hud", "round": round_i, "event": notice})


## Three pose frames in flight per client. An expensive shader or a late
## draw must not fill its UDP queue with obsolete poses. Phase changes,
## impacts and verdicts always go through. Retry a lost window at 2 Hz.
func _acknowledge(slot: int, seq: int) -> void:
	var sent: Array = _in_flight[slot]
	if sent.has(seq):
		while not sent.is_empty() and sent.front() <= seq:
			sent.pop_front()


func _reserve(slot: int, force: bool, now: int) -> bool:
	var sent: Array = _in_flight[slot]
	if force:
		sent.clear()
	elif sent.size() >= 3:
		if now - _last_send[slot] < 500:
			return false
		sent.pop_front()
	sent.append(_seq)
	_last_send[slot] = now
	return true


func _send_frames(force: bool) -> void:
	_seq += 1
	_phase_sent = m.phase
	var now := Time.get_ticks_msec()
	for s in 2:
		if not _reserve(s, force, now):
			continue
		var d: Dictionary = _pose[s].capture(m, s)
		d.merge({"seq": _seq, "phase": m.phase, "last": m.last, "winner": m.winner})
		if force:
			_send(s, {"op": "state", "round": m.round_i, "frame": d})
		else:
			for part in Pair.Frames.split(d):
				_send(s, part, false)


func _finish(winner: int, leaver := -1) -> void:
	var score := m.score.duplicate() if m != null else [0, 0]
	var before := [store.profile(ids[0]), store.profile(ids[1])]
	var saved := winner >= -1 and store.settle(_match_id, ids, winner, ranked)
	state = "closing"
	for s in 2:
		var profile := store.profile(ids[s])
		var reason := ""
		if not saved:
			reason = "Match cancelled" if winner == -2 else "Result could not be saved"
		elif leaver >= 0:
			reason = "You left" if leaver == s else "Opponent left"
		_send(s, {"op": "result", "profile": profile, "ranked": ranked,
			"score": [score[s], score[1 - s]], "won": (int(winner == s) if winner >= 0 else winner) if saved else -2,
			"delta": profile.rating - before[s].rating, "reason": reason})
	print("LEAGUE end session=", _session, " winner=", winner, " ranked=", ranked, " saved=", saved)
	seats.clear()
	ids.clear()
	if m != null:
		m.process_mode = Node.PROCESS_MODE_DISABLED
		m.queue_free()
		m = null
	_world = null
	_commands.clear()
	_pose.clear()
	_deadline = 0


func _physics_process(dt: float) -> void:
	if net == null:
		return
	var now := Time.get_ticks_msec()
	if _launcher_pid > 0 and now >= _check_launcher:
		_check_launcher = now + 1000
		if not OS.is_process_running(_launcher_pid):
			get_tree().quit()
			return
	for peer: int in _pending.keys():
		if now > _pending[peer]:
			_pending.erase(peer)
			net.multiplayer.multiplayer_peer.disconnect_peer(peer)
	match state:
		"closing":
			if not is_instance_valid(DuelMatch.current):
				state = "idle"
		"idle":
			if line.entries.size() >= 2:
				_pair()
		"draft", "build":
			if now >= _deadline:
				# A missing readiness acknowledgement after a completed round
				# must not let a duelist erase the match by stalling the build.
				if state == "build" and _started and _ready_seats.size() == 1:
					_depart(1 - int(_ready_seats.keys()[0]))
				else:
					_finish(-2)
		"reveal":
			if now >= _deadline:
				_start()
		"play":
			if m._building:
				return
			if now >= _next_ping:
				_next_ping = now + 1500
				for s in 2:
					_ping[s] = now
					_send(s, {"op": "ping", "token": now}, false)
			var batch: Array = _world.drain()
			for i in range(0, batch.size(), 128):
				_both({"op": "world", "round": m.round_i, "batch": batch.slice(i, i + 128)})
			_clock += dt
			if _phase_sent != m.phase or _clock >= 1.0 / Pair.FRAME_HZ:
				_clock = fmod(_clock, 1.0 / Pair.FRAME_HZ)
				_send_frames(_phase_sent != m.phase)
			if m.phase == "match_over":
				_finish(m.winner)


func _exit_tree() -> void:
	if is_instance_valid(net):
		net.leave()
