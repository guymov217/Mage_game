extends Node
## The test never contributes to the human tally, even if its results are
## opened in the comparison page. Use a private test-only output location.
const Kit := preload("res://tests/duel_c_kit.gd")
const Report := preload("res://scripts/duel/duel_report.gd")
var t


func _attach(m: DuelMatch, role: String, session: int) -> Report:
	var prior := OS.get_environment("ORDAN_DUEL_RESULTS")
	OS.set_environment("ORDAN_DUEL_RESULTS", OS.get_user_data_dir().path_join("report_tests"))
	var r := Report.new()
	r.attach(m, role, session, 120)
	OS.set_environment("ORDAN_DUEL_RESULTS", prior)
	return r


func _fire(m: DuelMatch, slot: int, symbols: Array, hit: bool, shoot := true) -> void:
	var ci: CasterInput = m.inputs[slot]
	ci.frame_clock = true
	ci.cam.frame_clock = true
	var hand := BotHand.new(hash([hash([2, 0]), "pen"]))
	var recipe := {"symbols": symbols, "ending": "bolt", "size": 0.23,
		"noise": 0.25, "speed": 1.2, "comma_s": 0.55, "feint": false, "echo": false}
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, 0.0), "drawing starts"):
		return
	for i in 600:
		await get_tree().physics_frame
		if hand.advance(ci) != "":
			break
	if not t.check(ci.charged(), "real ordered bolt recognized") or not shoot:
		return
	for i in 40:
		var aim := m.wizard(1 - slot).f.torso.global_position
		BotAim.turn(ci, aim if hit else aim + Vector3.UP * 7.0, Vector2.ZERO, 540.0, 1.0 / 120.0)
		await get_tree().physics_frame
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 210)


func test_only_host_counts_executed_pairs_including_misses_across_rounds() -> void:
	var m := Kit.start(self, {"mode": "net", "probe": true, "clear_lane": true, "round_s": 30.0, "max_rounds": 2})
	var session := Report.session_id()
	var host := _attach(m, "host", session)
	var guest := _attach(m, "guest", session)
	t.check(await Kit.fight(self, m), "first fight")
	await Kit.steps(self, 60)
	await _fire(m, 0, ["M", "wave"], true)
	await _fire(m, 0, ["wave", "M"], false)
	m.court.rules.time_up()
	t.check(await Kit.wait_round(self, m, 2), "second court")
	t.check(await Kit.fight(self, m), "second fight")
	await Kit.steps(self, 60)
	await _fire(m, 1, ["wave", "M"], false)
	await _fire(m, 1, ["M", "wave"], true, false)
	m.court.rules.time_up()
	t.check(await Kit.wait_phase(self, m, "match_over", 300), "match finished")
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(host.filename))
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(guest.filename))
	t.check(a.finished and b.finished and a.rounds.size() == 2 and a.score == b.score, "existing comparison fields")
	t.check(a.rounds == b.rounds and not b.has("casting"), "identical verdicts without duplicate samples")
	t.check(a.evidence.source == "simulation" and b.evidence.source == "simulation", "automated duel excluded")
	var first: Dictionary = a.casting[0][0]
	var second: Dictionary = a.casting[1][1]
	t.check(first.casts == 2 and first.clean == 2 and first.readings == 2, "counts both executions")
	t.check(first.pairs.get("fire+water", {}).get("contacts") == 1, "contact at 12 m")
	t.check(first.pairs.get("water+fire", {}).get("missed") == 1, "opposite order missed")
	t.check(second.casts == 1 and second.pairs.has("water+fire") and not second.pairs.has("fire+water"), "orb dropped at round end excluded")
	t.check(a.casting[0][1].casts == 0 and a.casting[1][0].casts == 0, "each seat starts fresh")
	await Kit.close(self, m)


func test_bot_and_probe_reports_preserve_network_numbers_without_personal_data() -> void:
	var m := Kit.start(self, {"peer_name": "NotToBeSaved", "mode": "bot", "foe": "bot"})
	var bot := _attach(m, "bot", Report.session_id())
	var frame := {"round": 1, "fighters": [{"line": [Vector2.ONE], "ward_strikes": 2}, {}]}
	bot.observe(frame, 130.0)
	bot.observe(frame, 127.0)
	bot.reconnect()
	t.check(Report._source(m, "host") == "bot" and bot.summary.evidence.source == "bot", "automated source")
	t.check(bot.summary.trace_seen[0] and bot.summary.ward_hits[0] == 2 and bot.summary.snapshots == 2, "network counters")
	var contents := FileAccess.get_file_as_string(bot.filename)
	t.check(not contents.contains("NotToBeSaved") and not contents.contains("Vector2"), "no names or samples")
	await Kit.close(self, m)
