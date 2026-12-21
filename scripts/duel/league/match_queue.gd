extends RefCounted
## Oldest compatible pair first. The queues never mix. A new player
## cannot age out of protection by waiting for a veteran to become free.
const PROTECTED_GAMES := 10
var entries := {}


func add(peer: int, ranked: bool, profile: Dictionary, gamepad := false, party := false) -> bool:
	if peer <= 1 or entries.has(peer) or profile.is_empty() or (ranked and (party or not profile.eligible)):
		return false
	entries[peer] = {"ranked": ranked, "party": party, "newcomer": not party and not ranked and profile.games < PROTECTED_GAMES,
		"pad": ranked and gamepad, "rating": profile.rating}
	return true


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.party == b.party and a.ranked == b.ranked and a.newcomer == b.newcomer and a.pad == b.pad


func position(peer: int) -> int:
	if not entries.has(peer):
		return 0
	var n := 0
	for other: int in entries:
		if _same(entries[peer], entries[other]):
			n += 1
		if other == peer:
			break
	return n


func take() -> Array:
	for a: int in entries.keys():
		var choice := 0
		var distance := INF
		for b: int in entries:
			if a == b or not _same(entries[a], entries[b]):
				continue
			var delta := absf(entries[a].rating - entries[b].rating) if entries[a].ranked else 0.0
			if delta < distance:
				choice = b
				distance = delta
		if choice > 0:
			var ranked: bool = entries[a].ranked
			var party: bool = entries[a].party
			entries.erase(a)
			entries.erase(choice)
			return [a, choice, ranked, party]
	return []
