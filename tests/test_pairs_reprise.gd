extends "res://tests/pair_robe_kit.gd"
const BATCH := ["reprise"]
const Roll := preload("res://scripts/duel/pairs/reprise_roll.gd")


func test_reprise_all_eight_in_the_yard() -> void:
	t.eq(Pairs.forms_of(BOOK.reprise), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "the eight rerolls")
	await forms_on_a_man(BATCH)


func test_reprise_all_eight_in_the_toad_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("reprise")


func test_reprise_paid_by_the_rival() -> void:
	await from_the_other_seat(BATCH)


func test_roll_table_follows_plain_time_rows_and_never_picks_a_second_copy() -> void:
	var cfg: Dictionary = Tuning.value("combo.reprise")
	var matrix: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/interactions.json"))
	var rows := []
	for r: Dictionary in matrix.matrix:
		if r.payload != "time" or r.tier != "plain" or r.subject in ["blood", "time", "chaos"]:
			continue
		var body := Grammar.school(r.subject)
		if body.damage != "none" and not body.get("summons", false) and float(body.base_cost) <= float(Grammar.school("time").base_cost):
			rows.append(r.subject)
	rows.sort()
	t.eq(cfg.pool, rows, "the generated table matches the affordable physical rows")
	t.check((float(cfg.first_k) + float(cfg.second_k)) * Tuning.f("chaos.power") <= 1.0 and Tuning.f("chaos.power_ranked") < Tuning.f("chaos.power"), "even the stronger roll fits a single Bolt")
	var seen := {}
	var correct := 0
	var different := true
	var stable := true
	for i in 384:
		var shot := Roll.opening(cfg.pool, i, 47, float(cfg.tell_k))
		var second := Roll.repeat(cfg.pool, i, 47, 1, shot.id)
		seen[shot.id] = true
		if shot.hint == shot.id:
			correct += 1
		different = different and shot.id != second and second in cfg.pool
		stable = stable and shot == Roll.opening(cfg.pool, i, 47, float(cfg.tell_k)) and second == Roll.repeat(cfg.pool, i, 47, 1, shot.id)
	t.check(seen.size() == rows.size() and different and stable, "different body, same seeded playback")
	t.check(correct > 170 and correct < 295, "the colour is helpful but can bluff")


func _paid(m: DuelMatch) -> Node:
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.reprise, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and c.spec.subject == "chaos" and c.spec.payload == "time" and c.thrown.size() == 1, "one real paid Chaos body"):
		return null
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(is_equal_approx(float(parts.base), float(Grammar.school("time").base_cost)) and is_equal_approx(float(parts.tier), 1.0), "the roll never borrows a more expensive tier")
	return c


func test_reprise_strikes_the_same_place_twice_with_different_material() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "chaos+time":
			blows.append(h.school))
	var c := await _paid(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("first_hit")), "real first contact"):
			var spot: Vector3 = marks.pinned
			var delay: float = c.delay
			var first: String = c.first
			var cap: float = c.budget
			var given: Dictionary = c._given
			t.check(c.pending.size() == 1 and not c.pending[0].has("id") and c.hazard(spot).is_finite(), "only the original spot is known")
			await Kit.steps(self, roundi(HZ * delay * 0.72))
			t.check(not marks.has("replay") and blows.size() == 1, "no early damage")
			var cells := []
			c.paint(cells)
			t.check(cells.size() > 63, "an actual hourglass at the mark")
			# He returns to the point after the first recoil.
			f.teleport(Vector3(spot.x, 0.0, spot.z), true)
			if t.check(await until(HZ, func(): return marks.has("replay")), "one changed strike"):
				await Kit.steps(self, 9)
				var second: Dictionary = marks.replay
				t.check(second.at == spot and second.id != first and second.elapsed >= delay, "fixed point, elapsed delay, different body")
				t.check(blows == [first, second.id] and marks.get("second_hit", "") == second.id, "the queue receives the two actual rolled schools")
				t.check(given.get(f.get_instance_id(), INF) <= cap and f.alive, "one capped budget")
				await Kit.steps(self, HZ + 8)
				t.check(blows.size() == 2, "the second school cannot create a third hit")
	await Kit.close(self, m)


func test_moving_out_of_the_spot_and_chaos_at_the_spot_both_work() -> void:
	for cancel: bool in [false, true]:
		var m := await duel()
		var c := await _paid(m)
		if is_instance_valid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("first_hit")), "a clock appears"):
				var at: Vector3 = marks.pinned
				pairs_of(m).touch("chaos", "blunt", at + UP * 6.0)
				t.check(c.pending.size() == 1, "distant chaos does nothing")
				if cancel:
					pairs_of(m).touch("chaos", "blunt", at)
				else:
					m.wizard(1).f.teleport(Vector3(at.x, 0.0, at.z - 4.3), true)
				await Kit.steps(self, HZ + 27)
				t.eq(marks.has("scrambled"), cancel, "only local chaos destroys the clock")
				t.eq(marks.has("replay"), not cancel, "a vacated mark still settles")
				t.check(not marks.has("second_hit"), "the replay never follows a departing player")
		await Kit.close(self, m)


func test_time_answers_the_moving_body_and_ward_stops_it_whole() -> void:
	var m := await duel()
	var c := await _paid(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown.front()
		pairs_of(m).touch("time", "blunt", p.pos)
		t.check(marks.has("rewound") and not p.in_flight() and not c.rewind.is_empty(), "a harmless visual rewind")
		await Kit.steps(self, HZ)
		t.check(not marks.has("pinned"), "no clock after reversal")
	await Kit.close(self, m)
	m = await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var rival := await rival_casts(m, BOOK.reprise)
	if t.check(is_instance_valid(rival) and rival.ev.mana_before > rival.ev.mana_after, "the other seat pays too"):
		var marks: Dictionary = rival.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("first_hit") and not marks.has("pinned"), "no second strike behind a Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_bot_prefers_the_still_target_without_a_ward() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "a real bot"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false, "airborne": false, "drawing": false, "down": false, "vel": Vector3.ZERO}
		var ready := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "chaos+time")
		t.check(ready.call(), "a still rival could be hit twice")
		foe.ward = true
		t.check(not ready.call(), "save it against Ward")
		foe.ward = false
		foe.vel = Vector3(5, 0, 0)
		t.check(not ready.call(), "a runner will be gone")
	await Kit.close(self, m)
