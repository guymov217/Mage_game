extends Node
## A controlled opponent draws with the live bot hand, waits with a charged
## Bolt, aims and fires. A fresh court per order keeps the target stationary
## and stops one cast's material, injuries or mana from influencing the next.

const Kit := preload("res://tests/duel_c_kit.gd")
const SYMBOL := {"fire": "M", "water": "wave", "earth": "square"}
const REACTIONS := {"fire+water": "steam_cloud", "water+fire": "steam_lane",
	"earth+water": "mud_cast", "water+earth": "mud_pool"}
# Same unobstructed line as test_spell_look_wired. The fountain is cover.
const ORIGIN := Vector3(6.0, 0.0, -7.5)
const TARGET := Vector3(6.0, 0.0, 4.5)

var t


func test_bot_hand_fires_a_mixed_bolt_in_both_orders() -> void:
	for key: String in REACTIONS:
		var pair := key.split("+")
		var c := Courtyard.new()
		add_child(c)
		c.build(true)
		c.wizards.append(Wizard.spawn(c, ORIGIN, TARGET, Color.STEEL_BLUE, 0, "ice", "Caster", "adept"))
		c.wizards.append(Wizard.spawn(c, TARGET, ORIGIN, Color.INDIAN_RED, 1, "fire", "Defender", "adept"))
		c.play()
		var spells := DuelSpells.attach(c)
		var bot := DuelBot.drive(c, c.casting, 5, 2)
		# Only the chosen recipe and the decision to fire are scripted.
		# The bot must not independently walk, dodge or start another stroke.
		bot.set_physics_process(false)
		await Kit.steps(self, 60)
		await _fire_pair(c, bot, spells, pair[0], pair[1])
		c.queue_free()
		Physique.forced = ""
		await Kit.steps(self, 4)


func _fire_pair(c: Courtyard, bot: DuelBot, spells: DuelSpells, subject: String, payload: String) -> void:
	var label := "%s then %s" % [subject, payload]
	var reaction: String = REACTIONS[subject + "+" + payload]
	var foe: Fighter = c.wizards[1].f
	var ci := bot.input
	var cs := bot.caster
	var hz := Engine.physics_ticks_per_second
	var fired: Array[CastEvent] = []
	var landed: Array[HitEvent] = []
	var hits := [0]
	var slow := []
	cs.cast.connect(func(ev: CastEvent): fired.append(ev))
	foe.hit_taken.connect(func(_f: Fighter, _res: Dictionary): hits[0] += 1)
	c.hits.landed.connect(func(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary):
		if f == foe:
			landed.append(ev)
			if ev.has_meta("mix"):
				slow.append(f.slow_factor if f.slow_timer > 0.0 else 1.0))
	var before := cs.pool.mana
	var recipe := {"symbols": [SYMBOL[subject], SYMBOL[payload]], "ending": "bolt",
		"size": 0.23, "noise": 0.25, "speed": 1.2, "comma_s": 0.55, "feint": false, "echo": false}
	# All orders use the same pen seed. The hand builds its own sampled path.
	var hand := bot.hand
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, float(bot.brain.rules.feint_k)), label + " began"):
		return
	var action := ""
	for i in 5 * hz:
		await get_tree().physics_frame
		action = hand.advance(ci)
		if action != "":
			break
	t.eq(action, "release", label + " finished one stroke")
	if not t.check(ci.charged() and cs.charge != null, label + " waits charged"):
		return
	var ev := cs.charge.ev
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form], [subject, payload, "bolt"], label + " recognized in order")
	t.eq(ev.spec.quality, RecognitionResult.Quality.CLEAN, label + " clean deliberate mix")
	t.check(fired.is_empty() and spells.casts == 0 and landed.is_empty(), label + " cannot strike on release")
	t.check(before > cs.pool.mana and is_equal_approx(cs.pool.mana, ev.mana_after), label + " paid at release")
	t.check(is_equal_approx(ev.mana_before - ev.mana_after, ev.spec.mana_cost), label + " paid the full mixed price")
	var ready := false
	for i in hz / 3:
		ready = BotAim.turn(ci, foe.torso.global_position, Vector2.ZERO, float(bot.brain.rank.turn_deg_s), 1.0 / hz)
		await get_tree().physics_frame
	t.check(ready and ci.charged(), label + " aimed at the defender while charged")
	var distance := bot.wizard.f.torso.global_position.distance_to(foe.torso.global_position)
	t.check(absf(distance - 12.0) < 0.25, "%s at %.2f m" % [label, distance])
	var mana := cs.pool.mana
	var button := ci.wand_hand()
	ci.press(button)
	ci.unpress(button)
	t.check(not ci.charged() and is_equal_approx(cs.pool.mana, mana), label + " fired without paying twice")
	t.check(fired.size() == 1 and fired[0] == ev and not ev.auto_fired, label + " clicked to send the same spell")
	t.eq(spells.casts, 1, label + " one execution")
	_check_bolt(spells, subject, payload)
	await Kit.steps(self, hz * 2)
	t.eq(landed.filter(func(h: HitEvent): return h.has_meta("mix")).size(), 1, label + " one mixed blow")
	t.eq(hits[0], landed.size(), label + " no unregistered physical blows")
	# A stone block can shed ordinary flakes after the carrier strikes. They
	# share its physical cast and cannot apply its reaction a second time.
	if subject == "earth":
		for i in range(1, landed.size()):
			var flake := landed[i]
			t.check(flake.school == "earth" and not flake.has_meta("mix")
				and is_same(flake.get_meta("cast"), landed[0].get_meta("cast")), label + " ordinary flakes")
	else:
		t.eq(landed.size(), 1, label + " one landed HitEvent")
	if not landed.is_empty():
		t.eq(landed[0].school, subject, label + " the first school owns the physical contact")
		t.eq(landed[0].get_meta("mix", ""), reaction, label + " reaction reached the original HitEvent")
		match reaction:
			"steam_cloud", "steam_lane":
				t.check(is_zero_approx(landed[0].heat) and (landed[0].wet > 0.0) == (reaction == "steam_cloud"),
					label + " cloud soaks on contact, lane leaves steam in flight")
			"mud_cast":
				t.check(slow.size() == 1 and slow[0] > 0.0 and slow[0] < 1.0, label + " mud on the body slows")
			"mud_pool":
				t.eq(slow, [0.0], label + " mud at the feet arrests movement")
	print("MIXED HAND %s (%s) at %.2f m, mana %.2f -> %.2f, landed %d, blows %d" % [
		label, reaction, distance, before, ev.mana_after, landed.size(), hits[0]])


func _check_bolt(spells: DuelSpells, subject: String, payload: String) -> void:
	var key := subject + "+" + payload
	var bolts := SpellPresenter.director(spells.court).effects.filter(
		func(fx: SpellFx): return fx.form == "bolt" and not fx.draw_only)
	if not t.check(bolts.size() == 1, key + " one physical Bolt in flight"):
		return
	var fx: SpellFx = bolts[0]
	t.eq([fx.school, fx.school2], [subject, payload], key + " carries both schools")
	if not t.check(fx.has_meta("mixed_cast"), key + " physical Bolt carries its reaction"):
		return
	var mix := fx.get_meta("mixed_cast") as Node
	if not t.check(is_instance_valid(mix), key + " live mixed cast"):
		return
	t.check(spells.get_child_count() == 1 and mix.get_parent() == spells, key + " one cast owned by the duel")
	t.eq(mix.get("key"), key, key + " preserves glyph order")
	t.eq(mix.get("kind"), REACTIONS[key], key + " resolves its own reaction")
