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
	summary = {"version": 1, "game": "Ordan", "session": str(session), "role": role,
		"added_rtt_ms": extra_ms, "reconnects": 0, "finished": false, "rounds": [], "winner": -2,
		"score": [0, 0], "snapshots": 0, "trace_seen": [false, false], "ward_hits": [0, 0]}
	if role == "bot":
		summary.bot_tier = m.opts.get("bot_tier", 2)
	m.round_ended.connect(_round)
	m.match_ended.connect(_end)
	_save()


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
	summary.rounds.append({"round": info.round, "score": info.score.duplicate(), "winner": info.winner_slot,
		"cause": info.cause, "duration_s": snappedf(info.time_s, 0.001), "lost": info.voxels_lost.duplicate()})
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
