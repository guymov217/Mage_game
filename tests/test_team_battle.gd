extends "res://tests/duel_a_kit.gd"
## Team decisions are authoritative. The event stream is then played on
## another court in sequence, just like test_duel_world.
const Kit := preload("res://tests/duel_c_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const ROOM := {"arena": "lake", "mode": "net", "party": true, "teams": true,
	"players": 4, "dedicated": true, "headless": true, "probe": true, "seed": 7, "between_s": 0.1}


func _fight(m: DuelMatch) -> void:
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "all live bows")


func test_either_partner_can_clinch_and_all_bodies_return_next_round() -> void:
	var m := DuelMatch.start(self, ROOM)
	t.check(m.opts.teams and not m.opts.party and not m.court.has_node("PartyRules"), "no casual pulses")
	t.check(m.round_s() == 120.0 and m.final_test_at_s() == 90.0, "team timing")
	for i in 4:
		t.check(m.same_team(i, i ^ 1) and not m.same_team(i, i ^ 2) and not m.same_team(i, -1), "same pair")
		t.eq(m.wizard(i).f.get_meta("duel_side", -1), i >> 1, "friendly damage affiliation")
		t.check(m.court.spawns[i].position.is_equal_approx(-m.court.spawns[i ^ 2].position), "opposed lanes")
	await _fight(m)
	m.wizard(0).f.die("heart")
	await Kit.steps(self, 4)
	t.check(m.phase == "fight" and m.is_out(0) and not m.is_out(1), "first elimination leaves the partner fighting")
	m.clock = 89.99
	await Kit.steps(self, 4)
	t.check(m.final_test() and DuelWard.of(m.wizard(1)).sealed and m.casters[3].pool.final_test, "final test at 90 s")
	m.wizard(2).f.die("heart")
	Kit.both_hands_off(m.wizard(3).f)
	t.check(await Kit.wait_phase(self, m, "over", 15) and m.last.winner_slot == 0 and m.score == [1, 1, 0, 0], "B wins for AB")
	t.check(await Kit.wait_round(self, m, 2), "fresh round")
	await _fight(m)
	t.check(not m.is_out(0) and not m.is_out(3) and m.wizard(0).f.alive, "eliminated players return")
	m.wizard(2).f.die("heart")
	m.wizard(3).f.die("heart")
	t.check(await Kit.wait_phase(self, m, "match_over", 150) and m.winner == 0 and m.score == [2, 2, 0, 0], "two survivors win together")
	await Kit.close(self, m)


func test_library_team_time_includes_both_players_and_simultaneous_ko_is_draw() -> void:
	var opts := ROOM.duplicate()
	opts.arena = "library"
	var m := DuelMatch.start(self, opts)
	for i in 4:
		t.check(m.court.spawns[i].position.x * m.court.spawns[i ^ 1].position.x > 0.0, "partners start together")
	await _fight(m)
	Kit.cut(m.wizard(0).f)
	m.court.rules._out(m.wizard(0), "ko")
	m.clock = 119.99
	await Kit.steps(self, 5)
	t.check(m.score == [0, 0, 1, 1] and m.last.cause == "time", "A's lost voxels count despite B being untouched")
	t.check(await Kit.wait_round(self, m, 2), "next library round")
	await _fight(m)
	for i in 4:
		m.court.rules._out(m.wizard(i), "ko")
	await Kit.steps(self, 5)
	t.check(m.last.winner_slot == -1 and m.score == [0, 0, 1, 1], "no points for simultaneous elimination")
	t.check(await Kit.wait_round(self, m, 3), "last library round")
	await _fight(m)
	t.eq(m.court.rules.time_up().winner, -1, "equal loss draws")
	t.check(m.decided and m.winner == 2, "only the earlier team win counts")
	await Kit.close(self, m)


## Simultaneous pens drawn through the real group command stream.
func _load_pair(m: DuelMatch, a: int, b: int, x := "M", y := "wave") -> void:
	var pen := [Commands.new(), Commands.new()]
	var server := [Commands.new(), Commands.new()]
	for i in 2:
		var st := stroke(x if i == 0 else y, "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)})
		t.check(pen[i].stroke(st), "begin pen")
	for k in 100:
		if not pen[0].stroke_running() and not pen[1].stroke_running():
			break
		for i in 2:
			t.check(server[i].apply(m, pen[i].sample(m.round_i), a if i == 0 else b), "ink accepted")
		await Kit.steps(self, 4)
	t.check(m.casters[a].charge != null and m.casters[b].charge != null, "both bolts ready")


func test_two_single_drawings_become_one_ordered_reaction_on_second_fire_and_on_wire() -> void:
	var m := DuelMatch.start(self, ROOM)
	var world := World.new()
	world.bind(m, true)
	var journal := []
	m.court.get_node("CastRecord").resolved.connect(func(row: Dictionary): journal.append(row))
	await _fight(m)
	await Kit.steps(self, 30)
	await _load_pair(m, 0, 1)
	# B's opposing lane is clear to D, so the combined shot hits a real
	# defender. A's earlier shot crosses cover, but both aim at D.
	var target := {"point": m.wizard(3).f.torso.global_position}
	var release := m.clock
	t.check(m.casters[0].fire(target), "first fire")
	var first := world.drain()
	m.clock = release + 0.8
	var mana: float = m.casters[1].pool.mana
	t.check(m.casters[1].fire(target), "second fire exactly on boundary")
	var events := world.drain()
	var ev: CastEvent = m.casters[1].last_event
	t.check(m.casters[0].last_event.spec.payload == "" and ev.spec.subject == "fire" and ev.spec.payload == "water", "first normal then ordered steam")
	t.check(ev.result.glyphs.size() == 1 and ev.result.subject().symbol == "wave" and m.casters[1].pool.mana == mana, "original reading and bill intact")
	t.check(events.has(["shared", 1, "fire", "water"]) and events.any(func(e): return e[0] == "cast" and e[4] == "fire" and e[5] == "water"), "joint receipt plus physical spell")
	t.check(m.court.get_node("DuelSpells").casts == 2, "no extra projectile")
	await Kit.steps(self, 125)
	var end := world.drain()
	t.check(end.any(func(e): return e[0] == "field" and e[3] == "steam_cloud"), "actual steam on impact")
	t.check(journal.any(func(e): return e.get("shared_with", -1) == 0 and e.slot == 1 and e.payload == "water" \
		and e.trace.is_empty() and e.outcome == "known"), "joint result does not record a single glyph as a recipe")
	await Kit.close(self, m)
	var options := ROOM.duplicate()
	options.erase("dedicated")
	options.merge({"replica": true, "local_slot": 0})
	m = DuelMatch.start(self, options)
	world.bind(m, false)
	t.check(world.apply(first) and world.apply(bytes_to_var(var_to_bytes(events))) and world.apply(end), "replica accepts shared reaction")
	t.check(m.court.get_node("DuelSpells").team_cast == null and not world.apply([["shared", 4, "fire", "water"]]) \
		and not world.apply([["shared", 0, "fire", "unknown"]]), "no replica pairing or bogus event")
	await Kit.close(self, m)


func test_no_pair_for_opponents_different_points_or_a_late_release() -> void:
	var m := DuelMatch.start(self, ROOM)
	await _fight(m)
	var at := Vector3.ZERO
	for case in [[0, 2, 0.0, at], [0, 1, 0.0, at + Vector3.RIGHT], [2, 3, 0.801, at]]:
		await _load_pair(m, case[0], case[1])
		t.check(m.casters[case[0]].fire({"point": at}), "first shot")
		m.clock += case[2]
		t.check(m.casters[case[1]].fire({"point": case[3]}), "second shot")
		t.eq(m.casters[case[1]].last_event.spec.payload, "", "no accidental combo " + str(case))
		await Kit.steps(self, 130)
	t.check(not m.round_log.any(func(e): return e.what == "shared"), "no match")
	await Kit.close(self, m)


func test_trio_third_seat_counts_at_timeout_and_can_win_after_both_fall() -> void:
	var opts := ROOM.duplicate()
	opts.players = 6
	var m := DuelMatch.start(self, opts)
	await _fight(m)
	for i in 6:
		for j in 6:
			var ally := (i < 3) == (j < 3)
			t.eq(bool(m.cams[i].cull_mask & MagisterCam.caster_layer(j)), i == j, "independent aim previews")
			t.eq(m.same_team(i, j), ally, "team roster")
			t.eq(SpellHits.damage_scale(i, m.wizard(j).f), 0.5 if ally and i != j else 1.0, "all thirty-six damage paths")
	Kit.cut(m.wizard(2).f)
	m.court.rules._out(m.wizard(2), "ko")
	t.eq(m.court.rules.time_up().winner, 3, "C's injury still tips the balance")
	t.eq(m.score, [0, 0, 0, 1, 1, 1], "the whole trio scores")
	t.check(await Kit.wait_round(self, m, 2), "fresh six")
	await _fight(m)
	for i in [0, 1, 3, 4]:
		m.court.rules._out(m.wizard(i), "ko")
	await Kit.steps(self, 3)
	t.check(m.phase == "fight" and not m.is_out(2) and not m.is_out(5), "C and F still fighting")
	m.court.rules._out(m.wizard(2), "ko")
	t.check(await Kit.wait_phase(self, m, "match_over", 150), "trio verdict")
	t.check(m.winner == 3 and m.score == [0, 0, 0, 2, 2, 2], "F wins the match for DEF")
	await Kit.close(self, m)


func test_trio_two_openers_nearest_aim_wins_and_each_glyph_is_consumed_once() -> void:
	var opts := ROOM.duplicate()
	opts.players = 6
	var m := DuelMatch.start(self, opts)
	await _fight(m)
	await _load_pair(m, 3, 4, "M", "M")
	await _load_pair(m, 2, 5, "wave", "wave")
	var close := {"point": Vector3.ZERO}
	var far := {"point": Vector3.RIGHT * 1.2}
	t.check(m.casters[3].fire(close) and m.casters[4].fire(far), "two separate openers")
	t.check(m.casters[2].fire(close) and m.casters[2].last_event.spec.payload == "", "C cannot steal D's glyph")
	t.check(m.casters[5].fire({"point": Vector3.RIGHT * 0.5}), "F fires inside both tolerances")
	var last: CastEvent = m.casters[5].last_event
	t.check(last.get_meta("shared_with", -1) == 3 and last.spec.payload == "water", "closest aim takes priority over adjacent seat")
	var pending: Dictionary = m.court.get_node("DuelSpells").team_cast._last
	t.check(pending.has(4) and pending.has(2) and not pending.has(3) and not pending.has(5), "only the two participants are spent")
	await Kit.close(self, m)
