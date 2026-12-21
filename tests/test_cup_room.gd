extends Node
## Drive the real referee and guest with captured packets and a synthetic
## clock. The separate LAN probe covers transport, bots and authority play.
const Server := preload("res://scripts/duel/league/cup_server.gd")
const Guest := preload("res://scripts/duel/league/cup_guest.gd")
const View := preload("res://scripts/duel/league/cup_view.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const HOST := {"address": "127.0.0.1", "port": 27643}
var t


class Mailbox extends RefCounted:
	var packets := {}

	func send_to(peer: int, _kind: String, data: Dictionary, _reliable := true) -> void:
		if not packets.has(peer):
			packets[peer] = {}
		packets[peer][data.op] = data.duplicate(true)


func _room(capacity := 8, people := 2) -> Server:
	var s := Server.new()
	s.net = Mailbox.new()
	s._probe = true # A bot consistently vetoes the library.
	s.state = "cup"
	s.arena = ""
	s._room_id = Server._token()
	s.draw.setup(capacity, people, 17)
	s._people.resize(people)
	s._people.fill(0)
	s._tokens.resize(people)
	s._tokens.fill("")
	for peer in range(10, 10 + people):
		s._joined(peer, {})
		s._message("duel_in", {"op": "cup_join", "room": s._room_id, "v": Server.PROTOCOL, "ticket": ""}, peer)
	return s


func _guest(s: Server, peer := 10) -> Guest:
	var guest := Guest.new()
	var mail: Dictionary = s.net.packets[peer]
	t.check(not guest.hello(mail.cup_hall, HOST).is_empty(), "recognised private room")
	t.check(guest.register(mail.cup_ticket), "received a seat")
	return guest


func test_only_the_assigned_guest_can_play_and_completed_scores_cannot_change() -> void:
	var s := _room()
	var guest := _guest(s)
	var watcher := _guest(s, 11)
	var start: Dictionary = s.net.packets[10].cup
	t.check(guest.valid(start, {}) and not watcher.valid(start, {}), "seat-bound bracket")
	t.check(not guest.register(s.net.packets[11].cup_ticket), "no second seat")
	for edit in [["room", "other"], ["points", 1], ["phase", "complete"], ["present", [false, true]], ["ms", -1]]:
		var bad := start.duplicate(true)
		bad[edit[0]] = edit[1]
		t.check(not guest.valid(bad, {}), "reject malformed " + edit[0])
	s._next_bout()
	var pick: Dictionary = s.net.packets[10].cup
	var spectator: Dictionary = s.net.packets[11].cup
	t.check(guest.valid(pick, start) and guest.eligible(pick) and not watcher.eligible(spectator), "players only")
	var veto := {"op": "veto", "arena": "library", "session": pick.session}
	s._message("duel_in", veto, 11)
	t.eq(s._veto[0], "", "spectator cannot pick")
	s._message("duel_in", veto, 10)
	var draft: Dictionary = s.net.packets[10].draft
	t.check(guest.duel(draft, pick) and not watcher.duel(draft, spectator), "guest sees own duel")
	t.eq(draft.arena, "courtyard", "respected the veto")
	t.check(not s.net.packets[11].has("draft"), "private draft")
	s._bank = [2, 0]
	s._record(0, "played")
	var settled: Dictionary = s.net.packets[10].cup
	t.check(guest.valid(settled, pick) and not guest.valid(pick, settled), "no rewind")
	var edited := settled.duplicate(true)
	edited.tree.bouts[0].score = [2, 1]
	t.check(guest.valid(edited, {}) and not guest.valid(edited, settled), "unchanged history")
	s.free()


func test_rejoining_reserves_the_seat_and_restores_the_score_after_one_lost_round() -> void:
	var s := _room()
	_guest(s)
	s._next_bout()
	s._message("duel_in", {"op": "veto", "arena": "library", "session": s._session}, 10)
	s.cup_phase = "play"
	s.m = Kit.start(self, {"mode": "net", "cup": true, "cup_score": [1, 0]})
	s.m.rounds.append({"winner_slot": 0})
	s._left(10)
	t.eq(s.cup_phase, "paused", "missing player pauses the match")
	await Kit.steps(self, 3)
	var due := s._round_due
	s._resume_cup(due - 1)
	t.eq(s._bank, [1, 0], "no early penalty")
	s._resume_cup(due)
	s._resume_cup(due + 1)
	t.eq(s._bank, [1, 1], "only one lost round at two minutes")
	s._joined(20, {})
	var hall: Dictionary = s.net.packets[20].cup_hall
	var other := Guest.new().hello(hall, {"address": "other", "port": HOST.port})
	t.eq(other.ticket, "", "tickets stay on the same host")
	s._message("duel_in", other, 20)
	t.check(not s.profiles.has(20), "late join cannot take a missing seat")
	s._joined(21, {})
	var back := Guest.new()
	var request := back.hello(hall, HOST)
	t.eq(request.ticket, s.net.packets[10].cup_ticket.ticket, "reused saved ticket")
	s._message("duel_in", request, 21)
	t.check(back.register(s.net.packets[21].cup_ticket), "ticket renewed")
	var paused: Dictionary = s.net.packets[21].cup
	t.check(back.valid(paused, {}), "guest sees the paused bracket")
	s._resume_cup(due + 2)
	var draft: Dictionary = s.net.packets[21].draft
	t.check(back.duel(draft, paused), "resumed draft on a fresh session")
	t.eq([draft.arena, back.bank, back.offset], ["courtyard", [1, 1], 2], "same arena and prior rounds")
	draft.session = paused.session
	t.check(not back.duel(draft, paused), "stale draft rejected")
	s.free()


func test_full_absence_forfeits_the_match_only_at_the_deadline() -> void:
	var s := _room()
	s._next_bout()
	var bot: int = s.draw.pair()[1]
	s._left(10)
	var deadline := s._timer
	s._resume_cup(deadline - 1)
	t.eq(s.draw.index, 0, "seat remains reserved")
	s._resume_cup(deadline)
	t.eq(s.draw.index, 1, "one bout consumed")
	t.eq([s.draw.bouts[0].winner, s.draw.bouts[0].reason], [bot, "absent"], "present opponent advances")
	s.free()


func test_bracket_shows_every_bout_and_only_one_map_ban_per_player() -> void:
	for capacity: int in [8, 16]:
		var s := _room(capacity, 2)
		var board: Variant = View.open(self)
		var bans := []
		board.veto_requested.connect(func(id: String) -> void: bans.append(id))
		s._next_bout()
		var frame: Dictionary = s.net.packets[10].cup
		board.show_cup(frame)
		t.eq(board._bounds.size(), capacity - 1, "all bouts including the final")
		t.check(board._interactive and board.page.has_node("Veto1"), "active player sees a choice")
		board.page.get_node("Veto1").pressed.emit()
		frame.ms -= 1000
		board.show_cup(frame)
		board._veto("courtyard")
		t.eq(bans, ["library"], "clock refresh cannot reopen a ban")
		board.show_cup(s.net.packets[11].cup)
		t.check(not board._interactive and not board.page.has_node("Veto0"), "spectator cannot ban")
		s._bank = [1, 0]
		s._stage("play")
		board.show_cup(s.net.packets[11].cup)
		t.eq(board.page.get_node("Seat0_0Score").text, "1", "spectator sees the score")
		board.queue_free()
		s.free()


func test_wins_and_permanent_title_are_credited_once_even_after_returning() -> void:
	var s := _room(8, 8)
	var guest := _guest(s)
	guest.view = View.open(self)
	var prior: Dictionary = s.net.packets[10].cup
	for i in 7:
		var goal := 3 if i == 6 else 2
		t.check(s.draw.record(s.draw.pair()[0], "played", "library", [goal, 1]), "settled bout")
		s._stage("result")
		var packet: Dictionary = s.net.packets[10].cup
		t.check(guest.valid(packet, prior), "verified result")
		guest.present(self, packet)
		prior = packet
	var receipt: Dictionary = Save.get_value("ordan_cup_awards", {})
	t.check(receipt.points == 3 and not receipt.champion, "win points before the title")
	s._stage("complete")
	var final: Dictionary = s.net.packets[10].cup
	t.check(guest.valid(final, prior), "verified final")
	guest.present(self, final)
	guest.present(self, final)
	var back := _guest(s)
	back.view = guest.view
	back.present(self, final)
	receipt = Save.get_value("ordan_cup_awards", {})
	t.check(receipt.points == 3 and receipt.champion, "one award for the winner")
	back.view.show_cup(final)
	t.eq(back.view.page.get_node("Distinction").text, Loc.t("Academy Champion"), "champion title")
	s.free()


func test_draw_at_two_all_forces_an_extra_final_round() -> void:
	var m := Kit.start(self, {"mode": "net", "cup": true, "cup_score": [2, 2], "rounds_to_win": 3, "max_rounds": 5})
	await Kit.fight(self, m)
	m.round_i = 5
	m._on_round_over(-1, -1, "draw")
	t.check(not m.decided and m.score == [2, 2], "a draw cannot award the cup")
	t.check(await Kit.wait_round(self, m, 6), "the final continues beyond five rounds")
	await Kit.fight(self, m)
	m._on_round_over(1, 0, "time")
	t.check(m.decided and m.winner == 1 and m.score == [2, 3], "first to three wins")
	await Kit.close(self, m)
