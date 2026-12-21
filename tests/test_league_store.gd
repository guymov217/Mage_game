extends Node
## No real server profiles. A private test file exercises restart, guarded
## settlement, failed writes and UTC rollover in addition to Glickman's math.
const Store := preload("res://scripts/duel/league/league_store.gd")
const Rating := preload("res://scripts/duel/league/league_rating.gd")
var _alice := ""
var _bob := ""
var _seats := []
var t
var _files := []


class CalendarStore extends Store:
	var quarter := "2026-Q4"
	func _season() -> String:
		return quarter


func _file() -> String:
	var path := "user://league_tests/%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	_files.append(path)
	return path


func _exit_tree() -> void:
	for path: String in _files:
		for suffix: String in ["", ".bak", ".tmp"]:
			var f := ProjectSettings.globalize_path(path + suffix)
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)


func _start(store: Store, path: String) -> bool:
	if not store.open(path):
		return false
	_alice = store.issue()
	_bob = store.issue()
	_seats = [_alice, _bob]
	return store.known(_alice) and store.known(_bob) and _alice != _bob


func _qualify(store: Store) -> void:
	for id: String in _seats:
		t.check(store.lesson(id), "trusted first lesson")
	for i in 20:
		t.check(store.settle("regular-%d" % i, _seats, i % 2, false), "ordinary result %d" % i)


func test_glickman_reference_period_and_inactivity() -> void:
	# https://www.glicko.net/glicko/glicko2.pdf (March 2022), pp. 5-6.
	var me := {"rating": 1500.0, "rd": 200.0, "volatility": 0.06}
	var updated := Rating.period(me, [
		{"rating": 1400.0, "rd": 30.0, "score": 1.0},
		{"rating": 1550.0, "rd": 100.0, "score": 0.0},
		{"rating": 1700.0, "rd": 300.0, "score": 0.0}])
	t.check(absf(updated.rating - 1464.06) < 0.01, "reference rating %.6f" % updated.rating)
	t.check(absf(updated.rd - 151.52) < 0.01, "reference deviation %.6f" % updated.rd)
	t.check(absf(updated.volatility - 0.0599959843) < 0.00000001, "reference volatility %.10f" % updated.volatility)
	t.eq(me.rating, 1500.0, "no input mutation")
	var idle := Rating.period(me, [])
	t.check(idle.rating == me.rating and idle.rd > me.rd and idle.volatility == me.volatility, "period without opponents")


func test_invalid_ids_and_results_never_open_ranked_or_consume_keys() -> void:
	var store := Store.new()
	t.check(store.issue() == "" and not store.lesson(_alice) and not store.settle("x", _seats, 0, false), "closed store")
	t.check(_start(store, _file()), "create ledger")
	for bad: String in ["", _alice.left(31), _alice + "0", "A".repeat(32), "../" + _alice.left(29), "z".repeat(32)]:
		t.check(not store.lesson(bad) and store.profile(bad).is_empty(), "opaque lower-case hex only")
	for ids: Array in [[], [_alice], [_alice, _bob, _bob], [_bob, _bob], [null, _alice], [_alice, 3], [_bob, "name"]]:
		t.check(not store.settle("x", ids, 0, false), "invalid seats")
	t.check(not store.settle("  ", _seats, 0, false) and not store.settle("x", _seats, 2, false), "invalid winner or key")
	t.check(not store.settle("x", _seats, 0, true), "unqualified")
	t.check(store.settle("x", _seats, -1, false), "first accepted result")
	var snapshot := store.profile(_alice)
	t.check(snapshot.games == 1 and snapshot.wins == 0 and snapshot.placements == 0, "ordinary draw")
	snapshot.lesson = true
	snapshot.wins = 500
	t.check(not store.profile(_alice).eligible and not store.profile(_alice).lesson, "read snapshot is detached")


func test_eligibility_requires_both_players_lesson_and_ten_wins() -> void:
	var store := Store.new()
	t.check(_start(store, _file()), "create ledger")
	for i in 10:
		store.settle("alice-%d" % i, _seats, 0, false)
	t.check(not store.profile(_alice).eligible, "wins alone insufficient")
	t.check(store.lesson(_alice) and store.lesson(_bob) and store.lesson(_alice), "idempotent attestation")
	t.check(store.profile(_alice).eligible and not store.profile(_bob).eligible, "lesson alone insufficient")
	for i in 9:
		store.settle("bob-%d" % i, _seats, 1, false)
	t.check(not store.settle("r", _seats, 1, true), "second seat has only nine wins")
	store.settle("bob-9", _seats, 1, false)
	var before := store.profile(_alice)
	t.check(before.games == 20 and before.wins == 10 and before.rating == 1500.0 and before.rd == 350.0, "no rating on ordinary results")
	t.check(store.settle("r", _seats, 1, true), "ranked result accepted once both qualify")
	var a := store.profile(_alice)
	var b := store.profile(_bob)
	t.check(a.rating < 1500.0 and b.rating > 1500.0 and absf(a.rating + b.rating - 3000.0) < 1e-8, "simultaneous symmetric update")
	t.check(a.rd == b.rd and a.rd < 350.0 and a.placements == 1 and b.placements == 1, "both seats progress")
	t.check(b.wins == 10 and b.games == 20, "ranked games do not farm ordinary wins")


func test_placement_draws_ranks_restart_and_duplicate_result() -> void:
	var path := _file()
	var store := Store.new()
	t.check(_start(store, path), "create ledger")
	_qualify(store)
	for i in 4:
		t.check(store.settle("p%d" % i, _seats, -1, true), "placement draw")
	var p := store.profile(_alice)
	t.check(p.placements == 4 and p.rank == "Initiate" and p.rating == 1500.0 and p.rd < 350.0, "provisional after four")
	t.check(store.settle("p4", _seats, -1, true), "fifth placement")
	t.eq(store.profile(_alice).rank, "Scholar", "placed at equal strength")
	t.check(store.settle("after", _seats, 0, true), "rated after placement")
	var final := store.profile(_alice)
	t.check(final.placements == 5 and final.rating > 1500.0, "placements capped")
	var reopened := Store.new()
	if not t.check(reopened.open(path), "open persisted ledger"):
		return
	t.check(not reopened.settle("after", _seats, 1, true) and not reopened.settle("after", [_bob, _alice], 0, false), "replays rejected across restart")
	t.eq(reopened.profile(_alice), final, "all displayed fields survive")
	for i in 5:
		t.eq(Store.rank_for(1100.0 + i * 200.0, 5), Store.RANKS[i], "rank %d" % i)
	t.check(reopened.settle("next", _seats, 1, true) and store.settle("next", _seats, 1, true), "resume from both snapshots")
	t.eq(reopened.profile(_bob), store.profile(_bob), "private volatility persists too")


func test_quarters_reset_ranked_only_and_keep_match_ids() -> void:
	for stamp: String in ["2026-03-31T23:59:59", "2026-04-01T00:00:00", "2026-07-01T00:00:00", "2026-10-01T00:00:00", "2027-01-01T00:00:00"]:
		var expected := {"03": "2026-Q1", "04": "2026-Q2", "07": "2026-Q3", "10": "2026-Q4", "01": "2027-Q1"}
		t.eq(Store.season_for(Time.get_unix_time_from_datetime_string(stamp)), expected[stamp.substr(5, 2)], stamp)
	var store := CalendarStore.new()
	t.check(_start(store, _file()), "create ledger")
	_qualify(store)
	for i in 5:
		t.check(store.settle("old%d" % i, _seats, 0, true), "last season")
	t.check(store.profile(_alice).rating > 1500.0, "placed last quarter")
	store.quarter = "2027-Q1"
	var p := store.profile(_alice)
	t.check(p.season == "2027-Q1" and p.placements == 0 and p.rating == 1500.0 and p.rd == 350.0, "fresh ranked season")
	t.check(p.games == 20 and p.wins == 10 and p.eligible and p.lesson, "ordinary eligibility retained")
	t.check(not store.settle("old1", _seats, 0, true) and store.settle("new", _seats, -1, true), "old match stays closed")
	t.check(store.profile(_bob).placements == 1 and store.profile(_bob).rating == 1500.0, "both use new season")


func test_failed_write_interrupted_rotation_and_malformed_ledger() -> void:
	var path := _file()
	var store := Store.new()
	t.check(_start(store, path) and store.lesson(_alice), "first durable change")
	var tmp := ProjectSettings.globalize_path(path + ".tmp")
	t.check(DirAccess.make_dir_absolute(tmp) == OK, "block the temporary output")
	t.check(store.issue() == "" and not store.settle("retry", _seats, 0, false), "failed write refused")
	t.check(store.profile(_alice).wins == 0 and store.profile(_bob).games == 0, "neither seat committed")
	DirAccess.remove_absolute(tmp)
	t.check(store.settle("retry", _seats, 0, false), "failed settlement can be retried")
	var dest := ProjectSettings.globalize_path(path)
	t.check(DirAccess.rename_absolute(dest, dest + ".bak") == OK, "simulate interruption between renames")
	if t.check(store.open(path), "recover last complete file"):
		t.check(store.profile(_alice).wins == 1 and not store.settle("retry", _seats, 0, false), "recovered exactly once")
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string('{"version":1,"players":{},"settled":{"retry":false}}')
	output.close()
	t.check(not store.open(path) and not store.settle("retry", _seats, 1, false), "invalid ledger is not erased")


func test_only_issued_handles_survive_restart_and_are_recognized() -> void:
	var store := Store.new()
	var path := _file()
	if not t.check(_start(store, path), "distinct handles issued"):
		return
	var identity := store.server_id
	t.check(Store.valid_id(identity) and not store.known(identity), "server identity is never a player")
	var other := "9".repeat(32)
	t.check(Store.valid_id(other) and not store.known(other), "syntax alone is not registration")
	t.check(store.profile(other).is_empty() and not store.lesson(other), "no claims for an unissued identity")
	t.check(not store.settle("foreign", [_alice, other], 0, false) and not store.known(other), "unknown opponent refused")
	var server := Store.new()
	if t.check(server.open(path) and server.known(_alice) and server.known(_bob), "both handles durable before first game"):
		t.check(server.server_id == identity, "identity survives issue and restart")
		t.check(server.profile(_alice).games == 0 and not server.profile(_alice).lesson, "new profile has no benefits")
		t.check(server.settle("foreign", _seats, 1, false), "registered players can resume")
	t.check(server.lesson(_alice) and server.open(path) and server.server_id == identity, "identity survives results and lesson")
	var other_store := Store.new()
	t.check(other_store.open(_file()) and other_store.server_id != identity, "separate ledgers have distinct identities")
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	legacy.erase("server_id")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	if not t.check(server.open(path), "legacy migration"):
		return
	var migrated := server.server_id
	t.check(Store.valid_id(migrated) and server.open(path) and server.server_id == migrated, "migration persisted before next match")
	t.check(server.profile(_alice).lesson and server.profile(_bob).wins == 1 and not server.settle("foreign", _seats, 1, false), "lesson, wins and deduplication retained")
	for invalid: Variant in [null, "", 7, "A".repeat(32), "g".repeat(32), migrated.left(31), _alice]:
		legacy.server_id = invalid
		file = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(legacy))
		file.close()
		t.check(not server.open(path) and server.server_id.is_empty(), "malformed or colliding server ID rejected")
