extends Node
## One local job per clean process. Run via tools/phase6_soak.py. Only smoke
## and fault fixtures may shorten play or inject outcomes. Full games use
## unmodified timers, scores, damage, movement, mana and recognition.

const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Draft := preload("res://scripts/duel/duel_draft.gd")
const Cup := preload("res://scripts/duel/league/cup_draw.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const MODES := ["duel", "teams", "open", "cup", "coop"]

var mode := ""
var kind := ""
var sd := 0
var index := 0
var issue := ""
var stats := {}
var _pilot: DuelBot
var _pens: Array[BotHand] = []
var _signals := 0
var _casts := 0
var _draws := 0
var _returns := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	var home := OS.get_environment("ORDAN_SOAK_HOME").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if args.size() != i + 4 or DisplayServer.get_name() != "headless" or not home.is_absolute_path() \
			or not user.to_lower().begins_with(home.to_lower() + "/") \
			or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		printerr("Expected an isolated headless profile. Use tools/phase6_soak.py")
		get_tree().quit(2)
		return
	mode = args[i]
	kind = args[i + 1]
	sd = int(args[i + 2])
	index = int(args[i + 3])
	if mode not in MODES or kind not in ["full", "smoke", "fault"] or sd <= 0 or index < 0:
		get_tree().quit(2)
		return
	seed(sd)
	await get_tree().physics_frame
	if kind == "fault":
		await _abnormal()
	elif mode == "cup":
		await _bracket()
	else:
		stats = await _play(_settings(), sd)
	print("SOAK_RESULT ", JSON.stringify({"mode": mode, "kind": kind, "index": index,
		"seed": sd, "passed": issue == "", "error": issue, "stats": stats}))
	get_tree().quit(0 if issue == "" else 1)


func _require(ok: bool, why: String) -> void:
	if not ok and issue == "":
		issue = why


func _settings() -> Dictionary:
	var o := {"mode": "bot", "foe": "bot", "players": 2, "bot_tier": 2 + index % 4,
		"arena": Arenas.CASUAL[index % Arenas.CASUAL.size()]}
	match mode:
		"teams", "open":
			o.training = true
			o.teams = mode == "teams"
			o.open_arena = mode == "open"
			o.players = 4 + 2 * (index % 2) if o.teams else 4 + index % 5
			# Shift the map once per complete seating cycle. A six-map
			# rotation must visit every seat count, including eight.
			var sizes := 2 if o.teams else 5
			var turn := index % sizes + floori(float(index) / sizes)
			o.arena = Arenas.GROUP[turn % Arenas.GROUP.size()]
		"coop":
			o.coop = true
			o.players = 1 + index % 4
			o.difficulty = 1 + index % 3
			o.arena = Arenas.CASUAL[(index + floori(float(index) / 6)) % Arenas.CASUAL.size()]
			o.dedicated = o.players > 1
			o.mode = "net" if o.dedicated else "coop"
		"duel":
			o.bans = _bans(sd)
	return o


func _bans(value: int) -> Array:
	var draft := Draft.new()
	var pool := Draft.allowed([])
	_require(draft.pick(0, pool[value % pool.size()]) and draft.reveal().is_empty(), "early draft reveal")
	_require(draft.pick(1, pool[(value + 1) % pool.size()]) and draft.ready(), "draft did not close")
	return draft.reveal()


func _bracket() -> void:
	var draw := Cup.new()
	var count := 8 + 8 * (index % 2)
	# Every entrant occupies a player seat, driven here by DuelBot. This
	# prevents byes and the normal CPU-only shortcut from counting as play.
	_require(draw.setup(count, count, sd), "registration")
	stats = {"players": count, "rounds": 0, "casts": 0, "bouts": [], "champion": -1}
	while not draw.done() and issue == "":
		var pair := draw.pair()
		var best := draw.best_of()
		var match_seed := 1 + (hash([sd, draw.index, pair]) & 0x3fffffff)
		var first: String = Arenas.RANKED[match_seed % Arenas.RANKED.size()]
		var second: String = Arenas.RANKED[(match_seed >> 4) % Arenas.RANKED.size()]
		var arena := draw.choose_map(first, second)
		_require(arena in Arenas.RANKED and (first != second or arena != first), "veto ignored")
		if issue != "":
			return
		var result := await _play({"mode": "net", "dedicated": true, "foe": "dummy",
			"players": 2, "cup": true, "arena": arena, "bans": _bans(match_seed),
			"rounds_to_win": (best + 1) >> 1, "max_rounds": best,
			"tiers": [2 + int(pair[0]) % 4, 2 + int(pair[1]) % 4]}, match_seed)
		stats.bouts.append(result)
		stats.rounds += result.rounds
		stats.casts += result.casts
		if issue != "" or result.winner not in [0, 1]:
			_require(false, "unresolved bout")
			return
		_require(draw.record(pair[result.winner], "played", arena, result.score)
			and Cup.valid_snapshot(draw.snapshot()), "bracket rejected a played bout")
	stats.champion = draw.champion
	_require(draw.done() and draw.champion >= 0 and draw.points(draw.champion) == (3 if count == 8 else 4),
		"missing champion or incorrect path")


func _attach(m: DuelMatch) -> void:
	var rs := DuelMatch.round_seed(m.opts.seed, m.round_i)
	for cs: Caster in m.casters:
		cs.cast.connect(_cast)
		cs.input.stroke_started.connect(_draw)
		_require(cs.schools_banned == m.opts.get("bans", []), "ban lost during rebuild")
	if mode == "coop":
		_pens.clear()
		for s in m.opts.players:
			var ci: CasterInput = m.inputs[s]
			ci.human = false
			ci.frame_clock = true
			ci.cam.frame_clock = true
			ci.tremor_seed = hash([rs, s])
			_pens.append(BotHand.new(ci.tremor_seed))
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
	elif mode == "cup":
		for s in 2:
			DuelBot.drive(m.court, m.casters[s], m.opts.tiers[s], rs)
	else:
		_pilot = DuelBot.drive(m.court, m.casters[0], 2 + (index + 1) % 4, rs)


func _returned(slot: int, m: DuelMatch) -> void:
	_returns += 1
	_require(m.protected_until[slot] > m.clock and not m.is_out(slot), "invalid fresh life")
	if mode == "coop":
		_pens[slot] = BotHand.new(hash([sd, slot, m.life[slot]]))
	elif mode == "open" and slot == 0:
		# OpenArena automatically replaces the other training bots. Slot 0
		# is normally a human. Retire its driver before this physics step.
		var tier := _pilot.tier
		m.court.remove_child(_pilot)
		_pilot.queue_free()
		_pilot = DuelBot.drive(m.court, m.casters[slot], tier, hash([sd, slot, m.life[slot]]))


func _draw(_hand: int, _point: Vector3) -> void:
	_draws += 1


func _cast(ev: CastEvent) -> void:
	if ev.stroke != null and ev.stroke.size() > 2:
		_casts += 1


func _ended(winner: int, score: Array, m: DuelMatch) -> void:
	_signals += 1
	_require(m.decided and m.phase == "match_over" and winner == m.winner and score == m.score, "stale verdict")



## PvP bots have no creature perception. This simple driver can see enemy
## positions directly. It must still turn, draw, pay mana and land a hit.
func _hunt(m: DuelMatch) -> void:
	for slot in m.score.size():
		if m.is_out(slot):
			continue
		var ci: CasterInput = m.inputs[slot]
		var hand := _pens[slot]
		if hand.path != null:
			hand.advance(ci)
			continue
		var origin := m.wizard(slot).f.torso.global_position
		var aim := Vector3.INF
		var gap := INF
		for enemy: Creature in m.coop_rules.beasts.active:
			var dist := origin.distance_to(enemy.pos())
			if dist < gap:
				gap = dist
				aim = enemy.pos()
		if not aim.is_finite():
			ci.move_axis = Vector2.ZERO
			continue
		var side := -1.0 if (floori(m.clock / 2.0) + slot) % 2 == 0 else 1.0
		ci.move_axis = Vector2(0.35 * side, 1.0 if gap > 4.0 else 0.0).normalized()
		var facing := BotAim.turn(ci, aim, Vector2.ZERO, 420.0, 1.0 / Engine.physics_ticks_per_second)
		if not facing or ci.wand_hand() < 0:
			continue
		if ci.charged():
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
		elif (m.casters[slot] as Caster).pool.mana >= 15.0:
			hand.start(ci, {"symbols": ["M"], "ending": "bolt", "noise": 0.15,
				"size": 0.26, "feint": false, "echo": false}, get_viewport().get_visible_rect().size, 0.0)


func _sample(m: DuelMatch) -> void:
	_require(is_finite(m.clock) and m.clock >= 0.0 and m.court.wizards.size() == m.opts.players,
		"invalid clock or roster")
	for slot in m.score.size():
		var cs: Caster = m.casters[slot]
		_require(m.score[slot] >= 0 and is_finite(cs.pool.mana), "invalid score or mana")
		if m.is_out(slot):
			continue
		var body := m.wizard(slot).f.torso
		_require(is_instance_valid(body) and body.global_position.is_finite() and body.linear_velocity.is_finite(),
			"invalid live body")


func _smoke(m: DuelMatch) -> void:
	if mode == "coop":
		Fast.accelerate(m)
		if m.clock > 2.5:
			Fast.defeat(m)
	elif mode == "cup":
		# Do not spend minutes waiting for a draw to resolve in a quick check.
		if m.clock > (2.4 if m.max_rounds() == 5 and m.round_i == 1 else 0.2):
			m.court.rules._out(m.wizard(m.opts.seed % 2), "ko")


func _play(o: Dictionary, match_seed: int) -> Dictionary:
	o.merge({"headless": true, "probe": true, "seed": match_seed})
	if kind == "smoke":
		o.merge({"round_s": 4.0, "final_test_at_s": 3.0, "between_s": 0.1})
	var m := DuelMatch.start(self, o)
	if kind == "smoke" and mode == "open":
		m.opts.round_s = 5.0
	_require(m.opts.players == o.players and m.opts.arena == o.arena
		and m.opts.coop == (mode == "coop") and m.opts.teams == (mode == "teams")
		and m.opts.open_arena == (mode == "open") and m.opts.training == (mode in ["teams", "open"]),
		"unexpected mode fallback")
	_require(m.court.has_meta(&"coop_boss_roster") == (mode == "coop" and o.arena in ["lake", "library"]), "unexpected changed wave roster")
	_signals = 0
	_casts = 0
	_draws = 0
	_returns = 0
	m.match_ended.connect(_ended.bind(m))
	m.respawned.connect(_returned.bind(m))
	var seen := 0
	var wave := 0
	var bosses := {}
	var last_progress := 0.0
	var hz := Engine.physics_ticks_per_second
	var cap := (m.round_s() + Tuning.f("duel.bow_timeout_s") + m.between_s() + 3.0) * (m.max_rounds() + (5 if mode == "cup" else 0))
	if mode == "coop":
		cap = 90.0 if kind == "smoke" else 1500.0
	for step in ceili(cap * hz):
		if issue != "" or m.phase == "match_over":
			break
		if not m._building:
			if seen != m.round_i:
				_require(m.phase == "bow" and m.round_i == seen + 1, "round barrier skipped")
				seen = m.round_i
				_attach(m)
			if step % hz == 0:
				_sample(m)
			if m.phase in ["fight", "final_test"]:
				if mode == "coop":
					var rules: Variant = m.coop_rules
					if rules.wave != wave:
						_require(rules.wave == wave + 1 and rules.cleared == wave, "wave skipped")
						wave = rules.wave
						last_progress = m.clock
					for enemy: Creature in rules.beasts.active:
						if enemy.boss:
							bosses[wave] = enemy.cid
					_require(m.clock - last_progress <= 210.0, "co-op stalled on wave %d" % wave)
					_hunt(m)
				if kind == "smoke":
					_smoke(m)
		await get_tree().physics_frame
	_require(m.phase == "match_over" and m.decided and _signals == 1, "terminal verdict missing or duplicated")
	_require(seen == m.rounds.size() and m.winner >= -1 and m.winner < m.score.size(), "invalid round history")
	if kind == "full":
		_require(_draws > 0 and _casts > 0, "no recognized combat strokes")
	if issue == "":
		_verify(m, bosses)
	var seconds := 0.0
	var causes := []
	var arrivals := 0
	for row: Dictionary in m.rounds:
		seconds += float(row.time_s)
		causes.append(row.cause)
	for entry: Dictionary in m.round_log:
		if entry.what == "creature":
			arrivals += 1
	var summary := {"arena": o.arena, "seed": match_seed, "players": o.players, "rounds": m.rounds.size(),
		"winner": m.winner, "score": m.score.duplicate(), "causes": causes, "seconds": snappedf(seconds, 0.001),
		"draws": _draws, "casts": _casts, "returns": _returns, "creatures": arrivals}
	if mode == "coop":
		summary.merge({"difficulty": o.difficulty, "wave": wave, "bosses": bosses})
	await Kit.close(self, m)
	return summary


func _verify(m: DuelMatch, bosses: Dictionary) -> void:
	var half := m.score.size() >> 1
	if mode == "coop":
		var cleared := int(m.coop_rules.cleared)
		_require((m.winner == 0 and m.last.cause == "survived" and cleared == 10)
			or (m.winner == -1 and m.last.cause == "wipe" and cleared < 10 and kind != "smoke"), "wrong expedition outcome")
		_require(m.score.count(cleared) == m.score.size(), "inconsistent co-op scores")
		if cleared >= 5:
			_require(bosses.get(5) == "forgotten_lecturer", "missing first boss")
		if cleared >= 10:
			var final_id := "devouring_cloud" if m.opts.arena == "lake" else ("open_tome" if m.opts.arena == "library" else "moth_mother")
			_require(bosses.get(10) == final_id, "missing final boss")
	elif mode == "open":
		var high := int(m.score.max())
		var lead := m.score.find(high) if m.score.count(high) == 1 else -1
		_require(m.winner == lead and m.last.cause in ["score", "draw", "time"], "wrong open arena winner")
		_require((m.last.cause == "score") == (high >= Tuning.i("open.score_target")), "incorrect point limit")
		var lives := 0
		for total: int in m.life:
			lives += total
		_require(lives == _returns, "missing life transition")
	else:
		var scored := [0, 0]
		for row: Dictionary in m.rounds:
			_require(row.winner_slot in [-1, 0, half], "unknown team leader")
			if row.winner_slot >= 0:
				scored[int(row.winner_slot != 0)] += 1
		for slot in m.score.size():
			_require(m.score[slot] == scored[int(slot >= half)], "round points diverged")
		var leader := -1 if scored[0] == scored[1] else (0 if scored[0] > scored[1] else half)
		_require(m.winner == leader, "match winner differs from score")
		_require(scored.max() == m.rounds_to_win() or (mode != "cup" and m.round_i == m.max_rounds()),
			"premature end")


# The real private-server disconnect policy. Intercept the final network
# broadcast only. No socket, account, lobby or rating store in this fixture.
class Referee extends "res://scripts/duel/league/league_server.gd":
	var verdicts := []

	func _finish(winner: int, leaver := -1) -> void:
		verdicts.append([winner, leaver])


func _abnormal() -> void:
	if mode == "cup":
		_missing_entrants()
		return
	var n := int({"duel": 2, "teams": 6, "open": 4, "coop": 3}[mode])
	var m := DuelMatch.start(self, {"seed": sd, "headless": true, "probe": true, "foe": "dummy",
		"mode": "net" if n > 2 else "bot", "players": n, "dedicated": n > 2, "arena": "lake",
		"party": mode in ["teams", "open"], "teams": mode == "teams", "open_arena": mode == "open",
		"coop": mode == "coop", "difficulty": 1})
	m.match_ended.connect(_ended.bind(m))
	var host := Referee.new()
	host.players = n
	host.teams = mode == "teams"
	host.open_arena = mode == "open"
	host.coop = mode == "coop"
	host._started = true
	host.m = m
	_require(m.score.size() == n, "fixture roster rejected")
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	_require(await Kit.wait_phase(self, m, "fight", 24), "bow barrier blocked")
	await Kit.steps(self, 12)
	if issue == "":
		match mode:
			"duel":
				stats.case_id = "duplicate_forfeit_mid_stroke"
				var pen: CasterInput = m.inputs[0]
				pen.press(pen.wand_hand())
				pen.look(Vector2(15, -35))
				_require(pen.drawing, "could not begin stroke")
				m.forfeit(0)
				m.forfeit(1)
				_require(_signals == 1 and m.winner == 1 and m.score == [0, 0]
					and m.last.cause == "forfeit" and not pen.drawing, "concession was not final")
			"teams":
				stats.case_id = "last_teammate_abandons"
				host._depart(1)
				host._depart(0)
				await Kit.steps(self, 4)
				_require(m.is_out(0) and m.is_out(1) and not m.is_out(2) and not m.decided
					and host.verdicts.is_empty(), "partial disconnect lost the match")
				host._depart(2)
				_require(host.verdicts == [[3, 2]], "empty team did not concede")
				stats.verdicts = host.verdicts
			"open":
				stats.case_id = "disconnect_before_respawn"
				m.credit(1, 0)
				m.court.rules._out(m.wizard(1), "ko")
				m.court.rules._out(m.wizard(2), "ko")
				host._depart(1)
				m.opts.round_s = m.clock + Tuning.f("open.respawn_s") + 1.0
				_require(await Kit.wait_phase(self, m, "match_over", 12 * Engine.physics_ticks_per_second),
					"timed result missing")
				_require(m.is_out(1) and not m.is_out(2) and m.life == [0, 0, 1, 0] and m.winner == 0
					and _signals == 1 and host.verdicts.is_empty(), "departed player returned or point lost")
				stats.lives = m.life.duplicate()
			"coop":
				stats.case_id = "departure_then_simultaneous_wipe"
				host._depart(2)
				m.court.rules._out(m.wizard(1), "ko")
				for i in 220:
					if m.coop_rules.wave == 2 and not m.coop_rules.beasts.active.is_empty():
						break
					Fast.accelerate(m)
					Fast.defeat(m)
					await Kit.steps(self, 1)
				_require(m.coop_rules.wave == 2 and not m.coop_rules.beasts.active.is_empty()
					and m.life == [0, 1, 0] and m.is_out(2), "return after disconnect failed")
				Fast.defeat(m)
				m.court.rules._out(m.wizard(0), "ko")
				m.court.rules._out(m.wizard(1), "ko")
				_require(await Kit.wait_phase(self, m, "match_over", 240), "wipe did not settle")
				_require(m.winner == -1 and m.last.get("cause") == "wipe" and m.score == [1, 1, 1]
					and _signals == 1 and host.verdicts.is_empty(), "wipe erroneously awarded wave")
				stats.lives = m.life.duplicate()
	stats.score = m.score.duplicate()
	host.free()
	await Kit.close(self, m)


func _missing_entrants() -> void:
	stats.case_id = "double_absence_and_forfeit"
	var draw := Cup.new()
	_require(draw.setup(8, 8, sd), "registration")
	_require(draw.record(Cup.BYE, "absent", "", [0, 0]), "double absence")
	_require(not draw.record(draw.pair()[0], "forfeit", "library", [2, 0]), "forfeit replaced a finished score")
	_require(draw.record(draw.pair()[1], "forfeit", "library", [1, 0]), "partial score not retained")
	while not draw.done() and issue == "":
		var pair := draw.pair()
		var winner := int(pair[1] if pair[0] == Cup.BYE else pair[0])
		_require(draw.record(winner, "absent", "", [0, 0]) and Cup.valid_snapshot(draw.snapshot()),
			"no-show blocked next round")
	_require(draw.done() and draw.champion >= 0 and draw.bouts[4].a == Cup.BYE
		and draw.bouts[4].winner == draw.bouts[1].winner and draw.bouts[1].score == [1, 0],
		"wrong bye or bracket winner")
	stats.champion = draw.champion
