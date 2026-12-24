extends RefCounted
## Local test evidence. Only enabled by a local output-directory setting.
## Never write names, Steam IDs, addresses, input samples or the room secret.
var folder := ""
var filename := ""
var summary := {}
var rtt: Array[float] = []
var _last_sample := -1
var _ward_counts := [0, 0]
var _round_i := -1
var _match: DuelMatch
var _active_round := -1
var _casting := []
var _reactions := []


static func session_id() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func attach(m: DuelMatch, role: String, session: int, extra_ms := 0) -> void:
	folder = OS.get_environment("ORDAN_DUEL_RESULTS")
	if folder.is_empty() or not folder.is_absolute_path() or role not in ["host", "guest", "bot"]:
		return
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_warning("Unable to create the local playtest results directory.")
		return
	filename = folder.path_join("Ordan_%d_%s.json" % [session, role])
	_match = m
	summary = {"version": 1, "game": "Ordan", "session": str(session), "role": role,
		"added_rtt_ms": extra_ms, "reconnects": 0, "finished": false, "rounds": [], "winner": -2,
		"score": [0, 0], "snapshots": 0, "trace_seen": [false, false], "ward_hits": [0, 0],
		"evidence": {"schema": 1, "arena": m.opts.get("arena", "courtyard"), "source": _source(m, role)}}
	if role == "bot":
		summary.bot_tier = m.opts.get("bot_tier", 2)
	if role == "host":
		summary.casting = []
		m.phase_changed.connect(_phase)
		_phase("bow", m.round_i)
	m.round_ended.connect(_round)
	m.match_ended.connect(_end)
	_save()


## Provenance only. A normal two-seat launch still requires both people's
## confirmation in the local survey. Old files without provenance remain
## readable for network comparison, never as human playtest evidence.
static func _source(m: DuelMatch, role: String) -> String:
	if role == "bot" or m.bot != null:
		return "bot"
	var flags := OS.get_cmdline_user_args()
	if m.opts.get("party", false) or m.opts.get("arena", "courtyard") != "courtyard" or m.opts.get("bans", []) != [] or not m.networked or m.headless() or DisplayServer.get_name() == "headless" \
			or m.opts.get("probe", false) or m.opts.get("clear_lane", false) \
			or "--probe" in flags or "--test" in flags or "--write-movie" in OS.get_cmdline_args() \
			or int(m.opts.get("local_slot", -1)) != (0 if role == "host" else 1) \
			or m.rounds_to_win() != 2 or m.max_rounds() != 3 or not is_equal_approx(m.round_s(), 90.0):
		return "simulation"
	return "network"


func _phase(phase: String, index: int) -> void:
	if phase != "bow" or index == _active_round or summary.finished:
		return
	_active_round = index
	_casting = []
	_reactions = []
	for slot in 2:
		var side := {"casts": 0, "clean": 0, "backfires": 0, "fizzled": 0, "refused": 0,
			"cancelled": 0, "readings": 0, "accuracy_sum": 0.0, "pairs": {}}
		_casting.append(side)
		var cs: Caster = _match.casters[slot]
		# Connected after DuelSpells.execute, once per fresh court. Counting
		# charge/release instead would count a dropped orb as a real choice.
		cs.cast.connect(_cast.bind(index, slot))
		cs.fizzled.connect(func(_s: Stroke, _p: Vector3, _why: String): side.fizzled += 1)
		cs.refused.connect(func(_ev: CastEvent): side.refused += 1)
		cs.cancelled.connect(func(_s: Stroke, _why: Dictionary): side.cancelled += 1)


func _cast(ev: CastEvent, index: int, slot: int) -> void:
	if summary.finished or index != _active_round or ev.spec == null or _match.phase not in ["fight", "final_test"]:
		return
	var side: Dictionary = _casting[slot]
	side.casts += 1
	if ev.result != null and not ev.result.echo:
		side.readings += 1
		side.accuracy_sum += clampf(ev.result.accuracy, 0.0, 1.0)
	if ev.spec.backfire:
		side.backfires += 1
	elif ev.spec.quality == RecognitionResult.Quality.CLEAN:
		side.clean += 1
	if ev.spec.payload.is_empty():
		return
	# The executor creates one reaction per deliberate ordered pair, shared
	# by all copies, fragments and beam ticks. A recognizer runner-up isn't
	# an intentional pairing. Include misses, walls and untriggered runes.
	var spells := _match.court.get_node("DuelSpells")
	for mix in spells.get_children():
		if mix.get_script() != DuelSpells.SpellMix or mix.spec != ev.spec:
			continue
		var key: String = mix.key
		if not side.pairs.has(key):
			side.pairs[key] = {"uses": 0, "contacts": 0, "blocked": 0, "missed": 0}
		side.pairs[key].uses += 1
		# Retain only two small contact ledgers. The effect may expire before
		# the round ends. No object ids or raw positions go into the report.
		_reactions.append([side.pairs[key], mix.touched, mix.blocked, _match.wizard(1 - slot).f.get_instance_id()])
		return


func _finish_casting() -> Array:
	for rx: Array in _reactions:
		if rx[2].has(rx[3]):
			rx[0].blocked += 1
		elif rx[1].has(rx[3]):
			rx[0].contacts += 1
		else:
			rx[0].missed += 1
	_reactions.clear()
	for side: Dictionary in _casting:
		side.accuracy_sum = snappedf(side.accuracy_sum, 0.0001)
	return _casting.duplicate(true)


func observe(frame: Dictionary, ping: float) -> void:
	if summary.is_empty() or summary.finished:
		return
	summary.snapshots += 1
	var now := Time.get_ticks_msec()
	if ping > 0 and is_finite(ping) and now - _last_sample > 750 and rtt.size() < 1000:
		rtt.append(ping)
		_last_sample = now
	if frame.round != _round_i:
		_round_i = frame.round
		_ward_counts = [0, 0]
	for i in 2:
		var hits := int(frame.fighters[i].get("ward_strikes", 0))
		if hits > _ward_counts[i]:
			summary.ward_hits[i] += hits - _ward_counts[i]
			_ward_counts[i] = hits
		if frame.fighters[i].has("line"):
			summary.trace_seen[i] = true


func reconnect() -> void:
	if not summary.is_empty() and not summary.finished:
		summary.reconnects += 1
		_save()


func _round(info: Dictionary) -> void:
	if summary.finished or info.round <= summary.rounds.size():
		return
	var row := {"round": info.round, "score": info.score.duplicate(), "winner": info.winner_slot,
		"cause": info.cause, "duration_s": snappedf(info.time_s, 0.001), "lost": info.voxels_lost.duplicate()}
	# Preserve the exact round verdict compared by the two-process gate.
	if summary.role == "host" and info.round == _active_round:
		summary.casting.append(_finish_casting())
	summary.rounds.append(row)
	summary.score = info.score.duplicate()
	_save()


func _end(winner: int, score: Array) -> void:
	summary.winner = winner
	summary.score = score.duplicate()
	summary.finished = true
	_save()


func _save() -> void:
	if not rtt.is_empty():
		var ordered := rtt.duplicate()
		ordered.sort()
		summary.median_rtt_ms = roundi(ordered[ordered.size() / 2])
	var file := FileAccess.open(filename, FileAccess.WRITE)
	if file == null:
		push_warning("Unable to write the local playtest report.")
		return
	file.store_string(JSON.stringify(summary, "  ") + "\n")
	file.close()
