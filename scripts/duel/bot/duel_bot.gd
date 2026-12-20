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
	if not foe.is_empty():
		_last_pos = foe.pos
	if clock >= _next_walk:
		var dist := (me.pos as Vector3).distance_to(_last_pos)
		input.move_axis = brain.footwork(dist, foe.is_empty())
		_next_walk = clock + float(brain.rules.walk_s)
	if _ward_button >= 0 and clock >= _ward_end:
		input.unpress(_ward_button)
		_ward_button = -1
		_note("lower")
	if input.fire_held and clock >= _beam_end:
		input.unpress(input.fire_hand)
		_note("end_beam")
	_answer(me, foe)
	if hand.path != null:
		var action := hand.advance(input)
		if action != "":
			_note(action)
			_fire_at = clock + maxf(_review_s, float(_intent.delay))
			if input.charged() and caster.charge.form == "wall":
				var sweep := BotAim.place_s(float(brain.rules.wall_m), float(brain.rank.turn_deg_s))
				_fire_at = maxf(_fire_at, clock + sweep)
			_next_attack = clock + float(brain.rank.think_s)
		return
	if foe.is_empty() and _last_pos.is_finite() and input.charged() and caster.charge.form in ["wall", "rune"]:
		# Place the prepared cover across the last visible lane even after
		# the other wizard disappears. No new information comes through it.
		foe = {"pos": _last_pos, "arm": _last_pos, "head": _last_pos, "vel": Vector3.ZERO}
	if foe.is_empty():
		# Search toward the last sighting, without following through a wall.
		if _last_pos.is_finite():
			BotAim.turn(input, _last_pos, Vector2.ZERO, float(brain.rank.turn_deg_s), dt)
		else:
			input.look(Vector2(deg_to_rad(float(brain.rank.turn_deg_s)) * dt / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")), 0.0))
		return
	if clock >= _next_attack and _ward_button < 0 and not input.fire_held and input.can_begin(input.wand_hand()):
		var choices := caster.symbols
		if not caster.schools_banned.is_empty():
			choices = choices.filter(func(glyph): return GlyphBank.school_of(glyph) not in caster.schools_banned)
		_intent = brain.attack(me, foe, choices)
		_aim_error = brain.aim_error()
		_next_attack = clock + float(brain.rank.think_s)
		if not _intent.is_empty():
			if hand.start(input, _intent, get_viewport().get_visible_rect().size, float(brain.rules.feint_k)):
				_note("echo" if _intent.echo else "draw", {"symbols": _intent.symbols, "ending": _intent.ending})
			return
	var form := caster.charge.form if input.charged() else "bolt"
	var target := BotAim.target(me, foe, clock - float(_seen.t), float(Tuning.arr("spell.bolt_speed_mps")[1]),
		float(brain.rank.lead_k), bool(_intent.get("arm", false)), bool(_intent.get("high", false)), form, float(brain.rules.wall_m))
	var ready := BotAim.turn(input, target, _aim_error, float(brain.rank.turn_deg_s), dt)
	if input.state() == "charged" and clock >= _fire_at:
		# Steering is continuous. Decide whether to click at regular
		# intervals, not on the first physics frame a moving sight aligns.
		_fire_at = clock + _review_s
		if not ready:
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
	if action != "":
		_note(action, {"seen_at": _seen.t, "threat": threat})
