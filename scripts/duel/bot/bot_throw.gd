extends RefCounted
## Bots throw people on purpose, in the social rooms and nowhere else (fun_plan_he.md N1: the laugh has to reach whoever comes in).
## A bot with telekinesis in its book and somebody standing before something worth breaking throws him into it, by the same hand,
## the same mana and the same aim packet as a player: it draws C, fires the charged Bolt, and turns while he hangs.
##   look    first it stands still and looks at the thing: what it is about to do can be read before it draws
##   draw    the violet glyph, the charged orb, the shot: BotHand and DuelBot as for any Bolt
##   turn    he hangs; after its own time to notice, it turns to where he shall go, no faster than `turn_dps`, off by its rank's error
##   rest    about one throw in ten seconds each; nobody is thrown twice running by bots (the room's own record of who flew last)
## Whom it is done to, bot or not, has today's answers: dash, Ward, cover; and a bot that saw the violet steps out of the line.
## All choices come from a seeded stream of its own. What it knows of the other is what its eyes saw, as late as they see.
## Every number is party.bots_throw.
enum { IDLE, LOOK, DRAW, FLY, TURN, WATCH }
const Rules := preload("res://scripts/duel/party_rules.gd")
const Toss := preload("res://scripts/duel/party_throw.gd")
const C := "C"
const LAST := &"bots_threw_last"     # on the match: [who flew last, the round]
const ROOM := &"bots_throws"         # on the court: {t: when a bot last threw, kinds: kind -> how often}
const UP := Vector3.UP

var bot: DuelBot
var m: DuelMatch
var cfg: Dictionary
var rng := RandomNumberGenerator.new()
var state := IDLE
var goal := {}                # {at, kind, what, worth}: what he shall fly into
var victim := -1
var log_: Array = []          # (tests, films) every throw: {t, victim, kind, at, aimed (rad off), result}
var _since := 0.0
var _ready_at := 0.0
var _threw_at := -INF         # when it last lifted somebody
var _down_at := {}            # slot -> when it was last seen off its feet
var _error := 0.0
var _far := 0.0
var _violet: Color
var _nudged := false
var _shot := {}               # (tests, the census) how its Bolt went: from how far, how near it came to him, was his Ward up


## Null wherever bots fight as they always did: no social room, a room of teams, a cup, a lesson, a trial, a bot without the glyph.
static func join(b: DuelBot) -> RefCounted:
	var d := DuelMatch.current
	if not room(d) or d.court != b.court or not C in b.caster.symbols or not "bolt" in b.caster.forms_allowed or b.get("exam") != null:
		return null
	var s := new()
	s.bot = b
	s.m = d
	s.cfg = Tuning.value("party.bots_throw")
	s.rng.seed = hash([b.seed_value, b.wizard.slot, "throws"])
	s._violet = Caster.school_color("telekinesis")
	s._ready_at = b.clock + s.rng.randf_range(s.cfg.first_s[0], s.cfg.first_s[1])
	d.court.knock.pushed.connect(s._pushed)
	return s


static func room(d: DuelMatch) -> bool:
	if not is_instance_valid(d) or not Rules._authority(d) or d.rector or not bool(Tuning.value("party.bots_throw").on):
		return false
	for key: String in ["cup", "teams", "coop", "school_lab", "scroll_trial", "rival_lesson", "public"]:
		if d.opts.get(key, false):
			return false
	return true


func _rank(key: String) -> float:
	return float((cfg[key] as Array)[bot.tier - 1])


# ------------------------------------------------------------------------------------------------ whom, and into what

## Who flew last is left alone by bots till somebody else has flown, whoever threw him. (Two seats: till the next round.)
static func spared(d: DuelMatch, slot: int) -> bool:
	var row: Array = d.get_meta(LAST, [-1, 0])
	return int(row[0]) == slot and (d.score.size() > 2 or int(row[1]) == d.round_i)


## A bot's Bolt that meets such a man on its way is an ordinary blow (PartyThrow.source), and so is any it fires while it still
## rests from its last throw (its hand slipped, and another glyph became this one).
static func spares(d: DuelMatch, slot: int, f: Fighter) -> bool:
	if not room(d):
		return false
	var ci: CasterInput = d.inputs[slot] if slot < d.inputs.size() else null
	if not is_instance_valid(ci) or ci.human:
		return false
	var s := _throws_of(d, slot)
	return s != null and (spared(d, f.slot) or s.bot.clock - s._threw_at < float(s.cfg.rest_s[0]))


static func _throws_of(d: DuelMatch, slot: int) -> RefCounted:
	for n in d.court.get_children():
		if n is DuelBot and n.wizard.slot == slot:
			return n._throws
	return null


func _pushed(f: Fighter, info: Dictionary) -> void:
	if state == FLY and f.slot == victim and info.get("tk", false) and not info.get("grip", false):
		_nudged = true      # (it met him and was too weak to lift him, or something in him would not be lifted)
	if not info.get("grip", false) or not info.has("thrower") or not is_instance_valid(m):
		return
	m.set_meta(LAST, [f.slot, m.round_i])
	if int(info.thrower) != bot.wizard.slot:
		return
	var book: Dictionary = m.court.get_meta(ROOM, {"t": -INF, "kinds": {}})
	book.t = m.clock
	m.court.set_meta(ROOM, book)
	_threw_at = bot.clock
	_ready_at = bot.clock + rng.randf_range(cfg.rest_s[0], cfg.rest_s[1])
	if state in [DRAW, FLY]:
		victim = f.slot
		_go(TURN)
		_error = rng.randfn() * deg_to_rad(_rank("error_deg"))
		log_.append({"t": m.clock, "victim": victim, "kind": "", "result": "gripped"})


## The brain's other choices never draw the glyph alone: a throw is always meant.
func plain(symbols: Array) -> Array:
	var rest := symbols.filter(func(s: String) -> bool: return s != C)
	return rest if not rest.is_empty() else symbols


## Everything a man at `from` could be thrown into, each way once: the first thing that stands there. Its worth by what it is, by
## how far (he needs a run-up), by how far the thrower has to turn from him to it, and by how often the room has seen that kind.
func things(from: Vector3, ground: float, thrower: Vector3) -> Array:
	var reach := float(cfg.thing_m)
	var space := m.court.get_world_3d().direct_space_state
	var eye := Vector3(from.x, ground + float(cfg.ray_m), from.z)
	var ways: Array[Vector3] = []
	for i in int(cfg.rays):
		ways.append(Vector3.BACK.rotated(UP, TAU * i / int(cfg.rays)))
	for node: Node in m.court.get_tree().get_nodes_in_group(Toss.FURNITURE):
		_way_to(ways, node, eye, reach)
	var board: Variant = m.court.get("things")      # (the map's special thing: map_things.gd, where that is built)
	if board is Object and is_instance_valid(board) and board.get("things") is Array:
		for thing: Variant in board.get("things"):
			_way_to(ways, thing, eye, reach)
	var out := []
	for way: Vector3 in ways:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + way * reach, VoxelPart.LAYER_WORLD)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
			continue
		var kind := kind_of(hit.collider)
		if kind == "":
			continue
		var far := eye.distance_to(hit.position)
		var back := (thrower - eye).slide(UP)
		# (Not over the thrower's own head.)
		if back.dot(way) > 0.0 and back.dot(way) < far + 1.0 and back.cross(way).length() < 0.9:
			continue
		var turn := absf((-back).normalized().signed_angle_to(way, UP))
		var seen := int((m.court.get_meta(ROOM, {"kinds": {}}).kinds as Dictionary).get(kind, 0))
		var worth := float((cfg.worth as Dictionary)[kind]) * smoothstep(float(cfg.run_m[0]), float(cfg.run_m[1]), far) \
			* (1.0 - 0.5 * smoothstep(float(cfg.run_m[2]), reach, far)) * (1.0 - float(cfg.turn_k) * turn / PI) * pow(float(cfg.again_k), seen)
		if turn > deg_to_rad(_speed()) * _hang_left():
			worth *= 0.2
		out.append({"at": hit.position, "way": way, "kind": kind, "what": hit.collider, "far": far, "worth": worth})
	return out


static func _way_to(ways: Array[Vector3], what: Variant, eye: Vector3, reach: float) -> void:
	if not is_instance_valid(what) or not what is Node3D or not (what as Node3D).is_inside_tree():
		return
	var to := ((what as Node3D).global_position - eye).slide(UP)
	if to.length() > 0.2 and to.length() < reach + 0.5:
		ways.append(to.normalized())


## "thing" | "furniture" | "prop" (a crate, an urn, a tomb) | "column" | "wall" (masonry, the arena's own edge), "" what is none.
static func kind_of(what: Object) -> String:
	if what.has_meta(&"map_thing"):
		var t: Variant = what.get_meta(&"map_thing")
		return "thing" if t is Object and is_instance_valid(t) and int(t.get("state")) < 2 else "wall"
	if what is Breakable:
		var b := what as Breakable
		if b.broken:
			return ""
		if b.is_in_group(Toss.FURNITURE):
			return "furniture"
		if b.topples:
			return "column"
		return "wall" if b.masonry or b.structure != null else "prop"
	return "wall" if what is StaticBody3D else ""


func best(from: Vector3, ground: float, thrower: Vector3) -> Dictionary:
	var top := {}
	for row: Dictionary in things(from, ground, thrower):
		if not goal.is_empty() and is_same(row.what, goal.what):
			row.worth *= 1.25      # (what it looked at it means)
		if row.worth >= float(cfg.least) and (top.is_empty() or row.worth > top.worth):
			top = row
	return top


## How long he still hangs when its look begins to turn, and how fast it turns.
func _hang_left() -> float:
	var held: float = Tuning.f("knockback.tk_grip_s") + (float(Tuning.value("party.held_part").hold_s) if Rules.gag("held_part") else 0.0)
	return held - float(bot.brain.rank.reaction_s) * float(cfg.react_k)


func _speed() -> float:
	return minf(float(bot.brain.rank.turn_deg_s), float(cfg.turn_dps))


## Asked when the bot is about to draw something. True: it will throw him, and begins to look at the thing.
func plan(me: Dictionary, foe: Dictionary) -> bool:
	if state != IDLE or bot.clock < _ready_at or me.down or me.airborne or foe.is_empty() or foe.down or foe.ward or foe.airborne \
			or not m.phase in ["fight", "final_test"] or float(me.mana) < float(cfg.mana):
		return false
	var slot := int(foe.slot)
	if spared(m, slot) or Rules.shielded(m, slot) or bot.clock - float(_down_at.get(slot, -INF)) < Tuning.f("defense.cc_immunity_s") + 0.3:
		return false
	var far := (me.pos as Vector3).distance_to(foe.pos)
	if far < float(cfg.reach_m[0]) or far > float(cfg.reach_m[1]) or m.clock - float(m.court.get_meta(ROOM, {"t": -INF}).t) < float(cfg.room_s):
		return false
	if not _open(foe.pos):
		return false
	if rng.randf() >= _rank("try_p"):
		_ready_at = bot.clock + 1.0
		return false
	goal = {}
	goal = best(foe.pos, me.floor_y, me.pos)
	if goal.is_empty():
		_ready_at = bot.clock + 0.5
		return false
	victim = slot
	_far = far
	_go(LOOK)
	bot._note("eye_thing", {"kind": goal.kind, "at": goal.at, "victim": slot})
	return true


## A Bolt has a way there: nothing of the court between the wand and him, by a hand's breadth on both sides. (What the eyes see
## over a low wall the wand may not reach.)
func _open(at: Vector3) -> bool:
	var from := bot.wizard.tip()
	var side := (at - from).cross(UP).normalized() * float(cfg.clear_m)
	var space := m.court.get_world_3d().direct_space_state
	for k: float in [-1.0, 1.0]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + side * k, at + side * k, VoxelPart.LAYER_WORLD)).is_empty():
			return false
	return true


## The charged glyph waits for that way too, as long as a charge waits (the hand lets go by itself in the end).
func holds_fire(target: Vector3) -> bool:
	return state == DRAW and not _open(target)


# ------------------------------------------------------------------------------------------------ doing it

func _go(to: int) -> void:
	state = to
	_since = bot.clock


func _stop(wait_s: float) -> void:
	_go(IDLE)
	_ready_at = maxf(_ready_at, bot.clock + wait_s)


## Every step before the bot's own steering. True: this step is the throw's.
func step(me: Dictionary, foe: Dictionary, dt: float) -> bool:
	if not foe.is_empty() and foe.down:
		_down_at[int(foe.slot)] = bot.clock
	if state == IDLE:
		return false
	var t := bot.clock - _since
	if me.down and state != TURN:
		_stop(1.0)
		return false
	match state:
		LOOK:
			# (Looking at the thing it may lose the man out of its picture. That does not stop it.)
			if not foe.is_empty() and int(foe.slot) == victim and (foe.down or foe.ward) or t > _rank("look_s") + 1.0:
				_stop(1.0)
				return false
			_stand()
			var there := BotAim.turn(bot.input, goal.at + UP * 0.2, Vector2.ZERO, _speed(), dt)
			if t < _rank("look_s") or not there and t < _rank("look_s") + 0.4 or bot._ward_button >= 0 or not bot.input.can_begin(bot.input.wand_hand()):
				return true
			if not _draw(me):
				_stop(1.0)
			return true
		DRAW:
			if bot.hand.path != null:
				return false
			if bot.input.charged():
				var c := bot.caster.charge
				if c.form != "bolt" or c.school != "telekinesis":
					_stop(1.0)      # (his hand slipped: whatever it became, it is fired as ever)
				return false
			if t > 0.2:
				if bot.history.any(func(e: Dictionary) -> bool: return e.what == "fire" and e.t >= _since):
					_go(FLY)
				else:
					_stop(2.0)     # (the stroke failed, or a Ward came between)
			return false
		FLY:
			_look_after_it(foe)
			if t > float(cfg.fly_s):
				log_.append({"t": m.clock, "victim": victim, "kind": goal.get("kind", ""), "result": "nudged" if _nudged else "missed", "shot": _shot})
				_stop(float(cfg.miss_s))
			return false
		TURN:
			return _turn(dt, t)
		WATCH:
			_stand()
			if t >= float(cfg.watch_s):
				_go(IDLE)
			elif is_instance_valid(m.wizard(victim)) and is_instance_valid(m.wizard(victim).f.torso):
				BotAim.turn(bot.input, m.wizard(victim).f.torso.global_position, Vector2.ZERO, _speed(), dt)
			return true
	return false


func _look_after_it(foe: Dictionary) -> void:
	var w := m.wizard(victim)
	if not is_instance_valid(w) or not is_instance_valid(w.f.torso) or not is_instance_valid(m.court.solid):
		return
	var at := w.f.torso.global_position
	if _shot.is_empty():
		_shot = {"far": at.distance_to(bot.wizard.f.torso.global_position), "near": INF, "v": Knockback.com_velocity(w.f).length(), "ward": false, "other": not foe.is_empty() and int(foe.slot) != victim}
	_shot.ward = _shot.ward or (not foe.is_empty() and bool(foe.ward))
	for p: SolidPieces.Piece in m.court.solid.pieces:
		if p.caster == bot.wizard.f and p.school == "telekinesis":
			_shot.near = minf(_shot.near, at.distance_to(p.pos))


func _stand() -> void:
	bot.input.move_axis = Vector2.ZERO
	bot._next_walk = bot.clock + 0.15


func _draw(me: Dictionary) -> bool:
	var rules := bot.brain.rules
	var rank := bot.brain.rank
	var rich := float(me.mana) >= float(cfg.rich)      # (a middling Bolt from far off does not always lift a man)
	bot._intent = {"symbols": [C], "ending": "bolt", "size": rules.sizes[2 if rich else 1], "noise": rank.noise, "charge_s": float(cfg.charge_s) if rich else 0.0,
		"speed": float(rules.speed) * float(rank.speed_k), "delay": 0.0, "feint": false, "echo": false, "high": false, "arm": false, "lead": float(cfg.lead_k),
		"low": rng.randf() < float(cfg.low_p) and _far < float(cfg.low_from_m)}
	# (It means this one: it takes more care over it than over the next spell in a row.)
	bot._aim_error = bot.brain.aim_error() * float(cfg.care_k)
	_nudged = false
	_shot = {}
	bot._next_attack = bot.clock + float(rank.think_s)
	if not bot.hand.start(bot.input, bot._intent, bot.get_viewport().get_visible_rect().size, float(rules.feint_k)):
		return false
	bot._note("draw", {"symbols": [C], "ending": "bolt"})
	_go(DRAW)
	return true


## He hangs by what the Bolt took. It looks where he shall go, and he goes where it looks when he is let go (PartyThrow.aimed).
func _turn(dt: float, t: float) -> bool:
	var grip := {}
	for g: Dictionary in m.court.knock.grips:
		if int(g.get("thrower", -1)) == bot.wizard.slot and is_instance_valid(g.f):
			grip = g
	if grip.is_empty():
		if not log_.is_empty():
			log_.back().result = "thrown"
			log_.back().aimed = m.cams[bot.wizard.slot].yaw
		_go(WATCH)
		bot._next_attack = maxf(bot._next_attack, bot.clock + float(bot.brain.rank.think_s))
		return true
	_stand()
	if t < float(bot.brain.rank.reaction_s) * float(cfg.react_k):
		return true
	var f: Fighter = grip.f
	var from := f.torso.global_position
	if log_.back().kind == "":
		var top := best(from, f.ground_level, bot.wizard.f.torso.global_position)
		if not top.is_empty():
			goal = top
		log_.back().kind = goal.kind
		log_.back().at = goal.at
		var kinds: Dictionary = m.court.get_meta(ROOM).kinds
		kinds[goal.kind] = int(kinds.get(goal.kind, 0)) + 1
		m._log("bot_throw", {"slot": bot.wizard.slot, "victim": f.slot, "kind": goal.kind, "at": goal.at})
		bot._note("throw", {"victim": f.slot, "kind": goal.kind, "at": goal.at})
	var way := ((goal.at as Vector3) - from).slide(UP).normalized().rotated(UP, _error)
	BotAim.turn(bot.input, bot.cam.global_position + way * 8.0, Vector2.ZERO, _speed(), dt)
	return true


# ------------------------------------------------------------------------------------------------ and the other side of it

## Told that something is coming at him, and neither his dash nor his Ward answered: if it is violet he walks out of the line,
## to the side where less stands that he could be thrown into.
func step_aside(me: Dictionary, foe: Dictionary) -> bool:
	if me.down or me.airborne or foe.is_empty() or not violet(foe) or rng.randf() >= float(bot.brain.rank.read_p) * float(cfg.aside_k):
		return false
	var line := ((me.pos as Vector3) - (foe.pos as Vector3)).slide(UP).normalized()
	var side := line.cross(UP)
	var free := [0.0, 0.0]
	var space := m.court.get_world_3d().direct_space_state
	for i in 2:
		var to := (side if i == 0 else -side) * 2.5
		var eye := Vector3(me.pos.x, me.floor_y + 0.6, me.pos.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + to, VoxelPart.LAYER_WORLD))
		free[i] = 2.5 if hit.is_empty() else eye.distance_to(hit.position)
	if free[1] > free[0] or (free[0] == free[1] and rng.randf() < 0.5):
		side = -side
	bot.input.move_axis = Vector2(side.dot(bot.cam.flat_right()), side.dot(bot.cam.flat_forward()))
	bot._next_walk = bot.clock + float(bot.brain.rules.walk_s)
	return true


func violet(foe: Dictionary) -> bool:
	if String((foe.orb as Dictionary).get("school", "")) == "telekinesis":
		return true
	for col: Color in foe.colors:
		if col.is_equal_approx(_violet):
			return true
	return false
