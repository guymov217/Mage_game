class_name DuelBot
extends Node
## A virtual player. Both drawing and steering use the same buttons and mouse
## motion as a human. The actual input state drives transitions, so losing a
## wand, dashing out of a stroke and an automatic release all keep working.

signal acted(entry: Dictionary)

var wizard: Wizard
var court: Courtyard
var tier: int
var seed_value: int
var input: CasterInput
var caster: Caster
var cam: MagisterCam
var history: Array = []

var brain: BotBrain
var eyes: BotEyes
var hand: BotHand
var clock := 0.0
var _bowed := false
var _next_attack := 0.0
var _next_walk := 0.0
var _fire_at := 0.0
var _bolt_speed := 0.0
var _review_s := 0.0
var _beam_end := 0.0
var _ward_end := 0.0
var _ward_button := -1
var _warned := false
var _missed_tell := false
var _profiles: Dictionary
var _read_mix := false
var _escape := Vector2.ZERO
var _intent := {}
var _aim_error := Vector2.ZERO
var _seen := {}
var _last_pos := Vector3.INF
var _last_seen_at := -INF
var _route := PackedVector3Array()
var _waypoint := 0
var _check_at := 0.0
var _check_pos := Vector3.INF
var _stuck_at := INF                   # he leaves it, and gets nowhere, since then
var _wary_until := -INF               # he has left such ground just now
var _leaving := Vector2.ZERO          # the way out of the ground the map's special thing is about to strike
var _danger_at := -1.0                # since when he stands in it
var _held_at := -1.0                  # since when that thing holds him
var _wriggle := false                 # and whether he will think of freeing himself
var _tricks: RefCounted               # the academy's book in a friends' room (academy_tricks.gd), null everywhere else
var _pairs: RefCounted                # BotSense: null in a duel whose books hold no unique pair
var _throws: RefCounted               # bot_throw.gd: null everywhere but in a social room
var _throws_asked := false


static func attach(c: Courtyard, w: Wizard, tier_: int, seed_: int, profile := {}) -> DuelBot:
	var cam_ := MagisterCam.attach(w, false)
	var ci := CasterInput.attach(w, cam_, false)
	return drive(c, Caster.attach(ci), tier_, seed_, profile)


## Reuse the first player's controller for a headless bot match, so the two
## seats play one match under the real round controller with one input each.
static func drive(c: Courtyard, cs: Caster, tier_: int, seed_: int, profile := {}) -> DuelBot:
	var b := DuelBot.new()
	b.court = c
	b.wizard = cs.wizard
	b.name = "DuelBot_" + b.wizard.name
	b.tier = clampi(tier_, 1, Tuning.i("bot.levels"))
	b.seed_value = seed_
	b.caster = cs
	b.input = cs.input
	b.cam = b.input.cam
	b.cam.frame_clock = true
	b.input.human = false
	b.input.frame_clock = true
	b.input.capture_mouse = false
	b.input.tremor_seed = seed_
	cs.draw_then_aim = true
	cs.forms_allowed = Tuning.arr("duel.forms").duplicate()
	var row: Dictionary = profile if not profile.is_empty() else BotBrain.tier(Tuning.value("bot.tiers"), b.tier)
	var sd := hash([seed_, b.wizard.slot])
	b.brain = BotBrain.new(row, Tuning.value("bot.tactics"), sd)
	b.hand = BotHand.new(hash([sd, "pen"]))
	b.eyes = BotEyes.new(float(row.reaction_s))
	b._profiles = Tuning.value("combo.duel_profiles")
	# Settle the hand after releasing a stroke. Use a reticle transition
	# at this player's drawing speed as one interval between aim checks.
	b._review_s = Tuning.f("hud.reticle_morph_s") / float(row.speed_k)
	var spells := c.get_node_or_null("DuelSpells") as DuelSpells
	if spells != null and not cs.cast.is_connected(spells.execute):
		cs.cast.connect(spells.execute)
	c.add_child(b)
	return b


func _note(what: String, info := {}) -> void:
	var entry := {"t": clock, "what": what}
	entry.merge(info)
	history.append(entry)
	acted.emit(entry)


func _physics_process(dt: float) -> void:
	clock += dt
	if not input.holds.is_empty():
		input.move_axis = Vector2.ZERO
		if input.holds.has("bow") and not _bowed and clock >= float(brain.rank.bow_s):
			var h := input.wand_hand()
			input.press(h)
			input.unpress(h)
			_bowed = true
			_note("bow")
		return
	if not wizard.f.alive or not is_instance_valid(wizard.f.torso):
		return
	var me := BotEyes.self_state(wizard, caster)
	var observed := eyes.see(court, input, clock)
	if not observed.is_empty():
		_seen = observed
	if _seen.is_empty():
		return
	var foe: Dictionary = _seen.foe
	# The roster announces eliminations to everyone. A sighting which
	# is still in the reaction queue must not revive an eliminated foe.
	var group := court.wizards.size() > 2
	if group and not foe.is_empty() and court.rules.out.has(court.wizards[foe.slot].get_instance_id()):
		foe = {}
		_last_pos = Vector3.INF
	if not foe.is_empty():
		_last_pos = foe.pos
		_last_seen_at = clock
	if clock >= _next_walk:
		var dist := (me.pos as Vector3).distance_to(_last_pos)
		input.move_axis = brain.footwork(dist, foe.is_empty())
		_next_walk = clock + float(brain.rules.walk_s)
	if _ward_button >= 0 and clock >= _ward_end:
		input.unpress(_ward_button)
		_ward_button = -1
		_note("lower")
	if input.fire_held and (clock >= _beam_end or (group and foe.is_empty())):
		input.unpress(input.fire_hand)
		_note("end_beam")
	_answer(me, foe)
	if _pairs == null:
		if court.has_node("UniquePairs"):
			_pairs = load("res://scripts/duel/pairs/bot_sense.gd").join(self)
	elif _pairs.leave(me):
		_next_walk = clock + float(brain.rules.walk_s) * 0.5
	if court.things != null:
		_beware(me)
	if not _throws_asked:
		_throws_asked = true
		_throws = load("res://scripts/duel/bot/bot_throw.gd").join(self)
	if _throws != null and _throws.step(me, foe, dt):
		return
	if hand.path != null:
		if court.rules.teams and input.drawing and _unsafe(me.pos, input.lock_point):
			input.cancel("button")
		var action := hand.advance(input)
		if action != "":
			_note(action)
			if input.charged() and caster.charge.form == "bolt":
				_bolt_speed = BotAim.bolt_speed(caster.charge.school, _intent, input.last_stroke)
			_fire_at = clock + maxf(_review_s, float(_intent.delay))
			if input.charged() and caster.charge.form == "wall":
				var sweep := BotAim.place_s(float(brain.rules.wall_m), float(brain.rank.turn_deg_s))
				_fire_at = maxf(_fire_at, clock + sweep)
			_next_attack = clock + float(brain.rank.think_s)
		return
	if foe.is_empty() and _last_pos.is_finite() and input.charged() and caster.charge.form in ["wall", "rune"] \
			and not _unsafe(me.pos, _last_pos):
		# Place the prepared cover across the last visible lane even after
		# the other wizard disappears. No new information comes through it.
		foe = {"pos": _last_pos, "arm": _last_pos, "head": _last_pos, "vel": Vector3.ZERO}
	if foe.is_empty():
		# Search toward the last sighting, without following through a wall.
		if court.rules.teams and input.charged() and _unsafe(me.pos, cam.global_position + cam.look_dir() * float(brain.rules.close_from_m)):
			# A charge cannot be cancelled. Lift the wand away from the
			# partner before the normal automatic release.
			_aim_high(me.pos, dt)
		elif group and (not _last_pos.is_finite() or clock - _last_seen_at > float(brain.rules.walk_s)):
			_search(me.pos, dt)
		elif _last_pos.is_finite():
			BotAim.turn(input, _last_pos, Vector2.ZERO, float(brain.rank.turn_deg_s), dt)
		else:
			input.look(Vector2(deg_to_rad(float(brain.rank.turn_deg_s)) * dt / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")), 0.0))
		return
	if clock >= _next_attack and _ward_button < 0 and not input.fire_held and input.can_begin(input.wand_hand()):
		if group and not BotAim.turn(input, foe.pos, Vector2.ZERO, float(brain.rank.turn_deg_s), dt):
			return
		var choices := caster.symbols
		if not caster.schools_banned.is_empty():
			choices = choices.filter(func(glyph): return GlyphBank.school_of(glyph) not in caster.schools_banned)
		if _throws != null:
			if _throws.plan(me, foe):
				return
			choices = _throws.plain(choices)
		_intent = brain.attack(me, foe, choices)
		if _pairs != null:
			_intent = _pairs.attack(me, foe, choices, _intent)
		if _tricks == null and court.has_node("FriendsMagic"):
			_tricks = load("res://scripts/duel/bot/academy_tricks.gd").join(self)
		if _tricks != null:
			_intent = _tricks.attack(me, foe, _intent)
		_aim_error = brain.aim_error()
		_next_attack = clock + float(brain.rank.think_s)
		if not _intent.is_empty():
			if hand.start(input, _intent, get_viewport().get_visible_rect().size, float(brain.rules.feint_k)):
				_note("echo" if _intent.echo else "draw", {"symbols": _intent.symbols, "ending": _intent.ending})
			return
	var form := caster.charge.form if input.charged() else "bolt"
	# Estimate from the visible school and the drawing we attempted.
	# A heavy stone and a fast small bolt need different leads.
	var speed := float(Tuning.arr("spell.bolt_speed_mps")[1])
	if form == "bolt" and input.charged() and _bolt_speed > 0.0:
		speed = _bolt_speed
	var target := BotAim.target(me, foe, clock - float(_seen.t), speed,
		maxf(float(brain.rank.lead_k), float(_intent.get("lead", 0.0))), bool(_intent.get("arm", false)), bool(_intent.get("high", false)), form, float(brain.rules.wall_m))
	if _pairs != null and input.charged() and _intent.get("gate_floor", false):
		target = _pairs.gate_target(target, _intent, caster.charge.school, form, me, foe, clock - float(_seen.t))
	if _pairs != null and input.charged() and form == "bolt":
		var coin: Vector3 = _pairs.coin(me, foe)
		if coin.is_finite():
			target = coin
	if _tricks != null and input.charged() and _intent.has("trick"):
		target = _tricks.target(target, me, foe, clock - float(_seen.t))
	if _intent.get("low", false):
		target.y = maxf(target.y - Tuning.value("party.bots_throw").low_m, float(me.floor_y) + 0.15)
	if _unsafe(me.pos, target):
		if input.charged():
			_aim_high(me.pos, dt)
		return
	var ready := BotAim.turn(input, target, _aim_error, float(brain.rank.turn_deg_s), dt)
	if input.state() == "charged" and clock >= _fire_at:
		# Steering is continuous. Decide whether to click at regular
		# intervals, not on the first physics frame a moving sight aligns.
		_fire_at = clock + _review_s
		if not ready or _unsafe(me.pos, cam.global_position + cam.look_dir() * cam.global_position.distance_to(target)):
			return
		if _throws != null and _throws.holds_fire(target):
			return
		var h := input.wand_hand()
		if h < 0:
			return
		input.press(h)
		if form == "beam":
			_beam_end = clock + float(brain.rules.beam_s)
		else:
			input.unpress(h)
		_note("fire", {"form": form})


func _unsafe(origin: Vector3, aim: Vector3) -> bool:
	return court.rules.teams and BotAim.blocked(origin, aim, _seen.allies, float(brain.rules.danger_m))


func _aim_high(origin: Vector3, dt: float) -> void:
	BotAim.turn(input, origin + Vector3.UP * float(brain.rules.close_from_m), Vector2.ZERO, float(brain.rank.turn_deg_s), dt)


## The map's special thing (court.things): he walks out of the ground it is about to strike once he has had his time to see it,
## with a dash when it is far; and held by it, a good one thinks of the jump that frees him.
func _beware(me: Dictionary) -> void:
	var was := _leaving
	_leaving = Vector2.ZERO
	var late := float(brain.rank.reaction_s)
	if court.things.held(wizard.f):
		if _held_at < 0.0:
			_held_at = clock
			_wriggle = brain.rng.randf() < float(brain.rank.read_p)
		elif _wriggle and clock - _held_at > late:
			_wriggle = false
			input.jump()
			_note("free")
		return
	_held_at = -1.0
	var c: Dictionary = Tuning.value("party.things")
	# (Whoever has just left it does not stroll back in: he keeps well off, and has not to notice it anew.)
	var wary := clock < _wary_until
	var out: Vector3 = court.things.way_out(me.pos, float(c.bot_margin_m) + (float(c.bot_wary_m) if wary else 0.0))
	if out.is_zero_approx() or me.down:
		_danger_at = -1.0
		return
	if _danger_at == -1.0:
		_danger_at = clock
	if clock - _danger_at < late and not wary:
		return
	_wary_until = clock + 1.0
	var way := out.normalized()
	# (Something stands in his way out: round it, the other way after a while.)
	if clock - _stuck_at > 0.2:
		way = way.rotated(Vector3.UP, 1.0 if fposmod(clock - _stuck_at, 1.6) < 0.8 else -1.0)
		if clock - _stuck_at > 0.6 and wizard.f.torso.linear_velocity.slide(Vector3.UP).dot(out.normalized()) > 1.2:
			_stuck_at = clock
	elif was == Vector2.ZERO or wizard.f.torso.linear_velocity.slide(Vector3.UP).length() > 0.6:
		_stuck_at = clock
	_leaving = Vector2(way.dot(cam.flat_right()), way.dot(cam.flat_forward()))
	input.move_axis = _leaving
	_next_walk = clock + float(brain.rules.walk_s) * 0.5
	if clock - _danger_at < late + 1.0:
		_note("leave_thing")
		if out.length() > float(c.bot_dash_m) and me.can_dash:
			input.dodge()
		_danger_at = -1.0e6   # (told and tried once; he keeps walking)


## Search known terrain, never an unseen player's transform. The library
## has tall cases between every starting pair. Cut inside the nearest
## shelf before circling the cistern. On the lake take the open centre.
func _search(pos: Vector3, dt: float) -> void:
	var margin := float(brain.rules.danger_m)
	if _route.is_empty():
		var spawn: Vector3 = court.spawns[wizard.slot].position
		if court.name == "LibraryDuel":
			var aisle := (absf(spawn.x) + Tuning.f("lib.case_x_m")) * 0.5
			_route.append(Vector3(signf(spawn.x) * aisle, 0, signf(spawn.z) * margin))
			_route.append(Vector3(signf(spawn.x) * float(brain.rules.duel_m), 0, signf(spawn.z) * margin))
		var corner := spawn.normalized() * float(brain.rules.retreat_at_m)
		for i in 4:
			_route.append(corner.rotated(Vector3.UP, i * PI * 0.5))
	var here := Vector3(pos.x, 0, pos.z)
	var advance := here.distance_to(_route[_waypoint]) < margin
	if clock >= _check_at:
		# A new wall can block a patrol leg. Try the next opening.
		advance = advance or here.distance_to(_check_pos) < margin
		_check_at = clock + float(brain.rules.walk_s)
		_check_pos = here
	if advance:
		_waypoint = (_waypoint + 1) % _route.size()
	var dir := here.direction_to(_route[_waypoint])
	if _escape == Vector2.ZERO and _leaving == Vector2.ZERO:
		input.move_axis = Vector2(dir.dot(cam.flat_right()), dir.dot(cam.flat_forward()))
		_next_walk = clock
	var gaze := pos + dir * float(brain.rules.close_from_m)
	BotAim.turn(input, gaze, Vector2.ZERO, float(brain.rank.turn_deg_s), dt)


func _answer(me: Dictionary, foe: Dictionary) -> void:
	var threat := ""
	if not foe.is_empty():
		if not foe.orb.is_empty():
			threat = "aimed"
		elif not foe.colors.is_empty():
			threat = "tell"
	for p: Dictionary in _seen.incoming:
		var delta := (me.pos as Vector3) - (p.pos as Vector3)
		var v := (p.vel as Vector3).normalized()
		if delta.dot(v) > 0.0 and delta.cross(v).length() < float(brain.rules.danger_m) + float(p.radius):
			threat = "blast" if p.form in ["burst", "nova"] else "aimed"
			break
	var hazard := brain.mixed_threat(me.pos, cam.flat_right(), foe, _seen.incoming, _profiles)
	if threat == "" and hazard.is_empty():
		_warned = false
		_missed_tell = false
		_read_mix = false
		_escape = Vector2.ZERO
		return
	# The first colour may already have prompted a defence. The second
	# can change footwork, without granting a second dash or Ward roll.
	if not hazard.is_empty() and not _read_mix and (not _missed_tell or hazard.flight):
		_read_mix = true
		_escape = brain.escape(me, hazard, input.move_axis)
		if _escape != Vector2.ZERO:
			input.move_axis = _escape
			_next_walk = clock + float(brain.rules.walk_s)
			_note("evade", {"seen_at": _seen.t, "pair": hazard.pair, "axis": _escape})
	if not hazard.is_empty() and _escape != Vector2.ZERO:
		threat = "wide" if hazard.wide else "aimed"
	elif threat == "":
		return
	if _warned or _ward_button >= 0 or input.fire_held:
		return
	if threat == "tell" and (_missed_tell or brain.rng.randf() >= float(brain.rank.read_p)):
		_missed_tell = true
		return
	_warned = true
	var action := brain.defend(me, threat)
	match action:
		"ward":
			_ward_button = 1 - input.wand_hand()
			input.press(_ward_button)
			_ward_end = clock + float(brain.rules.ward_s)
		"dodge":
			if _escape != Vector2.ZERO:
				input.move_axis = _escape
			else:
				input.move_axis = Vector2.LEFT if brain.rng.randf() < 0.5 else Vector2.RIGHT
			input.dodge()
		"jump":
			input.jump()
		"":
			if _throws != null and _throws.step_aside(me, foe):
				action = "step_aside"
	if action != "":
		_note(action, {"seen_at": _seen.t, "threat": threat})
