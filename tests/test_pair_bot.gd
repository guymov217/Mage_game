extends "res://tests/pair_duel_kit.gd"
## A duel bot with a wide book: it draws a pair for a reason and by its rank, a flash takes its sight, and it walks out of zones.
const Sense := preload("res://scripts/duel/pairs/bot_sense.gd")


func test_a_ranked_duel_teaches_it_nothing_of_them() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5, "book": [], "ranked": true})
	t.check(pairs_of(m) == null and m.bot._pairs == null, "a ranked duel gives the bot nothing of the pairs")
	await Kit.close(self, m)


## The bot of a wide-book duel, its hands stilled: what it makes of a scene is asked directly.
func _thinker(tier := 5) -> DuelMatch:
	var m := await duel({"foe": "bot", "bot_tier": tier})
	await lane(m, 7.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	return m


func _scene(m: DuelMatch, foe := {}) -> Array:
	var him := m.wizard(0).f
	var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
	var seen := {"slot": 0, "pos": him.torso.global_position, "vel": Vector3(4, 0, 0), "airborne": false, "down": false, "drawing": false, "ward": false}
	seen.merge(foe, true)
	return [me, seen]


func test_each_pair_has_its_one_reason() -> void:
	var m := await _thinker()
	var s: Sense = m.bot._pairs
	if not t.check(s != null, "the bot knows its pairs"):
		await Kit.close(self, m)
		return
	var names := func(foe: Dictionary) -> Array:
		var sc := _scene(m, foe)
		return s.reasons(sc[0], sc[1]).map(func(r): return r.pair)
	var options := func(foe: Dictionary, pair: String) -> String:
		var scene := _scene(m, foe)
		for option: Dictionary in s.reasons(scene[0], scene[1]):
			if option.pair == pair:
				return option.form
		return ""
	var ground_plays := {"lightning+air": "wall", "telekinesis+lightning": "rune", "lightning+telekinesis": "wall",
		"earth+levitation": "rune", "levitation+earth": "rune",
		"air+levitation": "rune", "levitation+air": "rune",
		"water+metal": "rune", "metal+water": "rune",
		"telekinesis+metal": "rune", "metal+telekinesis": "raise",
		"earth+psychic": "rune", "psychic+earth": "rune"}
	var eye := m.wizard(1).f.torso.global_position
	var lane_dir := eye.direction_to(m.wizard(0).f.torso.global_position)
	for key: String in ground_plays:
		var runner := {"ward": true}
		if key == "psychic+earth":
			# The gaze wall only works on a runner who can see it.
			runner["pos"] = eye + lane_dir * 5.0
			t.eq(options.call(runner, key), "rune", "without a visible face, trap the path instead")
			runner["facing"] = atan2(-lane_dir.x, -lane_dir.z)
		if key in ["telekinesis+metal", "metal+telekinesis", "earth+psychic", "psychic+earth"]:
			# The default lane lies on the near/far boundary. Test both sides.
			runner["pos"] = eye + lane_dir * 5.0
			t.eq(options.call(runner, key), "wall", key + " blocks a close guarded runner")
			runner["pos"] = eye + lane_dir * 9.0
		t.eq(options.call(runner, key), ground_plays[key], key + " protects a patch of ground against a guarded runner")
		t.eq(options.call(runner.merged({"airborne": true}), key), "", key + " holds fire against a jumping guarded runner")
	var early := func(foe: Dictionary) -> Array:
		return names.call(foe).filter(func(id): return not ground_plays.has(id) and id not in ["earth+fire", "water+earth", "ice+earth", "earth+air", "blades+ice", "ice+fire", "nature+ice"])
	t.eq(options.call({"ward": true}, "nature+ice"), "wall", "Hoarfrost places a barrier across a guarded runner's path")
	t.eq(options.call({"ward": true, "airborne": true}, "nature+ice"), "", "no Hoarfrost over an airborne opponent")
	t.eq(options.call({"ward": true}, "ice+fire"), "rune", "Runoff catches the guarded runner at the floor")
	t.eq(options.call({"ward": true, "airborne": true}, "ice+fire"), "", "no floor snare at a jumping target")
	t.eq(options.call({"ward": true, "vel": Vector3.ZERO}, "ice+fire"), "", "never fire the shard into a raised Ward")
	t.eq(options.call({"ward": true}, "blades+ice"), "rune", "Frostbite can catch a guarded runner only at his feet")
	t.eq(options.call({"vel": Vector3.ZERO}, "blades+ice"), "bolt", "a stationary open target gets the freezing cut")
	t.eq(options.call({"vel": Vector3.ZERO, "ward": true}, "blades+ice"), "", "no frost bolt into a shield")
	t.eq(early.call({"ward": true}), [], "a guarded runner leaves only ground and cover tactics")
	t.check("water+earth" in names.call({}) and "water+earth" not in names.call({"vel": Vector3.ZERO}), "he runs: mud")
	t.check("earth+fire" in names.call({}) and "earth+fire" not in names.call({"airborne": true}), "room to roll: the boulder")
	t.check("water+fire" in names.call({}) and "water+fire" not in names.call({"ward": true}), "a long lane: vents")
	t.check("fire+water" in names.call({"drawing": true}) and "fire+water" not in names.call({}), "he draws: the cloud")
	t.check("earth+water" in names.call({"drawing": true, "pos": m.wizard(1).f.torso.global_position + Vector3(-4, 0, 0)}), "his arm is out and near: clay on it")
	t.check("fire+earth" in names.call({"down": true}) and "fire+earth" not in names.call({}), "he is down: the melt")
	var close := {"pos": m.wizard(1).f.torso.global_position + Vector3(-3, 0, 0)}
	for key: String in ["earth+metal", "metal+earth"]:
		t.eq(options.call(close, key), "burst", key + " catches an exposed rush")
		t.eq(options.call(close.merged({"ward": true}), key), "", key + " holds fire against Ward")
		t.eq(options.call({"vel": Vector3.ZERO}, key), "bolt", key + " picks a single shot on a long open lane")
	t.eq(options.call(close, "shadow+ice"), "burst", "a close unguarded runner invites Nightglass")
	t.eq(options.call(close.merged({"ward": true}), "shadow+ice"), "", "wait for the Ward to drop")
	t.eq(options.call(close, "size+ice"), "rune", "the growing pin waits for a runner")
	t.eq(options.call({"vel": Vector3.ZERO}, "size+ice"), "bolt", "commit the pin to a still distant target")
	t.eq(options.call({"vel": Vector3.ZERO, "drawing": true}, "nature+water"), "bolt", "roots catch a planted caster")
	t.eq(options.call({"drawing": true}, "nature+water"), "", "a moving caster can leave the roots")
	t.eq(options.call({}, "light+fire"), "bolt", "a clean line for the burning lens")
	t.eq(options.call({"ward": true}, "light+fire"), "", "never aim a lens into a distant Ward")
	t.eq(options.call({"vel": Vector3.ZERO}, "lightning+water"), "bolt", "a standing target can conduct the pulse")
	t.eq(options.call({"vel": Vector3.ZERO, "ward": true}, "lightning+water"), "", "a raised pane blocks the direct pulse")
	t.eq(options.call(close, "fire+blades"), "burst", "a close open runner gets Cinder's fan")
	t.eq(options.call(close, "earth+blades"), "burst", "Flint spreads over the near floor")
	t.eq(options.call(close.merged({"airborne": true}), "earth+blades"), "", "no low flint ring under a jumping runner")
	t.eq(options.call(close, "air+blades"), "burst", "Shear catches a nearby rush")
	t.eq(options.call(close.merged({"drawing": true}), "air+blades"), "bolt", "Shear targets the casting hand first")
	t.eq(options.call(close.merged({"drawing": true, "ward": true}), "air+blades"), "", "a Ward blocks both tactics")
	for edge: String in ["ice+blades", "fire+ice"]:
		t.eq(options.call(close, edge), "wall", edge + " cuts off a near runner")
		t.eq(options.call({"vel": Vector3.ZERO}, edge), "bolt", edge + " targets a stationary wizard")
	t.eq(options.call(close, "water+blades"), "", "no water jet across a dry open lane")
	t.check("water+ice" in names.call({}) and "water+ice" not in names.call({"vel": Vector3.ZERO}), "he runs: ice under him")
	t.check("ice+earth" in names.call(close.merged({"ward": true})) and "ice+earth" not in names.call(close), "his Ward is up: the stone that comes down behind it")
	t.check("earth+ice" in names.call({"vel": Vector3.ZERO}) and "earth+ice" not in names.call({}), "he stands: the crack plants him")
	t.check("air+ice" in names.call(close) and "air+ice" not in names.call({}), "he is on it: the snow drives him off")
	t.check("ice+air" in names.call({"drawing": true}) and "ice+air" not in names.call({}), "he draws far off: the whirl shuts his eyes")
	t.check("air+fire" in names.call(close) and "air+fire" not in names.call({}), "he runs at me: a wave between us")
	t.check("fire+air" in names.call({"vel": Vector3.ZERO}) and "fire+air" not in names.call({}), "he stands: it goes off under him")
	t.check("air+water" in names.call(close) and "air+water" not in names.call({}), "he comes on: the spray washes him back")
	t.check("water+air" in names.call(close) and "water+air" not in names.call(close.merged({"vel": Vector3.ZERO})), "he runs: off his feet")
	t.check("air+earth" in names.call(close.merged({"drawing": true})) and "air+earth" not in names.call(close), "he looks at me and draws: sand")
	t.check("blades+fire" in names.call(close.merged({"drawing": true})) and "blades+fire" not in names.call(close), "Searing targets an exposed sleeve")
	t.check("blades+water" in names.call({}) and "blades+water" not in names.call({"airborne": true}), "Wet Line crosses a runner's path")
	t.check("blades+earth" in names.call({"drawing": true, "vel": Vector3.ZERO}) and "blades+earth" not in names.call({"drawing": true}), "Cleaver follows a still casting hand")
	t.eq(options.call({"vel": Vector3.ZERO, "drawing": true, "pos": close.pos}, "blades+air"), "burst", "a close stationary caster gets three Scythe cuts")
	t.check("blades+air" in names.call({}) and "blades+air" not in names.call({"ward": true}), "a broad edge against an unguarded runner")
	t.check("telekinesis+blades" in names.call(close) and "telekinesis+blades" not in names.call(close.merged({"ward": true})), "Talons stop a nearby runner without a Ward")
	t.check("earth+air" in names.call({"ward": true}) and "earth+air" not in names.call({}), "his Ward looks at me: the burst beside him")
	t.check("light+ice" in names.call({}), "far and in the clear: Prism")
	t.check("nature+fire" in names.call({"vel": Vector3.ZERO}), "he stands: Wildfire")
	t.check("fire+nature" in names.call({"down": true}), "he is down: the burning seed")
	t.check("metal+fire" in names.call({"drawing": true}), "he draws: Brand")
	var timber := m.court.add_wood_screen(m.wizard(1).f.torso.global_position.slide(UP) + Vector3(-2.8, 0, 1.5), 0.0)
	await Kit.steps(self, 2)
	t.check("telekinesis+fire" in names.call(close) and "telekinesis+fire" not in names.call(close.merged({"ward": true})), "a nearby slat and a clear throw for Torch")
	timber.away()
	var wet_at: Vector3 = close.pos.slide(UP)
	pairs_of(m).water_floor.lay(wet_at, 0.86, 2.0)
	t.eq(options.call(close, "water+blades"), "bolt", "a runner on wet ground is a Jetcut target")
	t.eq(options.call(close.merged({"ward": true}), "water+blades"), "", "Jetcut waits out a Ward")
	t.eq(options.call(close.merged({"airborne": true}), "water+blades"), "", "a jump clears the wet ground")
	t.check("telekinesis+water" in names.call(close) and "telekinesis+water" not in names.call(close.merged({"ward": true})), "the bot sees a nearby puddle to move")
	t.check("telekinesis+earth" in names.call({"drawing": true}) and "telekinesis+earth" not in names.call({"drawing": true, "ward": true}), "the exposed drawing hand gives the quarry time")
	t.check("telekinesis+air" in names.call(close.merged({"vel": Vector3.ZERO})) and "telekinesis+air" not in names.call(close), "a still target for Throughshot")
	t.check("telekinesis+ice" in names.call(close.merged({"drawing": true})) and "telekinesis+ice" not in names.call(close), "reach a casting hand to twist the wand")
	var near := {"drawing": true, "pos": m.wizard(1).f.torso.global_position + Vector3(-4, 0, 0)}
	t.check("telekinesis+life" in names.call(near), "his wand arm is out and near: Bonesetter")
	t.check("ice+light" not in names.call({}) and "sound+ice" not in names.call({}), "no ice and no water: neither Snowblind nor Splinter")
	var arm: VoxelPart = m.wizard(1).f.by_name.shinL
	arm.fracture = 1
	t.check("telekinesis+life" in names.call({}), "its own broken limb: Bonesetter")
	arm.fracture = 0
	# Ice round him, really there: the crystals of a Prism wall.
	var c := await cast_pair(m, BOOK.prism, "wall", m.wizard(0).f.torso.global_position + Vector3(1.6, -1.0, 0))
	if t.check(c != null, "crystals beside him"):
		await Kit.steps(self, HZ / 2)
		t.check("ice+light" in names.call({"pos": _gem_at(c)}), "ice round him: Snowblind")
	await Kit.close(self, m)


func _gem_at(c: Node) -> Vector3:
	for g: Dictionary in c.gems:
		return (g.at as Vector3) + UP * 0.8
	return Vector3.ZERO


func test_a_restricted_book_never_asks_for_a_forbidden_shear() -> void:
	var m := await _thinker()
	var sc := _scene(m, {"drawing": true, "pos": m.wizard(1).f.torso.global_position + Vector3(-3, 0, 0)})
	var brain: Sense = m.bot._pairs
	var plain := {"symbols": ["spiral"], "ending": "bolt"}
	for form: String in ["bolt", "burst"]:
		m.casters[1].forms_allowed = [form]
		plain.ending = form
		var found := false
		for i in 48:
			var intent := brain.attack(sc[0], sc[1], BOOK.shear, plain)
			t.eq(intent.ending, form, "only the allowed ending can be chosen")
			if intent.symbols == BOOK.shear:
				found = true
		t.check(found, "the running caster still gives a reason for Shear " + form)
	await Kit.close(self, m)


func test_a_higher_rank_draws_them_more() -> void:
	var drawn := []
	for tier: int in [1, 3, 5]:
		var m := await _thinker(tier)
		var sc := _scene(m, {"vel": Vector3.ZERO})
		var plain := {"symbols": ["M"], "ending": "bolt"}
		var n := 0
		for i in 400:
			var got: Dictionary = m.bot._pairs.attack(sc[0], sc[1], m.casters[1].symbols, plain)
			n += int(got != plain)
			if got != plain:
				t.check(got.symbols.size() == 2 and got.symbols.all(func(sym): return sym in m.casters[1].symbols), "two symbols of its own book")
		drawn.append(n)
		sc[0].mana = 10.0
		t.eq(m.bot._pairs.attack(sc[0], sc[1], m.casters[1].symbols, plain), plain, "no pair without the mana")
		sc[0].mana = 100.0
		t.eq(m.bot._pairs.attack(sc[0], sc[1], ["M"], plain), plain, "and none its book does not hold")
		await Kit.close(self, m)
	print("BOT pairs of 400 thoughts, ranks 1, 3, 5: ", drawn)
	t.check(drawn[0] > 0 and drawn[0] * 2 < drawn[1] and drawn[1] < drawn[2], "rarely at the lowest rank, often at the highest: %s" % [drawn])


func test_a_flash_takes_its_sight() -> void:
	var m := await _thinker()
	var eyes: BotEyes = m.bot.eyes
	eyes.reaction_s = 0.0
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	t.check(not eyes.see(m.court, m.inputs[1], 100.0).foe.is_empty(), "it sees him")
	pairs_of(m).blind(m.wizard(1).f, 0.5)
	t.check(eyes.see(m.court, m.inputs[1], 101.0).foe.is_empty(), "blinded, it sees nobody")
	await Kit.steps(self, HZ)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	t.check(not eyes.see(m.court, m.inputs[1], 102.0).foe.is_empty(), "and then again")
	await Kit.close(self, m)


func test_it_walks_out_of_a_zone() -> void:
	for id: String in ["wildfire", "lifeline", "snowblind"]:
		var m := await duel({"foe": "bot", "bot_tier": 5})
		await lane(m, 7.0)
		await until(HZ, func(): return m.bot._pairs != null)
		m.bot.brain.rank.read_p = 1.0
		m.bot.set_physics_process(false)
		var him := m.wizard(1).f
		var foot := him.torso.global_position + Vector3(-1.2, 0, 0)
		foot.y = 0.0
		var c := await cast_pair(m, BOOK[id], "rune", foot)
		if not t.check(c != null, "%s: a trap in front of the bot" % id):
			await Kit.close(self, m)
			continue
		var u := pairs_of(m)
		m.bot._next_attack = INF
		m.bot.set_physics_process(true)
		var left := func() -> bool: return not (u.hazard(him.torso.global_position, him) as Vector3).is_finite()
		if t.check(not left.call(), "%s: it stands in the zone" % id):
			t.check(await until(4 * HZ, left), "%s: and walks out of it" % id)
			t.check(m.bot.history.any(func(e): return e.what == "leave"), "%s: because it saw it" % id)
		await Kit.close(self, m)
