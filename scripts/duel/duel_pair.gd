extends Node
## One host-authoritative Ordan duel. The guest owns a camera and sends only
## input. Native Variant packets travel over Net's existing ENet or Steam peer.
## Every round has a build barrier. Old commands and poses cannot cross it.
const Commands = preload("res://scripts/duel/duel_commands.gd")
const Pose = preload("res://scripts/duel/duel_pose.gd")
const World = preload("res://scripts/duel/duel_world.gd")
const Frames = preload("res://scripts/duel/duel_frames.gd")
const Report = preload("res://scripts/duel/duel_report.gd")
const DraftRoom = preload("res://scripts/duel/draft_room.gd")
const Arenas = preload("res://scripts/duel/duel_arenas.gd")
const LandingBeat = preload("res://scripts/duel/landing_beat.gd")
const VERSION := Arenas.VERSION
const SEND_HZ := 30.0
const FRAME_HZ := 20.0
const WAIT_MS := 60000
const PORT := 27642

signal failed(reason: String)
signal received(frame: Dictionary)
signal sent(frame: Dictionary)
signal events_applied(batch: Array)

var net: Variant
var host := false
var peer := 0
var arena := "courtyard"
var party := false
var full_magic := false        # friends by invitation play with the academy's book (friends_magic.gd): both sides agree on it first
var players := 2
var initial_layout := 0
var local_seat := 1  # Replica seat. A dedicated server assigns either seat.
var m: DuelMatch
var commands: Variant
var pose: Variant
var world: Variant
var waiting := true
var closed := false
var frames := 0
var accepted := 0
var rejected := 0
var applied := 0
var _ready_round := 0
var _clock := 0.0
var _seq := 0
var _last_phase := ""
var _tail := 0.0     # s of settled poses already sent after the end (host); -1: no more
var _first := true
var _status: Label
var _status_art: Control
var _options: Dictionary
var _deadline := 0
var _old_lag := 0
var _old_jitter := 0
var _old_loss := 0.0
var _old_accumulated := true
var _old_name := ""
var _back := false
var _opening := false
var _parts := Frames.new()
var _connection := 0
var _ping_token := 0
var _ping_at := -1
var host_rtt_ms := 0.0
var report := Report.new()
var draft: DraftRoom
var _session := 0
var _room_looks: Array
var _names: Array


static func launch(parent: Node, args: PackedStringArray) -> bool:
	for mode: String in ["--duel-host", "--duel-join", "--duel-steam-host", "--duel-steam-join"]:
		var i := args.find(mode)
		if i == -1:
			continue
		var steam := mode.contains("steam")
		var server := mode.ends_with("host")
		var fallback := OS.get_environment("ORDAN_DUEL_ADDRESS").strip_edges()
		var address := _arg(args, i + 1, "127.0.0.1" if fallback.is_empty() and not steam else fallback)
		var port := int(_arg(args, i + (1 if server else 2), str(PORT)))
		var pair: Variant = load("res://scripts/duel/duel_pair.gd").new()
		parent.add_child(pair)
		pair.open(server, {"party": server and args.has("--duel-party"), "arena": Arenas.from_args(args), "steam": steam, "address": address, "port": port,
			"draft": server and args.has("--duel-draft"),
			"rtt_ms": 120 if args.has("--duel-120") else 0,
			"loopback": not args.has("--duel-lan"), "password": OS.get_environment("ORDAN_DUEL_PASSWORD")})
		return true
	return false


static func _arg(args: PackedStringArray, pos: int, fallback: String) -> String:
	return args[pos] if pos < args.size() and not args[pos].begins_with("--") else fallback


func open(server: bool, options: Dictionary) -> void:
	host = server
	if host and Arenas.valid(options.get("arena")):
		arena = options.arena
	if host:
		_session = Report.session_id()
	_options = options.duplicate()
	party = host and options.get("party", false)
	full_magic = party
	if party:
		_options.draft = false
	net = get_node("/root/Net")
	process_priority = -10
	_old_accumulated = Input.use_accumulated_input
	_old_lag = net.lag_ms
	_old_jitter = net.jitter_ms
	_old_loss = net.loss
	_old_name = net.my_name
	net.my_name = "Wizard A" if host else "Wizard B"
	net.duel_room = true
	if int(_options.get("rtt_ms", 0)) > 0:
		net.set_lag(roundi(float(options.rtt_ms) * 0.5))
		net.jitter_ms = 0
	net.message.connect(_message)
	net.peer_joined.connect(_joined)
	net.peer_left.connect(_left)
	net.connected.connect(_connected)
	net.connection_failed.connect(_fail)
	net.disconnected.connect(_disconnected)
	_status_text("Opening the courtyard..." if host else "Joining the courtyard...")
	var pw := str(options.get("password", ""))
	if options.get("steam", false):
		if not net.steam_available():
			_fail("Steam multiplayer is unavailable in this build.")
		elif host:
			net.host_steam(false, pw, false, "Ordan")
		else:
			var number: int = net.parse_room_number(str(options.address))
			if number <= 0:
				_fail("Invalid Steam room number.")
				return
			net.join_room_number(number, pw)
	else:
		var port := int(options.get("port", PORT))
		if port < 1024 or port > 65535:
			_fail("Invalid duel port.")
			return
		var err: int
		if host:
			err = net.host_enet(port, pw, bool(options.get("loopback", true)))
		else:
			err = net.join_enet(str(options.get("address", "127.0.0.1")), port, pw)
		if err != OK:
			_fail(error_string(err))


func _status_text(line: String) -> void:
	if line != "":
		print("DUEL ", "host " if host else "guest ", line)
	if DisplayServer.get_name() == "headless":
		return
	if _status == null:
		var layer := CanvasLayer.new()
		layer.layer = 120
		add_child(layer)
		_status_art = load("res://scripts/duel/league/queue_view.gd").status_background(layer)
		_status = Label.new()
		layer.add_child(_status)
		_status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status.add_theme_font_override("font", OrdanFonts.name_font())
		_status.add_theme_font_size_override("font_size", 28)
		_status.add_theme_constant_override("outline_size", 5)
		_status.add_theme_color_override("font_color", Color("f2d597"))
	_status.visible = not line.is_empty()
	_status_art.visible = _status.visible
	_status.text = line


func _connected() -> void:
	if host:
		var room := str(net.room_number()) if net.transport == "steam" else str(_options.get("port", PORT))
		_status_text("Waiting for a duelist   ·   " + room)
	else:
		_deadline = Time.get_ticks_msec() + WAIT_MS


func _pause() -> void:
	waiting = true
	_deadline = Time.get_ticks_msec() + WAIT_MS
	if is_instance_valid(m) and not m._building:
		m.process_mode = Node.PROCESS_MODE_DISABLED


func _lost_line() -> void:
	_opening = false
	if draft != null:
		draft.active = false
	_connection += 1
	report.reconnect()
	_ping_at = -1
	host_rtt_ms = 0.0
	_pause()
	if m == null or m._building or not is_instance_valid(m.inputs[1]):
		return
	var ci: CasterInput = m.inputs[1]
	if host:
		if ci.drawing:
			ci.cancel("disconnect")
		ci.unpress(Stroke.Hand.LEFT)
		ci.unpress(Stroke.Hand.RIGHT)
		ci.move_axis = Vector2.ZERO
	elif commands != null:
		commands.clear_input(ci)


## The last round is decided and only its landing is still awaited (landing_beat.gd): whoever leaves now ends it, nobody
## waits for him to come back.
func _only_landing() -> bool:
	if not host or m == null or not m.decided or m.phase != "over" or m.beat == null:
		return false
	m._beat_over = true
	m._end_match()
	return true


func _left(id: int) -> void:
	if host and id == peer and not closed and _only_landing():
		return
	if host and id == peer and not closed and (m == null or m.phase != "match_over"):
		peer = 0
		_lost_line()
		_status_text("Opponent disconnected. Waiting to rejoin...")


func _disconnected() -> void:
	if closed or host:
		return
	if m != null and m.phase == "match_over":
		net.leave()
		return
	if net.reconnecting:
		_lost_line()
		_status_text("Reconnecting...")
	else:
		_fail(net.leave_reason if net.leave_reason != "" else "The host has left.")


func _joined(id: int, info: Dictionary) -> void:
	if not host or closed:
		return
	if peer != 0 or ((m != null or draft != null) and not info.get("back", false)):
		net.kick(id)
		return
	peer = id
	_back = m != null
	_pause()
	_names = [net.my_name, net.clean_name(info.get("name", "Wizard B"))]
	var welcome := {"op": "welcome", "party": party, "arena": arena, "version": VERSION, "session": _session, "test120": _options.get("rtt_ms", 0) == 120}
	if full_magic:
		welcome.full_magic = true   # (a friend joined by invitation: the academy's book, scripts/duel/friends_magic.gd)
	if _options.get("draft", false):
		welcome.draft = true
	net.send_to(peer, "duel_out", welcome)


func _look() -> Dictionary:
	var saved: Variant = Save.get_value("look", null)
	return LookData.to_wire(LookData.migrate(saved) if saved is Dictionary else LookData.clean({}))


func _message(kind: String, data: Variant, sender: int) -> void:
	if host and kind == "duel_leave" and sender == peer and not closed and _only_landing():
		return
	if host and kind == "duel_leave" and sender == peer and (m == null or m.phase != "match_over"):
		_fail.call_deferred("The other duelist left the match.")
		return
	if closed or not data is Dictionary or not data.get("op") is String:
		return
	if host and kind == "duel_in" and sender == peer and peer != 0:
		match data.op:
			"respond":
				if not waiting or _opening or data.get("version") != VERSION:
					return
				if _options.get("draft", false) and data.get("draft") != true:
					_fail("This duel requires draft support.")
					return
				_opening = true
				if not _back:
					_room_looks = [LookData.from_wire(_look()), LookData.from_wire(data.get("look"))]
					if _options.get("draft", false):
						if draft == null:
							draft = DraftRoom.new(self, true, _session)
						draft.begin(peer)
					else:
						_start()
				else:
					_host_round()
			"draft":
				if m == null and waiting and _opening and draft != null:
					draft.receive(data)
			"ready":
				if not _opening or not waiting or m == null or data.get("round") != m.round_i or m._building:
					return
				if data.get("layout") != initial_layout or data.get("arena") != arena:
					_fail("The duel arenas did not match.")
					return
				_opening = false
				_resume()
				world.again()
				DuelWard.of(m.wizard(1)).set_host_rtt_ms(host_rtt_ms)
				_ping_at = -1
				_send_pose(true)
			"pong":
				if _ping_at >= 0 and data.get("token") == _ping_token and not waiting and m != null and not m._building:
					var rtt := clampf(float(Time.get_ticks_msec() - _ping_at), 0.0, 500.0)
					host_rtt_ms = rtt if host_rtt_ms <= 0.0 else lerpf(host_rtt_ms, rtt, 0.2)
					_ping_at = -1
					DuelWard.of(m.wizard(1)).set_host_rtt_ms(host_rtt_ms)
			"input":
				if waiting or m == null or m._building or m.phase in ["over", "match_over"]:
					return
				if data.get("body") is Dictionary and commands.apply(m, data.body):
					accepted += 1
				else:
					rejected += 1
	elif not host and kind == "duel_out" and sender == 1:
		match data.op:
			"ping":
				if data.get("token") is int:
					net.send_host("duel_in", {"op": "pong", "token": data.token}, false)
			"welcome":
				if data.get("version") != VERSION:
					_fail("Incompatible duel protocol.")
					return
				if not data.get("session") is int or data.session <= 0 or (_session > 0 and data.session != _session):
					_fail("This duel is no longer active.")
					return
				if not Arenas.valid(data.get("arena")) or not data.get("party") is bool \
						or (data.party and data.get("draft") == true) or not is_same(data.get("full_magic", false), data.party) \
						or (_session != 0 and (data.arena != arena or data.party != party)):
					_fail("Incompatible duel arena.")
					return
				party = data.party
				full_magic = party
				arena = data.arena
				_session = data.session
				if data.get("test120") == true and not _options.get("probe", false):
					_options.rtt_ms = 120
					net.set_lag(60)
					net.jitter_ms = 0
				var response := {"op": "respond", "version": VERSION, "look": _look()}
				if data.get("draft") == true:
					if draft == null:
						draft = DraftRoom.new(self, false, _session)
					response.draft = true
				net.send_host("duel_in", response)
			"draft":
				if m == null and waiting and draft != null:
					draft.receive(data)
			"build":
				if not _opening:
					if draft != null:
						if not draft.accepts_build(data.get("bans")):
							_fail("The duel selections did not match.")
							return
						draft.close()
					elif data.has("bans"):
						_fail("Unexpected duel selections.")
						return
					_guest_round(data)
			"part":
				if _same_round(data) and not _first:
					var frame := _parts.accept(data)
					if not frame.is_empty():
						_apply_pose(frame)
			"state":
				if _same_round(data) and data.get("frame") is Dictionary:
					_apply_pose(data.frame)
			"journal":
				if _same_round(data) and not m.headless() and not _options.get("probe", false):
					if data.has("ink"):
						load("res://scripts/ordan/book/rival_ink.gd").receive(m, local_seat, data.ink)
					else:
						load("res://scripts/ordan/book/cast_record.gd").receive(data.get("event"), local_seat, players)
			"hud":
				if _same_round(data) and is_instance_valid(m.court.hud):
					m.court.hud.apply_notice(data.get("event"))
			"ice":
				if _same_round(data) and arena == "lake":
					Arenas.apply_ice(m.court, data)
			"world":
				if _same_round(data) and data.get("batch") is Array and world.apply(data.batch):
					applied += data.batch.size()
					events_applied.emit(data.batch)


func _same_round(d: Dictionary) -> bool:
	return m != null and not m._building and not _opening and d.get("round") == _ready_round and _ready_round == m.round_i


func _start() -> void:
	var options := {"party": party, "full_magic": full_magic, "replica": not host, "arena": arena, "mode": "net", "foe": "dummy", "seed": int(_options.get("seed", 1)),
		"room_looks": _room_looks, "peer_name": _names[1 if host else 0], "local_slot": 0 if host else 1}
	if draft != null:
		options.bans = draft.bans.duplicate()
	if _options.get("probe", false):
		options.merge({"probe": true, "clear_lane": _options.get("clear_lane", false), "round_s": 18.0, "final_test_at_s": 14.0, "between_s": 0.5})
	options.full_replay = DisplayServer.get_name() != "headless"
	m = DuelMatch.start(self, options)
	m.match_ended.connect(m.review_standalone, CONNECT_ONE_SHOT)
	report.attach(m, "host" if host else "guest", _session, int(_options.get("rtt_ms", 0)))
	if host:
		m.phase_changed.connect(_phase)
		_host_round()


func _phase(ph: String, _round: int) -> void:
	if ph == "bow":
		_host_round()


func _host_round() -> void:
	_pause()
	m.process_mode = Node.PROCESS_MODE_DISABLED
	_opening = peer != 0
	commands = Commands.new()
	pose = Pose.new()
	if world == null or _ready_round != m.round_i:
		world = World.new()
		world.bind(m, true)
		initial_layout = Arenas.layout(m.court)
		_watch_ice(m.court, m.round_i)
		var observer := m.court.get_node_or_null("CastRecord")
		if observer != null:
			observer.connect("resolved", _journal.bind(m.round_i))
			if observer.study != null:
				observer.study.connect("for_seat", _ink.bind(m.round_i))
		m.casters[1].cast.connect(_notice.bind(false, m.round_i))
		m.casters[1].refused.connect(_notice.bind(true, m.round_i))
		m.casters[1].charged.connect(_notice.bind(false, m.round_i, "wait"))
		m.casters[1].charge_ended.connect(_charge_notice.bind(m.round_i))
		m.casters[1].fizzled.connect(_fizzle_notice.bind(m.round_i))
	_clock = 0.0
	_ready_round = m.round_i
	_status_text("Preparing round %d..." % m.round_i)
	if peer != 0:
		var build := {"op": "build", "party": party, "arena": arena, "round": m.round_i, "seed": m.opts.seed,
			"looks": [LookData.to_wire(_room_looks[0]), LookData.to_wire(_room_looks[1])], "names": _names}
		if full_magic:
			build.full_magic = true
		if draft != null:
			build.bans = draft.bans.duplicate()
		if arena == "lake":
			build.thawed = m.court.get_node("LakeIce").snapshot()
		net.send_to(peer, "duel_out", build)


func _watch_ice(c: Courtyard, which: int) -> void:
	if arena == "lake":
		c.get_node("LakeIce").connect("changed", _send_ice.bind(which))


func _send_ice(cell: Vector2i, frozen: bool, which: int) -> void:
	if peer != 0 and not waiting and not closed and which == _ready_round:
		net.send_to(peer, "duel_out", {"op": "ice", "round": which, "cell": cell, "frozen": frozen})


func _ink(seat: int, page: Dictionary, which: int) -> void:
	if seat == 1 and peer != 0 and not waiting and not closed and which == _ready_round:
		net.send_to(peer, "duel_out", {"op": "journal", "round": which, "ink": page})


func _journal(data: Dictionary, which: int) -> void:
	if peer != 0 and not waiting and not closed and which == _ready_round:
		net.send_to(peer, "duel_out", {"op": "journal", "round": which, "event": data})


func _notice(ev: CastEvent, refused: bool, which: int, charge := "") -> void:
	_send_notice(OrdanHud.duel_notice(ev, refused, charge), which)


func _charge_notice(_ev: CastEvent, how: String, which: int) -> void:
	if how not in ["fired", "auto"]:
		_send_notice({"fizzled": how}, which)


func _fizzle_notice(_s: Stroke, _at: Vector3, why: String, which: int) -> void:
	_send_notice({"fizzled": why}, which)


func _send_notice(notice: Dictionary, which: int) -> void:
	if peer == 0 or waiting or closed or which != _ready_round or notice.is_empty():
		return
	net.send_to(peer, "duel_out", {"op": "hud", "round": which, "event": notice})


func _guest_round(d: Dictionary) -> void:
	if not d.get("round") is int or not d.get("seed") is int or not d.get("looks") is Array or d.looks.size() != players \
			or not d.get("names") is Array or d.names.size() != players:
		return
	if d.get("party") != party or not is_same(d.get("full_magic", false), full_magic) or d.get("arena") != arena or (m != null and d.seed != m.opts.seed):
		_fail("Incompatible duel arena.")
		return
	var connection := _connection
	var next := 1 if m == null else m.round_i + 1
	if d.round != next and (m == null or d.round != m.round_i or not waiting):
		return
	_opening = true
	_pause()
	_status_text("Preparing round %d..." % d.round)
	if m == null:
		_options.seed = d.seed
		_room_looks.clear()
		_names.clear()
		for s in players:
			_room_looks.append(LookData.from_wire(d.looks[s]))
			_names.append(net.clean_name(d.names[s]))
		_start()
	elif m.round_i != d.round:
		m.process_mode = Node.PROCESS_MODE_INHERIT
		await m._next_round()
	if closed or connection != _connection:
		return
	commands = Commands.new()
	pose = Pose.new()
	pose.freeze(m, local_seat)
	if world == null or _ready_round != m.round_i:
		world = World.new()
		world.bind(m, false)
		initial_layout = Arenas.layout(m.court)
	if arena == "lake" and not Arenas.restore_ice(m.court, d.get("thawed")):
		_fail("Invalid lake state.")
		return
	_ready_round = m.round_i
	_clock = 0.0
	_opening = false
	_first = true
	_send_guest({"op": "ready", "round": m.round_i, "arena": arena, "layout": initial_layout})


func _send_guest(data: Dictionary) -> void:
	net.send_host("duel_in", data)


func _resume() -> void:
	waiting = false
	_deadline = 0
	m.process_mode = Node.PROCESS_MODE_INHERIT
	if not host and not m.headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Input.use_accumulated_input = false
	_status_text("")
	print("DUEL ready slot=", 0 if host else local_seat, " round=", m.round_i)


## Is it still worth a pose? The match is over, but in a social room somebody may be getting up: the poses go on until
## everybody has stood (or lain) still for a moment, at most duel.landing_up_s, and the last one goes reliably.
## Nothing of the result waits for it, and nothing goes out once the host looks back at the match (ReplayStage stops the court).
func _still_to_see(dt: float) -> bool:
	if m.phase != "match_over":
		_tail = 0.0
		return true
	if _tail < 0.0 or m.beat == null or not m.court.can_process():
		return false
	_tail = 0.0 if LandingBeat.unsettled(m) else _tail + dt
	if _tail >= 0.25 or m.phase_t >= Tuning.f("duel.landing_up_s"):
		_tail = -1.0
	return true


func _send_pose(force: bool) -> void:
	_seq += 1
	var d: Dictionary = pose.capture(m)
	d.seq = _seq
	d.phase = m.phase
	d.last = m.last
	d.winner = m.winner
	_last_phase = m.phase
	if force:
		net.send_to(peer, "duel_out", {"op": "state", "round": m.round_i, "frame": d})
	else:
		for part in Frames.split(d):
			net.send_to(peer, "duel_out", part, false)
	frames += 1
	report.observe(d, host_rtt_ms)
	sent.emit(d)


func _apply_pose(d: Dictionary) -> void:
	if not d.get("seq") is int or d.seq <= _seq or d.get("round") != m.round_i or m.has_node("DuelReview"):   # (he looks back already)
		return
	if d.get("phase") not in ["bow", "fight", "final_test", "over", "match_over"]:
		return
	if not d.get("fighters") is Array or d.fighters.size() != players or not d.fighters[local_seat] is Dictionary:
		return
	# Validate this before a phase transition can resume the match or
	# change the standings. Direct Pose consumers perform the same check.
	if not pose.valid_beasts(m, d):
		return
	var shared: bool = m.opts.get("coop", false)
	var returns: bool = m.opts.open_arena or shared
	var previous_life := int(m.life[local_seat]) if returns else 0
	var was_out: bool = returns and m.is_out(local_seat)
	# A single round spans the entire expedition. Install the final
	# wave state before listeners see the team's shared win or loss.
	var terminal: bool = shared and d.phase in ["over", "match_over"]
	if shared and d.phase == "final_test":
		return
	if terminal and (not d.get("winner") is int or d.winner not in [-1, 0] or not pose.apply(m, d)):
		return
	if _first:
		_first = false
		_resume()
	if m.phase != d.phase:
		match d.phase:
			"fight": m._fight()
			"final_test": m._final_test()
			"over", "match_over":
				if m.phase != "over" and d.get("last") is Dictionary:
					m._stop_casting()
					m.last = d.last
					m.rounds.append(m.last)
					m._set_phase("over")
					if is_instance_valid(m._music):
						if shared:
							m._music.finish(int(d.winner != 0), false)
						else:
							var slot := int(m.last.get("winner_slot", -1))
							var won := slot == local_seat or m.same_team(slot, local_seat)
							m._music.finish(-1 if slot < 0 else int(not won), m.last.get("cause", "") in ["time", "draw"])
					m.round_ended.emit(m.last)
				if d.phase == "match_over":
					m.winner = int(d.winner)
					m.decided = true
					m.score = d.score
					m._end_match()
	if not terminal and not pose.apply(m, d):
		return
	# A guest has no match physics tick. Film accepted poses only, at
	# the incoming rate. Never add traffic or run a second simulation.
	if m.archive != null and m.phase in ["fight", "final_test"]:
		m.replay.record(m.clock)
	if returns:
		# Drop the former life's pressed buttons, buffered stroke and axis.
		# The server creates an independent input sequence at the same boundary.
		if previous_life != m.life[local_seat]:
			commands.clear_input(m.inputs[local_seat])
			commands = Commands.new()
			commands.resume_movement(m.inputs[local_seat])
		elif not was_out and m.is_out(local_seat):
			commands.clear_input(m.inputs[local_seat])
	_seq = d.seq
	var mine: Dictionary = d.fighters[local_seat]
	commands.wand = Stroke.Hand.LEFT if mine.get("wand") == "L" else Stroke.Hand.RIGHT
	commands.charged = bool(mine.get("charged", false))
	commands.playing = m.phase in ["fight", "final_test"]
	if commands.playing and is_instance_valid(m._music):
		m._music.advance(m.clock)
	frames += 1
	report.observe(d, net.ping_ms)
	received.emit(d)


func _physics_process(dt: float) -> void:
	if closed or net == null:
		return
	if _deadline > 0 and Time.get_ticks_msec() > _deadline:
		_fail("The other duelist did not respond.")
		return
	if waiting and m == null and draft != null and draft.ready() and host:
		draft.close()
		_start()
		return
	if waiting or m == null or m._building or m.court == null:
		return
	_clock += dt
	if host:
		if m.phase != "match_over" and (_ping_at < 0 or Time.get_ticks_msec() - _ping_at > 1500) and m.step_n % 120 == 0:
			_ping_at = Time.get_ticks_msec()
			_ping_token += 1
			net.send_to(peer, "duel_out", {"op": "ping", "token": _ping_token}, false)
		var batch: Array = world.drain()
		for i in range(0, batch.size(), 128):
			net.send_to(peer, "duel_out", {"op": "world", "round": m.round_i, "batch": batch.slice(i, i + 128)})
		var changed := m.phase != _last_phase
		var see := _still_to_see(dt)
		var last := see and _tail < 0.0
		if changed or last or (_clock >= 1.0 / FRAME_HZ and see):
			_clock = fmod(_clock, 1.0 / FRAME_HZ)
			_send_pose(changed or last)
	elif _clock >= 1.0 / SEND_HZ and m.phase in ["bow", "fight", "final_test"]:
		_clock = fmod(_clock, 1.0 / SEND_HZ)
		_send_guest({"op": "input", "body": commands.sample(m.round_i)})


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if not host and not waiting and m != null and m.phase != "match_over" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			commands.clear_input(m.inputs[local_seat])
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		close()
		get_tree().quit()
		return
	if host or closed or waiting or m == null or m._building or not m.phase in ["bow", "fight", "final_test"]:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if (players > 2 or m.opts.get("coop", false)) and m.is_out(local_seat):
		return
	if commands.input(event, m.inputs[local_seat]):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not host and not closed and not waiting and m != null and not m._building:
		commands.clear_input(m.inputs[local_seat])


func _fail(reason: String) -> void:
	if closed:
		return
	close()
	_status_text(reason + "    ·    Esc")
	failed.emit(reason)


func close() -> void:
	if closed or net == null:
		return
	closed = true
	if draft != null:
		draft.close()
	if is_instance_valid(m) and m.is_inside_tree():
		m.queue_free()
	net.leave()
	net.set_lag(_old_lag)
	net.jitter_ms = _old_jitter
	net.loss = _old_loss
	net.my_name = _old_name
	Input.use_accumulated_input = _old_accumulated
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	if is_instance_valid(net):
		close()
