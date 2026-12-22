extends "res://tests/duel_a_kit.gd"
## The test league is a separate local opt-in. Neither its eligibility
## rules nor maps can leak into an ordinary league or tournament.
const Server := preload("res://scripts/duel/league/league_server.gd")
const Store := preload("res://scripts/duel/league/league_store.gd")
const Maps := preload("res://scripts/duel/duel_arenas.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


class Mailbox extends RefCounted:
	var last: Dictionary

	func send_to(_peer: int, _kind: String, packet: Dictionary, _reliable := true) -> void:
		last = packet.duplicate(true)


func _clear(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _path() -> String:
	return "user://league_tests/trial_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


func test_only_test_ledgers_allow_immediate_placement() -> void:
	var trial := Store.new()
	var regular := Store.new()
	var a: String = _path()
	var b: String = a + ".test"
	t.check(regular.open(a) and trial._open(b, true), "two stores")
	var solo: String = regular.issue()
	var first: String = trial.issue()
	var second: String = trial.issue()
	t.check(not regular.profile(solo).eligible and trial.profile(first).eligible, "no qualification shortcut in regular store")
	t.check(trial.settle("fixture", [first, second], 0, true), "immediate test match")
	t.check(not trial.known(solo) and not regular.known(first), "independent handles")
	t.check(not Store.new().open(b) and not Store.new()._open(a, true), "renaming a file cannot change its mode")
	t.check(trial._open(b, true) and trial.profile(first).placements == 1, "trial results survive a restart")
	t.check(regular.open(a) and regular.profile(solo).placements == 0, "regular results untouched")
	_clear(a)
	_clear(b)


func test_both_ends_must_agree_and_rotations_are_separate() -> void:
	var server := Server.new()
	var mail := Mailbox.new()
	server.net = mail
	server.evaluate_maps = true
	var path: String = _path()
	t.check(server.store._open(path, true), "trial ledger")
	for peer in [2, 3, 4, 5, 6]:
		server._joined(peer, {})
		t.check(mail.last.evaluate_maps, "test announcement")
		server._message("duel_in", {"op": "identity", "handle": "", "v": Server.PROTOCOL, "evaluate_maps": peer != 6}, peer)
	t.check(mail.last.op == "error" and not server.profiles.has(6), "ordinary guests refused")
	for pairs: bool in [false, true]:
		var maps: Array = Maps.EVAL_PAIRS if pairs else Maps.CASUAL
		for i in maps.size() + 1:
			for peer in range(2, 6 if pairs else 4):
				server._joined_at.erase(peer)
				server._message("duel_in", {"op": "join", "ranked": true, "doubles": pairs}, peer)
			server._pair()
			t.check(server.ranked and server.doubles == pairs and server.arena == maps[i % maps.size()], "ranked rotation")
			t.check(mail.last.evaluate_maps and not mail.last.has("handle"), "draft mode confirmed")
			server._finish(0)
			server.state = "idle"
	t.eq(Maps.RANKED, ["courtyard", "library"], "approved maps stay unchanged")
	t.eq(Maps.ranked_pool(true), ["library"], "approved pairs stay unchanged")
	t.check(not Maps.valid("lake", true) and "courtyard" not in Maps.ranked_pool(true, true), "cup and capacity restrictions")
	server.net = null
	server.free()
	_clear(path)


func test_ranked_maps_only_on_an_explicit_network_trial() -> void:
	var opts := {"arena": "greenhouse", "mode": "net", "dedicated": true, "ranked": true, "foe": "dummy"}
	var official: DuelMatch = Kit.start(self, opts)
	t.eq(official.opts.arena, "courtyard", "normal league blocks candidate")
	await Kit.close(self, official)
	opts.evaluate_maps = true
	var trial: DuelMatch = Kit.start(self, opts)
	t.check(trial.opts.arena == "greenhouse" and trial.casters[0].ctx.ranked, "candidate has competitive rules")
	await Kit.close(self, trial)
	opts.merge({"players": 4, "teams": true, "doubles": true})
	var pair: DuelMatch = Kit.start(self, opts)
	t.check(pair.opts.teams and pair.casters.size() == 4 and pair.casters[3].ctx.ranked, "four-seat trial")
	await Kit.close(self, pair)
