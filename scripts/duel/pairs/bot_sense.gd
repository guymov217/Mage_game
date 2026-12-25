extends RefCounted
## What a duel bot makes of the unique pairs: when to draw one (one plain reason each, looked for only when its book holds the
## pair), and how it leaves their zones. Its own seeded stream: a duel without pairs never reaches this file, and with them the
## brain's other choices fall as they would have. Where the other
## is and what he does it knows from its eyes, as late as they do; ice, wood and wet floors it reads as they stand.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const Bones := preload("res://scripts/duel/pairs/bonesetter.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP
var bot: DuelBot
var home: Node
var cfg: Dictionary
var rng := RandomNumberGenerator.new()
var draws := true                    # (the Rector's exam follows its own syllabus: it only leaves the zones)
var _felt: Array = []                # {t, spot}: a zone is known one reaction after he comes to it
var _in := false                     # he has answered this zone
var _away := Vector3.INF
var _until := -1.0


## Null in the School Lab (its rival is taught by the lab) and wherever there are no pairs.
static func join(b: DuelBot) -> RefCounted:
	var u := b.court.get_node_or_null("UniquePairs")
	if u == null or u.lab() != null:
		return null
	var s = load("res://scripts/duel/pairs/bot_sense.gd").new()
	s.bot = b
	s.home = u
	s.cfg = Tuning.value("pairs.bot")
	s.draws = b.get("exam") == null
	s.rng.seed = hash([b.seed_value, b.wizard.slot, "pairs"])
	return s


## The pair he draws in place of `plain` (the brain's own choice), or `plain`.
func attack(me: Dictionary, foe: Dictionary, symbols: Array, plain: Dictionary) -> Dictionary:
	if not draws or float(me.mana) < float(cfg.mana) or me.down or not foe.has("drawing") or rng.randf() >= float((cfg.draw_p as Array)[bot.tier - 1]):
		return plain
	var held: Array = home.in_book(symbols, bot.caster.forms_allowed)
	var open := reasons(me, foe).filter(func(r): return r.pair in held)
	if open.is_empty():
		return plain
	var pick: Dictionary = open[rng.randi_range(0, open.size() - 1)]
	var ids := (pick.pair as String).split("+")
	var glyphs := []
	for id in ids:
		glyphs.append(symbols.filter(func(sym): return GlyphBank.school_entry(sym).get("id", "") == id)[0])
	var rules := bot.brain.rules
	var rank := bot.brain.rank
	bot._note("pair", {"pair": pick.pair, "why": pick.why})
	return {"symbols": glyphs, "ending": pick.form, "size": rules.sizes[1], "noise": rank.noise, "charge_s": 0.0,
		"speed": float(rules.speed) * float(rank.speed_k), "delay": 0.0, "feint": false, "echo": false, "high": false, "arm": bool(pick.get("arm", false))}


## Every pair whose moment this is: {pair, form, why}.
func reasons(me: Dictionary, foe: Dictionary) -> Array:
	var out := []
	var at: Vector3 = foe.pos
	var far := at.distance_to(me.pos)
	var f := bot.wizard.f
	var here := home as Node
	if Bones.worst_bone(f) != null:
		out.append({"pair": "telekinesis+life", "form": "nova", "why": "own broken limb"})
	elif foe.drawing and far <= float(cfg.near_m) and not foe.ward:
		out.append({"pair": "telekinesis+life", "form": "bolt", "why": "his wand arm is out", "arm": true})
	if not foe.airborne and (foe.vel as Vector3).slide(UP).length() <= float(cfg.still_mps):
		out.append({"pair": "nature+fire", "form": "bolt", "why": "he stands"})
	if foe.down or _wood(at):
		out.append({"pair": "fire+nature", "form": "bolt", "why": "he is down" if foe.down else "wood beside him"})
	var mid: Vector3 = here.hazard(at.lerp(me.pos, 0.35))
	if mid.is_finite() and not foe.ward:
		out.append({"pair": "life+telekinesis", "form": "bolt", "why": "a zone between them"})
	if far >= float(cfg.far_m) and not foe.ward:
		out.append({"pair": "light+ice", "form": "bolt", "why": "far and in the clear"})
	var ice := Ice.mirrors(here, at, float(cfg.ice_m), 9).size()
	if ice >= int(cfg.ice_n):
		out.append({"pair": "ice+light", "form": "bolt", "why": "ice round him"})
	if foe.drawing and not foe.ward:
		out.append({"pair": "metal+fire", "form": "bolt", "why": "he draws", "arm": true})
	var other: Wizard = bot.court.wizards[foe.slot] if foe.has("slot") else null
	if ice >= int(cfg.ice_n) or here.soaked(at.slide(UP)) or (other != null and ClothLayer.soak_k(other.f) >= float(cfg.wet_k)):
		out.append({"pair": "sound+ice", "form": "bolt", "why": "wet or frozen"})
	return out


func _wood(at: Vector3) -> bool:
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and Growth.fuel_of(b) != null and Growth.box_of(b).get_center().distance_to(at) <= float(cfg.wood_m):
			return true
	return false


## True while he is walking out of a zone. One roll for each zone he comes to, as with every other threat.
func leave(me: Dictionary) -> bool:
	var now: float = bot.clock
	_felt.append({"t": now, "spot": home.hazard(me.pos, bot.wizard.f)})
	var spot := Vector3.INF
	while not _felt.is_empty() and float(_felt[0].t) <= now - bot.eyes.reaction_s + 1e-6:
		spot = _felt.pop_front().spot
	if not spot.is_finite():
		_in = _in and now < _until
	elif not _in:
		_in = true
		if rng.randf() < float(bot.brain.rank.read_p):
			_away = spot
			_until = now + float(cfg.leave_s)
			bot._note("leave", {"spot": spot})
			if me.can_dash and rng.randf() < float(bot.brain.rank.dodge_p):
				_walk(me)
				bot.input.dodge()
	elif _away.is_finite():
		_until = now + float(cfg.leave_s)
	if not _in or not _away.is_finite() or now >= _until:
		_away = Vector3.INF if now >= _until else _away
		return false
	_walk(me)
	return true


func _walk(me: Dictionary) -> void:
	var out: Vector3 = ((me.pos as Vector3) - _away).slide(UP)
	var dir := out.normalized() if out.length() > 0.05 else bot.cam.flat_right() as Vector3
	bot.input.move_axis = Vector2(dir.dot(bot.cam.flat_right()), dir.dot(bot.cam.flat_forward()))
