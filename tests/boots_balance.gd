extends Node
## Are the boots of glass fair (scripts/duel/glass_boots.gd)? Bot duels for two in a friends' room, both of one rank, where only one
## seat ever thinks of the rune of glass and neither of any other trick of the academy; the same seeds again with nobody thinking
## of it. A probe, not a suite: one line a round, `BOOTS {...}`, and the sums at the end.
##   -- --probe boots_balance    ROUNDS=20 (a map)  MAPS=library,courtyard,graveyard  FROM=0  ONLY=with  P=0.5 (how often he draws it when his moment is there)


class Boots extends "res://scripts/duel/bot/academy_tricks.gd":
	func _moment(name: String, me: Dictionary, foe: Dictionary) -> bool:
		return name == "boots" and super(name, me, foe)


func _ready() -> void:
	_run.call_deferred()


static func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _run() -> void:
	var sums := {true: [0, 0, 0], false: [0, 0, 0]}      # [the seat's wins, the other's, drawn]
	var did := [0, 0, 0]
	for map: String in _env("MAPS", "library,courtyard,graveyard").split(","):
		for i in range(int(_env("FROM", "0")), int(_env("FROM", "0")) + int(_env("ROUNDS", "20"))):
			for with: bool in ([true] if _env("ONLY", "") == "with" else [true, false]):
				var r := await _round(map, 2 + i % 3, 7100 + i, i % 2, with)
				sums[with][0 if r.won == 1 else (1 if r.won == -1 else 2)] += 1
				for k in 3:
					did[k] += [r.drawn, r.worn, r.sat][k]
				print("BOOTS ", JSON.stringify(r))
	print("SUMS with the boots: won %d lost %d drawn %d; the same rounds without: won %d lost %d drawn %d; runes drawn %d, pairs worn %d, sat down %d" %
		(sums[true] + sums[false] + did))
	get_tree().quit()


func _round(map: String, tier: int, sd: int, seat: int, with: bool) -> Dictionary:
	seed(sd)
	var m := DuelMatch.start(self, {"headless": true, "probe": true, "mode": "bot", "foe": "bot", "bot_tier": tier, "seed": sd, "arena": map, "party": true,
		"full_magic": true, "players": 2, "rounds_to_win": 2, "max_rounds": 1, "between_s": 0.1, "first_matches": false})
	while m._building or not is_instance_valid(m.court):
		await get_tree().physics_frame
	var out := {"map": map, "rank": tier, "seed": sd, "seat": seat, "with": with, "won": 0, "drawn": 0, "worn": 0, "sat": 0}
	var bots := [DuelBot.drive(m.court, m.casters[0], tier, DuelMatch.round_seed(sd, 1)), m.bot]
	for b: DuelBot in bots:
		var t: RefCounted = Boots.new()
		t.bot = b
		t.rng.seed = hash([b.seed_value, b.wizard.slot, "academy"])
		t.cfg = (Tuning.value("party.magic").bots as Dictionary).duplicate(true)
		var p := float(_env("P", "0.5")) if with and b.wizard.slot == seat else 0.0
		t.cfg.p = [p, p, p, p, p]
		b._tricks = t
	m.casters[seat].cast.connect(func(ev: CastEvent) -> void: out.drawn += int(ev.spec != null and ev.spec.form == "rune" and ev.spec.subject == "alchemy"))
	var home := m.court.get_node("FriendsMagic")
	var glass: Node = null
	var steps := 0
	var on := false
	while not m.phase in ["over", "match_over"]:
		await get_tree().physics_frame
		steps += 1
		if glass == null and is_instance_valid(home) and home.lab != null and home.lab.glass != null:      # (made with the first rune of it)
			glass = home.lab.glass
			glass.slipped.connect(func(_f: Fighter, sat: bool) -> void: out.sat += int(sat))
		if glass != null and is_instance_valid(glass):
			var now: bool = not (glass.boots as Dictionary).is_empty()
			out.worn += int(now and not on)
			on = now
	var w := int(m.last.get("winner_slot", -1))
	out.won = 0 if w < 0 else (1 if w == seat else -1)
	out.cause = m.last.get("cause", "")
	out.s = snappedf(steps / 120.0, 0.1)
	m.queue_free()
	Engine.time_scale = 1.0
	for i in 4:
		await get_tree().physics_frame
	return out
