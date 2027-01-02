extends Node
## Bots in a friends' room use its book: only what is open there, the same with the same seed, and not at all elsewhere.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const Tricks := preload("res://scripts/duel/bot/academy_tricks.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
var t
var _seen: Dictionary = {}


## A match of bots alone for `seconds`: what each of them drew, what left its wand, and the longest anyone was held.
func _play(o: Dictionary, seconds: float) -> Dictionary:
	var d := Room.options(o)
	d.merge({"round_s":40.0, "final_test_at_s":34.0, "bot_tier":3, "rounds_to_win":9, "max_rounds":9}, true)
	var m := Kit.start(self, d)
	var out := {"tricks":[], "cast":{}, "closed":[], "rounds":0, "lifted":0.0}
	var heard := {}
	for i in int(seconds * 120.0):
		await Kit.steps(self, 1)
		if m.phase == "over":
			break
		if m._building or not is_instance_valid(m.court):
			continue
		for s in m.casters.size():
			var cs: Caster = m.casters[s]
			if not heard.has(cs.get_instance_id()):
				heard[cs.get_instance_id()] = true
				cs.cast.connect(func(ev: CastEvent):
					var key := "%s:%s:%d" % [ev.spec.subject, ev.spec.form, 1 if ev.spec.payload == "" else 2]
					out.cast[key] = int(out.cast.get(key, 0)) + 1
					if Friends.academy(ev.spec.subject) and not Friends.opens(ev.spec.subject, ev.spec.form, 1 if ev.spec.payload == "" else 2, false):
						out.closed.append(key))
		for b: Node in m.training_bots + ([m.bot] if m.bot != null else []):
			if b._tricks != null:
				heard[b._tricks] = b.wizard.slot
	for k: Variant in heard:
		if k is RefCounted:
			out.tricks.append([heard[k], k.drawn])
	out.rounds = m.round_i
	out.score = m.score.duplicate()
	await Kit.close(self, m)
	return out


func _count(row: Dictionary) -> int:
	return row.tricks.reduce(func(n, r): return n + r[1].size(), 0)


func test_every_recipe_is_an_open_row_and_reads() -> void:
	var m := await Room.room(self, {"seed":41})
	for name: String in Tricks.TRICKS:
		var row: Array = Tricks.TRICKS[name]
		t.check(Friends.opens(row[0], row[1], row[2], false), "%s is open" % name)
		var ids := [row[0]] if row[2] == 1 else [row[0], row[0]]
		t.check(Room.stroke(m, 3, ids, row[1]) != null, "%s can be drawn" % name)
	await Kit.close(self, m)


func test_four_bots_and_two_pairs_use_the_book() -> void:
	for o: Dictionary in [{"seed":51, "players":4}, {"seed":52, "players":4, "teams":true, "party":false}]:
		var row := await _play(o, 60.0)
		print("BOTS %s: tricks %s, casts %s, round %d, score %s" % ["2v2" if o.has("teams") else "four", row.tricks, row.cast, row.rounds, row.score])
		t.check(_count(row) >= 3, "they think of it (%d)" % _count(row))
		t.check(row.cast.keys().any(func(k): return Tricks.TRICKS.values().any(func(r): return k == "%s:%s:%d" % [r[0], r[1], r[2]])), "and it leaves a wand")
		t.eq(row.closed, [], "nothing that is closed here ever does")


func test_the_same_seed_the_same_choices_and_none_without_the_book() -> void:
	var a := await _play({"seed":53, "players":2}, 14.0)
	var b := await _play({"seed":53, "players":2}, 14.0)
	t.eq(a.tricks, b.tricks, "the same seed thinks of the same things")
	t.eq(a.cast, b.cast, "and casts them")
	var c := await _play({"seed":53, "players":2, "full_magic":false}, 14.0)
	t.eq(c.tricks, [], "without the book there is no such thought")
	t.check(not c.cast.keys().any(func(k): return Friends.academy(k.get_slice(":", 0))), "and no academy cast")
