extends RefCounted
## What a duel bot makes of the unique pairs: when to draw one (one plain reason each, looked for only when its book holds the
## pair), and how it leaves their zones. Its own seeded stream: a duel without pairs never reaches this file, and with them the
## brain's other choices fall as they would have. Where the other
## is and what he does it knows from its eyes, as late as they do; ice, wood and wet floors it reads as they stand.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const Bones := preload("res://scripts/duel/pairs/bonesetter.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Coin := preload("res://scripts/duel/pairs/coin_spin.gd")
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


var _drawn: Array = []               # the pairs it drew last


## Null in the School Lab (its rival is taught by the lab) and wherever there are no pairs.
static func join(b: DuelBot) -> RefCounted:
	var u := b.court.get_node_or_null("UniquePairs")
	if u == null or u.lab() != null:
		return null
	var s = load("res://scripts/duel/pairs/bot_sense.gd").new()
	s.bot = b
	s.home = u
	s.cfg = Tuning.value("pairs.bot")
	# In the Ray lesson, even waiting is intentional. A pair chosen
	# while the pupil draws can leave no time for the responding Ray.
	s.draws = b.get("exam") == null and (u.duel == null or not u.duel.ray_lesson())
	s.rng.seed = hash([b.seed_value, b.wizard.slot, "pairs"])
	return s


## A rich bot may already have planned a two-glyph bolt before considering
## a special tactic. Respect the same ordered menu on every fallback path.
## Only change the hand's proposal. A misdraw must still be recognized as such.
static func menu_fallback(plain: Dictionary, allowed: Array) -> Dictionary:
	var glyphs: Array = plain.get("symbols", [])
	if glyphs.size() != 2:
		return plain
	var pair := GlyphBank.school_of(glyphs[0]) + "+" + GlyphBank.school_of(glyphs[1])
	if pair in allowed:
		return plain
	var single := plain.duplicate()
	single["symbols"] = [glyphs[0]]
	return single


## The pair he draws in place of `plain` (the brain's own choice), or `plain`.
func attack(me: Dictionary, foe: Dictionary, symbols: Array, plain: Dictionary) -> Dictionary:
	if home.has_meta(&"bot_pair_menu"):
		plain = menu_fallback(plain, home.get_meta(&"bot_pair_menu"))
	var last: Variant = home.last
	if is_instance_valid(last) and last.source == bot.wizard.f and last.age < float(cfg.follow_s) and last.told.has("paid_off"):
		return plain      # (the pair has opened him: now the plain blow that ends it)
	if plain.get("ending", "") == "bolt" and coin(me, foe).is_finite():
		return plain      # (the plain Bolt is quick, and sends it back)
	if not draws or float(me.mana) < float(cfg.mana) or me.down or not foe.has("drawing") or rng.randf() >= float((cfg.draw_p as Array)[bot.tier - 1]):
		return plain
	var held: Array = home.in_book(symbols, bot.caster.forms_allowed)
	# Restrict the bot's menu for this match only. The paid actor can
	# still resolve another material, including a school outside the menu.
	if home.has_meta(&"bot_pair_menu"):
		var allowed: Array = home.get_meta(&"bot_pair_menu")
		held = held.filter(func(id): return id in allowed)
	var open := reasons(me, foe, bot.caster.forms_allowed).filter(func(r): return r.pair in held)
	if open.is_empty():
		return plain
	var fresh := open.filter(func(r): return r.pair not in _drawn)      # (he does not show the same trick twice running)
	if not fresh.is_empty():
		open = fresh
	var pick: Dictionary = open[rng.randi_range(0, open.size() - 1)]
	_drawn = [pick.pair] + _drawn.slice(0, int(cfg.repeat) - 1)
	var ids := (pick.pair as String).split("+")
	var glyphs := []
	for id in ids:
		glyphs.append(symbols.filter(func(sym): return GlyphBank.school_entry(sym).get("id", "") == id)[0])
	var rules := bot.brain.rules
	var rank := bot.brain.rank
	bot._note("pair", {"pair": pick.pair, "why": pick.why})
	var plan := {"symbols": glyphs, "ending": pick.form, "size": rules.sizes[1], "noise": rank.noise, "charge_s": 0.0,
		"speed": float(rules.speed) * float(rank.speed_k), "delay": 0.0, "feint": false, "echo": false, "high": bool(pick.get("high", false)), "arm": bool(pick.get("arm", false))}
	# Pooling marks the floor. Its warning is a delay, not a projectile flight.
	if pick.pair == "gravity+blood" and pick.form in ["bolt", "beam", "rune"]:
		plan["gate_floor"] = true
		plan["pooling"] = true
	# These Space-first Bolts place a gate on the ground at the chime.
	if (pick.pair == "space+size" and pick.form in ["bolt", "wall"]) or (pick.pair == "space+illusion" and pick.form == "bolt"):
		plan["gate_floor"] = true
	if pick.form == "bolt" and bool(pick.get("instant", false)):
		plan["instant_subject"] = ids[0]
	elif pick.form == "bolt" and pick.pair in ["blood+air", "ice+arcane"]:
		# Our own intended recipe, before the recognizer reads the hand.
		plan["ordered_bolt"] = pick.pair
	return plan


## This gate opens on a patch of ground after the chime. Estimate that patch
## from the same old visible body and motion used for any other aim. A hidden
## rival or a different colour or ending keeps the ordinary aim.
func gate_target(normal: Vector3, plan: Dictionary, school: String, form: String,
		me: Dictionary, foe: Dictionary, age: float) -> Vector3:
	if plan.get("pooling", false):
		if not plan.get("gate_floor", false) or school != "gravity" or form != plan.get("ending", "") \
				or form not in ["bolt", "beam", "rune"] or not foe.has("drawing") or foe.get("airborne", false):
			return normal
		# Only the last sighting is available. A turn after release still beats the mark.
		var delay := Tuning.f("combo.gravity_drop_delay_s")
		if form == "rune":
			delay += float(Tuning.value("lab.pooling").arm_s)
		var crossing: Vector3 = foe.pos + (foe.vel as Vector3).slide(UP) * (age + delay) * float(bot.brain.rank.lead_k)
		crossing.y = float(me.floor_y)
		return crossing
	if not plan.get("gate_floor", false) or school != "space" or form != plan.get("ending", "") \
			or form not in ["bolt", "wall"] or not foe.has("drawing"):
		return normal
	var wait := Tuning.f("combo.space_exit_telegraph_s")
	if form == "wall":
		wait = maxf(wait, float(Tuning.value("lab.warp_weft").arm_s))
	var drift := (foe.vel as Vector3).slide(UP) * (age + wait) * float(bot.brain.rank.lead_k)
	var foot: Vector3 = foe.pos + drift
	foot.y = float(me.floor_y)
	return foot


## A table that rings down beside him, between him and his foe (Spinner's coin): whoever strikes it sends it off along his blow.
## He has to have seen it first. INF: none.
func coin(me: Dictionary, foe: Dictionary) -> Vector3:
	var mover := bot.court.get_node_or_null(^"WholeMover")
	if mover == null or not foe.has("pos"):
		return Vector3.INF
	var to := ((foe.pos as Vector3) - (me.pos as Vector3)).slide(UP)
	for h: RefCounted in mover.held.values():
		var c: Variant = h.by
		if not is_instance_valid(c) or not c is Coin or c.state != Coin.COIN or c.t < float(bot.brain.rank.reaction_s) or c.t > float(c.cfg.coin_s) - 0.4:
			continue
		var d: Vector3 = (h.middle() - (me.pos as Vector3)).slide(UP)
		if d.length() < float(c.cfg.bot_coin_m) + c.half and d.length() < to.length() and d.normalized().dot(to.normalized()) > 0.8:
			return h.middle()
	return Vector3.INF


## Every pair whose moment this is: {pair, form, why, arm}. The rows of data/pairs.json say when; the first that holds counts.
func reasons(me: Dictionary, foe: Dictionary, forms := []) -> Array:
	var true_now := now(me, foe)
	var out := []
	var rows: Dictionary = home.table()
	for id: String in rows:
		for r: Dictionary in rows[id].bot:
			# A book can hold the pair but only some of its endings.
			if not forms.is_empty() and r.form not in forms:
				continue
			if (r["when"] as Array).all(func(c): return true_now[c]):
				if id=="arcane+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court,me.pos,false).is_empty()):
					continue
				if id=="blood+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court,me.pos,false).is_empty()):
					continue
				if id=="life+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court,me.pos,false).is_empty()):
					continue
				if id=="gravity+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court,foe.pos,false).is_empty()):
					continue
				if id=="animation+gravity" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1):
					continue
				if id=="alchemy+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/iron_stock.gd").wood(bot.court,me.pos).is_empty()):
					continue
				if id=="chaos+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/iron_stock.gd").wood(bot.court,me.pos).is_empty()):
					continue
				if id=="levitation+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court,me.pos,false).is_empty()):
					continue
				if id=="lightning+animation" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1 or preload("res://scripts/duel/pairs/live_metal.gd").row(bot.court,me.pos,foe.pos-me.pos,false).is_empty()):
					continue
				if id=="animation+metal" and preload("res://scripts/duel/pairs/iron_guard.gd").stock(bot.court,me.pos).is_empty():
					continue
				if id=="animation+nature" and preload("res://scripts/duel/pairs/iron_stock.gd").loose_roots(bot.court,me.pos).is_empty():
					continue
				if id=="animation+psychic":
					var stock_only := preload("res://scripts/duel/pairs/prop_stock.gd")
					var loose := preload("res://scripts/duel/pairs/glancing_prop.gd")
					if stock_only.nearest(bot.court,me.pos,false,false,0.0,loose.free_piece).is_empty():
						continue
				if id=="animation+psychic" and (preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1):
					continue
				if id=="animation+sound" and preload("res://scripts/duel/pairs/prop_blast.gd").supply(bot.court,me.pos).is_empty():
					continue
				if id=="beasts+fire" and preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1:
					continue
				if id=="fire+beasts" and preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<1:
					continue
				if id=="beasts+animation" and preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(home,bot.wizard.f)<2:
					continue
				if ((id.begins_with("animation+") and id!="animation+sound" and (id!="animation+blood" or preload("res://scripts/duel/pairs/risen_supply.gd").nearest(home,me.pos).is_empty())) or id in ["size+animation","beasts+animation","telekinesis+animation","water+animation","space+animation"]) and preload("res://scripts/duel/pairs/prop_stock.gd").nearest(bot.court, me.pos, id == "animation+earth").is_empty() and (id!="animation+ice" or preload("res://scripts/duel/pairs/rime_freight.gd").nearest(bot.court,me.pos).is_empty()):
					continue
				var pick := r.duplicate()
				# Birdlime samples a single disc under the caster. A slow
				# approach can still enter it during the drawing and fuse.
				if id == "telekinesis+alchemy" and r.form == "nova" and true_now.still:
					var gap := ((foe.pos as Vector3) - (me.pos as Vector3)).slide(UP)
					if gap.dot(foe.vel) >= 0.0 and gap.length() > float(Tuning.value(rows[id].tuning).nova_m):
						continue
				pick["pair"] = id
				out.append(pick)
				break
	return out


## What a bot can tell about this moment, by the names data/pairs.json uses.
func now(me: Dictionary, foe: Dictionary) -> Dictionary:
	var at: Vector3 = foe.pos
	var far := at.distance_to(me.pos)
	var pace := (foe.vel as Vector3).slide(UP).length()
	var here := home as Node
	var other: Wizard = bot.court.wizards[foe.slot] if foe.has("slot") else null
	var ice := Ice.mirrors(here, at, float(cfg.ice_m), 9).size() >= int(cfg.ice_n)
	var floor_ := not bool(foe.airborne)
	var wet: bool = here.soaked(at.slide(UP)) or (other != null and ClothLayer.soak_k(other.f) >= float(cfg.wet_k))
	# Only use a facing captured in the delayed visible snapshot.
	var looks := false
	var turns_away := false
	if foe.has("facing"):
		var yaw := float(foe.facing)
		var toward := ((me.pos as Vector3) - at).slide(UP).normalized()
		looks = Vector3(sin(yaw), 0, cos(yaw)).dot(toward) >= cos(deg_to_rad(float(Tuning.value("lab.blind_spot").face_deg)))
		turns_away = not toward.is_zero_approx() and Vector3(sin(yaw), 0, cos(yaw)).dot(toward) < cos(deg_to_rad(Tuning.f("psychic.sight_cone")))
	return {"own_break": Bones.worst_bone(bot.wizard.f) != null, "he_draws": foe.drawing, "no_ward": not foe.ward, "ward": foe.ward,
		"near": far <= float(cfg.near_m), "far": far >= float(cfg.far_m), "close": far <= float(cfg.close_m),
		"on_floor": floor_, "wraith_stock": floor_ and pace >= float(cfg.runs_mps) and far <= float(cfg.near_m) and preload("res://scripts/duel/pairs/dark_plot.gd").stock(bot.court, at), "faces_me": looks, "turns_away": turns_away, "still": pace <= float(cfg.still_mps), "runs": floor_ and pace >= float(cfg.runs_mps), "down": foe.down,
		"wood": _wood(at), "ice": ice, "cornered": floor_ and _cornered(at, me.pos),
		"wet": wet, "dry_hem": floor_ and not wet,
		"zone_between": (here.hazard(at.lerp(me.pos, 0.35)) as Vector3).is_finite(),
		"haze_between": preload("res://scripts/duel/pairs/fan_air.gd").haze(here, me.pos, at),
		"shots": _shot_at(me), "held_fast": other != null and other.f.slow_timer > 0.0 and other.f.slow_factor <= 0.05,
		"visible_fire": bool(foe.get("flames", false)),
		"open_cut": bool(foe.get("open_cut", false)),
		"closed_skin": not bool(foe.get("open_cut", false)),
		"own_cut": preload("res://scripts/duel/pairs/life_suture.gd").has_wound(bot.wizard.f),
		"no_flames": not bool(foe.get("flames", false)),
		"healthy_arm": _healthy_arm(),
		"dry_self": not preload("res://scripts/duel/pairs/arc_path.gd").wet(self, bot.wizard.f),
		"own_low": float(me.mana) <= float(cfg.low_mana)}


## Blood subject spells cut the current casting arm. No observation of
## other players is needed to know whether our own hand can afford it.
func _healthy_arm() -> bool:
	var hand := bot.input.wand_hand()
	if hand < 0:
		return false
	var side := CastBody.side_of(hand)
	var w := bot.wizard
	var row: Dictionary = Tuning.value("pairs.blood_bot")
	if not w.f.alive or w.f.blood < float(row.reserve) or not CastBody.hand_there(w, side) or CastBody.arm_fracture(w, side) >= 2:
		return false
	var fore: VoxelPart = w.f.arm[side].fore
	if fore.artery > 0.0 or fore.bleed >= float(row.forearm_flow):
		return false
	var flow := 0.0
	for p: VoxelPart in w.f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			flow += p.bleed + p.artery
	return flow < float(row.total_flow)


## Something flies at him that a row of vents would carry over his head.
func _shot_at(me: Dictionary) -> bool:
	return (bot._seen.get("incoming", []) as Array).any(func(p): return (p.vel as Vector3).dot((me.pos as Vector3) - (p.pos as Vector3)) > 0.0)


## A wall close behind him, seen from where the bot stands.
func _cornered(at: Vector3, from: Vector3) -> bool:
	var way := (at - from).slide(UP).normalized()
	var space := home.court.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way * float(cfg.corner_m), VoxelPart.LAYER_WORLD)).is_empty()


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
