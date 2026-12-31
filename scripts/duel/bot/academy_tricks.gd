extends RefCounted
## What a bot does with the academy's book in a friends' room (friends_magic.gd). It never opens anything by itself: a
## trick is a recipe for the same pen as any other cast, picked only when its row is open here and its moment is there to
## be seen. Its own seeded stream, so a bot's other choices are what they were without the book.
const Friends := preload("res://scripts/duel/friends_magic.gd")
const FURNITURE := &"party_furniture"
## name -> [school, form, glyphs, how he aims it]
const TRICKS := {
	"moths": ["beasts", "bolt", 2, "him"],           # he is in the middle of a drawing
	"cork": ["sound", "bolt", 2, "him"],
	"furniture": ["animation", "bolt", 1, "piece"],  # a table stands between them, or near him
	"crowd": ["animation", "bolt", 2, "piece"],      # and more than one
	"boots": ["alchemy", "rune", 1, "ahead"],        # he runs
	"geyser": ["water", "raise", 1, "under"],        # he stands still
	"wind": ["air", "raise", 1, "under"],
	"cage": ["necromancy", "bolt", 2, "him"],
	"crush": ["gravity", "bolt", 2, "him"],          # near a table: it comes too
	"field": ["levitation", "bolt", 2, "him"],
	"images": ["illusion", "bolt", 2, "him"]}

var bot: DuelBot
var rng := RandomNumberGenerator.new()
var cfg: Dictionary
var drawn: Array = []          # what he has tried, in order (for the tests)
var _piece: Breakable


static func join(b: DuelBot) -> RefCounted:
	var out := new()
	out.bot = b
	out.rng.seed = hash([b.seed_value, b.wizard.slot, "academy"])
	out.cfg = Tuning.value("party.magic").bots
	return out


func attack(me: Dictionary, foe: Dictionary, was: Dictionary) -> Dictionary:
	if was.is_empty() or foe.down or float(me.mana) < float(bot.brain.rules.reserve) or rng.randf() >= float(cfg.p[bot.tier - 1]):
		return was
	var fit: Array = []
	for name: String in TRICKS:
		var row: Array = TRICKS[name]
		if Friends.opens(row[0], row[1], row[2], DuelMatch.current.networked) and row[0] not in bot.caster.schools_banned \
				and (row[2] == 1 or float(me.mana) >= float(bot.brain.rules.surplus)) and _moment(name, me, foe):
			fit.append(name)
	if fit.is_empty():
		return was
	var pick: String = fit[rng.randi_range(0, fit.size() - 1)]
	var row: Array = TRICKS[pick]
	var mark := String(Grammar.school(row[0]).symbol)
	var out := was.duplicate()
	out.merge({"symbols": [mark] if row[2] == 1 else [mark, mark], "ending": row[1], "size": bot.brain.rules.sizes[1], "charge_s": 0.0,
		"feint": false, "echo": false, "high": false, "arm": false, "gate_floor": false, "trick": pick, "aim": row[3]}, true)
	drawn.append(pick)
	return out


## His moment, from what the bot has seen of him.
func _moment(name: String, me: Dictionary, foe: Dictionary) -> bool:
	var gap: float = (me.pos as Vector3).distance_to(foe.pos)
	var pace: float = (foe.vel as Vector3).slide(Vector3.UP).length()
	match name:
		"moths", "cork":
			return foe.drawing
		"furniture", "crowd":
			var all := _pieces(me, foe)
			_piece = all[0] if not all.is_empty() else null
			return all.size() >= (1 if name == "furniture" else 2)
		"boots":
			return pace > float(cfg.runs_mps) and not foe.airborne
		"geyser", "wind":
			return pace < float(cfg.still_mps) and gap > 2.0 and not foe.airborne
		"cage":
			return pace < float(cfg.still_mps) and not foe.ward
		"crush":
			return not foe.ward and not _pieces(foe, foe, 2.6).is_empty()
		"images":
			return foe.drawing or not foe.orb.is_empty()
		"field":
			return not foe.ward and gap > 3.0
	return false


## The furniture he can see that has him within its walk, the nearest to him first.
func _pieces(me: Dictionary, foe: Dictionary, reach := -1.0) -> Array:
	var far := float(cfg.walk_m) if reach < 0.0 else reach
	var out: Array = []
	for b: Node in bot.get_tree().get_nodes_in_group(FURNITURE):
		var it := b as Breakable
		if it.broken or not bot.court.is_ancestor_of(it):
			continue
		var at: Vector3 = it.global_position + Vector3.UP * 0.6
		var d: float = at.distance_to(foe.pos)
		if d < far and at.distance_to(me.pos) < 11.0 and bot.eyes.visible(bot.cam, at):
			out.append([d, it.pid, it])
	out.sort()
	return out.map(func(r): return r[2])


## Where the charged trick goes. The usual aim is handed in and kept for all that is thrown at a man.
func target(usual: Vector3, me: Dictionary, foe: Dictionary, age: float) -> Vector3:
	match String(bot._intent.get("aim", "")):
		"piece":
			return _piece.global_position + Vector3.UP * 0.6 if is_instance_valid(_piece) and not _piece.broken else usual
		"ahead", "under":
			var ahead := (foe.vel as Vector3).slide(Vector3.UP) * (age + (float(cfg.ahead_s) if bot._intent.aim == "ahead" else 0.0))
			var at: Vector3 = (foe.pos as Vector3) + ahead.limit_length(2.4)
			at.y = float(me.floor_y)
			return at
	return usual
