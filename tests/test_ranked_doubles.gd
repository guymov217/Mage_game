extends "res://tests/duel_a_kit.gd"
## Keep league pairs separate from casual queues, parties, cups and private
## team seats. tools/doubles_probe.py repeats the build over real ENet.
const Queue := preload("res://scripts/duel/league/match_queue.gd")
const Server := preload("res://scripts/duel/league/league_server.gd")
const Store := preload("res://scripts/duel/league/league_store.gd")
const Hall := preload("res://scripts/duel/league/queue_view.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


class Calendar extends Store:
	var season := "2026-Q4"

	func _season() -> String:
		return season


class Mailbox extends RefCounted:
	var letters := []

	func send_to(peer: int, _kind: String, packet: Dictionary, _reliable := true) -> void:
		letters.append([peer, packet.duplicate(true)])


func _path() -> String:
	return "user://league_tests/doubles_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func _clear(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _players(store: Store) -> Array:
	var other := store.issue()
	var ids := []
	for seat in 4:
		var id := store.issue()
		ids.append(id)
		t.check(store.lesson(id), "first lesson")
		for i in Store.WIN_REQUIREMENT:
			t.check(store.settle("qualify-%d-%d" % [seat, i], [id, other], 0, false), "casual wins")
	return ids


func test_four_closest_balanced_sides_and_isolated_pools() -> void:
	var q := Queue.new()
	var p := {"games": 10, "eligible": true, "rating": 1000.0, "doubles": {"rating": 1500.0}}
	t.check(not q.add(2, false, p, false, false, true), "no unranked entry")
	t.check(not q.add(2, true, p, false, true, true), "no party events")
	for peer in [2, 3, 4]:
		p.doubles.rating = {2: 1570.0, 3: 1610.0, 4: 1490.0}[peer]
		q.add(peer, true, p, false, false, true)
	q.add(5, true, p, true, false, true)
	q.add(6, true, p)
	q.add(7, true, p)
	t.eq(q.take(), [6, 7, true, false], "incomplete four does not block duels")
	t.eq(q.position(5), 1, "device split")
	t.check(q.take().is_empty(), "incompatible fourth player")
	p.doubles.rating = 2200.0
	q.add(8, true, p, false, false, true)
	p.doubles.rating = 1450.0
	q.add(9, true, p, false, false, true)
	var group := q.take()
	t.eq(group.slice(0, 2), [2, 4], "stronger member paired to balance sums")
	t.check(group.size() == 6 and group[2] in [3, 9] and group[3] in [3, 9], "other side")
	t.eq(q.entries.keys(), [5, 8], "far or incompatible ratings still waiting")


func test_independent_seasonal_records_settle_atomically() -> void:
	var path := _path()
	var db := Calendar.new()
	t.check(db.open(path), "ledger")
	var ids := _players(db)
	var starter := db.profile(ids[0])
	var locked := db.issue()
	t.check(not db.settle_doubles("match", [ids[0], ids[1], ids[2], locked], 2), "needs all four qualified")
	t.check(not db.settle_doubles("match", [ids[0], ids[1], ids[2], ids[2]], 2), "no repeated player")
	t.check(not db.settle_doubles("match", ids, 3), "team leader required")
	var tmp := ProjectSettings.globalize_path(path + ".tmp")
	t.eq(DirAccess.make_dir_absolute(tmp), OK, "block temp file")
	t.check(not db.settle_doubles("match", ids, 2), "failed write refused")
	DirAccess.remove_absolute(tmp)
	for id: String in ids:
		t.eq(db.doubles_profile(id).placements, 0, "no partial writes")
	t.check(db.settle_doubles("match", ids, 2), "retry committed")
	for i in 4:
		var pair := db.doubles_profile(ids[i])
		t.eq(db.profile(ids[i]), starter, "solo progress unchanged")
		t.check(pair.placements == 1 and (pair.rating < 1500 if i < 2 else pair.rating > 1500), "one team placement")
	var reloaded := Calendar.new()
	t.check(reloaded.open(path), "load existing league")
	t.check(not reloaded.settle("match", ids.slice(0, 2), 1, true), "cross-mode duplicate")
	for i in 4:
		t.eq(reloaded.doubles_profile(ids[i]), db.doubles_profile(ids[i]), "same rank after reboot")
	for i in 4:
		t.check(reloaded.settle_doubles("draw%d" % i, ids, -1), "count draws")
	t.eq(reloaded.doubles_profile(ids[2]).placements, 5, "placement period")
	reloaded.season = "2027-Q1"
	t.eq(reloaded.doubles_profile(ids[2]).placements, 0, "next quarter")
	t.check(reloaded.profile(ids[2]).eligible, "keep eligibility")
	t.check(not reloaded.settle_doubles("match", ids, 0), "no replay in next season")
	_clear(path)


func test_ranked_build_forfeit_and_return_to_solo_matchmaking() -> void:
	var path := _path()
	var server := Server.new()
	var inbox := Mailbox.new()
	server.net = inbox
	add_child(server)
	server.set_physics_process(false)
	t.check(server.store.open(path), "server ledger")
	var ids := _players(server.store)
	for i in 4:
		server._joined(2 + i, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": ids[i], "wand": 63}, 2 + i)
		server._message("duel_in", {"op": "join", "ranked": true, "doubles": true, "seat": 0}, 2 + i)
		t.check(inbox.letters.back()[1].doubles, "queued in pairs")
	server._pair()
	t.check(server.state == "reveal" and server.teams and server.ranked and not server.party and server.players == 4, "competitive team table")
	server._joined(6, {})
	var hall: Dictionary = inbox.letters.back()[1]
	t.check(hall.players == 2 and not hall.teams and hall.server_id != "", "late guest sees public queue")
	server._start()
	var m := server.m
	t.check(m.opts.teams and m.opts.players == 4 and m.opts.arena == "library" and not m.opts.party and not m.court.has_node("PartyRules"), "four team spawns")
	t.eq(m.opts.round_s, Tuning.f("teams.round_s"), "team clock")
	for slot in 4:
		t.check(m.casters[slot].ctx.ranked and m.casters[slot].ctx.wand_code == 0, "neutral settings")
		t.eq(m.casters[slot].schools_banned, [], "team glyphs")
		server._message("duel_in", {"op": "ready", "session": 1, "arena": "library", "round": 1, "layout": server._layout}, server.seats[slot])
		t.eq(server.state, "play" if slot == 3 else "build", "four ready confirmations")
		if slot == 0:
			server._message("duel_in", {"op": "ready", "session": 1, "round": 1}, server.seats[slot])
			t.check(server.state == "build" and server._ready_seats.size() == 1, "duplicate ready cannot cancel a valid build")
	m._fight()
	var leaver: int = server.seats[3]
	inbox.letters.clear()
	server._message("duel_in", {"op": "forfeit", "session": 1}, leaver)
	t.check(server.state == "closing" and not server.doubles and not server.teams and server.players == 2, "restored public hall")
	t.eq(inbox.letters.size(), 4, "four verdicts")
	var guest := preload("res://scripts/duel/league/league_client.gd").new()
	guest.doubles = true
	guest.ranked = true
	for i in 4:
		var result: Dictionary = inbox.letters[i][1]
		t.check(result.op == "result" and result.doubles and result.ranked and result.won == int(i < 2), "both teammates share outcome")
		t.check(result.profile.doubles.placements == 1 and result.profile.placements == 0, "separate results")
		t.check(not result.has("handle"), "opaque credentials")
		t.check(guest._valid_profile(result.profile), "server profile accepted")
		var wrong: Dictionary = result.duplicate(true)
		wrong.profile.evaluate_maps = true
		guest._match_packet(wrong)
		wrong.profile.evaluate_maps = false
		wrong.profile.doubles.placements = -1
		guest._match_packet(wrong)
		t.check(guest.last_result.is_empty(), "wrong ledger and invalid standings rejected before display")
	guest.free()
	await Kit.steps(self, 4)
	server._physics_process(0.0)
	for peer in [2, 3]:
		server._joined_at.erase(peer)
		server._message("duel_in", {"op": "join", "ranked": true}, peer)
	server._pair()
	t.check(server.state == "draft" and server.players == 2 and not server.teams and server.arena == "courtyard", "duel map rotation preserved")
	server._finish(-2)
	server.net = null
	server.queue_free()
	await Kit.steps(self, 2)
	_clear(path)


func test_only_friends_exchange_bounded_wand_codes() -> void:
	var server := Server.new()
	server.players = 4
	server.teams = true
	server.net = Mailbox.new()
	for peer in range(2, 6):
		server._joined(peer, {})
		server._message("duel_in", {"op": "identity", "v": Server.PROTOCOL, "handle": "", "players": 4,
			"teams": true, "wand": [0, 63, 64, "1"][peer - 2]}, peer)
	server._pair()
	t.eq(server._wands, [0, 63, 0, 0], "private server validates every loadout")
	server._finish(-2)
	server.net = null
	server.free()


func test_hall_pair_choice_unlock_and_rematch() -> void:
	var hall := Hall.open(self) as Hall
	var calls := []
	hall.doubles_requested.connect(func(): calls.append(true))
	var p := {"eligible": false, "lesson": false, "wins": 0, "games": 0, "placements": 0,
		"arenas": ["library", "lake"], "ranked_arenas": ["courtyard", "library"], "doubles": {"placements": 3},
		"weekend": {"points": 4, "champion": true}}
	hall.show_lobby(p)
	hall._join_doubles()
	t.check(calls.is_empty() and hall.page.get_node("Doubles").disabled, "same entry lock as solo")
	p.eligible = true
	hall.show_lobby(p)
	t.check("3 / 5" in hall.page.get_node("PairStanding").text and hall.page.has_node("CupChampion"), "two ladders and reward")
	var key := InputEventKey.new()
	key.keycode = KEY_4
	key.pressed = true
	hall._input(key)
	hall._join_doubles()
	t.eq(calls.size(), 1, "one join")
	hall.show_queue(true, 2, 10, false, true)
	t.check("2 × 2" in hall.page.get_node("Title").text, "pair queue")
	hall.show_result(p, 1, [2, 0], 12.5, true, "", false, true)
	t.check("3 / 5" in hall.page.get_node("Standing").text, "team result")
	hall.page.get_node("Again").emit_signal("pressed")
	t.eq(calls.size(), 2, "requeue in pairs")
	hall.queue_free()
	await frames(2)
