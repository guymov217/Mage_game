class_name LobbyChat
extends RefCounted
## What is said in a room's waiting room: a typed line, or one of a few quick phrases sent as a number (so that each reader has it in his own language). A guest's word goes to the host, who
## makes it safe, puts a name to it and tells everyone; a guest takes only the host's word. Pure, so that the host's rules can be tried without a room.

const MAX_LEN := 140        # letters in a line
const KEEP := 60            # lines a room's log keeps
const GAP_MS := 600         # the least between two lines of one speaker
## The quick phrases, in English as the catalog has them (shown through Loc.t); a message carries the number.
const PHRASES := ["Ready!", "Wait for me", "Let's go", "Good fight!", "I need healing", "Follow me"]

## A line from the wire as it may be shown: plain letters (no markup brackets, no control characters, runs of spaces folded), MAX_LEN at most. "" when nothing is left.
static func clean_text(v) -> String:
	var src := String(v) if (v is String or v is StringName) else ""
	var t := ""
	var gap := true
	for ch in src.left(MAX_LEN * 4):
		var c := ch.unicode_at(0)
		if c < 32 or c == 127 or ch == "[" or ch == "]":
			c = 32
			ch = " "
		if ch == " ":
			if gap:
				continue
			gap = true
		else:
			gap = false
		t += ch
		if t.length() >= MAX_LEN:
			break
	return t.strip_edges()

## A message as the room keeps it: {from, name, t} for a typed line, {from, name, q} for a quick phrase; {} when it is neither (`data` is what came, `who` the name already cleaned).
static func entry(from: int, who: String, data) -> Dictionary:
	if not (data is Dictionary):
		return {}
	if data.has("q"):
		var q := int(Net.num(data.get("q"), -1.0))
		return {"from": from, "name": who, "q": q} if q >= 0 and q < PHRASES.size() else {}
	var t := clean_text(data.get("t", ""))
	return {"from": from, "name": who, "t": t} if t != "" else {}

## What an entry says, in this player's language.
static func text_of(e: Dictionary) -> String:
	if e.has("q"):
		var q := clampi(int(e.q), 0, PHRASES.size() - 1)
		return Loc.t(PHRASES[q])
	return String(e.get("t", ""))

## One more line in a log of the last KEEP.
static func add(log: Array, e: Dictionary) -> void:
	if e.is_empty():
		return
	log.append(e)
	while log.size() > KEEP:
		log.pop_front()

## Whether `id` may speak now: not within GAP_MS of his last line (`last`: id -> ms, kept by the one who asks).
static func allowed(last: Dictionary, id: int, now_ms: int) -> bool:
	if now_ms - int(last.get(id, -1000000)) < GAP_MS:
		return false
	last[id] = now_ms
	return true
