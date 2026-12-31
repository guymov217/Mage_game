extends Node
## Friends' battles play with the academy's book (Guy, 31 Dec): what used to work only in the School Lab. One option of
## DuelMatch, `full_magic`, opens it: the room asks and this file alone decides. Ranked, exams, the cup, co-op, the
## campaign, the deathmatch and the public party queue never hold it.

## A room that is any of these is never a friends' room, whatever it asks for. `book`: it chose its own symbols.
const CLOSED := ["ranked", "doubles", "cup", "coop", "open_arena", "rector", "rival_lesson", "evaluate_maps", "playback",
	"ghost", "school_lab", "book", "scroll_trial", "demo"]


## `o`: what the caller asked for. `m`: the match once its players, teams and party are settled.
static func accepts(o: Dictionary, m: DuelMatch) -> bool:
	if not is_same(o.get("full_magic"), true) or m.rector:
		return false
	for key: String in CLOSED:
		var v: Variant = o.get(key, false)
		if not (v is bool and v == false):
			return false
	if m.opts.teams:
		if m.opts.players != 4:
			return false
	elif not m.opts.party or m.opts.players not in [2, 3, 4]:
		return false
	# Bots in the seats of a networked room (docs/plans/friends_room.md) are not built yet. Closed until they are.
	return not (m.networked and bool(o.get("hosted", false)))


static func on(m: DuelMatch) -> bool:
	return is_instance_valid(m) and is_same(m.opts.get("full_magic"), true)
