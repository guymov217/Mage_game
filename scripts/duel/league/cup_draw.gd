extends RefCounted
## A single-elimination cup in play order, with every round visible from
## registration onward. Entrant IDs survive seat changes between duels.
const Arenas := preload("res://scripts/duel/duel_arenas.gd")
const PENDING := -1
const BYE := -2

var size := 0
var humans := 0
var bouts: Array = []
var index := 0
var champion := PENDING
var _seed := 0


## Spreading the first seeds over alternating halves puts two friends on
## opposite sides and gives each a bot opponent while enough bots remain.
static func _seed_at(slot: int, capacity: int) -> int:
	var rank := 0
	while capacity > 1:
		rank = (rank << 1) | (slot & 1)
		slot >>= 1
		capacity >>= 1
	return rank


func setup(size_: int, humans_: int, seed_: int) -> bool:
	if size_ not in [8, 16] or humans_ < 1 or humans_ > size_:
		return false
	size = size_
	humans = humans_
	index = 0
	champion = PENDING
	_seed = seed_
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	# The first registrant opens the cup. Shuffle the other human seeds
	# and the bot seeds separately, without consuming game physics RNG.
	var ids := range(size)
	for i in range(size - 1, 0, -1):
		var j := rng.randi_range(humans if i >= humans else 1, i)
		var tmp: int = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	bouts.clear()
	for i in size - 1:
		var a := PENDING
		var b := PENDING
		if i < (size >> 1):
			a = ids[_seed_at(i * 2, size)]
			b = ids[_seed_at(i * 2 + 1, size)]
		bouts.append({"a": a, "b": b, "winner": PENDING, "reason": "", "arena": "", "score": [0, 0]})
	return true


func done() -> bool:
	return index >= bouts.size()


func pair() -> Array:
	return [] if done() else [bouts[index].a, bouts[index].b]


func best_of() -> int:
	if done():
		return 0
	return 5 if index == size - 2 else 3


## A lobby redraw, map timeout or repeated query cannot reroll a result.
func _pick(pool: Array, purpose: String) -> Variant:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, index, purpose])
	return pool[rng.randi_range(0, pool.size() - 1)]


func bot_winner() -> int:
	if done() or bouts[index].a < humans or bouts[index].b < humans:
		return PENDING
	return _pick(pair(), "bot")


func choose_map(veto_a: String, veto_b: String) -> String:
	if done():
		return ""
	var maps := Arenas.RANKED.duplicate()
	for choice in [veto_a, veto_b]:
		if choice != "" and not Arenas.valid(choice, true):
			return ""
		maps.erase(choice)
	# With just two competitive maps, opposite vetoes exhaust the pool.
	# Draw which veto stands. Never substitute an unranked arena.
	return _pick(Arenas.RANKED if maps.is_empty() else maps, "map")


static func _score_ok(score: Variant) -> bool:
	return score is Array and score.size() == 2 and score[0] is int and score[1] is int \
		and score[0] >= 0 and score[1] >= 0


static func _result_ok(a: int, b: int, count: int, target: int, winner: int, reason: String, arena: String, score: Array) -> bool:
	if not _score_ok(score) or winner not in [a, b, BYE] or winner == PENDING:
		return false
	if reason in ["absent", "forfeit"]:
		# No bot can fail to turn up. A double absence leaves its parent a
		# bye, which the referee advances explicitly for the whole lobby.
		if (a >= count and winner != a) or (b >= count and winner != b):
			return false
		return (arena == "" or Arenas.valid(arena, true)) and score[0] < target and score[1] < target \
			and ((a >= 0 and b >= 0) or score == [0, 0])
	if reason not in ["played", "simulated"] or a < 0 or b < 0 or winner < 0 or not Arenas.valid(arena, true):
		return false
	if (reason == "simulated") != (a >= count and b >= count):
		return false
	var seat := 0 if winner == a else 1
	return score[seat] == target and score[1 - seat] < target


func record(winner: int, reason: String, arena: String, score: Array) -> bool:
	if done():
		return false
	var row: Dictionary = bouts[index]
	var target := (best_of() + 1) >> 1
	if not _result_ok(row.a, row.b, humans, target, winner, reason, arena, score):
		return false
	row.winner = winner
	row.reason = reason
	row.arena = arena
	row.score = score.duplicate()
	if index == size - 2:
		champion = winner
	else:
		var next: Dictionary = bouts[(size >> 1) + (index >> 1)]
		next["a" if index % 2 == 0 else "b"] = winner
	index += 1
	return true


func points(id: int) -> int:
	if id < 0 or id >= size:
		return 0
	var wins := 0
	for row: Dictionary in bouts:
		if row.winner == id and row.a >= 0 and row.b >= 0:
			wins += 1
	return wins


func snapshot() -> Dictionary:
	return {"size": size, "humans": humans, "bouts": bouts.duplicate(true), "index": index, "champion": champion}


## Check the whole tree before replacing the displayed bracket. Downstream
## slots must contain exactly the winners of their two feeder bouts.
static func valid_snapshot(d: Variant) -> bool:
	if not d is Dictionary or d.size() != 5 or not d.get("size") is int or d["size"] not in [8, 16] \
			or not d.get("humans") is int or d.humans < 1 or d.humans > d["size"] \
			or not d.get("bouts") is Array or d.bouts.size() != d["size"] - 1 \
			or not d.get("index") is int or d.index < 0 or d.index > d.bouts.size() or not d.get("champion") is int:
		return false
	var capacity: int = d["size"]
	var seen := {}
	for i in d.bouts.size():
		var row: Variant = d.bouts[i]
		if not row is Dictionary or row.size() != 6 or not row.get("a") is int or not row.get("b") is int \
				or not row.get("winner") is int or not row.get("reason") is String or not row.get("arena") is String \
				or not _score_ok(row.get("score")):
			return false
		if i < (capacity >> 1):
			for side in 2:
				var id: int = row.a if side == 0 else row.b
				var rank := _seed_at(i * 2 + side, capacity)
				if id < 0 or id >= capacity or seen.has(id) or (rank == 0 and id != 0) or (rank < d.humans) != (id < d.humans):
					return false
				seen[id] = true
		else:
			var source: int = i * 2 - capacity
			if row.a != d.bouts[source].winner or row.b != d.bouts[source + 1].winner:
				return false
		if i < d.index:
			var target := 3 if i == capacity - 2 else 2
			if not _result_ok(row.a, row.b, d.humans, target, row.winner, row.reason, row.arena, row.score):
				return false
		elif row.winner != PENDING or row.reason != "" or row.arena != "" or row.score != [0, 0]:
			return false
	return d.champion == d.bouts.back().winner
