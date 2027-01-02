extends Node
## One headless authority, one live Courtyard (DuelMatch.current is global).
## Lobby traffic is not an input channel. The authority alone chooses teams,
## gets the two builds past the barrier, measures latency and writes results.
const Store = preload("res://scripts/duel/league/league_store.gd")
const Queue = preload("res://scripts/duel/league/match_queue.gd")
const Rules = preload("res://scripts/duel/duel_draft.gd")
const Pair = preload("res://scripts/duel/duel_pair.gd")
const Arenas = preload("res://scripts/duel/duel_arenas.gd")
const Assessment = preload("res://scripts/duel/league/map_assessment.gd")
const PROTOCOL := Arenas.VERSION
const PORT := 27643
const WAIT := 60000
var net: Variant
var store := Store.new()
var line := Queue.new()
var profiles := {}  # peer -> {handle, look}. Never send this dictionary.
var seats := []
var ids := []
var ranked := false
var arena := "courtyard"
var players := 2
var friends_arena := "lake"
var party := false
var teams := false # Fixed by the private host or the server's active match.
var evaluate_maps := false
var _assessment: Assessment
var doubles := false # A four-seat match in the normal league, never a private room.
var _wands := []
var open_arena := false
var coop := false
var difficulty := 2
var _stage_sent := ""
var _life_changed := false
var _next := [0, 0, 2, 0] # casual, solo ranked, party, ranked pairs
var _looks := []
var _gone := {}
var _layout := 0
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
var gallery := preload("res://scripts/duel/league/gallery_feed.gd").new()
var _pending := {}
var _joined_at := {}


## League guests retain identities, a queue and a ledger for both
## 1v1 and 2v2. Private hosts, including co-op, never rate games.
func _private_room() -> bool:
	return coop or (players > 2 and not doubles)


## Three or four friends, or two pairs, by invitation: the academy's book (friends_magic.gd). Never the queue, co-op or the
## open arena. Said on the wire only where it is true, so every other room's messages are what they were.
func _full_magic() -> bool:
	return _private_room() and not coop and not open_arena and players <= 4


func _agreed(d: Dictionary) -> Dictionary:
	if _full_magic():
		d.full_magic = true
	return d


func open_server(options: Dictionary) -> bool:
	var port := int(options.get("port", PORT))
	_probe = options.get("probe", false)
	evaluate_maps = options.get("evaluate_maps") == true
	_launcher_pid = OS.get_environment("ORDAN_DUEL_LAUNCHER_PID").to_int()
	if not Arenas.valid_room(options.get("players", 2), options.get("teams", false), options.get("open_arena", false), options.get("coop", false)):
		return false
	players = options.get("players", 2)
	teams = options.get("teams", false)
	open_arena = options.get("open_arena", false)
	coop = options.get("coop", false)
	if evaluate_maps and (_private_room() or options.has("path")):
		return false
	if coop:
		if players < 2 or not options.get("difficulty", 2) is int or options.get("difficulty", 2) not in [1, 2, 3]:
			return false
		difficulty = options.get("difficulty", 2)
	if _private_room():
		if options.get("friends_arena", "lake") not in (Arenas.CASUAL if coop else Arenas.GROUP):
			return false
		friends_arena = options.get("friends_arena", "lake")
	if port < 1024 or port > 65535 or DisplayServer.get_name() != "headless":
		return false
	if options.get("gallery") == true and not _private_room():
		return false
	gallery.enabled = options.get("gallery") == true
	net = get_node("/root/Net")
	net.duel_gallery = gallery.enabled
	net.duel_room = true
	net.duel_server = true
	# Bind first. A second instance on this port must not touch the ledger.
	var password := OS.get_environment("ORDAN_DUEL_PASSWORD")
	if password.length() > 32 or net.host_enet(port, password, options.get("loopback", true)) != OK:
		return false
	if not _private_room():
		var ok := store.open_evaluation(port) if evaluate_maps else store.open(options.get("path", "user://league_%d.json" % port))
		if not ok:
			net.leave()
			return false
		if evaluate_maps:
			print("MAP TEST league, ratings isolated on port ", port)
			if not _probe and OS.get_environment("ORDAN_MAP_ASSESS") == "1":
				_assessment = Assessment.new()
	net.peer_joined.connect(_joined)
	net.peer_left.connect(_left)
	net.message.connect(_message)
	print("LEAGUE listening port=", port, " local_only=", options.get("loopback", true))
	return true


func _joined(peer: int, _info: Dictionary) -> void:
	_pending[peer] = Time.get_ticks_msec() + WAIT
	net.send_to(peer, "duel_out", _agreed({"op": "hall", "v": PROTOCOL, "evaluate_maps": evaluate_maps, "players": 2 if doubles else players, "teams": teams and not doubles,
		"open_arena": open_arena, "coop": coop, "difficulty": difficulty, "server_id": "" if _private_room() else store.server_id}))


func _identify(peer: int, d: Dictionary) -> void:
	if not _pending.has(peer) or d.get("v") != PROTOCOL or not d.get("handle") is String:
		return
	_pending.erase(peer)
	if not is_same(d.get("evaluate_maps", false), evaluate_maps) or not is_same(d.get("coop", false), coop) \
			or (coop and not is_same(d.get("difficulty"), difficulty)):
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Server unavailable"})
		return
	if _private_room():
		# Old clients must not take a seat in a mode they cannot display.
		var size_required := coop or open_arena or players > 4 or d.has("players")
		if not is_same(d.get("teams", false), teams) or not is_same(d.get("open_arena", false), open_arena) \
				or (size_required and not is_same(d.get("players"), players)):
			net.send_to(peer, "duel_out", {"op": "error", "reason": "Server unavailable"})
			return
		if state not in ["idle", "closing"] or profiles.size() >= players:
			net.send_to(peer, "duel_out", {"op": "error", "reason": "Server busy"})
			return
		profiles[peer] = {"look": LookData.from_wire(d.get("look")), "wand": preload("res://scripts/duel/wand_parts.gd").clean(d.get("wand", 0))}
		_invite(peer)
		return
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


func _public_profile(handle: String) -> Dictionary:
	var p := store.profile(handle)
	p.arenas = Arenas.CASUAL.duplicate()
	p.party_arenas = Arenas.SOCIAL.duplicate()
	p.ranked_arenas = Arenas.ranked_pool(false, evaluate_maps).duplicate()
	p.evaluate_maps = evaluate_maps
	p.doubles = store.doubles_profile(handle)
	if not evaluate_maps:
		p.weekend = preload("res://scripts/duel/league/cup_weekend.gd").profile_for(store, handle)
	return p


func _lobby(peer: int) -> void:
	var handle: String = profiles[peer].handle
	net.send_to(peer, "duel_out", {"op": "lobby", "handle": handle, "profile": _public_profile(handle)})


func _invite(peer: int) -> void:
	# Friends on the same LAN can play from the same PC/profile.
	# Identity and rating never enter this room.
	line.entries[peer] = {"party": not coop, "ranked": false}
	_positions()


func _positions() -> void:
	if _private_room():
		var seat := 0
		for peer: int in line.entries:
			net.send_to(peer, "duel_out", _agreed({"op": "friends", "arena": friends_arena, "joined": line.entries.size(),
				"teams": teams, "open_arena": open_arena, "coop": coop, "difficulty": difficulty, "seat": seat}))
			seat += 1
		return
	for peer: int in line.entries:
		net.send_to(peer, "duel_out", {"op": "queued", "party": line.entries[peer].party, "ranked": line.entries[peer].ranked,
			"doubles": line.entries[peer].doubles, "position": line.position(peer)})


func _left(peer: int) -> void:
	gallery.audience.erase(peer)
	_pending.erase(peer)
	_joined_at.erase(peer)
	profiles.erase(peer)
	if line.entries.erase(peer):
		_positions()
	var seat := seats.find(peer)
	if seat >= 0 and not _gone.has(seat):
		_depart(seat)


func _team_left(seat: int) -> bool:
	var first := RoundRules.team_leader(seat, players)
	for i in range(first, first + (players >> 1)):
		if not _gone.has(i):
			return false
	return true


func _depart(seat: int) -> void:
	if m != null and m.decided:
		_finish(m.winner)
	elif _private_room():
		_gone[seat] = true
		if not _started:
			_finish(-2)
		elif coop:
			# A wizard who left cannot return at the next wave. Even
			# the last connected player can still finish the expedition.
			if _gone.size() == players:
				_finish(-2)
			else:
				m.coop_rules.depart(seat)
		elif teams and _team_left(seat):
			# Only an entirely abandoned side forfeits. Keep the score
			# of rounds actually played, even if a lone survivor won.
			_finish((players >> 1) - RoundRules.team_leader(seat, players), seat)
		elif players - _gone.size() < 2:
			_finish(-2)
		elif not m._building:
			if open_arena:
				m.leave_open(seat)
			else:
				m.court.rules._out(m.wizard(seat), "left")
			if state == "build":
				_ready_seats[seat] = true
				_check_ready()
	elif _started:
		# A competitive departure concedes the match. Unlike a friends
		# room, no wizard can stay ranked by closing a losing game early.
		_finish(2 - RoundRules.team_leader(seat, players) if doubles else 1 - seat, seat)
	else:
		_finish(-2)


func _message(kind: String, data: Variant, peer: int) -> void:
	if kind == "duel_leave":
		_left(peer)
		return
	if kind != "duel_in" or not data is Dictionary or not data.get("op") is String:
		return
	if gallery.audience.has(peer):
		return
	if data.op == "watch":
		gallery.request(net, _pending, peer, data)
		return
	if data.op == "identity":
		_identify(peer, data)
		return
	if not profiles.has(peer):
		return
	var slot := seats.find(peer)
	if slot < 0:
		if not is_same(data.get("coop", false), coop):
			return
		if _private_room():
			if data.op == "join" and is_same(data.get("party"), not coop) and is_same(data.get("ranked"), false) \
					and (not coop or (is_same(data.get("difficulty"), difficulty) and data.get("session") == _session)) and not line.entries.has(peer):
				_invite(peer)
			return
		if data.op == "cancel":
			if line.entries.erase(peer):
				_positions()
			_lobby(peer)
		elif data.op == "join" and data.get("ranked") is bool and not line.entries.has(peer):
			var p := store.profile(profiles[peer].handle)
			var pair: Variant = data.get("doubles", false)
			if not pair is bool:
				return
			if pair:
				p.doubles = store.doubles_profile(profiles[peer].handle)
			# Prevent repeated join/cancel from spamming other players' UI.
			var now := Time.get_ticks_msec()
			if now - int(_joined_at.get(peer, -1000)) >= 250 and data.get("party", false) is bool \
					and line.add(peer, data.ranked, p, false, data.get("party", false), pair):
				_joined_at[peer] = now
				_positions()
			else:
				_lobby(peer)
		return
	if data.op == "cancel" and state == "draft":
		_finish(-2)
		return
	if _gone.has(slot) or data.get("session") != _session:
		return
	match data.op:
		"forfeit":
			if _private_room():
				_left(peer)
			else:
				_depart(slot)
		"pick":
			if state == "draft" and data.get("school") is String and _rules.pick(slot, data.school) and _rules.ready():
				state = "reveal"
				_deadline = Time.get_ticks_msec() + Pair.DraftRoom.REVEAL_MS
				_both({"op": "reveal", "bans": _rules.reveal()})
		"ready":
			if state == "build" and not m._building and is_same(data.get("round"), m.round_i) and not _ready_seats.has(slot):
				if not is_same(data.get("arena"), arena) or not is_same(data.get("layout"), _layout):
					# A failed rebuild after combat began must not void
					# previously played ranked rounds.
					if ranked and _started:
						_depart(slot)
					else:
						printerr("Mismatched arena layout, cancelling before play: ", arena)
						_finish(-2)
					return
				_ready_seats[slot] = true
				_check_ready()
		"pong":
			if state == "play" and not m._building and _ping[slot] >= 0 and data.get("token") == _ping[slot]:
				var ms := clampf(Time.get_ticks_msec() - _ping[slot], 0.0, 500.0)
				_ping[slot] = -1
				_rtt[slot] = ms if _rtt[slot] <= 0.0 else lerpf(_rtt[slot], ms, 0.2)
				DuelWard.of(m.wizard(slot)).set_host_rtt_ms(_rtt[slot])
		"input":
			if state == "play" and not m._building and m.phase in ["bow", "fight", "final_test"] and data.get("body") is Dictionary:
				# An in-flight press from the previous life must not cast,
				# release a Ward or end protection on the new body.
				if (open_arena or coop) and not is_same(data.get("life"), m.life[slot]):
					return
				# Spectators acknowledge poses but cannot spend mana or move.
				if (((_private_room() or doubles) and m.is_out(slot)) or _commands[slot].apply(m, data.body, slot)) and data.get("seen") is int:
					_acknowledge(slot, data.seen)


## The first arena build can include synchronous asset loading and shader
## compilation. Give each playing peer the full ready barrier on both ends.
## The ordinary disconnect window applies again as soon as play resumes.
static func loading(net_node: Variant, peer: int, active: bool) -> void:
	if not net_node is Node or not net_node.is_inside_tree() or net_node.transport != "enet":
		return
	var link := net_node.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not is_instance_valid(link) or not net_node.multiplayer.get_peers().has(peer):
		return
	var remote := link.get_peer(peer)
	if remote != null:
		remote.set_timeout(0, WAIT if active else 16000, WAIT + 30000 if active else 45000)


func _check_ready() -> void:
	if _ready_seats.size() == players:
		state = "play"
		for peer: int in seats:
			loading(net, peer, false)
		_deadline = 0
		m.process_mode = Node.PROCESS_MODE_INHERIT
		_send_frames(true)


## A stalled teammate cannot cancel a match already in progress. Treat
## missing acknowledgements like departures and keep the same seats.
func _expire_team_build() -> void:
	var stalled := []
	for s in players:
		if not _ready_seats.has(s):
			stalled.append(seats[s])
	if stalled.size() + _gone.size() == players:
		_finish(-2)
		return
	for peer: int in stalled:
		net.send_to(peer, "duel_out", {"op": "error", "reason": "Connection lost"})
		_left(peer)


func _send(slot: int, data: Dictionary, reliable := true) -> void:
	if not _gone.has(slot) and profiles.has(seats[slot]):
		data.session = _session
		net.send_to(seats[slot], "duel_out", data, reliable)


func _both(data: Dictionary) -> void:
	for s in players:
		_send(s, data)


func _rotation() -> int:
	return 3 if doubles else (2 if party else int(ranked))


func _pair() -> void:
	if _private_room():
		if line.entries.size() != players:
			return
		seats = line.entries.keys()
		line.entries.clear()
		party = not coop
		ranked = false
		arena = friends_arena
	else:
		var result := line.take()
		if result.is_empty():
			return
		seats = result.slice(0, result.size() - 2)
		ranked = result[-2]
		party = result[-1]
		players = seats.size()
		doubles = players == 4
		teams = doubles
		ids = []
		for peer: int in seats:
			ids.append(profiles[peer].handle)
		var maps := Arenas.ranked_pool(doubles, evaluate_maps) if ranked else (Arenas.SOCIAL if party else Arenas.CASUAL)
		arena = maps[_next[_rotation()] % maps.size()]
	_session += 1
	_gone.clear()
	_looks = []
	_wands = []
	_in_flight = []
	_last_send = []
	_rtt = []
	for peer: int in seats:
		loading(net, peer, true)
		_looks.append(profiles[peer].look)
		_wands.append(profiles[peer].get("wand", 0))
		_in_flight.append([])
		_last_send.append(0)
		_rtt.append(0.0)
	_match_id = Crypto.new().generate_random_bytes(16).hex_encode()
	_rules = Rules.new()
	_started = false
	state = "reveal" if party or coop or doubles else "draft"
	_deadline = Time.get_ticks_msec() + (Pair.DraftRoom.REVEAL_MS if party or coop or doubles else WAIT)
	_positions()
	for s in players:
		_send(s, _agreed({"op": "draft", "evaluate_maps": evaluate_maps, "party": party, "teams": teams, "doubles": doubles, "open_arena": open_arena,
			"coop": coop, "difficulty": difficulty, "arena": arena, "seat": s, "ranked": ranked}))


func _start() -> void:
	var opts := {"party": party, "teams": teams, "players": players, "arena": arena, "evaluate_maps": evaluate_maps, "full_magic": _full_magic(), "dedicated": true, "mode": "net", "seed": randi(),
		"open_arena": open_arena, "ranked": ranked, "room_looks": _looks, "wands": _wands, "doubles": doubles, "coop": coop, "difficulty": difficulty,
		"public": not _private_room()}     # (the public lines stay as they are: LandingBeat, PartyFurnish)
	if coop:
		opts.merge({"foe": "coop", "probe": _probe})
	else:
		opts.merge({"foe": "dummy", "bans": _rules.reveal()})
	if _probe and not coop:
		opts.merge({"probe": true, "clear_lane": true, "round_s": 18.0, "final_test_at_s": 14.0, "between_s": 0.5})
	m = DuelMatch.start(self, opts)
	m.phase_changed.connect(_phase)
	if open_arena or coop:
		m.respawned.connect(_respawned)
	_phase("bow", 1)


func _respawned(slot: int) -> void:
	# The same camera and caster survive. The hand, wounded voxel cursor
	# and RTT-adjusted Ward now belong to a new body.
	_commands[slot] = Pair.Commands.new()
	for view in _pose:
		view.reset_wounds(slot)
	DuelWard.of(m.wizard(slot)).set_host_rtt_ms(_rtt[slot])
	_life_changed = true


func _phase(phase: String, round_i: int) -> void:
	if phase == "fight":
		_started = true
	if phase == "over":
		for peer: int in seats:
			loading(net, peer, true)
	if phase != "bow":
		return
	state = "build"
	_deadline = Time.get_ticks_msec() + WAIT
	m.process_mode = Node.PROCESS_MODE_DISABLED
	_commands = []
	_pose = []
	_ping = []
	_world = Pair.World.new()
	_world.bind(m, true)
	_layout = Arenas.layout(m.court)
	if _assessment != null and ranked:
		_assessment.observe(m)
	if arena == "lake":
		m.court.get_node("LakeIce").connect("changed", _ice.bind(round_i))
	_ready_seats.clear()
	_clock = 0.0
	_next_ping = 0
	_phase_sent = ""
	_stage_sent = ""
	_life_changed = false
	var recorder := m.court.get_node("CastRecord")
	recorder.connect("resolved", _journal.bind(round_i))
	if recorder.study != null:
		recorder.study.connect("for_seat", _ink_for_seat.bind(round_i))
	var names := []
	var looks := []
	for s in players:
		_commands.append(Pair.Commands.new())
		_pose.append(Pair.Pose.new())
		_ping.append(-1)
		if _gone.has(s):
			_ready_seats[s] = true
			m.court.rules._out(m.wizard(s), "left")
		names.append("Wizard " + "ABCDEFGH"[s])
		looks.append(LookData.to_wire(_looks[s]))
		m.casters[s].cast.connect(_notice.bind(false, s, round_i))
		m.casters[s].refused.connect(_notice.bind(true, s, round_i))
		m.casters[s].charged.connect(_charge_named.bind(s, round_i))
		m.casters[s].charge_ended.connect(_charge_lost.bind(s, round_i))
		m.casters[s].fizzled.connect(_fizzled.bind(s, round_i))
		DuelWard.of(m.wizard(s)).set_host_rtt_ms(_rtt[s])
	_both(_agreed({"op": "build", "evaluate_maps": evaluate_maps, "party": party, "teams": teams, "doubles": doubles, "open_arena": open_arena, "arena": arena, "thawed": [], "round": round_i, "seed": m.opts.seed, "bans": _rules.reveal(),
		"coop": coop, "difficulty": difficulty, "names": names, "looks": looks, "wands": _wands}))


func _ice(cell: Vector2i, frozen: bool, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		_both({"op": "ice", "round": round_i, "cell": cell, "frozen": frozen})


func _ink_for_seat(slot: int, page: Dictionary, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		_send(slot, {"op": "journal", "ink": page, "round": round_i})


func _journal(data: Dictionary, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		_both({"op": "journal", "event": data, "round": round_i})


func _charge_named(event: CastEvent, slot: int, round_i: int) -> void:
	_own_notice(OrdanHud.duel_notice(event, false, "wait"), slot, round_i)


func _charge_lost(_event: CastEvent, how: String, slot: int, round_i: int) -> void:
	if how not in ["fired", "auto"]:
		_own_notice({"fizzled": how}, slot, round_i)


func _fizzled(_stroke: Stroke, _at: Vector3, why: String, slot: int, round_i: int) -> void:
	_own_notice({"fizzled": why}, slot, round_i)


func _own_notice(notice: Dictionary, slot: int, round_i: int) -> void:
	if state == "play" and m.round_i == round_i and not notice.is_empty():
		_send(slot, {"op": "hud", "round": round_i, "event": notice})


func _notice(event: CastEvent, refused: bool, slot: int, round_i: int) -> void:
	if state == "play" and m.round_i == round_i:
		if not refused and not gallery.audience.is_empty():
			gallery.flash(slot, event.school())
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
	# Share only the packed bodies during this call. A forced send or a
	# return can change a fighter even within the same simulation step.
	var batch := Pair.Pose.BodyBatch.new() if players > 2 else null
	for s in players:
		if _gone.has(s) or not _reserve(s, force, now):
			continue
		var d: Dictionary = _pose[s].capture(m, s, batch)
		d.merge({"seq": _seq, "phase": m.phase, "last": m.last, "winner": m.winner})
		if force:
			_send(s, {"op": "state", "round": m.round_i, "frame": d})
		else:
			for part in Pair.Frames.split(d):
				_send(s, part, false)


func _finish(winner: int, leaver := -1) -> void:
	var score := m.score.duplicate() if m != null else []
	if score.is_empty():
		score.resize(players)
		score.fill(0)
	if gallery.enabled:
		gallery.finish(net, score, winner, _session, teams, coop)
	var before := []
	if not _private_room():
		for id: String in ids:
			before.append(store.doubles_profile(id) if doubles else store.profile(id))
	var saved := false
	if winner >= -1:
		if doubles:
			saved = store.settle_doubles(_match_id, ids, winner)
		else:
			saved = coop or party or store.settle(_match_id, ids, winner, ranked)
	state = "closing"
	# No reroll for cancelling during draft or failing to build.
	if saved and not _private_room():
		_next[_rotation()] += 1
	for s in players:
		if _private_room():
			_send(s, _agreed({"op": "standings", "teams": teams, "open_arena": open_arena, "coop": coop, "difficulty": difficulty,
				"winner": winner, "score": score, "forfeit": leaver >= 0}))
			continue
		var profile := _public_profile(ids[s])
		var reason := ""
		if not saved:
			reason = "Match cancelled" if winner == -2 else "Result could not be saved"
		elif leaver >= 0:
			if leaver == s:
				reason = "You left"
			elif not doubles or RoundRules.team_leader(leaver, players) != RoundRules.team_leader(s, players):
				reason = "Opponent left"
			else:
				reason = "Connection lost"
		var side := RoundRules.team_leader(s, players) if doubles else s
		var other := 2 - side if doubles else 1 - side
		var after: float = profile.doubles.rating if doubles else profile.rating
		_send(s, {"op": "result", "party": party, "profile": profile, "ranked": ranked, "doubles": doubles,
			"score": [score[side], score[other]], "won": (int(winner == side) if winner >= 0 else winner) if saved else -2,
			"delta": after - before[s].rating, "reason": reason})
	print("LEAGUE end session=", _session, " arena=", arena, " winner=", winner, " ranked=", ranked, " party=", party, " teams=", teams, " seats=", players, " saved=", saved and not party and not coop, " coop=", coop)
	if _assessment != null and ranked and m != null:
		_assessment.finish(m, ids, winner, leaver, saved)
	for peer: int in seats:
		loading(net, peer, false)
	seats.clear()
	ids.clear()
	if doubles:
		doubles = false
		teams = false
		players = 2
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
			if line.entries.size() >= players:
				_pair()
		"draft", "build":
			if now >= _deadline:
				# A missing readiness acknowledgement after a completed round
				# must not let a duelist erase the match by stalling the build.
				if doubles and state == "build" and _started:
					# One side failing to acknowledge cannot void the match.
					var stalled := {}
					for s in players:
						if not _ready_seats.has(s):
							stalled[RoundRules.team_leader(s, players)] = s
					if stalled.size() == 1:
						_depart(stalled.values()[0])
					else:
						_finish(-2)
				elif not _private_room() and state == "build" and _started and _ready_seats.size() == 1:
					_depart(1 - int(_ready_seats.keys()[0]))
				elif teams and state == "build" and _started:
					_expire_team_build()
				else:
					_finish(-2)
		"reveal":
			if now >= _deadline:
				_start()
		"play":
			if m._building:
				return
			if not gallery.audience.is_empty():
				gallery.update(net, m, arena, now, _session)
			if now >= _next_ping:
				_next_ping = now + 1500
				for s in players:
					_ping[s] = now
					_send(s, {"op": "ping", "token": now}, false)
			var batch: Array = _world.drain()
			for i in range(0, batch.size(), 128):
				_both({"op": "world", "round": m.round_i, "batch": batch.slice(i, i + 128)})
			_clock += dt
			var force := _life_changed or _phase_sent != m.phase
			if coop and _stage_sent != m.coop_rules.stage:
				_stage_sent = m.coop_rules.stage
				force = true
			if force or _clock >= 1.0 / Pair.FRAME_HZ:
				_clock = fmod(_clock, 1.0 / Pair.FRAME_HZ)
				_send_frames(force)
				_life_changed = false
			if m.phase == "match_over":
				_finish(m.winner)


func _exit_tree() -> void:
	if is_instance_valid(net):
		net.leave()
