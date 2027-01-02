extends "res://scripts/duel/duel_pair.gd"
## The same camera, strokes, HUD, world and pose path as a private guest.
## The dedicated host can assign either seat and can admit another pair
## after the result, so both match and round must match before applying data.
const Rules = preload("res://scripts/duel/duel_draft.gd")
const Server = preload("res://scripts/duel/league/league_server.gd")
const Store = preload("res://scripts/duel/league/league_store.gd")
const View = preload("res://scripts/duel/league/queue_view.gd")

signal departed
var cup := {}
var _cup := preload("res://scripts/duel/league/cup_guest.gd").new()
var state := "connecting"
var profile := {}
var last_result := {}
var rank_scrolls := []
var bans := []
var ranked := false
var teams := false
var doubles := false
var evaluate_maps := false
var _wands := []
var open_arena := false
var coop := false
var difficulty := 2
var _waiting_seat := -1
var view: Variant
var _picker: Variant
var _choice := ""
var _save_key := ""
var _theme: ThemePlayer


func _private_room() -> bool:
	return coop or (players > 2 and not doubles)


## The hall fixes the rules before the guest takes a seat. Never let a
## later lobby update, build or result silently change the agreed mode.
func _same_mode(data: Dictionary) -> bool:
	return is_same(data.get("teams", false), teams) and is_same(data.get("open_arena", false), open_arena) \
		and is_same(data.get("doubles", false), doubles) and is_same(data.get("evaluate_maps", false), evaluate_maps) \
		and is_same(data.get("full_magic", false), full_magic) and is_same(data.get("coop", false), coop) and (not coop or is_same(data.get("difficulty"), difficulty))


func open_client(options: Dictionary) -> void:
	var port := int(options.get("port", 27643))
	evaluate_maps = options.get("evaluate_maps") == true
	if DisplayServer.get_name() != "headless":
		_theme = ThemePlayer.make(self, options.get("embedded", false))
		view = View.open(self)
		view.join_requested.connect(join)
		view.party_requested.connect(join.bind(false, true))
		view.doubles_requested.connect(join.bind(true, false, true))
		view.cancel_requested.connect(_cancel)
		view.leave_requested.connect(_leave)
	var opts := options.duplicate()
	opts.port = port
	opts.password = OS.get_environment("ORDAN_DUEL_PASSWORD")
	_deadline = Time.get_ticks_msec() + WAIT_MS
	open(false, opts)
	# A broken connection ends this duel. Do not silently return as a new seat.
	net.rejoin.clear()


func _status_text(line: String) -> void:
	if not is_instance_valid(view):
		return
	if line.is_empty():
		view.hide()
	else:
		view.show()
		var message := "Preparing the courtyard" if arena == "courtyard" else "Preparing the arena"
		view.show_status("Connecting to the duel server" if state == "connecting" else message)


func _send_guest(data: Dictionary) -> void:
	# Rendering a new court can compile shaders on the first few frames.
	# Do not start the server clock or snapshot stream during this stall.
	if data.op == "ready" and is_instance_valid(m) and not m.headless():
		var connection := _connection
		for i in 3:
			await RenderingServer.frame_post_draw
			if closed or connection != _connection or state != "build":
				return
	if data.op == "input":
		data.seen = _seq
		if open_arena or coop:
			data.life = m.life[local_seat]
	data.session = _session
	super._send_guest(data)


func join(want_ranked: bool, want_party := false, want_doubles := false) -> void:
	if want_doubles and (not want_ranked or _private_room() or not profile.get("doubles") is Dictionary):
		return
	if (want_ranked and want_party) or (_private_room() and not want_party):
		return
	if state in ["lobby", "result"] and (not want_ranked or profile.get("eligible", false)):
		state = "joining"
		party = want_party and not coop
		ranked = want_ranked
		if not _private_room():
			doubles = want_doubles
			players = 4 if doubles else 2
			teams = doubles
		_send_guest({"op": "join", "doubles": doubles, "ranked": ranked, "party": party, "coop": coop, "difficulty": difficulty})


func veto(map_id: String) -> void:
	if state == "queued" and _cup.eligible(cup) and cup.phase == "veto" and not cup.picked and Arenas.valid(map_id, true):
		net.send_host("duel_in", {"op": "veto", "session": cup.session, "arena": map_id})


func _bracket(data: Dictionary) -> void:
	if not _cup.valid(data, cup) or data.session < _session:
		return
	if state in ["draft", "reveal", "build", "play", "leaving"]:
		if data.phase not in ["paused", "result", "complete"] or data.session != _session:
			return
		_clear_court()
	cup = data
	state = "result" if data.phase == "complete" else "queued"
	_deadline = 0
	if is_instance_valid(view):
		view.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not is_instance_valid(_theme):
			_theme = ThemePlayer.make(self, true)
	_cup.present(self, cup)


func _cancel() -> void:
	if state == "queued":
		_send_guest({"op": "cancel"})


func pick(school: String) -> void:
	if state == "draft" and _choice.is_empty() and school in Rules.allowed([]):
		_choice = school
		_send_guest({"op": "pick", "school": school})


func forfeit() -> void:
	if _private_room():
		_leave()
		return
	if state in ["draft", "reveal", "build", "play"]:
		state = "leaving"
		waiting = true
		_send_guest({"op": "forfeit"})
		_deadline = Time.get_ticks_msec() + WAIT_MS


func _leave() -> void:
	close()
	if _options.get("embedded", false):
		departed.emit()
	else:
		get_tree().quit()


func _clear_court() -> void:
	Server.loading(net, 1, false)
	_connection += 1
	if is_instance_valid(_picker):
		_picker.queue_free()
	_picker = null
	if is_instance_valid(m):
		m.process_mode = Node.PROCESS_MODE_DISABLED
		m.queue_free()
		m = null
	commands = null
	world = null
	pose = null
	_ready_round = 0
	_parts = Frames.new()
	_seq = 0
	_first = true
	_opening = false
	waiting = true
	_deadline = 0
	Input.use_accumulated_input = _old_accumulated
	if is_instance_valid(view):
		view.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _fail(reason: String) -> void:
	if closed:
		return
	_cup.hide()
	_clear_court()
	state = "error"
	close()
	var label := reason if reason in ["Profile already connected", "Connection lost", "Server busy", "Result could not be saved"] else "Server unavailable"
	if is_instance_valid(view):
		view.show_status(label)
	print("LEAGUE ", label)
	failed.emit(label)


func _disconnected() -> void:
	_fail("Connection lost")


## The lobby and results both feed the same ledger view. Refuse
## mismatched trial profiles and incomplete ranking snapshots before
## updating the active account or invoking any typed UI helpers.
func _valid_profile(p: Variant) -> bool:
	if not p is Dictionary or not is_same(p.get("evaluate_maps", false), evaluate_maps):
		return false
	if not p.get("eligible") is bool or not p.get("lesson") is bool or not p.get("games") is int or not p.get("wins") is int:
		return false
	if p.games < 0 or p.wins < 0 or p.wins > p.games or not p.get("season") is String:
		return false
	if p.has("weekend") and (evaluate_maps or not preload("res://scripts/duel/league/cup_weekend.gd").valid_award(p.weekend)):
		return false
	if (doubles and not p.has("doubles")) or (p.has("doubles") and not p.doubles is Dictionary):
		return false
	for row: Dictionary in [p, p.get("doubles", p)]:
		if not row.get("placements") is int or row.placements < 0 or row.placements > Store.PLACEMENTS:
			return false
		if not row.get("rating") is float or not is_finite(row.rating) or row.get("rank") not in Store.RANKS:
			return false
	return true


func _message(kind: String, data: Variant, sender: int) -> void:
	if closed or sender != 1 or kind != "duel_out" or not data is Dictionary or not data.get("op") is String:
		return
	if state == "review" and data.op != "error":
		return
	if not _cup.room.is_empty() and data.op in ["hall", "lobby", "friends", "queued", "standings", "result"]:
		return
	match data.op:
		"cup_hall":
			if evaluate_maps:
				_fail("Server unavailable")
				return
			if state != "connecting":
				return
			var hello := _cup.hello(data, _options)
			if hello.is_empty():
				_fail("Server unavailable")
				return
			state = "joining"
			hello.look = _look()
			_send_guest(hello)
		"cup_ticket":
			if state != "joining" or not _cup.register(data):
				_fail("Server unavailable")
		"cup":
			_bracket(data)
		"hall":
			var shared: Variant = data.get("coop", false)
			if not is_same(data.get("evaluate_maps", false), evaluate_maps) or (evaluate_maps and (shared == true or not is_same(data.get("players"), 2))) \
					or data.get("v") != Arenas.VERSION or not Arenas.valid_room(data.get("players"), data.get("teams", false), data.get("open_arena", false), shared) \
					or data.players < 2 or (shared and (not data.get("difficulty") is int or data.difficulty not in [1, 2, 3])):
				_fail("Server unavailable")
				return
			if state == "connecting" and (data.players > 2 or shared):
				players = data.players
				teams = data.get("teams", false)
				open_arena = data.get("open_arena", false)
				coop = shared
				if coop:
					difficulty = data.difficulty
				party = not coop
				full_magic = is_same(data.get("full_magic"), true)
				if full_magic and (coop or open_arena or players > 4):
					_fail("Server unavailable")
					return
				state = "joining"
				_send_guest({"op": "identity", "v": Arenas.VERSION, "players": players, "teams": teams, "open_arena": open_arena,
					"coop": coop, "difficulty": difficulty, "handle": "", "look": _look(),
					"wand": preload("res://scripts/duel/wand_parts.gd").saved(Save)})
			elif state == "connecting" and Store.valid_id(data.get("server_id")):
				_save_key = ("arena_eval_" if evaluate_maps else "league_server_") + data.server_id
				_send_guest({"op": "identity", "v": Arenas.VERSION, "evaluate_maps": evaluate_maps, "handle": str(Save.get_value(_save_key, "")),
					"lesson": Save.get_value("first_lesson_done", false) == true, "look": _look()})
		"error":
			_fail(str(data.get("reason", "")))
		"lobby":
			if state not in ["connecting", "joining", "queued"] or _private_room() or _save_key.is_empty() \
					or not Store.valid_id(data.get("handle")) or not _valid_profile(data.get("profile")):
				return
			_deadline = 0
			if data.handle != Save.get_value(_save_key, ""):
				Save.set_value(_save_key, data.handle)
			players = 2
			teams = false
			doubles = false
			state = "lobby"
			profile = data.profile
			if is_instance_valid(view):
				view.show_lobby(profile)
		"friends":
			if not _private_room() or state not in ["joining", "queued"] or not data.get("joined") is int or data.joined < 1 or data.joined > players:
				return
			if not _same_mode(data) or data.get("arena") not in (Arenas.CASUAL if coop else Arenas.GROUP) \
					or ((teams or open_arena or coop) and (not data.get("seat") is int or data.seat < 0 or data.seat >= data.joined)):
				_fail("Server unavailable")
				return
			_waiting_seat = data.seat if teams or open_arena or coop else -1
			arena = data.arena
			_deadline = 0
			state = "queued"
			if is_instance_valid(view):
				if coop:
					view.show_coop(data.joined, players, arena, _waiting_seat, difficulty)
				else:
					view.show_friends(data.joined, players, arena, teams, _waiting_seat, open_arena)
		"queued":
			if _private_room() or data.get("party") != party or data.get("ranked") != ranked or not is_same(data.get("doubles", false), doubles):
				return
			if state not in ["joining", "queued"] or not data.get("ranked") is bool or not data.get("position") is int:
				return
			state = "queued"
			ranked = data.ranked
			if is_instance_valid(view):
				view.show_queue(ranked, data.position, int(profile.games), party, doubles)
		"draft":
			if state != "queued" or data.get("party") != party or data.get("ranked") != ranked or not data.get("session") is int \
					or data.session <= _session or not data.get("seat") is int or data.seat < 0 or data.seat >= players:
				return
			if not _same_mode(data) or not Arenas.valid(data.get("arena"), ranked and not evaluate_maps) or (_private_room() and data.arena != arena) \
					or (not party and data.arena not in Arenas.CASUAL) \
					or (doubles and data.arena not in Arenas.ranked_pool(true, evaluate_maps)) \
					or ((_private_room() and (teams or open_arena or coop)) and data.seat != _waiting_seat):
				_fail("Server unavailable")
				return
			if not _cup.room.is_empty():
				if not _cup.duel(data, cup):
					return
				_cup.hide()
			elif data.has("cup"):
				return
			arena = data.arena
			Server.loading(net, 1, true)
			_session = data.session
			state = "draft"
			local_seat = data.seat
			_choice = ""
			bans = []
			if party or coop or doubles:
				state = "reveal"
				# Keep the final teams visible for the reveal beat. Otherwise
				# the last player can miss the team screen entirely.
				if coop and is_instance_valid(view):
					view.show_coop(players, players, arena, local_seat, difficulty)
				elif (teams or open_arena) and is_instance_valid(view):
					view.show_friends(players, players, arena, teams, local_seat, open_arena, doubles)
				else:
					_status_text("Preparing the arena")
				if is_instance_valid(_theme):
					_theme.fade_out(1.0)
			elif is_instance_valid(view):
				view.hide()
				_picker = load("res://scripts/duel/draft_view.gd").open(self, local_seat, arena, false, ranked)
				_picker.chosen.connect(pick)
		_:
			if data.get("session") != _session or state not in ["draft", "reveal", "build", "play", "leaving"]:
				return
			_match_packet(data)


func _match_packet(data: Dictionary) -> void:
	match data.op:
		"reveal":
			if state == "draft" and Rules.valid(data.get("bans")) and data.bans[local_seat] == _choice:
				state = "reveal"
				bans = data.bans
				if is_instance_valid(_picker):
					_picker.show_result(bans)
					_theme.fade_out(2.5)
		"build":
			if not _cup.room.is_empty() and (not is_same(data.get("cup"), true) or not is_same(data.get("best_of"), _cup.best_of)):
				return
			if state in ["reveal", "play"] and not _opening and data.get("bans") == bans and (bans.is_empty() if party or coop or doubles else Rules.valid(bans)):
				if not _same_mode(data) or (coop and (state != "reveal" or not is_same(data.get("round"), 1))):
					_fail("Server unavailable")
					return
				if is_instance_valid(_picker):
					_picker.queue_free()
					_picker = null
				_wands.clear()
				var codes: Variant = data.get("wands")
				if _private_room() and codes is Array and codes.size() == players:
					for code: Variant in codes:
						_wands.append(preload("res://scripts/duel/wand_parts.gd").clean(code))
				Server.loading(net, 1, true)
				state = "build"
				_guest_round(data)
		"ping":
			if data.get("token") is int:
				net.send_host("duel_in", {"op": "pong", "session": _session, "token": data.token}, false)
		"standings":
			if not _private_room() or not _same_mode(data) or not data.get("winner") is int or data.winner < -2 or data.winner >= players \
					or not data.get("score") is Array or data.score.size() != players:
				return
			# A double-point finish may overshoot the open arena goal by one.
			var top := Tuning.i("open.score_target") + 1 if open_arena else 3
			if coop:
				top = Arenas.COOP_WAVES
				if data.winner > 0 or (data.winner == 0) != (data.score[0] == top):
					return
			for points: Variant in data.score:
				if not points is int or points < 0 or points > top or (coop and points != data.score[0]):
					return
			if teams:
				if data.winner >= 0 and data.winner != RoundRules.team_leader(data.winner, players):
					return
				for s in players:
					if data.score[s] != data.score[RoundRules.team_leader(s, players)]:
						return
			last_result = data
			_clear_court()
			state = "result"
			if is_instance_valid(view):
				if not is_instance_valid(_theme):
					_theme = ThemePlayer.make(self, true)
				if coop:
					view.show_coop_result(data.winner == 0, data.score[0], difficulty, data.winner == -2)
					return
				var reason := "Match cancelled" if data.winner == -2 else ""
				if teams and data.winner >= 0 and is_same(data.get("forfeit"), true):
					reason = "Opponent left"
				view.show_standings(data.score, local_seat, data.winner, reason, teams, open_arena)
		"result":
			if _private_room() or not is_same(data.get("party"), party) or not _valid_profile(data.get("profile")) \
					or not data.get("score") is Array or data.score.size() != 2 or not data.get("reason") is String \
					or not data.get("won") is int or data.won not in [-2, -1, 0, 1] or not is_same(data.get("ranked"), ranked) \
					or not is_same(data.get("doubles", false), doubles) or not data.get("delta") is float or not is_finite(data.delta):
				return
			for points: Variant in data.score:
				if not points is int or points < 0 or points > 3:
					return
			rank_scrolls = []
			if state == "play" and ranked and data.won != -2 and data.reason in ["", "Opponent left"] \
					and not party and not evaluate_maps and not _options.get("probe", false) and _cup.room.is_empty():
				rank_scrolls = preload("res://scripts/ordan/book/ink_scrolls.gd").promote(profile, data.profile, doubles)
			last_result = data
			profile = data.profile
			if _reviewable(data) and m.show_review(_leave_review.bind(_session)):
				state = "review"
				waiting = true
				_deadline = 0
				Input.use_accumulated_input = _old_accumulated
				view.hide()
				return
			_show_result()
		"state", "part", "world", "journal", "hud", "ice":
			if state in ["play", "build"]:
				super._message("duel_out", data, 1)


## Only a regular two-seat queue with a local results screen records.
func _record_duel() -> bool:
	return is_instance_valid(view) and players == 2 and not ranked and not party and not teams and not doubles \
		and not coop and not open_arena and not evaluate_maps and _cup.room.is_empty() and not _options.get("probe", false)


## The reliable final pose precedes the saved result. The latter is
## seat-relative, while round history and the pose are in host order.
## Any discrepancy skips the film, never the ordinary league result.
func _reviewable(data: Dictionary) -> bool:
	if state != "play" or not _record_duel() or not is_instance_valid(m) or m.phase != "match_over" \
			or data.reason != "" or data.won == -2 or m.rounds.size() != m.round_i or local_seat not in [0, 1]:
		return false
	var points := [0, 0]
	for bout: Dictionary in m.rounds:
		var seat: Variant = bout.get("winner_slot")
		if not seat is int or seat not in [-1, 0, 1] or bout.get("cause") == "forfeit":
			return false
		if seat >= 0:
			points[seat] += 1
	var winner := DuelMatch.match_result(points, m.round_i, m.rounds_to_win(), m.max_rounds())
	return winner != -2 and m.winner == winner and m.score == points \
		and data.score == [points[local_seat], points[1 - local_seat]] and data.won == (-1 if winner < 0 else int(winner == local_seat))


func _leave_review(session: int) -> void:
	# Deferred by the replay controls. A disconnect may already have
	# disposed of this court or returned the embedded client to the hall.
	if not closed and not is_queued_for_deletion() and state == "review" and session == _session:
		_show_result()


func _show_result() -> void:
	_clear_court()
	state = "result"
	if is_instance_valid(view):
		if is_instance_valid(_theme):
			_theme.stop()
			_theme.queue_free()
		_theme = ThemePlayer.make(self, true)
		view.show_result(profile, last_result.won, last_result.score, last_result.delta, ranked, last_result.reason, party, doubles, rank_scrolls.size())


func _start() -> void:
	if is_instance_valid(_theme):
		_theme.stop()
		_theme.queue_free()
		_theme = null
	var opts := {"party": party, "teams": teams, "players": players, "arena": arena, "mode": "net", "seed": _options.seed, "ranked": ranked, "evaluate_maps": evaluate_maps, "full_magic": full_magic, "replica": true,
		"open_arena": open_arena, "room_looks": _room_looks, "wands": _wands.duplicate(), "doubles": doubles, "local_slot": local_seat, "coop": coop, "difficulty": difficulty,
		"public": not _private_room()}     # (as the server has it: LeagueServer._start)
	if coop:
		opts.merge({"foe": "coop", "probe": _options.get("probe", false)})
	else:
		opts.merge({"foe": "dummy", "peer_name": _names[(local_seat + 1) % players], "bans": bans})
	if _options.get("probe", false) and not coop:
		opts.merge({"probe": true, "clear_lane": true, "round_s": 18.0, "final_test_at_s": 14.0, "between_s": 0.5})
	if not _cup.room.is_empty():
		opts.merge({"cup": true, "rounds_to_win": (_cup.best_of + 1) >> 1, "max_rounds": _cup.best_of,
			"cup_score": _cup.bank.duplicate(), "cup_offset": _cup.offset})
	opts.full_replay = _record_duel()
	m = DuelMatch.start(self, opts)


func _resume() -> void:
	Server.loading(net, 1, false)
	state = "play"
	super._resume()


func _input(event: InputEvent) -> void:
	if closed or state not in ["play", "draft", "reveal"]:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE \
			and (state != "play" or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		forfeit()
		get_viewport().set_input_as_handled()
		return
	if state == "play":
		super._input(event)
