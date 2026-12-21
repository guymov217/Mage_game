extends Node
const Weekend := preload("res://scripts/duel/league/cup_weekend.gd")
const Store := preload("res://scripts/duel/league/league_store.gd")
const Draw := preload("res://scripts/duel/league/cup_draw.gd")
const SAT := 1798308000 # 26 Dec 2026 18:00 UTC
var t
const Server := preload("res://scripts/duel/league/cup_server.gd")
const Guest := preload("res://scripts/duel/league/cup_guest.gd")
const View := preload("res://scripts/duel/league/cup_view.gd")
const Host := {"address": "localhost", "port": 27643}


class Mailbox extends RefCounted:
	var packets := {}

	func send_to(peer: int, _kind: String, d: Dictionary, _reliable := true) -> void:
		if not packets.has(peer):
			packets[peer] = {}
		packets[peer][d.op] = d.duplicate(true)


func _room(practice := false) -> Server:
	var s := Server.new()
	s.net = Mailbox.new()
	s.state = "cup"
	s.arena = ""
	s.draw = _draw()
	s._people.resize(8)
	s._people.fill(0)
	s._tokens.resize(8)
	s._tokens.fill("")
	t.check(s._schedule(_store().ledger_path(), practice, SAT - 86400), "scheduled authority")
	return s


func _arrive(s: Server, peer: int, utc: int, handle := "") -> Guest:
	s._joined(peer, {})
	var guest := Guest.new()
	var request := guest.hello(s.net.packets[peer].cup_hall, Host)
	t.check(not request.is_empty(), "supported scheduled event")
	request.handle = handle
	s._pending.erase(peer)
	s._enroll(peer, request, utc)
	return guest


func _draw() -> Draw:
	var draw := Draw.new()
	draw.setup(8, 8, 1)
	return draw


func _store() -> Store:
	var store := Store.new()
	t.check(store.open("user://cup_trial_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()), "test ledger")
	return store


func test_one_weekly_cutoff_and_three_minutes_to_return() -> void:
	t.eq(Weekend.label(SAT), "2026-12-26 18:00 UTC", "Saturday evening")
	for now in [SAT - 604620, SAT - 400, SAT, SAT + 179]:
		t.eq(Weekend.fixture(now), SAT, "same fixture for all peers")
	t.eq(Weekend.fixture(SAT + 180), SAT + 7 * 86400, "next Saturday after check-in")
	var store := _store()
	var a := store.issue()
	var b := store.issue()
	var book := Weekend.new()
	t.check(book.open(store, _draw(), SAT - 5000), "open calendar")
	t.eq(book.reserve(a, SAT - 4000), 0, "sign up")
	t.eq(book.reserve(b, SAT - 10), 1, "second player")
	t.eq(book.reserve(a, SAT - 2), 0, "one seat per account")
	t.eq(book.reserve(store.issue(), SAT), -1, "no late registration")
	t.eq(book.reserve(a, SAT + 50), 0, "reserved seat can return")
	var present := [true, false, false, false, false, false, false, false]
	t.check(not book.check_in(present, SAT + 179), "give missing entrant full grace")
	t.check(book.check_in(present, SAT + 180), "forfeit at the deadline")
	t.check(not book.check_in(present, SAT + 190), "lock attendance")
	var back := Weekend.new()
	t.check(back.open(store, _draw(), SAT + 220), "recover incomplete draw")
	t.eq(back.checked, present, "absences survive reboot")
	t.eq(back.room, book.room, "same event")


func test_scheduled_rewards_survive_restarts_without_affecting_duel_rating() -> void:
	var store := _store()
	var before := []
	var book := Weekend.new()
	var draw := _draw()
	t.check(book.open(store, draw, SAT - 1000), "schedule")
	for i in 8:
		var handle := store.issue()
		before.append(store.profile(handle))
		t.eq(book.reserve(handle, SAT - 60), i, "book once")
	var players := book.registered.duplicate()
	var attendance := [true, true, true, true, true, true, true, true]
	t.check(not book.check_in(attendance, SAT - 1), "full bracket cannot start early")
	t.check(book.check_in(attendance, SAT), "start on time")
	for i in 7:
		var goal := 3 if i == 6 else 2
		t.check(draw.record(draw.pair()[0], "played", "library", [goal, 0]), "server scored a match")
		t.check(book.advance(draw) and not book.advance(draw), "credit the bout once")
		if i == 2:
			book = Weekend.new()
			draw = _draw()
			t.check(book.open(store, draw, SAT + 500), "resume bracket")
			t.eq(draw.index, 3, "completed matches stay completed")
	var next := Weekend.new()
	t.check(next.open(store, _draw(), SAT + 86400), "next registration")
	t.eq(next.registered, [], "seats reset")
	for i in 8:
		t.eq(store.profile(players[i]), before[i], "ordinary win and rating unchanged")
		var result := Weekend.profile_for(store, players[i])
		t.eq(result, {"points": draw.points(i), "champion": i == 0}, "authoritative points and title")
		next.reserve(players[i], SAT + 86500)
		t.eq(next.award(i), result, "account can see previous points")


func test_offline_bookings_countdown_check_in_and_locked_seats() -> void:
	var s := _room()
	var g := _arrive(s, 17, SAT - 86390)
	var first: Dictionary = s.net.packets[17]
	t.check(g.register(first.cup_ticket) and g.valid(first.cup, {}), "reserved entrant sees the weekend")
	t.check(first.cup.ms > 180000 and not str(first.cup).contains(first.cup_ticket.handle), "long wait without public identity")
	var board: Variant = View.open(self)
	board.show_cup(first.cup)
	t.check(board.page.get_node("Status").text.contains("18:00 UTC"), "published time is always UTC")
	t.eq(board.page.get_node("Timer").text.count(":"), 2, "long countdown shows hours")
	var spoof: Dictionary = first.cup.duplicate(true)
	spoof.weekend.start += 60
	t.check(not g.valid(spoof, {}), "schedule cannot drift in a new packet")
	spoof = first.cup.duplicate(true)
	spoof.weekend.award.points = -1
	t.check(not g.valid(spoof, {}), "invalid award rejected")
	s._left(17)
	_arrive(s, 18, SAT - 200)
	t.eq(s.profiles[18].id, 1, "empty registered seat cannot be stolen")
	_arrive(s, 19, SAT - 100, s.net.packets[18].cup_ticket.handle)
	t.check(not s.profiles.has(19), "no two seats for the same profile")
	s._week_tick(Time.get_ticks_msec(), SAT)
	t.check(s.net.packets[18].cup.weekend.check_in, "return window")
	_arrive(s, 20, SAT + 1)
	t.check(not s.profiles.has(20), "late stranger does not enter")
	s._joined(21, {})
	var back := Guest.new()
	var request := back.hello(s.net.packets[21].cup_hall, Host)
	t.eq(request.handle, first.cup_ticket.handle, "same league account recovers the booking")
	s._pending.erase(21)
	s._enroll(21, request, SAT + 179)
	t.check(back.register(s.net.packets[21].cup_ticket) and back.me == 0, "same original slot")
	s._week_tick(Time.get_ticks_msec(), SAT + 179)
	t.eq(s._weekend.checked.count(true), 2, "only two checked in")
	t.check(s.cup_phase in ["result", "veto"], "bracket starts when everyone has checked in")
	board.queue_free()
	s.free()


func test_no_rewards_for_walkovers_or_rehearsals_and_next_week_is_fresh() -> void:
	for practice in [false, true]:
		var s := _room(practice)
		var start := s._weekend.start
		t.eq(start, SAT - 86400 + Weekend.REHEARSAL if practice else SAT, "practice delay or real fixture")
		_arrive(s, 16, start - 1)
		s._week_tick(Time.get_ticks_msec(), start)
		for remaining in (s.draw.size - 1 - s.draw.index):
			s._next_bout()
		s._next_bout()
		t.eq(s.cup_phase, "complete", "walkovers resolve")
		t.eq(s.draw.champion, 0, "only attendee")
		t.eq(s._weekend.award(0), {"points": 0, "champion": false}, "no farmable prize")
		var original := s._room_id
		s._left(16)
		s._next_fixture(start + 210)
		if practice:
			t.check(s.store.server_id.is_empty() and s._room_id == original, "rehearsal is isolated")
		else:
			t.eq(s._weekend.start, start + Weekend.WEEK, "next weekend")
			t.check(s._room_id != original and s._weekend.registered.is_empty(), "new room, seats cleared")
		s.free()
