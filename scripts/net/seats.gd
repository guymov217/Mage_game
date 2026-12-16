class_name Seats
extends RefCounted
## The places a room keeps for guests whose connection dropped (a blip of the line, a crash, a game started again): each is his for KEEP_MS, by a word he made when he first came in
## (`new_token`, sent in his hello), so that he comes back to his own place in the room (its order, its colour) and nobody else takes it meanwhile. A guest who leaves of his own accord, or
## whom the host turns out, keeps none. Pure bookkeeping: the clock is handed in, so a test can run it as fast as it likes.

const KEEP_MS := 120000
const MOST := 8

var _by := {}   # token -> {name, seq, until}

## A word for a guest to prove it is he who comes back: sixteen hex digits from the system's own source, not the game's random stream (a fight's replay is not touched).
static func new_token() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()

## A token from the wire: 8 to 32 lower-case hex digits, else "" (no token: he comes in as a stranger).
static func clean_token(v) -> String:
	if not (v is String):
		return ""
	var s := String(v)
	if s.length() < 8 or s.length() > 32:
		return ""
	for ch in s:
		var c := ch.unicode_at(0)
		if not ((c >= 48 and c <= 57) or (c >= 97 and c <= 102)):
			return ""
	return s

func _expire(now_ms: int) -> void:
	for t in _by.keys():
		if now_ms >= int(_by[t].until):
			_by.erase(t)

## Keeps a place for `token` (the guest `who`, the `seq`th to come in). False when there is no token or the room already keeps as many as it may.
func keep(token: String, who: String, seq: int, now_ms: int) -> bool:
	_expire(now_ms)
	if token == "" or (not _by.has(token) and _by.size() >= MOST):
		return false
	_by[token] = {"name": who, "seq": seq, "until": now_ms + KEEP_MS}
	return true

## The place kept for `token`, given up to him ({} when there is none, or it has run out).
func take(token: String, now_ms: int) -> Dictionary:
	_expire(now_ms)
	if token == "" or not _by.has(token):
		return {}
	var s: Dictionary = _by[token]
	_by.erase(token)
	return s

func has(token: String, now_ms: int) -> bool:
	_expire(now_ms)
	return token != "" and _by.has(token)

## How many places are kept now.
func count(now_ms: int) -> int:
	_expire(now_ms)
	return _by.size()

## The places kept, in the order their guests came in: [{token, name, seq, left}] (`left`: seconds to go).
func list(now_ms: int) -> Array:
	_expire(now_ms)
	var out := []
	for t in _by:
		out.append({"token": t, "name": _by[t].name, "seq": _by[t].seq, "left": maxf(0.0, float(int(_by[t].until) - now_ms) / 1000.0)})
	out.sort_custom(func(a, b): return int(a.seq) < int(b.seq))
	return out

func drop(token: String) -> void:
	_by.erase(token)

func clear() -> void:
	_by.clear()
