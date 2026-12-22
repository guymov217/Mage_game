extends "res://tests/duel_a_kit.gd"
const Queue = preload("res://scripts/duel/league/match_queue.gd")
const Kit = preload("res://tests/duel_c_kit.gd")
const Server = preload("res://scripts/duel/league/league_server.gd")
const Client = preload("res://scripts/duel/league/league_client.gd")


func _profile(games: int, rating := 1500.0) -> Dictionary:
	return {"games": games, "rating": rating, "eligible": games >= 10}


func test_protection_checks_games_not_wins_and_cannot_block_other_pairs() -> void:
	var line := Queue.new()
	t.check(line.add(2, false, _profile(9)), "tenth duel protected")
	t.check(not line.add(2, false, _profile(10)), "no duplicate entries")
	t.check(not line.add(4, true, _profile(9)), "ranked gate")
	line.add(3, false, _profile(10))
	t.check(line.take().is_empty(), "veteran not matched to newcomer")
	line.add(4, false, _profile(200))
	t.eq(line.position(4), 2, "position within actual pool")
	t.eq(line.take(), [3, 4, false, false], "compatible veterans play")
	line.add(5, false, _profile(0))
	t.eq(line.take(), [2, 5, false, false], "oldest newcomer stays first")
	t.eq(line.position(2), 0, "removed after assignment")


func test_ranked_separate_by_device_nearest_rating_for_oldest() -> void:
	var line := Queue.new()
	line.add(2, true, _profile(41))
	line.add(3, true, _profile(14), true)
	line.add(4, false, _profile(60))
	t.check(line.take().is_empty(), "no mixing")
	line.add(5, true, _profile(35, 1840.0))
	line.add(6, true, _profile(23, 1490.0))
	t.eq(line.take(), [2, 6, true, false], "closest to oldest rating")
	line.entries.erase(5)
	line.add(7, true, _profile(15), true)
	t.eq(line.take(), [3, 7, true, false], "controller pool kept separate")
	t.check(line.take().is_empty(), "cancelled player remains out")


func test_ranked_uses_per_seat_competitive_rules_after_rebuild() -> void:
	var m := Kit.start(self, {"mode": "net", "ranked": true, "dedicated": true, "bans": ["earth", "water"]})
	for r in [1, 2]:
		t.check(m.bot == null and m.networked and m.round_i == r, "independent authority")
		t.check(m.court.get_node("CastRecord").relay_only, "no headless journal")
		for s in 2:
			var cs: Caster = m.casters[s]
			t.check(cs.ctx.ranked and cs.read_opts().get("ranked", false), "ranked timing and recognition")
			t.check(not m.inputs[s].human and m.inputs[s].frame_clock and m.cams[s].frame_clock, "same seat clock")
			t.eq(cs.schools_banned, ["earth", "water"], "blind picks retained")
		if r == 1:
			await m._next_round()
	await Kit.close(self, m)
	var ordinary := Kit.start(self, {"mode": "net", "local_slot": 0, "replica": true})
	t.check(not ordinary.casters[0].ctx.ranked, "ordinary duel unaffected")
	t.check(ordinary.court.get_node_or_null("CastRecord") == null, "replica cannot log its own claims")
	await Kit.close(self, ordinary)


func test_pose_window_is_per_client_and_recovers_after_stall_or_loss() -> void:
	var server := Server.new()
	for i in range(1, 4):
		server._seq = i
		t.check(server._reserve(0, false, 50 * i), "initial window")
	server._seq = 4
	server._acknowledge(0, 999)
	t.check(not server._reserve(0, false, 200), "cannot acknowledge unsent poses")
	t.check(server._reserve(1, false, 200), "opponent continues")
	server._seq = 13
	t.check(server._reserve(0, false, 650), "timeout retransmits a fresh pose")
	server._acknowledge(0, 13)
	server._seq = 17
	t.check(server._reserve(0, false, 850), "missing ticks do not count as in-flight")
	t.eq(server._in_flight[0], [17], "cumulative receipt")
	server._seq = 18
	t.check(server._reserve(0, true, 851), "phase bypasses throttling")
	t.eq(server._in_flight[0], [18], "new phase clears stale window")
	server.free()


class Mailbox extends RefCounted:
	var inbox := []
	func send_to(peer: int, kind: String, data: Dictionary, _reliable := true) -> void:
		inbox.append([peer, kind, data.duplicate(true)])


class GuestMail extends RefCounted:
	var ping_ms := 0.0
	var requests := []
	func send_host(_kind: String, data: Dictionary, _reliable := true) -> void:
		requests.append(data.op)


func test_only_regular_two_seat_league_clients_record() -> void:
	var client := Client.new()
	t.check(not client._record_duel(), "a client without a results surface has no archive")
	client.view = CanvasLayer.new()
	t.check(client._record_duel(), "ordinary duel with a local results screen")
	for key in ["ranked", "party", "teams", "doubles", "coop", "open_arena", "evaluate_maps"]:
		client.set(key, true)
		t.check(not client._record_duel(), "%s is outside the local league archive" % key)
		client.set(key, false)
	client.players = 4
	t.check(not client._record_duel(), "two seats only")
	client.players = 2
	client._cup.room = "cup"
	t.check(not client._record_duel(), "cup results stay in the bracket")
	client._cup.room = ""
	client._options = {"probe": true}
	t.check(not client._record_duel(), "probes use the original return path")
	client.view.free()
	client.free()


func test_league_review_needs_the_saved_result_and_returns_once() -> void:
	var client := Client.new()
	add_child(client)
	var mail := GuestMail.new()
	client.net = mail
	client.view = Client.View.open(client)
	client.view.join_requested.connect(client.join)
	client._options = {"seed": 7}
	client._names = ["A", "B"]
	client._session = 5
	client._ready_round = 1
	client._old_accumulated = Input.use_accumulated_input
	client.local_seat = 1
	client.state = "build"
	client._start()
	var m := client.m
	m.opts.max_rounds = 1
	m.opts.headless = true
	client.commands = Client.Commands.new()
	client.pose = Client.Pose.new()
	client.pose.freeze(m, 1)
	# Two accepted poses then a reliable terminal pose. Host seat B wins.
	var frame: Dictionary = client.pose.capture(m, 1)
	var packet := {"op": "state", "session": 5, "round": 1, "frame": frame}
	for i in 2:
		frame.merge({"seq": i + 1, "phase": "fight", "clock": 0.1 * i}, true)
		client._message("duel_out", packet, 1)
	frame.merge({"seq": 3, "phase": "match_over", "winner": 1, "score": [0, 1],
		"last": {"round": 1, "winner_slot": 1, "loser_slot": 0, "cause": "ko", "score": [0, 1]}}, true)
	client._message("duel_out", packet, 1)
	t.check(client.state == "play" and m.phase == "match_over" and not m.has_node("DuelReview"), "wait for the ledger")
	t.check(m.archive != null and m.archive.complete(1), "only received poses were needed")
	var verdict := {"op": "result", "session": 5, "ranked": false, "party": false, "reason": "", "delta": 0.0,
		"score": [1, 0], "won": 1, "profile": {"lesson": true, "eligible": false, "games": 1, "wins": 1,
		"season": "test", "placements": 0, "rating": 1500.0, "rank": "Initiate"}}
	# Allow only the finished court to display the ordinary controls headless.
	m.opts.headless = false
	client._message("duel_out", verdict, 2)
	for bad: Dictionary in [{"session": 4}, {"profile": {}}, {"ranked": true}]:
		client._message("duel_out", verdict.merged(bad, true), 1)
	t.check(client.last_result.is_empty() and not m.has_node("DuelReview"), "old or invalid results cannot unlock a film")
	for bad: Dictionary in [{"won": -2}, {"reason": "Opponent left"}, {"score": [0, 1]}, {"won": 0}]:
		t.check(not client._reviewable(verdict.merged(bad, true)), "skip a cancelled, abandoned or conflicting verdict")
	client._message("duel_out", verdict, 1)
	var review: Variant = m.get_node_or_null("DuelReview/Review")
	if t.check(client.state == "review" and is_instance_valid(review), "saved seat-relative win opens the picker"):
		t.check(client.waiting and not client.view.visible and review._local == 1, "queue hidden and commands suspended")
		review._act("play")
		client.join(false)
		client.forfeit()
		client._leave_review(4)
		client._message("duel_out", verdict.merged({"won": 0}, true), 1)
		frame.seq = 4
		client._message("duel_out", packet, 1)
		client._physics_process(1.0)
		t.check(client.state == "review" and client._seq == 3 and client.last_result.won == 1, "late packets have no effect")
		review._act("back")
		review._act("enter")
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(client.state == "result" and client.view.visible and client.view.state == "result", "ordinary league result restored")
		t.check(client.m == null and not is_instance_valid(m) and client.profile.games == 1 and mail.requests.is_empty(), "released once without traffic")
		client.view._join(false)
		client._leave_review(5)
		t.check(client.state == "joining" and mail.requests == ["join"], "only an explicit rematch requeues")
	client.net = null
	client.queue_free()
	await Kit.steps(self, 3)


func test_authority_ignores_claims_and_only_reveals_a_complete_pair() -> void:
	var server := Server.new()
	var mail := Mailbox.new()
	server.net = mail
	var path := "user://league_tests/wire_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	t.check(server.store.open(path), "isolated ledger")
	for peer in [2, 3, 4]:
		server._joined(peer, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "lesson": true, "handle": "",
			"wins": 120, "rating": 4000, "eligible": true}, peer)
		var p: Dictionary = mail.inbox.back()[2].profile
		t.check(p.wins == 0 and p.games == 0 and not p.eligible and p.rating == 1500.0, "server profile only")
		server._message("duel_in", {"op": "join", "ranked": true}, peer)
		t.check(not server.line.entries.has(peer), "ineligible player received no place")
		t.eq(server.line.entries.size(), peer - 2, "previous casual entries unchanged")
		for other: int in server.line.entries:
			t.check(not server.line.entries[other].ranked, "cannot unlock ranked on the wire")
		server._message("duel_in", {"op": "join", "ranked": false}, peer)
	var token: String = server.profiles[2].handle
	server._joined(5, {})
	server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": token}, 5)
	t.check(not server.profiles.has(5) and mail.inbox.back()[2].reason == "Profile already connected", "no shared seat")
	server._pair()
	t.eq(server.seats, [2, 3], "first two")
	t.eq(server.line.position(4), 1, "third guest stays queued")
	mail.inbox.clear()
	for source in [2, 4]:
		server._message("duel_in", {"op": "pick", "session": 1, "school": "earth"}, source)
	server._message("duel_in", {"op": "pick", "session": 7, "school": "fire"}, 3)
	server._message("duel_in", {"op": "result", "session": 1, "winner": 0}, 2)
	t.check(mail.inbox.is_empty() and server.state == "draft", "no leak or client verdict")
	server._message("duel_in", {"op": "pick", "session": 1, "school": "water"}, 3)
	t.eq(mail.inbox.size(), 2, "each player receives one reveal")
	for packet: Array in mail.inbox:
		t.check(packet[0] in [2, 3] and packet[2].bans == ["earth", "water"] and not packet[2].has("handle"), "private reveal")
	server._left(3)
	t.check(server.store.profile(token).games == 0 and mail.inbox.back()[2].won == -2, "disconnect before combat is void")
	server._left(4)
	t.check(server.line.entries.is_empty(), "dropped waiting entry removed")
	server.net = null
	server.free()
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func test_friends_room_reserves_departed_seats_and_can_start_again() -> void:
	var server := Server.new()
	var mail := Mailbox.new()
	server.net = mail
	server.players = 4
	server._probe = true
	add_child(server)
	server.set_physics_process(false)
	for peer in range(2, 7):
		server._joined(peer, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": ""}, peer)
	t.eq(server.line.entries.keys(), [2, 3, 4, 5], "the fifth client cannot enter")
	t.eq(mail.inbox.back()[2].reason, "Server busy", "clear capacity response")
	server._pair()
	server._start()
	var m := server.m
	for peer in server.seats:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 1, "layout": server._layout}, peer)
	t.eq(server.state, "play", "all builds match")
	m._fight()
	server._left(3)
	t.check(m.is_out(1) and server.state == "play" and not m.decided, "three remain")
	m.court.rules._out(m.wizard(0), "ko")
	m.court.rules._out(m.wizard(2), "ko")
	await Kit.steps(self, 3)
	t.eq(m.score, [0, 0, 0, 1], "only survivor scores")
	await m._next_round()
	t.check(m.is_out(1) and server._ready_seats.has(1), "departed seat cannot stall the next bow")
	for peer in [2, 4, 5]:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 2, "layout": server._layout}, peer)
	t.eq(server.state, "play", "remaining seats resume")
	server._left(5)
	server._left(4)
	t.check(server.state == "closing" and mail.inbox.back()[2].winner == -2, "cancel if fewer than two friends remain")
	await Kit.steps(self, 3)
	server._physics_process(0.0)
	server._message("duel_in", {"op": "join", "party": true, "ranked": false}, 2)
	for peer in [7, 8, 9]:
		server._joined(peer, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": ""}, peer)
	server._pair()
	t.check(server._session == 2 and server.seats == [2, 7, 8, 9] and server._gone.is_empty(), "new friends can replace leavers between games")
	t.check(server.store.server_id.is_empty(), "no ledger")
	server.net = null
	server.queue_free()
	await Kit.steps(self, 3)


func _team_guest(server: Server, peer: int) -> void:
	server._joined(peer, {})
	server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": "", "teams": true,
		"players": server.players, "seat": 0}, peer)


func test_open_room_negotiates_eight_seats_and_discards_pre_respawn_input() -> void:
	for n in range(2, 10):
		t.eq(Server.Arenas.valid_room(n, false, true), n >= 4 and n <= 8, "open room capacity")
		t.check(not Server.Arenas.valid_room(n, true, true), "no open teams")
	t.check(not Server.Arenas.valid_room(8, false, 1), "explicit boolean mode")
	var server := Server.new()
	var mail := Mailbox.new()
	server.net = mail
	server.players = 8
	server.open_arena = true
	server._probe = true
	add_child(server)
	server.set_physics_process(false)
	server._joined(12, {})
	t.check(mail.inbox.back()[2].open_arena, "open mode announced")
	server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": "", "players": 8}, 12)
	t.check(server.profiles.is_empty(), "old client cannot join open play")
	for peer in range(2, 10):
		server._joined(peer, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": "",
			"players": 8, "open_arena": true}, peer)
	server._pair()
	t.eq(server.seats, range(2, 10), "one connection per wizard")
	server._start()
	for peer in server.seats:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 1, "layout": server._layout}, peer)
	var m := server.m
	m._fight()
	m.credit(0, 7)
	m.wizard(0).f.die("heart")
	await Kit.steps(self, 4)
	t.check(m.is_out(0) and m.return_at[0] > m.clock and m.score[7] == 1, "H earned one point")
	m.clock = m.return_at[0] - 0.01
	await Kit.steps(self, 4)
	t.check(m.life[0] == 1 and server._life_changed, "new life forces a reliable snapshot")
	server._physics_process(0.0)
	var last: Dictionary = mail.inbox.back()[2]
	t.check(last.op == "state" and last.frame.fighters[0].life == 1, "all seats informed of the return")
	var packet := {"op": "input", "session": 1, "life": 0, "body": {"round": 1, "seq": 1,
		"move": Vector2.RIGHT, "ops": PackedVector3Array()}}
	server._message("duel_in", packet, 2)
	t.eq(m.inputs[0].move_axis, Vector2.ZERO, "reject delayed movement")
	packet.life = 1
	server._message("duel_in", packet, 2)
	t.eq(m.inputs[0].move_axis, Vector2.RIGHT, "accept the new input sequence")
	m.court.rules._out(m.wizard(3), "ko")
	server._left(5)
	t.check(m.is_out(3) and m.return_at[3] == 0.0 and server.state == "play", "no return after leaving")
	server.net = null
	server.queue_free()
	await Kit.steps(self, 3)


func test_six_seat_lobby_needs_explicit_trios_and_every_member_to_forfeit() -> void:
	var server := Server.new()
	t.check(not server.open_server({"players": 6}), "six seats cannot start an ordinary friends room")
	t.check(not server.open_server({"players": 5, "teams": true}), "no uneven trios")
	var mail := Mailbox.new()
	server.net = mail
	server.players = 6
	server.teams = true
	server._probe = true
	add_child(server)
	server.set_physics_process(false)
	server._joined(8, {})
	server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": "", "teams": true}, 8)
	t.check(server.profiles.is_empty() and mail.inbox.back()[2].op == "error", "pairs-only guest rejected before seating")
	for peer in [2, 3, 4, 5, 6]:
		_team_guest(server, peer)
	server._pair()
	t.check(server.state == "idle" and server.seats.is_empty(), "wait for the last player")
	_team_guest(server, 7)
	server._pair()
	t.eq(server.seats, [2, 3, 4, 5, 6, 7], "lobby seats ABC versus DEF")
	server._start()
	var m := server.m
	t.eq(mail.inbox.back()[2].names.back(), "Wizard F", "last player has a name")
	for peer in server.seats:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 1, "layout": server._layout}, peer)
	m._fight()
	for peer in [2, 3, 6, 7]:
		server._left(peer)
	t.check(server.state == "play" and server._gone.size() == 4, "C and D can keep fighting")
	t.check(not m.is_out(2) and not m.is_out(3), "one survivor on each side")
	server._left(4)
	var result: Dictionary = mail.inbox.back()[2]
	t.check(server.state == "closing" and result.forfeit and result.winner == 3, "last ABC departure awards DEF")
	t.eq(result.score, [0, 0, 0, 0, 0, 0], "no round fabricated")
	server.net = null
	server.queue_free()
	await Kit.steps(self, 3)


func test_trio_standings_reject_nonleaders_and_mismatched_scores() -> void:
	var client := preload("res://scripts/duel/league/league_client.gd").new()
	client.players = 6
	client.teams = true
	client._old_accumulated = Input.use_accumulated_input
	var packet := {"op": "standings", "teams": true, "winner": 2, "score": [0, 0, 0, 2, 2, 2]}
	client._match_packet(packet)
	t.check(client.last_result.is_empty(), "old CD leader cannot win ABC versus DEF")
	packet.winner = 3
	packet.score[5] = 1
	client._match_packet(packet)
	t.check(client.last_result.is_empty(), "every winning seat must agree")
	packet.score[5] = 2
	client._match_packet(packet)
	t.check(client.state == "result" and client.last_result.winner == 3, "valid DEF win accepted")
	client.free()


func test_team_lobby_requires_four_compatible_clients_and_reseats_before_lock() -> void:
	var server := Server.new()
	t.check(not server.open_server({"players": 3, "teams": true}), "no uneven teams")
	t.check(not server.open_server({"players": 2, "teams": true}), "teams cannot alter ranked matchmaking")
	var mail := Mailbox.new()
	server.net = mail
	server.players = 4
	server.teams = true
	server._joined(9, {})
	t.check(mail.inbox.back()[2].teams, "team mode announced on connection")
	server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": ""}, 9)
	t.check(server.profiles.is_empty() and mail.inbox.back()[2].op == "error", "incompatible client never occupies a seat")
	for peer in [6, 3, 8]:
		_team_guest(server, peer)
	t.eq(mail.inbox.back()[2].seat, 2, "third arrival sees team CD")
	server._left(3)
	t.check(mail.inbox.back()[0] == 8 and mail.inbox.back()[2].seat == 1, "remaining guests see updated positions")
	_team_guest(server, 4)
	_team_guest(server, 7)
	server._pair()
	t.eq(server.seats, [6, 8, 4, 7], "server seats by actual arrival, ignoring client seat claims")
	t.check(server.state == "reveal" and not server.ranked and mail.inbox.back()[2].teams, "private match skips draft")
	server._left(8)
	t.check(mail.inbox.back()[2].winner == -2 and mail.inbox.back()[2].teams, "incomplete team before combat cancels")
	server.net = null
	server.free()


func test_team_disconnect_reserves_one_seat_then_forfeits_without_inventing_rounds() -> void:
	var server := Server.new()
	var mail := Mailbox.new()
	server.net = mail
	server.players = 4
	server.teams = true
	server._probe = true
	add_child(server)
	server.set_physics_process(false)
	for peer in [3, 4, 5, 6]:
		_team_guest(server, peer)
	server._pair()
	server._start()
	var m := server.m
	for peer in server.seats:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 1, "layout": server._layout}, peer)
	m._fight()
	server._left(5)
	server._left(5)
	t.check(m.is_out(2) and not m.is_out(3) and server.state == "play", "single departure still lets D play")
	m.court.rules._out(m.wizard(0), "ko")
	m.court.rules._out(m.wizard(1), "ko")
	await Kit.steps(self, 3)
	t.eq(m.score, [0, 0, 1, 1], "D won alone")
	await m._next_round()
	t.check(m.is_out(2) and server._ready_seats.has(2), "departed slot remains out through rebuild")
	for peer in [3, 6]:
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "lake", "round": 2, "layout": server._layout}, peer)
	server._deadline = -1
	server._physics_process(0.0)
	t.check(server.state == "play" and m.is_out(1) and not server.profiles.has(4), "one stalled teammate cannot erase round one")
	server._left(6)
	var result: Dictionary = mail.inbox.back()[2]
	t.check(server.state == "closing" and result.teams and result.forfeit and result.winner == 0, "CD abandoned after combat, AB win")
	t.eq(result.score, [0, 0, 1, 1], "forfeit does not rewrite the completed round")
	t.check(server.store.server_id.is_empty(), "no team lobby ledger")
	server.net = null
	server.queue_free()
	await Kit.steps(self, 3)
