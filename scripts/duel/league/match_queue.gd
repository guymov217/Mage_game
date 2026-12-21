extends RefCounted
## Oldest compatible pair first. The queues never mix. A new player
## cannot age out of protection by waiting for a veteran to become free.
const PROTECTED_GAMES := 10
var entries := {}


func add(peer: int, ranked: bool, profile: Dictionary, gamepad := false, party := false, doubles := false) -> bool:
	if doubles and (not ranked or not profile.has("doubles")):
		return false
	if peer <= 1 or entries.has(peer) or profile.is_empty() or (ranked and (party or not profile.eligible)):
		return false
	entries[peer] = {"ranked": ranked, "party": party, "newcomer": not party and not ranked and profile.games < PROTECTED_GAMES,
		"pad": ranked and gamepad, "doubles": doubles, "rating": profile.doubles.rating if doubles else profile.rating}
	return true


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a.doubles == b.doubles and a.party == b.party and a.ranked == b.ranked and a.newcomer == b.newcomer and a.pad == b.pad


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


## Offer the oldest ranked teammate the three nearest opponents in
## their device pool. With four selected, try all three partitions and
## minimise the difference between the two sides' pre-match mean ratings.
func _four(first: int) -> Array:
	var neighbours := []
	for peer: int in entries:
		if peer != first and _same(entries[first], entries[peer]):
			var delta := absf(entries[first].rating - entries[peer].rating)
			var order := neighbours.size()
			while order > 0 and neighbours[order - 1][0] > delta:
				order -= 1
			neighbours.insert(order, [delta, peer])
	if neighbours.size() < 3:
		return []
	var quartet := []
	var gap := INF
	for i in 3:
		var mate: int = neighbours[i][1]
		var b: int = neighbours[(i + 1) % 3][1]
		var c: int = neighbours[(i + 2) % 3][1]
		var skew := absf(entries[first].rating + entries[mate].rating - entries[b].rating - entries[c].rating)
		if skew < gap:
			quartet = [first, mate, b, c]
			gap = skew
	for peer: int in quartet:
		entries.erase(peer)
	return quartet + [true, false]


## Two or four seats in team order followed by ranked and party flags.
func take() -> Array:
	for a: int in entries.keys():
		if entries[a].doubles:
			var team := _four(a)
			if not team.is_empty():
				return team
			continue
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
