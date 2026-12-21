extends RefCounted
## One independent event ledger per league authority. Keep the permanent
## rewards and the entire draw in one transaction so a repeated match packet
## or a restarted referee cannot credit a win twice. No player supplied score.
const Store := preload("res://scripts/duel/league/league_store.gd")
const Draw := preload("res://scripts/duel/league/cup_draw.gd")
const WEEK := 7 * 86400
const FIRST := 2 * 86400 + 18 * 3600 # Unix epoch was a Thursday. Saturday 18:00 UTC.
const GRACE := 180
const REHEARSAL := 90
const RECOVER := 86400
var start := 0
var room := ""
var rehearsal := false
var registered := []
var checked := []
var _tree := {}
var _awards := {}
var _path := ""
var _ledger: Store


static func fixture(now: int) -> int:
	var current := now - posmod(now - FIRST, WEEK)
	return current if now < current + GRACE else current + WEEK


static func label(starts_at: int) -> String:
	return Time.get_datetime_string_from_unix_time(starts_at, true).left(16) + " UTC"


static func valid_award(a: Variant) -> bool:
	return a is Dictionary and a.size() == 2 and a.get("points") is int and a.points >= 0 and a.points < 2147483647 \
		and a.get("champion") is bool


static func _load(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var result: Variant = file.get_var(false)
	file.close()
	return result if result is Dictionary else {}


static func profile_for(store: Store, handle: String) -> Dictionary:
	var empty := {"points": 0, "champion": false}
	if not store.known(handle):
		return empty
	var path := store.ledger_path() + ".weekend"
	if not FileAccess.file_exists(path):
		path += ".bak"
	if not FileAccess.file_exists(path):
		return empty
	var data := _load(path)
	if data.get("authority") != store.server_id or not data.get("awards") is Dictionary:
		return empty
	var result: Variant = data.awards.get(handle)
	return result if valid_award(result) else empty


func open(store: Store, draw: Draw, now: int, practice := false) -> bool:
	rehearsal = practice
	_ledger = store
	start = now + REHEARSAL if practice else fixture(now)
	room = Crypto.new().generate_random_bytes(16).hex_encode()
	_awards = {}
	checked = []
	registered = []
	draw.setup(draw.size, draw.humans, hash(room))
	_tree = draw.snapshot()
	if rehearsal:
		return true
	if store.server_id.is_empty() or draw.size != draw.humans:
		return false
	_path = store.ledger_path() + ".weekend"
	if not FileAccess.file_exists(_path) and FileAccess.file_exists(_path + ".bak"):
		if DirAccess.rename_absolute(_path + ".bak", _path) != OK:
			return false
	if not FileAccess.file_exists(_path):
		return _commit([], [], _tree, {})
	var d := _load(_path)
	if not _valid(d):
		return false
	_awards = d.awards
	# Do not lose a draw, a booking or its reward by restarting the host.
	# A completed draw is sealed. A later launch opens the next event.
	if d.start < start and (now >= d.start + RECOVER or d.checked.is_empty() or d.tree.index == d.tree.size - 1):
		return _commit([], [], _tree, _awards)
	if d.start > start or d.tree.size != draw.size:
		return false
	room = d.room
	start = d.start
	registered = d.registered
	checked = d.checked
	_tree = d.tree
	draw.setup(draw.size, draw.humans, hash(room))
	for i in d.tree.index:
		var row: Dictionary = d.tree.bouts[i]
		if not draw.record(row.winner, row.reason, row.arena, row.score):
			return false
	return draw.snapshot() == _tree


func _valid(d: Dictionary) -> bool:
	if d.get("authority") != _ledger.server_id or not Store.valid_id(d.get("room")) \
			or not d.get("start") is int or posmod(d.start - FIRST, WEEK) != 0 \
			or not Draw.valid_snapshot(d.get("tree")) or d.tree.humans != d.tree.size \
			or not d.get("registered") is Array or d.registered.size() > d.tree.humans \
			or not d.get("checked") is Array or d.checked.size() not in [0, d.tree.humans] \
			or (d.tree.index > 0 and d.checked.is_empty()) or not d.get("awards") is Dictionary:
		return false
	for id in d.registered:
		if not Store.valid_id(id) or not _ledger.known(id) or d.registered.count(id) != 1:
			return false
	for i in d.checked.size():
		if not d.checked[i] is bool or (d.checked[i] and i >= d.registered.size()):
			return false
	for key in d.awards:
		if not Store.valid_id(key) or not _ledger.known(key) or not valid_award(d.awards[key]):
			return false
	return true


func _commit(bookings: Array, attendance: Array, tree: Dictionary, awards: Dictionary) -> bool:
	if not rehearsal:
		var f := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
		if f == null:
			return false
		f.store_var({"authority": _ledger.server_id, "room": room, "start": start,
			"registered": bookings, "checked": attendance, "tree": tree, "awards": awards}, false)
		f.flush()
		var err := f.get_error()
		f.close()
		if err != OK:
			return false
		if FileAccess.file_exists(_path + ".bak") and DirAccess.remove_absolute(_path + ".bak") != OK:
			return false
		if FileAccess.file_exists(_path) and DirAccess.rename_absolute(_path, _path + ".bak") != OK:
			return false
		if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
			if FileAccess.file_exists(_path + ".bak"):
				DirAccess.rename_absolute(_path + ".bak", _path)
			return false
	registered = bookings
	checked = attendance
	_tree = tree
	_awards = awards
	return true


func can_book(now: int) -> bool:
	return now < start and checked.is_empty() and registered.size() < _tree.humans


func reserve(handle: String, now: int) -> int:
	if not Store.valid_id(handle) or (not rehearsal and not _ledger.known(handle)):
		return -1
	var id := registered.find(handle)
	if id >= 0:
		return id
	if not can_book(now) or not _commit(registered + [handle], [], _tree, _awards):
		return -1
	return registered.size() - 1


func check_in(present: Array, now: int) -> bool:
	if now < start or not checked.is_empty() or present.size() != _tree.humans:
		return false
	for i in present.size():
		if not present[i] is bool or (present[i] and i >= registered.size()):
			return false
		if not present[i] and i < registered.size() and now < start + GRACE:
			return false
	return _commit(registered, present.duplicate(), _tree, _awards)


func advance(draw: Draw) -> bool:
	if checked.is_empty() or draw.index != _tree.index + 1:
		return false
	var tree := draw.snapshot()
	if not Draw.valid_snapshot(tree) or tree.size != _tree.size or tree.humans != _tree.humans:
		return false
	for i in _tree.index:
		if _tree.bouts[i] != tree.bouts[i]:
			return false
	var row: Dictionary = tree.bouts[_tree.index]
	var awards := _awards.duplicate()
	# Only wins against actual players on the court pay out. An empty
	# bracket cannot be farmed for points or championship titles.
	if not rehearsal and row.reason == "played" and row.a < registered.size() and row.b < registered.size() \
			and checked[row.a] and checked[row.b]:
		var id: String = registered[row.winner]
		var total := award(row.winner)
		total.points += 1
		total.champion = total.champion or draw.done()
		awards[id] = total
	return _commit(registered, checked, tree, awards)


func award(id: int) -> Dictionary:
	if id >= 0 and id < registered.size() and _awards.has(registered[id]):
		return _awards[registered[id]].duplicate()
	return {"points": 0, "champion": false}
