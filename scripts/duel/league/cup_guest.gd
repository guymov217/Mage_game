extends RefCounted
## A bracket is display data. Validate all entrants and previous results
## before switching a client out of an active duel or saving a title.
const Weekend := preload("res://scripts/duel/league/cup_weekend.gd")
const Draw := preload("res://scripts/duel/league/cup_draw.gd")
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const Store := preload("res://scripts/duel/league/league_store.gd")
var room := ""
var humans := 0
var size := 0
var me := -1
var best_of := 0
var bank := [0, 0]
var offset := 0
var view: Variant
var _address := ""
var _local_only := false
var _starts := 0
var _practice := false
var _account_key := ""


func hello(data: Dictionary, options: Dictionary) -> Dictionary:
	if not room.is_empty() or data.get("v") != Arenas.VERSION or not Store.valid_id(data.get("room")) \
			or not data.get("size") is int or data["size"] not in [8, 16] \
			or not data.get("humans") is int or data.humans < 1 or data.humans > data["size"]:
		return {}
	if data.has("weekend"):
		var event: Variant = data.weekend
		if not event is Dictionary or not event.get("start") is int or event.start < 0 or event.start > 4102444800 \
				or not event.get("rehearsal") is bool or event.get("start") == 0:
			return {}
		_starts = event.start
		_practice = event.rehearsal
		if not _practice:
			if not Store.valid_id(event.get("authority")) or data.humans != data["size"] \
					or posmod(_starts - Weekend.FIRST, Weekend.WEEK) != 0:
				return {}
			_account_key = "league_server_" + event.authority
	room = data.room
	humans = data.humans
	size = data["size"]
	_address = str(options.get("address", "")) + ":" + str(options.port)
	_local_only = options.get("probe", false)
	var pass_ := ""
	var saved: Variant = Save.get_value("ordan_cup_seat", {})
	if saved is Dictionary and saved.get("room") == room and saved.get("host") == _address and Store.valid_id(saved.get("ticket")):
		pass_ = saved.ticket
	var request := {"op": "cup_join", "room": room, "ticket": pass_, "v": Arenas.VERSION}
	if _starts > 0:
		request.weekend = _starts
		request.handle = str(Save.get_value(_account_key, "")) if not _account_key.is_empty() else ""
	return request


func register(data: Dictionary) -> bool:
	if room.is_empty() or data.get("room") != room or me >= 0 or not data.get("me") is int \
			or data.me < 0 or data.me >= humans or not Store.valid_id(data.get("ticket")):
		return false
	if not _account_key.is_empty():
		var old := str(Save.get_value(_account_key, ""))
		if not Store.valid_id(data.get("handle")) or (not old.is_empty() and data.handle != old):
			return false
		if old.is_empty():
			Save.set_value(_account_key, data.handle)
	else:
		Save.set_value("ordan_cup_seat", {"room": room, "host": _address, "ticket": data.ticket})
	me = data.me
	return true


func valid(d: Dictionary, old: Dictionary) -> bool:
	if me < 0 or d.get("room") != room or not is_same(d.get("me"), me) or not Draw.valid_snapshot(d.get("tree")) \
			or d.tree["size"] != size or d.tree.humans != humans or not d.get("session") is int or d.session < 0 \
			or not d.get("present") is Array or d.present.size() != humans or not d.get("names") is Array or d.names.size() != size \
			or not d.get("ms") is int or d.ms < 0 or d.ms > (Weekend.WEEK * 1000 if _starts > 0 and d.get("phase") == "register" else 180000) or not d.get("points") is int or not d.get("picked") is bool \
			or not d.get("phase") is String or d.phase not in ["register", "veto", "draft", "play", "result", "paused", "complete"] \
			or not d.get("arena") is String or (d.arena != "" and not Arenas.valid(d.arena, true)) \
			or not Draw._score_ok(d.get("score")) or d.score.max() > 3:
		return false
	if _starts > 0:
		var event: Variant = d.get("weekend")
		if not event is Dictionary or not is_same(event.get("start"), _starts) or not is_same(event.get("rehearsal"), _practice) \
				or not event.get("booked") is int or event.booked <= me or event.booked > humans \
				or not event.get("check_in") is bool or not Weekend.valid_award(event.get("award")):
			return false
		if not old.is_empty() and (event.booked < old.weekend.booked or event.award.points < old.weekend.award.points):
			return false
		for i in range(event.booked, humans):
			if d.present[i] != false:
				return false
	elif d.has("weekend"):
		return false
	if not old.is_empty():
		if d.session < old.session or d.tree.index < old.tree.index:
			return false
		for i in old.tree.index:
			if d.tree.bouts[i] != old.tree.bouts[i]:
				return false
	if d.phase == "complete" and d.tree.index != size - 1:
		return false
	if d.phase not in ["result", "complete"] and d.tree.index >= size - 1:
		return false
	if d.phase == "register" and (d.tree.index != 0 or d.session != 0):
		return false
	for i in size:
		if d.names[i] != ("Bot " if i >= humans else "Wizard ") + "ABCDEFGHIJKLMNOP"[i]:
			return false
		if i < humans and not d.present[i] is bool:
			return false
	var points := 0
	for row: Dictionary in d.tree.bouts:
		if row.winner == me and row.a >= 0 and row.b >= 0:
			points += 1
	return d.present[me] and d.points == points


func eligible(d: Dictionary) -> bool:
	if d.is_empty() or d.tree.index >= size - 1 or d.phase not in ["veto", "paused"]:
		return false
	var row: Dictionary = d.tree.bouts[d.tree.index]
	return me == row.a or me == row.b


func duel(data: Dictionary, d: Dictionary) -> bool:
	if not eligible(d) or not is_same(data.get("cup"), true) or not Arenas.valid(data.get("arena"), true) \
			or not Draw._score_ok(data.get("bank")) or not data.get("offset") is int or data.offset < 0 \
			or not data.get("session") is int or data.session != d.session + int(d.phase == "paused") \
			or not data.get("seat") is int or data.seat not in [0, 1]:
		return false
	var row: Dictionary = d.tree.bouts[d.tree.index]
	var length := 5 if d.tree.index == size - 2 else 3
	if not is_same(data.get("best_of"), length) or data.bank.max() > (length >> 1) or [row.a, row.b][data.seat] != me:
		return false
	best_of = length
	bank = data.bank.duplicate()
	offset = data.offset
	return true


func present(client: Node, d: Dictionary) -> void:
	if _local_only:
		return
	var previous: Variant = Save.get_value("ordan_cup_awards", {})
	var awards: Dictionary = previous.duplicate() if previous is Dictionary else {}
	# Retain one receipt for this private room, so replayed frames or a
	# returning guest never collect the same win twice.
	var old := int(awards.get("credited", 0)) if awards.get("room") == room and awards.get("me") == me else 0
	var champion: bool = d.phase == "complete" and d.tree.champion == me
	if _starts > 0:
		# The server owns the account award. A rehearsal, replay or walkover
		# never increments a private title or a league win.
		awards = d.weekend.award
	elif d.points > old or (champion and not awards.get("champion", false)):
		awards = {"room": room, "me": me, "credited": d.points, "points": int(awards.get("points", 0)) + maxi(0, int(d.points) - old),
			"champion": champion or bool(awards.get("champion", false))}
		Save.set_value("ordan_cup_awards", awards)
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(view):
		view = load("res://scripts/duel/league/cup_view.gd").open(client)
		view.veto_requested.connect(client.veto)
		view.leave_requested.connect(client._leave)
	var page := d.duplicate()
	page.title = awards.get("champion", false)
	view.show_cup(page)


func hide() -> void:
	if is_instance_valid(view):
		view.hide()
