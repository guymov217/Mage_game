extends RefCounted
## What kind of fight a DuelMatch is, and what that kind shows, decided here and nowhere else.
## THE FOE'S SPELL NAME (docs/tech/glyph_reading.md D4, Guy, 24 December 2026): shown in practice, never in any other fight.
## A kind that is not in NAMES_FOE hides it, and so does a fight this file does not recognise ("").

## Practice: an offline fight against a bot begun at the training dais, a tower's practice, the demo's bout or
## `--duel-bot`; and the school lab (two schools at will against a bot, a scroll's exhibition).
const NAMES_FOE := ["practice", "school_lab"]


## "practice" | "school_lab" | "duel" (the hub's own duel) | "chapter" | "rector" | "ranked" | "cup" | "network" | "coop" |
## "room" (more than two) | "replay" | "" (not known: treated as a real fight).
static func of(m: DuelMatch) -> String:
	if not is_instance_valid(m):
		return ""
	var o := m.opts
	for kind: String in ["ranked", "cup", "coop"]:
		if o.get(kind, false):
			return kind
	if m.networked or o.get("mode", "bot") != "bot" or o.get("replica", false) or o.get("dedicated", false) \
			or int(o.get("local_slot", 0)) != 0:
		return "network"
	if o.get("playback", false) or o.get("ghost", false):
		return "replay"
	if m.rector:
		return "rector"
	if int(o.get("players", 2)) != 2:
		return "room"
	if o.get("foe", "bot") != "bot":
		return ""
	var session := m.get_parent() as AcademySession
	if session != null and session.duel_mode != "training":
		return session.duel_mode
	if o.get("school_lab", false):
		return "school_lab"
	return "practice" if session != null or is_same(o.get("practice"), true) else ""


static func names_foe(m: DuelMatch) -> bool:
	return of(m) in NAMES_FOE
