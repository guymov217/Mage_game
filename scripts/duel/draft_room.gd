extends RefCounted
## Optional pre-match exchange. Neither choice leaves its computer until
## the host is locked. Only a full result may travel back to the guest.
## Rejoining preserves the commitments. Every subsequent build must carry
## exactly the same ordered pair, including when both schools are equal.
const Rules = preload("res://scripts/duel/duel_draft.gd")
const REVEAL_MS := 3100

var active := false
var bans: Array = []
var _parent: Node
var _view: Node
var _rules := Rules.new()
var _host := false
var _peer := 0
var _session := 0
var _choice := ""
var _host_locked := false
var _seen := false
var _until := 0


func _init(parent: Node, server: bool, session: int) -> void:
	_parent = parent
	_host = server
	_session = session


func _send(action: String, data := {}) -> void:
	data.merge({"op": "draft", "action": action, "session": _session})
	if _host:
		_parent.net.send_to(_peer, "duel_out", data)
	else:
		_parent.net.send_host("duel_in", data)


func begin(peer: int) -> void:
	active = true
	_peer = peer
	_seen = false
	_until = 0
	_parent._status_text("")
	if not is_instance_valid(_view) and DisplayServer.get_name() != "headless":
		_view = load("res://scripts/duel/draft_view.gd").open(_parent, 0 if _host else 1, _parent.arena)
		_view.connect("chosen", pick)
	if _host:
		_send("choose", {"locked": _host_locked})
		if _rules.ready():
			_reveal(_rules.reveal())


func pick(school: String) -> bool:
	if not _choice.is_empty() or not _rules.pick(0 if _host else 1, school):
		return false
	_choice = school
	if _host:
		_host_locked = true
		if active:
			_send("locked")
	elif active and _host_locked:
		_send("choice", {"school": _choice})
	return true


func receive(data: Dictionary) -> void:
	if not data.get("session") is int or data.session != _session or not data.get("action") is String:
		return
	var action: String = data.action
	if not _host and action == "choose" and not active and data.get("locked") is bool:
		begin(1)
		_host_locked = data.locked
		if _host_locked and _choice != "":
			_send("choice", {"school": _choice})
		return
	if not active:
		return
	if _host:
		if action == "choice" and _host_locked and data.get("school") is String and _rules.pick(1, data.school):
			_reveal(_rules.reveal())
		elif action == "seen" and matches(data.get("bans")):
			_seen = true
	elif action == "locked" and not _host_locked:
		_host_locked = true
		if _choice != "":
			_send("choice", {"school": _choice})
	elif action == "reveal" and _host_locked and _until == 0 and Rules.valid(data.get("bans")):
		if data.bans[1] == _choice and (bans.is_empty() or matches(data.bans)):
			_reveal(data.bans)


func _reveal(choices: Array) -> void:
	bans = choices.duplicate()
	_until = Time.get_ticks_msec() + REVEAL_MS
	if _host:
		_send("reveal", {"bans": bans})
	if is_instance_valid(_view):
		_view.call("show_result", bans.duplicate())


## The guest acknowledges only after its own reveal interval. Build the
## host court after both intervals, regardless of latency or frame rate.
func ready() -> bool:
	if not active or _until == 0 or Time.get_ticks_msec() < _until:
		return false
	if not _host and not _seen:
		_seen = true
		_send("seen", {"bans": bans})
	return _seen


func matches(value: Variant) -> bool:
	return Rules.valid(value) and value == bans


func accepts_build(value: Variant) -> bool:
	# The first build packet may have been lost after our acknowledgement.
	return _seen and matches(value)


func close() -> void:
	active = false
	if is_instance_valid(_view):
		_view.queue_free()
