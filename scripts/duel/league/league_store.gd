extends RefCounted
## One local writer on the duel authority. Only completed server results
## and a trusted first-lesson attestation may change these records.
## DESIGN 1844-1850. Ordinary wins and the lesson survive season changes.

const Rating := preload("res://scripts/duel/league/league_rating.gd")
const DEFAULT_PATH := "user://league.json"
const WIN_REQUIREMENT := 10
const PLACEMENTS := 5
const RANKS := ["Initiate", "Student", "Scholar", "Magister", "Archmage"]
# Initial tuning. DESIGN names the ranks but leaves their cutoffs open.
const CUTS := [1300.0, 1500.0, 1700.0, 1900.0]

## Public identity of this ledger, independent of address, port or hostname.
## It is never a bearer handle and cannot stand in for one.
var server_id: String:
	get:
		return _server_id
var _server_id := ""
var _evaluation := false
var _path := ""
var _players := {}
var _settled := {}


func ledger_path() -> String:
	return _path


static func valid_id(id: Variant) -> bool:
	if not id is String or id.length() != 32:
		return false
	for digit: String in id:
		if not "0123456789abcdef".contains(digit):
			return false
	return true


## Issue a handle only after the new record is on disk. A read of an
## unknown profile never registers it, even if its shape is valid.
func issue() -> String:
	if _path.is_empty():
		return ""
	var crypto := Crypto.new()
	for attempt in 4:
		var id := crypto.generate_random_bytes(16).hex_encode()
		if not valid_id(id) or id == _server_id or _players.has(id):
			continue
		var players := _players.duplicate()
		players[id] = _player(id, _season())
		return id if _commit(players, _settled) else ""
	return ""


func known(id: String) -> bool:
	return not _path.is_empty() and valid_id(id) and _players.has(id)


static func _match_key(key: Variant) -> bool:
	return key is String and key.length() <= 128 and not key.strip_edges().is_empty()


static func season_for(unix_seconds: int) -> String:
	var utc := Time.get_datetime_dict_from_unix_time(unix_seconds)
	return "%04d-Q%d" % [utc.year, 1 + floori((float(utc.month) - 1.0) / 3.0)]


func _season() -> String:
	return season_for(int(Time.get_unix_time_from_system()))


static func rank_for(rating: float, placements: int) -> String:
	var tier := 0
	if placements >= PLACEMENTS:
		for cut: float in CUTS:
			if rating >= cut:
				tier += 1
	return RANKS[tier]


func _eligible(p: Dictionary) -> bool:
	return _evaluation or (p.lesson and p.wins >= WIN_REQUIREMENT)


## The public snapshot omits private volatility and has no live references.
func profile(id: String) -> Dictionary:
	if not known(id):
		return {}
	var p := _player(id, _season())
	return {"rating": float(p.rating), "rd": float(p.rd), "season": p.season,
		"placements": int(p.placements), "rank": rank_for(p.rating, p.placements),
		"wins": int(p.wins), "games": int(p.games), "lesson": p.lesson, "eligible": _eligible(p)}


## Legacy ledgers gain the second rating only after the first ranked
## team game. The same quarter boundary resets both ladders.
static func _team_record(p: Dictionary) -> Dictionary:
	if p.has("doubles"):
		return p.doubles.duplicate()
	var record := Rating.initial()
	record.placements = 0
	return record


func doubles_profile(id: String) -> Dictionary:
	if not known(id):
		return {}
	var pair := _team_record(_player(id, _season()))
	return {"rating": float(pair.rating), "rd": float(pair.rd), "placements": int(pair.placements),
		"rank": rank_for(pair.rating, pair.placements)}


## Apply quarter boundaries lazily. A single timestamp covers all seats.
func _player(id: String, season: String) -> Dictionary:
	var p: Dictionary = _players.get(id, {})
	if p.get("season", "") == season:
		return p.duplicate()
	var fresh := Rating.initial()
	fresh.merge({"season": season, "placements": 0, "wins": p.get("wins", 0),
		"games": p.get("games", 0), "lesson": p.get("lesson", false)})
	return fresh


func lesson(id: String) -> bool:
	if not known(id):
		return false
	var p := _player(id, _season())
	if p.lesson:
		return true
	p.lesson = true
	var players := _players.duplicate()
	players[id] = p
	return _commit(players, _settled)


## True only on the first durable settlement. A duplicate cannot switch
## winners, queues or seats, even after restart or a change of season.
func settle(match_id: String, ids: Array, winner: int, ranked: bool) -> bool:
	if _path.is_empty() or not _match_key(match_id) or _settled.has(match_id):
		return false
	if ids.size() != 2 or not ids[0] is String or not ids[1] is String or ids[0] == ids[1]:
		return false
	if not known(ids[0]) or not known(ids[1]):
		return false
	if winner not in [-1, 0, 1]:
		return false
	var season := _season()
	var before := [_player(ids[0], season), _player(ids[1], season)]
	if ranked and (not _eligible(before[0]) or not _eligible(before[1])):
		return false
	var players := _players.duplicate()
	for seat in 2:
		var p: Dictionary = before[seat].duplicate()
		if ranked:
			var foe: Dictionary = before[1 - seat]
			var score := 0.5 if winner == -1 else (1.0 if winner == seat else 0.0)
			var result := {"rating": foe.rating, "rd": foe.rd, "score": score}
			p.merge(Rating.period(p, [result]), true)
			p.placements = mini(PLACEMENTS, p.placements + 1)
		else:
			p.games += 1
			if winner == seat:
				p.wins += 1
		players[ids[seat]] = p
	var matches := _settled.duplicate()
	matches[match_id] = true
	return _commit(players, matches)


## One 2v2 game is a single Glicko period and one placement. Each
## player faces one virtual opponent with the other side's mean rating
## and RMS uncertainty. All four see the same pre-match snapshot.
func settle_doubles(match_id: String, ids: Array, winner: int) -> bool:
	if _path.is_empty() or not _match_key(match_id) or _settled.has(match_id):
		return false
	if ids.size() != 4 or winner not in [-1, 0, 2]:
		return false
	var season := _season()
	var before := []
	var updated := _players.duplicate()
	for seat in 4:
		var id: Variant = ids[seat]
		if not id is String or ids.find(id) != seat or not known(id):
			return false
		var p := _player(id, season)
		if not _eligible(p):
			return false
		updated[id] = p
		before.append(_team_record(p))
	for seat in 4:
		var leader := 0 if seat < 2 else 2
		var left: Dictionary = before[2 - leader]
		var right: Dictionary = before[3 - leader]
		var result := {"rating": (left.rating + right.rating) * 0.5,
			"rd": sqrt((left.rd * left.rd + right.rd * right.rd) * 0.5),
			"score": 0.5 if winner < 0 else float(winner == leader)}
		var next := Rating.period(before[seat], [result])
		next.placements = mini(PLACEMENTS, before[seat].placements + 1)
		updated[ids[seat]].doubles = next
	var matches := _settled.duplicate()
	matches[match_id] = true
	return _commit(updated, matches)


## Return false on malformed files. Never silently start a second ledger.
func open(path: String = DEFAULT_PATH) -> bool:
	return _open(path, false)


## No custom path is accepted for test ratings. Check both path and
## on-disk mode so even a renamed ledger cannot cross between pools.
func open_evaluation(port: int) -> bool:
	return port >= 1024 and port <= 65535 and _open("user://arena_eval_%d.json" % port, true)


func _open(path: String, evaluation: bool) -> bool:
	_evaluation = evaluation
	_path = ""
	_server_id = ""
	_players = {}
	_settled = {}
	if path.strip_edges().is_empty():
		return false
	var dest := ProjectSettings.globalize_path(path)
	if DirAccess.dir_exists_absolute(dest):
		return false
	if not FileAccess.file_exists(dest):
		if FileAccess.file_exists(dest + ".bak"):
			# Interrupted between rotating the old file and installing its successor.
			if DirAccess.rename_absolute(dest + ".bak", dest) != OK:
				return false
		else:
			if DirAccess.make_dir_recursive_absolute(dest.get_base_dir()) != OK:
				return false
			_path = dest
			return _assign_identity()
	var f := FileAccess.open(dest, FileAccess.READ)
	if f == null:
		return false
	var parsed := JSON.new()
	var error := parsed.parse(f.get_as_text())
	f.close()
	if error != OK or not _valid_file(parsed.data) or not is_same(parsed.data.get("evaluation", false), _evaluation):
		return false
	_path = dest
	_players = parsed.data.players
	_settled = parsed.data.settled
	for p: Dictionary in _players.values():
		for key in ["games", "wins", "placements"]:
			p[key] = int(p[key])
		if p.has("doubles"):
			p.doubles.placements = int(p.doubles.placements)
	if not parsed.data.has("server_id"):
		return _assign_identity()
	_server_id = parsed.data.server_id
	return true


## New and legacy ledgers receive an ID once, before the server can
## announce it. Failed writes never expose a temporary identity.
func _assign_identity() -> bool:
	_server_id = Crypto.new().generate_random_bytes(16).hex_encode()
	if valid_id(_server_id) and not _players.has(_server_id) and _commit(_players, _settled):
		return true
	_server_id = ""
	_path = ""
	return false


static func _valid_file(data: Variant) -> bool:
	if not data is Dictionary or not (data.get("version") is float or data.get("version") is int) or data.version != 1:
		return false
	if not data.get("players") is Dictionary or not data.get("settled") is Dictionary:
		return false
	if data.has("server_id") and (not valid_id(data.server_id) or data.players.has(data.server_id)):
		return false
	for key in data.settled:
		if not _match_key(key) or not data.settled[key] is bool or not data.settled[key]:
			return false
	for id in data.players:
		var p: Variant = data.players[id]
		if not valid_id(id) or not p is Dictionary or not p.get("lesson") is bool:
			return false
		if not p.get("season") is String or p.season.length() != 7 or p.season.substr(4) not in ["-Q1", "-Q2", "-Q3", "-Q4"] or not p.season.left(4).is_valid_int():
			return false
		for key in ["rating", "rd", "volatility", "games", "wins", "placements"]:
			var n: Variant = p.get(key)
			if not (n is float or n is int) or not is_finite(n):
				return false
			if key in ["games", "wins", "placements"] and (n < 0 or n != floor(n) or n > 2147483647):
				return false
		if p.has("doubles"):
			if not p.doubles is Dictionary:
				return false
			for key in ["rating", "rd", "volatility", "placements"]:
				var number: Variant = p.doubles.get(key)
				if not (number is int or number is float) or not is_finite(number):
					return false
			var count: float = p.doubles.placements
			if count != floor(count) or count < 0 or count > PLACEMENTS or p.doubles.rd <= 0.0 or p.doubles.volatility <= 0.0:
				return false
		if p.wins > p.games or p.placements > PLACEMENTS or p.rd <= 0.0 or p.volatility <= 0.0:
			return false
	return true


## Publish players and the deduplication record together, after a durable
## file write. In-memory records change only when the replacement succeeds.
func _commit(players: Dictionary, matches: Dictionary) -> bool:
	var tmp := _path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var data := {"version": 1, "server_id": _server_id, "players": players, "settled": matches}
	if _evaluation:
		data.evaluation = true
	f.store_string(JSON.stringify(data, "", false, true))
	f.flush()
	var error := f.get_error()
	f.close()
	if error != OK:
		return false
	var backup := _path + ".bak"
	if FileAccess.file_exists(_path) and DirAccess.rename_absolute(_path, backup) != OK:
		return false
	if DirAccess.rename_absolute(tmp, _path) != OK:
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, _path)
		return false
	_players = players
	_settled = matches
	return true
