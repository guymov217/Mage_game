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


func test_red_mist_estimate_requires_our_order_and_visible_leading_colour() -> void:
	var m := await _thinker()
	var s: Sense = m.bot._pairs
	if not t.check(s != null, "the bot knows its pairs"):
		await Kit.close(self, m)
		return
	var sc := _scene(m, {"vel": Vector3.ZERO})
	var plain := {"symbols":["square"],"ending":"bolt"}
	var plan := {}
	m.casters[1].forms_allowed = ["bolt"]
	for i in 48:
		var candidate := s.attack(sc[0], sc[1], BOOK.red_mist, plain)
		if candidate != plain and candidate.symbols == BOOK.red_mist:
			plan = candidate
			break
	if t.check(not plan.is_empty() and plan.get("ordered_bolt", "") == "blood+air", "real clean-lane bot decision"):
		var speed := float(Tuning.value("lab.red_mist").dart_mps)
		var generic := plan.duplicate()
		generic.erase("ordered_bolt")
		t.check(is_equal_approx(BotAim.bolt_speed("blood",plan,null),speed) and not is_inf(speed), "the travelling dart retains finite flight time")
		t.eq(BotAim.bolt_speed("air",plan,null),BotAim.bolt_speed("air",generic,null), "an unexpected leading colour falls back to the normal estimate")
		var reverse := plan.merged({"ordered_bolt":"air+blood"},true)
		var wall := plan.merged({"ending":"wall"},true)
		var expected := BotAim.bolt_speed("blood",generic,null)
		t.eq(BotAim.bolt_speed("blood",reverse,null),expected, "reverse order never inherits a dart")
		t.eq(BotAim.bolt_speed("blood",wall,null),expected, "alternative ending cannot acquire the estimate")
		t.check(not is_equal_approx(speed,expected), "the test compares different flight speeds")
		var foe: Dictionary = sc[1].merged({"ward":true},true)
		for i in 12:
			t.eq(s.attack(sc[0],foe,BOOK.red_mist,plain),plain, "the bot still respects a raised Ward")
	m.casters[1].forms_allowed = []
	await Kit.close(self,m)


func test_impale_estimate_requires_the_corner_decision_and_ice_colour() -> void:
	var m := await _thinker()
	var s: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1),m.casters[1])
	var seen := _shadow_lane(m,me)
	if seen.is_empty() or not t.check(s != null, "the bot knows its pairs"):
		await Kit.close(self,m)
		return
	seen.vel = Vector3.ZERO
	await _shadow_corner(m,me,seen)
	m.casters[1].forms_allowed = ["bolt"]
	var plain := {"symbols":["square"],"ending":"bolt"}
	var plan := {}
	for i in 48:
		var candidate := s.attack(me,seen,BOOK.impale,plain)
		if candidate != plain and candidate.symbols == BOOK.impale:
			plan = candidate
			break
	if t.check(not plan.is_empty() and plan.get("ordered_bolt", "") == "ice+arcane", "impale offered against physical backing"):
		var ordinary := plan.duplicate()
		ordinary.erase("ordered_bolt")
		var speed := float(Tuning.value("lab.impale").bolt_mps)
		t.check(is_equal_approx(BotAim.bolt_speed("ice",plan,null),speed) and not is_inf(speed), "the cornered target faces a swept spike")
		t.eq(BotAim.bolt_speed("arcane",plan,null),BotAim.bolt_speed("arcane",ordinary,null), "no recognition shortcut on the wrong leading colour")
		t.check(not is_equal_approx(speed,BotAim.bolt_speed("ice",ordinary,null)), "a plain ice bolt retains its ordinary estimate")
		seen.airborne = true
		for i in 12:
			t.eq(s.attack(me,seen,BOOK.impale,plain),plain, "a jumper still defeats the corner tactic")
	m.casters[1].forms_allowed = []
	await Kit.close(self,m)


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
		"earth+psychic": "rune", "psychic+earth": "rune",
		"telekinesis+psychic": "rune", "psychic+telekinesis": "rune", "blades+psychic": "rune",
		"water+shadow": "wall", "ice+shadow": "wall"}
	var eye := m.wizard(1).f.torso.global_position
	var lane_dir := eye.direction_to(m.wizard(0).f.torso.global_position)
	for key: String in ground_plays:
		var runner := {"ward": true}
		if key in ["water+shadow", "ice+shadow"]:
			# Both rings seed the floor before the direct Ward check.
			runner["pos"] = eye + lane_dir * 3.0
			t.eq(options.call(runner, key), "nova", key + " coats the ground inside the ring")
			t.eq(options.call(runner.merged({"airborne": true}), key), "", key + " avoids a jumping guard up close")
			runner["pos"] = eye + lane_dir * 9.0
			t.eq(options.call(runner, key), "wall" if key == "water+shadow" else "", key + " distinguishes a distant crossing")
			t.eq(options.call(runner.merged({"airborne": true}), key), "", key + " avoids a jumping guard far away")
			runner["pos"] = eye + lane_dir * 5.0
		if key == "psychic+earth":
			# The gaze wall only works on a runner who can see it.
			runner["pos"] = eye + lane_dir * 5.0
			t.eq(options.call(runner, key), "rune", "without a visible face, trap the path instead")
			runner["facing"] = atan2(-lane_dir.x, -lane_dir.z)
		if key in ["telekinesis+metal", "metal+telekinesis", "earth+psychic", "psychic+earth", "blades+psychic"]:
			# The default lane lies on the near/far boundary. Test both sides.
			runner["pos"] = eye + lane_dir * 5.0
			t.eq(options.call(runner, key), "wall", key + " blocks a close guarded runner")
			runner["pos"] = eye + lane_dir * 9.0
		t.eq(options.call(runner, key), ground_plays[key], key + " protects a patch of ground against a guarded runner")
		t.eq(options.call(runner.merged({"airborne": true}), key), "", key + " holds fire against a jumping guarded runner")
	# A drop comes down behind a front Ward, so a raised shield does not put these away (their own ranges and forms are asked below).
	var drops := ["gravity+shadow", "gravity+beasts", "gravity+illusion", "gravity+lightning", "gravity+light", "gravity+psychic"]
	for key: String in drops:
		t.check(options.call({"ward": true}, key) != "", key + " falls past a guarded runner's front shield")
	var early := func(foe: Dictionary) -> Array:
		return names.call(foe).filter(func(id): return not ground_plays.has(id) and id not in drops and id not in ["earth+fire", "water+earth", "ice+earth", "earth+air", "blades+ice", "ice+fire", "nature+ice"])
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


## A delayed view from a real duel. Replay that view at deliberate distances on
## either side of the overlapping near/far ranges and vary only observed fields.
func test_psychic_tactics_follow_the_last_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	if not t.check(sense != null, "the rival has a wide book"):
		await Kit.close(self, m)
		return
	var eyes: BotEyes = m.bot.eyes
	eyes.buffer.clear()
	eyes.reaction_s = 0.2
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var other := m.wizard(0)
	var axis := (other.f.torso.global_position - (me.pos as Vector3)).slide(UP).normalized()
	var yaw := atan2(-axis.x, -axis.z)
	aim_at(m, other.f.torso.global_position, 1)
	other.face_yaw = yaw
	t.check(eyes.see(m.court, m.inputs[1], 100.0).is_empty(), "the first sighting is still in flight")
	other.face_yaw = yaw + PI
	var seen: Dictionary = eyes.see(m.court, m.inputs[1], 100.25).get("foe", {})
	var away: Dictionary = eyes.see(m.court, m.inputs[1], 100.5).get("foe", {})
	if not t.check(seen.has("facing") and away.has("facing"), "both sightings include the visible face"):
		await Kit.close(self, m)
		return
	t.check(sense.now(me, seen).faces_me and not sense.now(me, away).faces_me, "the turn is known only after the reaction delay")
	var check_plays := func(label: String, foe: Dictionary, expected: Dictionary) -> void:
		var picks := {}
		for row: Dictionary in sense.reasons(me, foe):
			picks[row.pair] = row.form
		for key: String in expected:
			t.eq(picks.get(key, ""), expected[key], label + " / " + key)

	var runner := seen.merged({"pos": me.pos + axis * 5.0, "vel": -axis * 4.0, "airborne": false,
		"down": false, "drawing": false, "ward": false}, true)
	var close := runner.merged({"pos": me.pos + axis * 3.0}, true)
	var far := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var still := far.merged({"vel": Vector3.ZERO}, true)
	check_plays.call("a watcher running in", runner, {
		"air+psychic": "bolt", "psychic+air": "bolt", "ice+psychic": "wall", "psychic+ice": "",
		"telekinesis+psychic": "bolt", "psychic+telekinesis": "bolt", "blades+psychic": "bolt", "psychic+blades": "wall"})
	check_plays.call("a rush inside the ring", close, {
		"ice+psychic": "nova", "psychic+ice": "nova", "psychic+telekinesis": "nova", "psychic+blades": "nova"})
	check_plays.call("a long open lane", far, {
		"air+psychic": "beam", "psychic+air": "bolt", "ice+psychic": "", "psychic+ice": "bolt"})
	check_plays.call("planted feet", still, {
		"psychic+air": "beam", "ice+psychic": "bolt", "psychic+ice": "beam", "telekinesis+psychic": "beam",
		"psychic+telekinesis": "bolt", "blades+psychic": "bolt", "psychic+blades": "beam"})
	check_plays.call("a visible stroke", still.merged({"drawing": true}, true), {
		"psychic+telekinesis": "beam", "blades+psychic": "beam", "psychic+blades": "bolt"})
	check_plays.call("a jump defeats the rink", still.merged({"airborne": true}, true), {"ice+psychic": ""})
	check_plays.call("no running feet in flight", runner.merged({"airborne": true}, true), {
		"air+psychic": "", "psychic+air": "", "ice+psychic": "", "psychic+blades": ""})

	var shield := runner.merged({"ward": true}, true)
	check_plays.call("near Ward", shield, {
		"air+psychic": "wall", "psychic+air": "wall", "ice+psychic": "", "psychic+ice": "",
		"telekinesis+psychic": "rune", "psychic+telekinesis": "rune", "blades+psychic": "wall", "psychic+blades": "wall"})
	check_plays.call("far Ward", far.merged({"ward": true}, true), {
		"air+psychic": "", "psychic+air": "", "ice+psychic": "", "psychic+ice": "",
		"telekinesis+psychic": "rune", "psychic+telekinesis": "rune", "blades+psychic": "rune", "psychic+blades": "wall"})
	var hold := shield.merged({"vel": Vector3.ZERO}, true)
	check_plays.call("a stationary Ward", hold, {
		"air+psychic": "", "psychic+air": "", "ice+psychic": "", "psychic+ice": "",
		"telekinesis+psychic": "wall", "psychic+telekinesis": "wall", "blades+psychic": "raise", "psychic+blades": "rune"})
	var none := {"air+psychic": "", "psychic+air": "", "ice+psychic": "", "psychic+ice": "",
		"telekinesis+psychic": "", "psychic+telekinesis": "", "blades+psychic": "", "psychic+blades": ""}
	for target: Dictionary in [shield, hold, far.merged({"ward": true}, true)]:
		check_plays.call("airborne Ward", target.merged({"airborne": true}, true), none)

	var unseen := shield.duplicate()
	unseen.erase("facing")
	for target: Dictionary in [unseen, shield.merged({"facing": away.facing}, true)]:
		check_plays.call("no gaze through the wall", target, {
			"air+psychic": "", "psychic+air": "", "psychic+blades": "", "blades+psychic": "wall"})
		check_plays.call("no gaze at a standstill", target.merged({"vel": Vector3.ZERO}, true), {
			"psychic+telekinesis": "", "telekinesis+psychic": "wall"})
		check_plays.call("physical ice still catches an averted runner", target.merged({"ward": false}, true), {
			"air+psychic": "", "psychic+air": "", "ice+psychic": "wall", "psychic+ice": "", "psychic+blades": ""})

	# Both orders share a book. Check the final draw and the allowed endings,
	# including fallback to a wall when the close Nova is unavailable.
	var plain := {"symbols": ["triangle"], "ending": "bolt"}
	var draw := func(foe: Dictionary) -> Dictionary:
		for _attempt in 48:
			var choice := sense.attack(me, foe, BOOK.mirror_rink, plain)
			if choice != plain:
				return choice
		return plain
	var skater := close.merged({"facing": away.facing}, true)
	m.casters[1].forms_allowed = ["bolt", "wall", "nova"]
	var rink: Dictionary = draw.call(skater)
	t.eq(rink.symbols, BOOK.mirror_rink, "an averted charge calls for the physical ice first")
	t.eq(rink.ending, "nova", "the ring beats the wall at arm's length")
	var collar: Dictionary = draw.call(far)
	t.eq(collar.symbols, BOOK.stiff_neck, "a distant watching runner calls for the eye first")
	t.eq(collar.ending, "bolt", "send the collar down the open lane")
	m.casters[1].forms_allowed = ["wall"]
	t.eq(draw.call(skater).ending, "wall", "a smaller book can still stop the rush")
	t.eq(draw.call(skater.merged({"airborne": true}, true)), plain, "the ground trick cannot catch a jumper")
	t.eq(draw.call(skater.merged({"ward": true}, true)), plain, "neither ice order fires at a guarded skater")
	await Kit.close(self, m)


## Replay one visible lane through the same first-match resolver used by a
## wide-book duel. Unrelated spells may have their own reasons in this lane.
func _shadow_lane(m: DuelMatch, me: Dictionary) -> Dictionary:
	var axis := (m.wizard(0).f.torso.global_position - (me.pos as Vector3)).slide(UP).normalized()
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	var eyes := BotEyes.new(0.0)
	t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "even the quickest glance waits for the reader")
	var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
	if not t.check(seen.has("drawing") and seen.has("ward"), "the lane is visible to the bot"):
		return {}
	seen.merge({"pos": me.pos + axis * 5.0, "vel": -axis * 4.0, "airborne": false,
		"down": false, "drawing": false, "ward": false}, true)
	return seen


func _shadow_plays(sense: Sense, me: Dictionary, foe: Dictionary, label: String, expected: Dictionary, forms := []) -> Dictionary:
	var picks := {}
	for row: Dictionary in sense.reasons(me, foe, forms):
		if expected.has(row.pair):
			picks[row.pair] = row
	for key: String in expected:
		t.eq(picks.get(key, {}).get("form", ""), expected[key], label + " / " + key)
	return picks


## Use the actual world ray behind the reported body. No corner flag is
## supplied by the target, and a jump loses the ground opportunity.
func _shadow_corner(m: DuelMatch, me: Dictionary, runner: Dictionary) -> void:
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var block := StaticBody3D.new()
	block.collision_layer = VoxelPart.LAYER_WORLD
	block.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 1.9, 0.92)
	shape.shape = box
	block.add_child(shape)
	m.court.add_child(block)
	block.global_position = runner.pos + axis * 0.86
	await Kit.steps(self, 3)
	t.check(m.bot._pairs.now(me, runner).cornered, "real stone behind the runner")
	t.check(not m.bot._pairs.now(me, runner.merged({"airborne": true}, true)).cornered, "no corner tactic in the air")


func test_shadow_banks_and_stones_read_the_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the rival knows the shadow pairs"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 3.0}, true)
	var far := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var still := far.merged({"vel": Vector3.ZERO}, true)
	var leap := runner.merged({"airborne": true}, true)
	m.bot._seen["incoming"] = []
	_shadow_plays(sense, me, runner, "crossing the lane", {
		"fire+shadow": "wall", "shadow+fire": "wall", "water+shadow": "wall",
		"earth+shadow": "rune", "shadow+earth": "rune", "ice+shadow": "bolt"})
	_shadow_plays(sense, me, rush, "inside the short ring", {
		"fire+shadow": "nova", "shadow+fire": "wall", "water+shadow": "nova",
		"earth+shadow": "nova", "shadow+earth": "nova", "ice+shadow": "nova"})
	_shadow_plays(sense, me, rush.merged({"vel": Vector3.ZERO}, true), "a planted target in reach", {
		"fire+shadow": "nova", "shadow+fire": "burst", "earth+shadow": "", "shadow+earth": "burst"})
	_shadow_plays(sense, me, still, "distant planted target", {
		"fire+shadow": "bolt", "shadow+fire": "bolt", "water+shadow": "",
		"earth+shadow": "wall", "shadow+earth": "bolt", "ice+shadow": ""})
	_shadow_plays(sense, me, leap, "feet in the air", {
		"fire+shadow": "", "shadow+fire": "", "water+shadow": "",
		"earth+shadow": "", "shadow+earth": "", "ice+shadow": ""})
	var drawing := far.merged({"drawing": true}, true)
	var picks := _shadow_plays(sense, me, drawing, "a distant moving pen", {
		"fire+shadow": "bolt", "shadow+fire": "", "water+shadow": "bolt",
		"earth+shadow": "bolt", "shadow+earth": "rune", "ice+shadow": "bolt"})
	t.check(picks.get("water+shadow", {}).get("high", false), "ink aims high at the face")
	_shadow_plays(sense, me, drawing.merged({"airborne": true}, true), "a rising pen", {
		"water+shadow": "", "earth+shadow": "bolt", "shadow+earth": "", "ice+shadow": ""})
	_shadow_plays(sense, me, runner, "a restricted book still has ground cover", {
		"water+shadow": "nova", "ice+shadow": "nova"}, ["nova"])
	_shadow_plays(sense, me, rush, "bolt-only book", {"ice+shadow": "bolt"}, ["bolt"])

	# Only an incoming shot justifies a shell or spending a hidden stone.
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": axis * 9.0}]
	_shadow_plays(sense, me, rush, "receding shot", {"earth+shadow": "nova", "shadow+earth": "nova"})
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": -axis * 9.0}]
	_shadow_plays(sense, me, rush, "incoming shot", {"earth+shadow": "burst", "shadow+earth": "wall"})
	for target: Dictionary in [runner, rush, still, drawing, leap]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "Ward even under fire", {
			"fire+shadow": "", "shadow+fire": "", "earth+shadow": "", "shadow+earth": ""})
	m.bot._seen["incoming"] = []

	var busy := runner.merged({"drawing": true}, true)
	_shadow_plays(sense, me, busy, "dry floor", {"water+shadow": "bolt"})
	pairs_of(m).water_floor.lay((runner.pos as Vector3).slide(UP), 0.86, 2.0)
	t.check(sense.now(me, busy).wet, "a real pool reaches the hem")
	_shadow_plays(sense, me, busy, "wet floor", {"water+shadow": "wall"})
	_shadow_plays(sense, me, busy, "wet floor, bolts only", {"water+shadow": ""}, ["bolt"])
	for target: Dictionary in [drawing, runner, rush]:
		_shadow_plays(sense, me, target.merged({"flames": true}, true), "avoid soaking a burning foe", {"water+shadow": ""})
	var backed := runner.merged({"vel": Vector3.ZERO}, true)
	t.check(not sense.now(me, backed).cornered, "open behind the wizard")
	await _shadow_corner(m, me, runner)
	_shadow_plays(sense, me, backed, "stone at the exit", {
		"earth+shadow": "raise", "shadow+earth": "raise", "ice+shadow": "wall"})
	_shadow_plays(sense, me, backed.merged({"ward": true}, true), "guarded exit", {
		"earth+shadow": "", "shadow+earth": "", "ice+shadow": "wall"})
	_shadow_plays(sense, me, leap, "jumping past stone", {
		"earth+shadow": "", "shadow+earth": "", "ice+shadow": ""})
	await Kit.close(self, m)


func test_shadow_gusts_pins_and_blades_read_the_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the rival knows the shadow pairs"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.75}, true)
	var far := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var still := far.merged({"vel": Vector3.ZERO}, true)
	var leap := runner.merged({"airborne": true}, true)
	var drawing := runner.merged({"drawing": true}, true)
	var none := {"air+shadow": "", "shadow+air": "", "shadow+telekinesis": "",
		"telekinesis+shadow": "", "shadow+blades": "", "blades+shadow": ""}
	_shadow_plays(sense, me, runner, "a crossing lane", {
		"air+shadow": "wall", "shadow+air": "wall", "shadow+telekinesis": "wall",
		"telekinesis+shadow": "wall", "shadow+blades": "wall", "blades+shadow": "wall"})
	_shadow_plays(sense, me, rush, "a close pursuit", {
		"air+shadow": "burst", "shadow+air": "nova", "shadow+telekinesis": "nova",
		"telekinesis+shadow": "nova", "shadow+blades": "nova", "blades+shadow": "wall"})
	_shadow_plays(sense, me, rush.merged({"vel": Vector3.ZERO}, true), "a halt inside the ring", {
		"blades+shadow": "nova", "shadow+blades": "nova"})
	_shadow_plays(sense, me, far, "open running lane", {
		"air+shadow": "", "shadow+air": "", "shadow+telekinesis": "wall",
		"telekinesis+shadow": "bolt", "shadow+blades": "", "blades+shadow": "bolt"})
	_shadow_plays(sense, me, still, "a distant stationary sleeve", {
		"air+shadow": "", "shadow+air": "", "shadow+telekinesis": "",
		"telekinesis+shadow": "", "shadow+blades": "bolt", "blades+shadow": "bolt"})
	_shadow_plays(sense, me, leap, "an airborne crossing", none)
	_shadow_plays(sense, me, drawing, "a moving pen", {
		"air+shadow": "bolt", "shadow+air": "wall", "shadow+telekinesis": "bolt",
		"telekinesis+shadow": "wall", "shadow+blades": "wall", "blades+shadow": "wall"})
	_shadow_plays(sense, me, leap.merged({"drawing": true}, true), "a pen in flight", {
		"air+shadow": "bolt", "shadow+air": "", "shadow+telekinesis": "bolt", "telekinesis+shadow": ""})
	_shadow_plays(sense, me, rush, "a short lane with bolts only", {
		"telekinesis+shadow": "bolt", "shadow+telekinesis": ""}, ["bolt"])
	_shadow_plays(sense, me, rush, "the same lane with walls only", {
		"air+shadow": "wall", "shadow+air": "wall", "shadow+telekinesis": "wall",
		"telekinesis+shadow": "wall", "shadow+blades": "wall", "blades+shadow": "wall"}, ["wall"])
	for target: Dictionary in [runner, rush, far, still, drawing, leap]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "a raised Ward", none)

	# Both orders use the same two symbols. A running target with a free
	# hand invites the pin. A stationary drawing target invites the hood.
	m.casters[1].forms_allowed = ["bolt"]
	var plain := {"symbols": ["C"], "ending": "bolt"}
	var choose := func(foe: Dictionary) -> Array:
		for _attempt in 48:
			var choice := sense.attack(me, foe, BOOK.shadow_stake, plain)
			if choice != plain:
				return choice.symbols
		return plain.symbols
	t.eq(choose.call(runner), BOOK.shadow_stake, "pin the runner's shadow")
	t.eq(choose.call(still.merged({"drawing": true}, true)), BOOK.hood_down, "take the busy wizard's hood")
	t.eq(choose.call(drawing.merged({"ward": true}, true)), plain.symbols, "no pin or hood through a Ward")
	m.casters[1].forms_allowed = []

	# A real visible fire reaches the reader one reaction late. The gust
	# extinguishes a foe even at the wall, so the wall must respect it too.
	var f := m.wizard(0).f
	var eyes := BotEyes.new(0.2)
	aim_at(m, f.torso.global_position, 1)
	t.check(eyes.see(m.court, m.inputs[1], 20.0).is_empty(), "the initial glance is buffered")
	var clean := eyes.see(m.court, m.inputs[1], 20.24)
	var spot := Fire.add_spot(f.torso, "fire", 4.0, f.torso.global_position + Vector3.RIGHT * 0.14)
	if t.check(not spot.is_empty() and not clean.foe.is_empty(), "a visible enemy and a real flame"):
		t.check(eyes.see(m.court, m.inputs[1], 20.28).is_empty(), "the fire has not reached the reader yet")
		var lit := eyes.see(m.court, m.inputs[1], 20.5)
		t.check(not clean.foe.has("flames") and lit.foe.get("flames", false), "only the new sighting shows the fire")
		var old: Dictionary = clean.foe.merged(runner, true)
		var fresh: Dictionary = lit.foe.merged(runner, true)
		_shadow_plays(sense, me, old, "no knowledge of a new fire", {"shadow+air": "wall"})
		_shadow_plays(sense, me, fresh, "no cold wall on visible fire", {"shadow+air": "", "air+shadow": "wall"})
		_shadow_plays(sense, me, fresh.merged({"pos": rush.pos}, true), "no cold ring on visible fire", {"shadow+air": ""})
	var backed := runner.merged({"vel": Vector3.ZERO}, true)
	_shadow_plays(sense, me, backed, "room to escape", {"shadow+air": ""})
	await _shadow_corner(m, me, runner)
	_shadow_plays(sense, me, backed, "stone behind the rival", {"shadow+air": "bolt"})
	_shadow_plays(sense, me, backed.merged({"flames": true}, true), "no cold dart on visible fire", {"shadow+air": ""})
	_shadow_plays(sense, me, backed.merged({"ward": true}, true), "guarded corner", none)
	_shadow_plays(sense, me, leap, "a leap clears the exit", none)
	await Kit.close(self, m)


func test_summoners_read_the_lane_and_respect_a_visible_fire() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the rival knows the summoning orders"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.75}, true)
	var planted := rush.merged({"vel": Vector3.ZERO}, true)
	var far := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var still := far.merged({"vel": Vector3.ZERO}, true)
	var writing := runner.merged({"drawing": true}, true)
	var leap := runner.merged({"airborne": true}, true)
	var none := {"fire+necromancy": "", "necromancy+fire": "", "water+necromancy": "",
		"necromancy+water": "", "air+necromancy": "", "necromancy+air": ""}
	_shadow_plays(sense, me, runner, "a crossing", {
		"fire+necromancy": "wall", "necromancy+fire": "wall", "water+necromancy": "wall",
		"necromancy+water": "rune", "air+necromancy": "bolt", "necromancy+air": "wall"})
	_shadow_plays(sense, me, rush, "a close charge", {
		"fire+necromancy": "wall", "necromancy+fire": "nova", "water+necromancy": "nova",
		"necromancy+water": "rune", "air+necromancy": "nova", "necromancy+air": "burst"})
	_shadow_plays(sense, me, planted, "a halt within reach", {
		"fire+necromancy": "nova", "necromancy+fire": "nova", "water+necromancy": "nova",
		"necromancy+water": "nova", "air+necromancy": "nova", "necromancy+air": "burst"})
	_shadow_plays(sense, me, far, "a long sprint", {
		"fire+necromancy": "", "necromancy+fire": "bolt", "water+necromancy": "",
		"necromancy+water": "rune", "air+necromancy": "bolt", "necromancy+air": "bolt"})
	_shadow_plays(sense, me, still, "a distant pause", {
		"fire+necromancy": "", "necromancy+fire": "", "water+necromancy": "bolt",
		"necromancy+water": "bolt", "air+necromancy": "", "necromancy+air": "bolt"})
	_shadow_plays(sense, me, writing, "a visible moving pen", {
		"fire+necromancy": "bolt", "necromancy+fire": "wall", "air+necromancy": "wall", "necromancy+air": "wall"})
	_shadow_plays(sense, me, leap, "a leap over the crossing", none)
	_shadow_plays(sense, me, leap.merged({"drawing": true}, true), "a pen in flight", {
		"fire+necromancy": "bolt", "necromancy+fire": "", "air+necromancy": "", "necromancy+air": ""})
	_shadow_plays(sense, me, rush.merged({"airborne": true}, true), "a jump escapes the ankle traps", {
		"necromancy+fire": "", "water+necromancy": "", "necromancy+water": "", "necromancy+air": ""})
	_shadow_plays(sense, me, rush, "a restricted bolt book", {
		"fire+necromancy": "", "necromancy+fire": "bolt", "air+necromancy": "bolt"}, ["bolt"])
	_shadow_plays(sense, me, rush, "a restricted wall book", {
		"fire+necromancy": "wall", "necromancy+fire": "wall", "water+necromancy": "wall",
		"necromancy+water": "", "air+necromancy": "", "necromancy+air": "wall"}, ["wall"])
	for target: Dictionary in [runner, far, still, writing, leap]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "a raised Ward", none)
	# Undertide opens a pool and raises its water body even if the initial
	# splash is caught. Keelbone needs its contact to begin the dunk.
	var sheltered := rush.merged({"ward": true}, true)
	_shadow_plays(sense, me, sheltered, "a guarded rush", none.merged({"water+necromancy": "nova"}, true))
	_shadow_plays(sense, me, sheltered.merged({"airborne": true}, true), "an airborne Ward", none)
	_shadow_plays(sense, me, sheltered.merged({"flames": true}, true), "a burning guarded pursuer", none)
	for target: Dictionary in [runner, rush, planted, still]:
		_shadow_plays(sense, me, target.merged({"flames": true}, true), "avoid dousing the rival", {
			"water+necromancy": "", "necromancy+water": ""})

	# Both orders share a book. Check the actual plan after the form filter.
	var plain := {"symbols": ["wave"], "ending": "bolt"}
	var plan := func(foe: Dictionary) -> Dictionary:
		for _attempt in 48:
			var pick := sense.attack(me, foe, BOOK.undertide, plain)
			if pick != plain:
				return pick
		return plain
	m.casters[1].forms_allowed = ["rune", "nova"]
	var grave: Dictionary = plan.call(runner)
	t.eq(grave.symbols, BOOK.keelbone, "a running lane selects the flooded grave")
	t.eq(grave.ending, "rune", "the grave is laid at the crossing")
	var pool: Dictionary = plan.call(sheltered)
	t.eq(pool.symbols, BOOK.undertide, "a nearby Ward leaves the water body")
	t.eq(pool.ending, "nova", "the summon starts at the caster's feet")
	t.eq(plan.call(sheltered.merged({"airborne": true}, true)), plain, "a jumping Ward leaves no water order")
	await Kit.close(self, m)


func test_cold_bones_and_blades_follow_the_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the rival knows the cold bones"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.75}, true)
	var planted := rush.merged({"vel": Vector3.ZERO}, true)
	var far := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var still := far.merged({"vel": Vector3.ZERO}, true)
	var writing := runner.merged({"drawing": true}, true)
	var leap := runner.merged({"airborne": true}, true)
	var none := {"ice+necromancy": "", "necromancy+ice": "", "telekinesis+necromancy": "",
		"necromancy+telekinesis": "", "necromancy+blades": "", "blades+necromancy": ""}
	_shadow_plays(sense, me, runner, "an open crossing", {
		"ice+necromancy": "wall", "necromancy+ice": "wall", "telekinesis+necromancy": "wall",
		"necromancy+telekinesis": "rune", "necromancy+blades": "wall", "blades+necromancy": "wall"})
	# (Frozen Dead answers a rush with its ring: his own likeness in front of him; a book of walls alone still gives the row.)
	_shadow_plays(sense, me, rush, "a close charge", {
		"ice+necromancy": "nova", "necromancy+ice": "nova", "telekinesis+necromancy": "nova",
		"necromancy+telekinesis": "rune", "necromancy+blades": "nova", "blades+necromancy": "wall"})
	_shadow_plays(sense, me, planted, "a planted rival inside the ring", {
		"ice+necromancy": "nova", "necromancy+ice": "nova", "telekinesis+necromancy": "nova",
		"necromancy+telekinesis": "nova", "necromancy+blades": "nova", "blades+necromancy": "nova"})
	_shadow_plays(sense, me, far, "a distant runner", {
		"ice+necromancy": "", "necromancy+ice": "bolt", "telekinesis+necromancy": "",
		"necromancy+telekinesis": "rune", "necromancy+blades": "bolt", "blades+necromancy": "bolt"})
	var long_shot := _shadow_plays(sense, me, still, "a still distant rival", {
		"ice+necromancy": "", "necromancy+ice": "", "telekinesis+necromancy": "bolt",
		"necromancy+telekinesis": "", "necromancy+blades": "bolt", "blades+necromancy": "bolt"})
	t.check(not long_shot.get("blades+necromancy", {}).get("arm", false), "no arm preference without a visible pen")
	var pen := _shadow_plays(sense, me, writing, "a moving pen", {
		"ice+necromancy": "bolt", "necromancy+ice": "wall", "telekinesis+necromancy": "wall",
		"necromancy+telekinesis": "rune", "necromancy+blades": "wall", "blades+necromancy": "bolt"})
	t.check(pen.get("blades+necromancy", {}).get("arm", false), "numb the drawing arm while it is exposed")
	_shadow_plays(sense, me, leap, "a leap clears the lane", none)
	_shadow_plays(sense, me, rush.merged({"airborne": true}, true), "no grounded pin on a rising foe", {
		"telekinesis+necromancy": "", "necromancy+ice": ""})
	_shadow_plays(sense, me, rush, "a restricted bolt book", {
		"ice+necromancy": "", "necromancy+ice": "bolt", "telekinesis+necromancy": ""}, ["bolt"])
	_shadow_plays(sense, me, rush, "a restricted wall book", {
		"ice+necromancy": "wall", "necromancy+ice": "wall", "telekinesis+necromancy": "wall",
		"necromancy+telekinesis": "", "necromancy+blades": "wall", "blades+necromancy": "wall"}, ["wall"])
	for target: Dictionary in [runner, rush, planted, far, still, writing, leap]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "no direct hit into a Ward", none)

	# A wound in the old view is an opportunity, never proof of a sever.
	# Restore the live torso before the sighting reaches the bot.
	var torso := m.wizard(0).f.torso
	var old_flow := torso.bleed
	var eyes := BotEyes.new(0.2)
	torso.bleed = 1.2
	t.check(eyes.see(m.court, m.inputs[1], 30.0).is_empty(), "the wound has not reached the reader yet")
	torso.bleed = old_flow
	var seen: Dictionary = eyes.see(m.court, m.inputs[1], 30.25).get("foe", {})
	var clean: Dictionary = eyes.see(m.court, m.inputs[1], 30.5).get("foe", {})
	if t.check(seen.get("open_cut", false) and not clean.is_empty() and not clean.get("open_cut", false), "only the earlier view contains a drip"):
		var pause := {"pos": runner.pos, "vel": Vector3.ZERO, "airborne": false, "ward": false, "drawing": false}
		var marked := seen.merged(pause, true)
		_shadow_plays(sense, me, marked, "a visible wound at rest", {"necromancy+blades": "raise", "blades+necromancy": ""})
		_shadow_plays(sense, me, clean.merged(pause, true), "the drip is gone", {"necromancy+blades": ""})
		_shadow_plays(sense, me, marked.merged({"airborne": true}, true), "no ground blade in the air", {"necromancy+blades": ""})
		_shadow_plays(sense, me, marked.merged({"ward": true}, true), "guarded wound", none)
		m.casters[1].forms_allowed = ["raise", "bolt"]
		var plain := {"symbols": ["barb"], "ending": "bolt"}
		var plan := func(foe: Dictionary) -> Dictionary:
			for _attempt in 48:
				var pick := sense.attack(me, foe, BOOK.bone_carrier, plain)
				if pick != plain:
					return pick
			return plain
		var hunter: Dictionary = plan.call(marked)
		t.eq(hunter.symbols, BOOK.bone_carrier, "the hunter starts with bone")
		t.eq(hunter.ending, "raise", "give the hunter room to rise")
		var hook: Dictionary = plan.call(writing)
		t.eq(hook.symbols, BOOK.dead_cut, "the grey hook starts with the blade")
		t.check(hook.ending == "bolt" and hook.get("arm", false), "the observed arm survives the final plan")
		m.casters[1].forms_allowed = []
	var backed := runner.merged({"vel": Vector3.ZERO}, true)
	_shadow_plays(sense, me, backed, "no cover for the throw", {"necromancy+telekinesis": ""})
	await _shadow_corner(m, me, runner)
	_shadow_plays(sense, me, backed, "a wall to wrestle against", {
		"necromancy+telekinesis": "bolt", "telekinesis+necromancy": ""})
	_shadow_plays(sense, me, backed.merged({"ward": true}, true), "a guarded corner", none)
	_shadow_plays(sense, me, leap, "no wrestling a jumping target into the wall", none)
	await Kit.close(self, m)


func test_life_pairs_treat_the_wound_on_the_correct_side() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "an open view of the lane"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.8}, true)
	var still := runner.merged({"pos": me.pos + axis * 9.0, "vel": Vector3.ZERO}, true)
	var writing := runner.merged({"drawing": true, "vel": Vector3.ZERO}, true)
	var cut := runner.merged({"open_cut": true}, true)
	var none := {"fire+life": "", "life+fire": "", "water+life": "",
		"life+water": "", "earth+life": "", "life+earth": ""}
	_shadow_plays(sense, me, runner, "plant obstacles across a running lane", {
		"fire+life": "wall", "life+fire": "wall", "water+life": "wall",
		"life+water": "", "earth+life": "bolt", "life+earth": "wall"})
	_shadow_plays(sense, me, rush, "a close charge", {
		"fire+life": "nova", "life+fire": "nova", "water+life": "wall",
		"life+water": "burst", "earth+life": "nova", "life+earth": "burst"})
	var close_boot := rush.merged({"vel": Vector3.ZERO}, true)
	_shadow_plays(sense, me, close_boot, "wash a nearby standing target", {"water+life": "burst"})
	_shadow_plays(sense, me, close_boot.merged({"airborne": true}, true), "no wet roots in the air", {"water+life": ""})
	_shadow_plays(sense, me, close_boot.merged({"ward": true}, true), "no splash into a Ward", {"water+life": ""})
	_shadow_plays(sense, me, still, "a stationary mark beyond the hedge", {
		"fire+life": "bolt", "life+fire": "bolt", "water+life": "bolt",
		"life+water": "bolt", "earth+life": "", "life+earth": "bolt"})
	_shadow_plays(sense, me, cut, "never seal a visible enemy wound", {
		"fire+life": "", "life+fire": "wall", "life+water": ""})
	_shadow_plays(sense, me, writing, "a grounded caster leaves ankles exposed", {
		"earth+life": "beam", "life+earth": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "a leap leaves the lane empty", none)
	for rival: Dictionary in [runner, rush, still, writing]:
		_shadow_plays(sense, me, rival.merged({"ward": true}, true), "hold direct attacks for a Ward", none)
	var chest := m.wizard(1).f.torso
	var old := chest.bleed
	chest.bleed = 1.2
	_shadow_plays(sense, me, cut, "own bleeding takes priority over a counterattack", {
		"fire+life": "imbue", "life+water": "nova"})
	_shadow_plays(sense, me, cut, "a disabled coat cannot be selected", {"fire+life": ""}, ["wall", "bolt"])
	chest.bleed = old
	_shadow_plays(sense, me, cut, "a closed wound needs neither remedy", {"fire+life": "", "life+water": ""})

	# The same two symbols and permitted forms must allow either order.
	var plain := {"symbols": ["square"], "ending": "burst"}
	m.casters[1].forms_allowed = ["bolt", "wall", "beam"]
	var decide := func(foe: Dictionary, hand: Array) -> Dictionary:
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				return pick
		return plain
	var snare: Dictionary = decide.call(runner.merged({"pos": me.pos + axis * 9.0}, true), BOOK.ball_chain)
	t.eq(snare.symbols, BOOK.ball_chain, "throw a weight after the distant runner")
	t.eq(snare.ending, "bolt", "lead with stone")
	var split: Dictionary = decide.call(still, BOOK.ball_chain)
	t.eq(split.symbols, BOOK.root_wedge, "give roots time to split a stationary support")
	t.eq(split.ending, "bolt", "lead with life")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_living_air_frost_and_blades_read_the_approach() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the life order can see the lane"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.75}, true)
	var walking := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var stopped := walking.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var writing := runner.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var none := {"air+life": "", "life+air": "", "ice+life": "", "life+ice": "",
		"blades+life": "", "life+blades": ""}
	_shadow_plays(sense, me, runner, "a runner outside the short arc", {
		"air+life": "wall", "life+air": "wall", "ice+life": "wall", "life+ice": "",
		"blades+life": "bolt", "life+blades": "bolt"})
	_shadow_plays(sense, me, rush, "a close rush", {
		"air+life": "nova", "life+air": "nova", "ice+life": "wall", "life+ice": "burst",
		"blades+life": "nova", "life+blades": "burst"})
	_shadow_plays(sense, me, writing, "the nearer wand is occupied", {
		"air+life": "bolt", "life+air": "", "ice+life": "", "life+ice": "wall",
		"blades+life": "beam", "life+blades": "wall"})
	_shadow_plays(sense, me, stopped, "a distant drawing hand", {
		"air+life": "", "life+air": "bolt", "ice+life": "bolt", "life+ice": "",
		"blades+life": "", "life+blades": ""})
	_shadow_plays(sense, me, walking, "a distant moving ankle", {
		"ice+life": "", "life+ice": "bolt", "blades+life": "bolt", "life+blades": "bolt"})
	for target: Dictionary in [runner, rush, walking, writing, stopped]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "no exposed target", none)
		_shadow_plays(sense, me, target.merged({"flames": true}, true), "keep a fan off a burning rival", {"life+air": ""})
		_shadow_plays(sense, me, target.merged({"airborne": true}, true), "nothing to tether to the floor", {
			"blades+life": "", "life+blades": ""})
	var chest := m.wizard(1).f.torso
	var old := chest.bleed
	chest.bleed = 1.1
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": axis * 9.0}]
	_shadow_plays(sense, me, runner, "heal a cut while the shot recedes", {
		"air+life": "imbue", "ice+life": ""}, ["imbue"])
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": -axis * 9.0}]
	_shadow_plays(sense, me, runner, "a real cut and approaching shot justify shelter", {
		"air+life": "imbue", "ice+life": "imbue"})
	chest.bleed = old
	_shadow_plays(sense, me, runner, "a projectile alone does not justify either coat", {
		"air+life": "", "ice+life": ""}, ["imbue"])
	m.bot._seen["incoming"] = []
	var plain := {"symbols": ["triangle"], "ending": "bolt"}
	m.casters[1].forms_allowed = ["bolt"]
	var decide := func(foe: Dictionary) -> Dictionary:
		for _attempt in 48:
			var pick := sense.attack(me, foe, BOOK.rime_hoop, plain)
			if pick != plain:
				return pick
		return plain
	t.eq(decide.call(stopped).symbols, BOOK.frost_cocoon, "the farther hand is drawing")
	t.eq(decide.call(walking).symbols, BOOK.rime_hoop, "the farther ankle is running")
	t.eq(decide.call(rush), plain, "do not invent a close Bolt when the book lacks Burst")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_the_open_wound_and_the_cost_of_a_blood_subject() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the duel has a clear lane"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var cut := runner.merged({"open_cut": true}, true)
	var rush := cut.merged({"pos": me.pos + axis * 2.8}, true)
	var far := cut.merged({"pos": me.pos + axis * 9.0, "vel": Vector3.ZERO}, true)
	var writing := cut.merged({"drawing": true, "vel": Vector3.ZERO}, true)
	var none := {"fire+blood": "", "blood+fire": "", "air+blood": "", "blood+air": "",
		"ice+blood": "", "blood+ice": ""}
	_shadow_plays(sense, me, cut, "a wounded runner is crossing the mid lane", {
		"fire+blood": "wall", "blood+fire": "wall", "blood+ice": "bolt"})
	_shadow_plays(sense, me, rush.merged({"open_cut": false}, true), "wind can lift the near scab", {
		"air+blood": "nova", "fire+blood": "", "ice+blood": ""})
	_shadow_plays(sense, me, rush, "the bleeding runner is close", {
		"fire+blood": "nova", "blood+fire": "nova", "air+blood": "wall",
		"blood+air": "burst", "ice+blood": "burst", "blood+ice": "burst"})
	_shadow_plays(sense, me, far, "a distant wound", {
		"fire+blood": "bolt", "blood+fire": "bolt", "air+blood": "",
		"blood+air": "bolt", "ice+blood": "bolt", "blood+ice": ""})
	_shadow_plays(sense, me, writing, "a nearby caster stops to draw", {
		"fire+blood": "beam", "blood+fire": "beam", "air+blood": "",
		"blood+air": "wall", "ice+blood": "beam", "blood+ice": "wall"})
	_shadow_plays(sense, me, far.merged({"open_cut": false, "drawing": true}, true),
		"no open wound to steam or freeze", {"fire+blood": "", "air+blood": "bolt", "ice+blood": ""})
	for target: Dictionary in [rush, far, writing, cut]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "respect a raised Ward", none)
	var owner := m.wizard(1).f
	var old := owner.blood
	owner.blood = float(Tuning.value("pairs.blood_bot").reserve) - 1.0
	for target: Dictionary in [rush, far, writing, cut]:
		_shadow_plays(sense, me, target, "too little blood to lead with it",
			{"blood+fire": "", "blood+air": "", "blood+ice": ""})
	_shadow_plays(sense, me, far, "a payload still costs mana", {"fire+blood": "bolt", "ice+blood": "bolt"})
	owner.blood = old
	await Kit.close(self, m)


func test_blood_orders_use_their_own_cut_and_the_rivals_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the rival and the lane can be seen"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	var cut := runner.merged({"open_cut": true}, true)
	var rush := cut.merged({"pos": me.pos + axis * 2.8}, true)
	var far := cut.merged({"pos": me.pos + axis * 9.0, "vel": Vector3.ZERO, "drawing": true}, true)
	var writing := cut.merged({"drawing": true, "vel": Vector3.ZERO}, true)
	var none := {"telekinesis+blood": "", "blood+telekinesis": "", "blades+blood": "",
		"blood+blades": "", "water+blood": "", "earth+blood": ""}
	_shadow_plays(sense, me, cut, "an injured runner crosses the central lane", {
		"telekinesis+blood": "wall", "blood+telekinesis": "wall", "blades+blood": "wall"})
	_shadow_plays(sense, me, rush, "answer a wounded runner up close", {
		"telekinesis+blood": "nova", "blood+telekinesis": "nova", "blades+blood": "nova",
		"blood+blades": "nova", "water+blood": "burst", "earth+blood": "burst"})
	_shadow_plays(sense, me, far, "stationary caster beyond the wall", {
		"telekinesis+blood": "bolt", "blood+telekinesis": "bolt", "blades+blood": "bolt",
		"blood+blades": "bolt", "water+blood": "bolt", "earth+blood": ""})
	_shadow_plays(sense, me, writing, "writing inside the lane", {
		"telekinesis+blood": "beam", "blood+telekinesis": "beam", "blades+blood": "",
		"blood+blades": "beam", "water+blood": "beam", "earth+blood": "wall"})
	_shadow_plays(sense, me, runner, "a closed wound offers no blood to take", {
		"telekinesis+blood": "", "water+blood": "", "earth+blood": "bolt"})
	for target: Dictionary in [rush, far, writing, cut]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "never spend into a Ward", none)
	var self_f := m.wizard(1).f
	var chest := self_f.torso
	var old := chest.bleed
	chest.bleed = 0.1
	_shadow_plays(sense, me, far, "tie off our own small cut", {"blood+telekinesis": "imbue"})
	chest.bleed = old
	var reserve := self_f.blood
	self_f.blood = float(Tuning.value("pairs.blood_bot").reserve) - 1.0
	for target: Dictionary in [rush, far, writing, cut]:
		_shadow_plays(sense, me, target, "save a depleted arm", {
			"blood+telekinesis": "", "blood+blades": ""})
	self_f.blood = reserve
	await Kit.close(self, m)


func test_force_with_fire_water_and_ice_reads_the_ground_and_the_pen() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "wait for a sighting in an open lane"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var close := runner.merged({"pos": me.pos + axis * 2.71}, true)
	var stop := runner.merged({"vel": Vector3.ZERO}, true)
	var drawing := stop.merged({"drawing": true}, true)
	var distant := drawing.merged({"pos": me.pos + axis * 8.17}, true)
	var none := {"fire+arcane": "", "arcane+fire": "", "water+arcane": "",
		"arcane+water": "", "ice+arcane": "", "arcane+ice": ""}
	_shadow_plays(sense, me, close, "rush inside the lane", {
		"fire+arcane": "nova", "arcane+fire": "nova", "water+arcane": "nova",
		"arcane+water": "burst", "ice+arcane": "burst", "arcane+ice": "nova"})
	_shadow_plays(sense, me, runner, "a moving target and an open floor", {
		"fire+arcane": "wall", "arcane+fire": "wall", "water+arcane": "",
		"arcane+water": "wall", "ice+arcane": "", "arcane+ice": "bolt"})
	_shadow_plays(sense, me, drawing, "a steady visible pen in range", {
		"fire+arcane": "beam", "arcane+fire": "beam", "water+arcane": "beam",
		"arcane+water": "", "ice+arcane": "beam", "arcane+ice": "beam"})
	_shadow_plays(sense, me, distant, "a distant drawing", {
		"fire+arcane": "bolt", "arcane+fire": "bolt", "water+arcane": "bolt",
		"arcane+water": "bolt", "arcane+ice": ""})
	_shadow_plays(sense, me, distant.merged({"drawing": false}, true), "the pen was put away", {"water+arcane": ""})
	_shadow_plays(sense, me, runner, "no wall in a beam-only book", none, ["beam"])
	_shadow_plays(sense, me, close, "no close-only option in a wall book", {
		"fire+arcane": "wall", "arcane+fire": "wall", "arcane+water": "wall",
		"water+arcane": "", "ice+arcane": "", "arcane+ice": ""}, ["wall"])
	for target: Dictionary in [close, runner, drawing, distant]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "do not waste either order on Ward", none)
	_shadow_plays(sense, me, close.merged({"airborne": true}, true), "a leap clears the floor", {
		"fire+arcane": "", "arcane+fire": "", "water+arcane": "",
		"arcane+water": "", "ice+arcane": "burst", "arcane+ice": "nova"})
	await _shadow_corner(m, me, runner)
	_shadow_plays(sense, me, stop, "the stone closes an otherwise open exit", {"ice+arcane": "bolt", "arcane+ice": ""})
	pairs_of(m).water_floor.lay((runner.pos as Vector3).slide(UP), 0.92, 2.0)
	t.check(sense.now(me, runner).wet, "the exposed lane now contains a real pool")
	_shadow_plays(sense, me, drawing, "a wet hem rules out the two fire openings", {
		"fire+arcane": "", "arcane+fire": "", "water+arcane": "beam", "ice+arcane": "beam"})
	await Kit.close(self, m)


func test_force_with_stone_air_and_hands_commits_only_to_an_open_route() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "delayed view from the opposite seat"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.72}, true)
	var close := rush.merged({"drawing": true}, true)
	var still := runner.merged({"vel": Vector3.ZERO}, true)
	var pen := still.merged({"drawing": true}, true)
	var crossing := runner.merged({"pos": me.pos + axis * 8.28}, true)
	var long_pen := crossing.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var none := {"earth+arcane": "", "arcane+earth": "", "air+arcane": "",
		"arcane+air": "", "telekinesis+arcane": "", "arcane+telekinesis": ""}
	_shadow_plays(sense, me, rush, "a close rush with no pen", {
		"earth+arcane": "nova", "arcane+earth": "nova", "air+arcane": "nova",
		"arcane+air": "", "telekinesis+arcane": "nova", "arcane+telekinesis": "burst"})
	_shadow_plays(sense, me, close, "the close caster starts drawing", {
		"earth+arcane": "burst", "arcane+earth": "nova", "arcane+air": "burst"})
	_shadow_plays(sense, me, runner, "a runner halfway across the lane", {
		"earth+arcane": "wall", "arcane+earth": "wall", "air+arcane": "burst",
		"arcane+air": "", "telekinesis+arcane": "", "arcane+telekinesis": ""})
	_shadow_plays(sense, me, pen, "a near pen holds still", {
		"earth+arcane": "beam", "arcane+earth": "beam", "air+arcane": "",
		"arcane+air": "beam", "telekinesis+arcane": "beam", "arcane+telekinesis": "beam"})
	_shadow_plays(sense, me, crossing, "bracket a long crossing", {
		"earth+arcane": "bolt", "arcane+earth": "burst", "air+arcane": "bolt",
		"arcane+air": "", "telekinesis+arcane": "bolt", "arcane+telekinesis": ""})
	_shadow_plays(sense, me, long_pen, "take the distant opening", {
		"earth+arcane": "bolt", "arcane+earth": "bolt", "air+arcane": "bolt",
		"arcane+air": "bolt", "telekinesis+arcane": "bolt", "arcane+telekinesis": "bolt"})
	_shadow_plays(sense, me, crossing, "fan unavailable, take a single clean shot", {"arcane+earth": "bolt"}, ["bolt"])
	_shadow_plays(sense, me, pen, "a hand can still interrupt with a bolt", {
		"telekinesis+arcane": "", "arcane+telekinesis": "bolt"}, ["bolt"])
	_shadow_plays(sense, me, still, "the pen drops and both hands lose the opening", {
		"telekinesis+arcane": "", "arcane+telekinesis": ""})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "nothing to roll or push against", none)
	for target: Dictionary in [rush, close, runner, pen, crossing, long_pen]:
		_shadow_plays(sense, me, target.merged({"ward": true}, true), "keep the opening in reserve against Ward", none)
		_shadow_plays(sense, me, target, "a trap-only book has no active shot", none, ["rune"])
	await Kit.close(self, m)


func test_cut_and_time_orders_choose_the_open_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "a visible opponent in a clear lane"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var pen := runner.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var far_pen := pen.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := far_pen.merged({"vel": axis * 4.2}, true)
	var idle := far_pen.merged({"drawing": false}, true)
	var none := {"blades+arcane": "", "arcane+blades": "", "fire+time": "",
		"time+fire": "", "water+time": "", "time+water": ""}
	_shadow_plays(sense, me, rush, "meet a charge before it passes", {
		"blades+arcane": "nova", "arcane+blades": "burst", "fire+time": "nova",
		"time+fire": "nova", "water+time": "nova", "time+water": "burst"})
	_shadow_plays(sense, me, runner, "lead the run or block the lane", {
		"blades+arcane": "wall", "arcane+blades": "", "fire+time": "wall",
		"time+fire": "wall", "water+time": "bolt", "time+water": "bolt"})
	_shadow_plays(sense, me, pen, "a still drawing hand nearby", {
		"blades+arcane": "", "arcane+blades": "beam", "fire+time": "beam",
		"time+fire": "beam", "water+time": "beam", "time+water": "beam"})
	_shadow_plays(sense, me, far_pen, "a raised sleeve beyond the near lane", {
		"blades+arcane": "bolt", "arcane+blades": "bolt", "fire+time": "bolt",
		"time+fire": "bolt", "water+time": "", "time+water": "bolt"})
	_shadow_plays(sense, me, idle, "an idle hand still wears fastenings", {
		"blades+arcane": "", "arcane+blades": "bolt"})
	_shadow_plays(sense, me, escape, "follow the moving pen or lead with a splash", {
		"blades+arcane": "bolt", "arcane+blades": "", "water+time": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "lost footing", none)
	for rival: Dictionary in [rush, runner, pen, far_pen, escape, idle]:
		_shadow_plays(sense, me, rival.merged({"ward": true}, true), "guarded rival", none)
		_shadow_plays(sense, me, rival, "no invented ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "use the available ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.unlace, escape, "bolt").symbols, BOOK.pure_edge, "a moving distant pen calls for edge first")
	t.eq(decide.call(BOOK.pure_edge, idle, "bolt").symbols, BOOK.unlace, "a still idle hand reverses that order")
	t.eq(decide.call(BOOK.salt_crust, rush, "nova").symbols, BOOK.time_crown, "returning water in a circle")
	t.eq(decide.call(BOOK.time_crown, rush, "burst").symbols, BOOK.salt_crust, "a fan of salt instead")
	pairs_of(m).water_floor.lay((runner.pos as Vector3).slide(UP), 0.92, 2.0)
	t.check(sense.now(me, runner).wet, "a real wet patch lies in the observed lane")
	_shadow_plays(sense, me, runner, "no dry ash to rekindle", {"fire+time": "", "time+fire": "wall"})
	_shadow_plays(sense, me, pen, "heat can still dry the ground", {"fire+time": "", "time+fire": "beam"})
	t.eq(decide.call(BOOK.rekindle, runner, "wall").symbols, BOOK.kiln, "open the oven on the wet run")
	t.eq(decide.call(BOOK.kiln, runner.merged({"ward": true}, true), "wall"), plain, "save the pair when both orders lose")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_time_with_earth_air_ice_and_hands_reads_the_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "an open lane in the delayed view"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var pen := runner.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var writing := pen.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := writing.merged({"vel": axis * 4.2}, true)
	var idle := writing.merged({"drawing":false}, true)
	var none := {"earth+time": "", "time+earth": "", "air+time": "", "time+air": "",
		"ice+time": "", "time+ice": "", "telekinesis+time": "", "time+telekinesis": ""}
	_shadow_plays(sense, me, rush, "meet the charge before it closes", {
		"earth+time": "burst", "time+earth": "nova", "air+time": "nova", "time+air": "nova",
		"ice+time": "burst", "time+ice": "nova", "telekinesis+time": "burst", "time+telekinesis": "nova"})
	_shadow_plays(sense, me, runner, "lead a runner or put a barrier ahead", {
		"earth+time": "", "time+earth": "wall", "air+time": "burst", "time+air": "",
		"ice+time": "bolt", "time+ice": "", "telekinesis+time": "wall", "time+telekinesis": ""})
	_shadow_plays(sense, me, pen, "steady hand nearby", {
		"earth+time": "beam", "time+earth": "", "air+time": "", "time+air": "beam",
		"ice+time": "beam", "time+ice": "beam", "telekinesis+time": "", "time+telekinesis": "beam"})
	_shadow_plays(sense, me, writing, "a distant glyph", {
		"earth+time": "bolt", "time+earth": "bolt", "air+time": "beam", "time+air": "bolt",
		"ice+time": "", "time+ice": "", "telekinesis+time": "bolt", "time+telekinesis": "bolt"})
	_shadow_plays(sense, me, escape, "a moving glyph", {
		"earth+time": "bolt", "time+earth": "bolt", "air+time": "", "time+air": "bolt",
		"ice+time": "bolt", "time+ice": "", "telekinesis+time": "", "time+telekinesis": "bolt"})
	_shadow_plays(sense, me, idle, "idle and dry", {
		"air+time": "beam", "time+air": "", "time+ice": "", "telekinesis+time": "bolt", "time+telekinesis": ""})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "the runner left the ground", none)
	for scene: Dictionary in [rush, runner, pen, writing, escape, idle]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "respect the raised Ward", none)
		_shadow_plays(sense, me, scene, "no unsupported ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to an available ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.hanging_rubble, rush, "burst").symbols, BOOK.keystone_return, "throw the returning stone first")
	t.eq(decide.call(BOOK.keystone_return, runner, "wall").symbols, BOOK.hanging_rubble, "leave rubble in the lane")
	t.eq(decide.call(BOOK.supercool, runner, "bolt").symbols, BOOK.frost_seed, "lead the dry runner")
	t.eq(decide.call(BOOK.stone_hands, idle, "bolt").symbols, BOOK.boomerang, "an idle target offers the return path")
	t.eq(decide.call(BOOK.boomerang, escape, "bolt").symbols, BOOK.stone_hands, "reverse the hand for a moving glyph")
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": axis * 9.0}]
	_shadow_plays(sense, me, pen, "outgoing shot offers no catch", {"time+air": "beam", "time+telekinesis": "beam"})
	m.bot._seen["incoming"] = [{"pos": me.pos + axis, "vel": -axis * 9.0}]
	_shadow_plays(sense, me, pen, "intercept before aiming at the pen", {"time+air": "wall", "time+telekinesis": "wall"})
	_shadow_plays(sense, me, pen.merged({"ward": true}, true), "no catch against a Ward", none)
	t.eq(decide.call(BOOK.weathering, pen, "wall").symbols, BOOK.held_breath, "arrest a real approach in the sighting")
	m.bot._seen["incoming"] = []
	pairs_of(m).water_floor.lay((idle.pos as Vector3).slide(UP), 0.92, 2.0)
	t.check(sense.now(me, idle).wet, "visible wet floor")
	_shadow_plays(sense, me, idle, "water changes the leading glyph", {
		"air+time": "bolt", "time+air": "", "ice+time": "", "time+ice": "bolt"})
	t.eq(decide.call(BOOK.held_breath, idle, "bolt").symbols, BOOK.weathering, "age a wet target")
	t.eq(decide.call(BOOK.frost_seed, idle, "bolt").symbols, BOOK.supercool, "freeze standing water")
	t.eq(decide.call(BOOK.supercool, idle.merged({"ward": true}, true), "bolt"), plain, "keep mana when both orders lose")
	t.eq(decide.call(["hourglass"], idle, "bolt"), plain, "never invent a missing glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_repeating_edges_stone_rams_and_falling_fire_read_the_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "a runner in the delayed view"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var pen := runner.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var idle := pen.merged({"pos": me.pos + axis * 8.4, "drawing": false}, true)
	var escape := idle.merged({"vel": axis * 4.2}, true)
	var none := {"blades+time": "", "time+blades": "", "earth+necromancy": "", "metal+air": "",
		"fire+gravity": "", "gravity+fire": ""}
	_shadow_plays(sense, me, rush, "a sudden rush", {
		"blades+time": "nova", "time+blades": "nova", "earth+necromancy": "nova",
		"metal+air": "nova", "fire+gravity": "nova", "gravity+fire": "burst"})
	_shadow_plays(sense, me, runner, "close a crossing", {
		"blades+time": "wall", "time+blades": "wall", "earth+necromancy": "wall",
		"metal+air": "wall", "fire+gravity": "wall", "gravity+fire": ""})
	_shadow_plays(sense, me, pen, "a nearby hand at work", {
		"blades+time": "burst", "time+blades": "bolt", "earth+necromancy": "",
		"metal+air": "beam", "fire+gravity": "", "gravity+fire": "raise"})
	_shadow_plays(sense, me, idle, "a steady distant mark", {
		"blades+time": "bolt", "time+blades": "beam", "earth+necromancy": "bolt",
		"metal+air": "bolt", "fire+gravity": "bolt", "gravity+fire": "bolt"})
	_shadow_plays(sense, me, escape, "leave the delayed drop for a still target", {
		"blades+time": "", "time+blades": "", "earth+necromancy": "bolt",
		"metal+air": "", "fire+gravity": "bolt", "gravity+fire": ""})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "lost the lane", none)
	_shadow_plays(sense, me, runner.merged({"ward": true}, true), "the runner is guarded", none)
	var guarded := pen.merged({"ward": true}, true)
	_shadow_plays(sense, me, guarded, "a warning from above can pass a front Ward",
		none.merged({"gravity+fire": "raise"}, true))
	_shadow_plays(sense, me, guarded, "use the permitted drop in a duel",
		none.merged({"gravity+fire": "bolt"}, true), Tuning.arr("duel.forms"))
	for scene: Dictionary in [rush, runner, pen, idle, escape, guarded]:
		_shadow_plays(sense, me, scene, "no unsupported ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to an available ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.blade_clock, idle, "bolt").symbols, BOOK.gilt_echo, "echo the long cut")
	t.eq(decide.call(BOOK.gilt_echo, pen, "bolt").symbols, BOOK.blade_clock, "turn the clock at short range")
	t.eq(decide.call(BOOK.ossuary, runner, "wall").symbols, BOOK.cairn_heart, "raise the moving stones")
	t.eq(decide.call(BOOK.scrapwind, idle, "bolt").symbols, BOOK.low_ram, "drive the distant skid")
	t.eq(decide.call(BOOK.slag, escape, "bolt").symbols, BOOK.furnace, "draw a moving foe in")
	t.eq(decide.call(BOOK.furnace, guarded, "bolt").symbols, BOOK.slag, "mark the guarded floor")
	t.eq(decide.call(BOOK.low_ram, guarded, "beam"), plain, "neither wind order beats this Ward")
	t.eq(decide.call(["barb"], pen, "bolt"), plain, "no invented second glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_gravity_uses_the_open_roof_or_the_unshielded_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the runner appeared in the delayed view"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var pen := runner.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var writing := pen.merged({"pos": me.pos + axis * 8.4}, true)
	var idle := writing.merged({"drawing": false}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"water+gravity": "", "gravity+water": "", "earth+gravity": "",
		"gravity+earth": "", "air+gravity": "", "gravity+air": ""}
	_shadow_plays(sense, me, rush, "a charge within the ring", {
		"water+gravity": "nova", "gravity+water": "nova", "earth+gravity": "nova",
		"gravity+earth": "nova", "air+gravity": "nova", "gravity+air": "burst"})
	_shadow_plays(sense, me, runner, "an open crossing", {
		"water+gravity": "wall", "gravity+water": "wall", "earth+gravity": "wall",
		"gravity+earth": "wall", "air+gravity": "bolt", "gravity+air": "wall"})
	_shadow_plays(sense, me, pen, "a nearby stroke", {
		"water+gravity": "beam", "gravity+water": "beam", "earth+gravity": "beam",
		"gravity+earth": "beam", "air+gravity": "", "gravity+air": "bolt"})
	_shadow_plays(sense, me, writing, "a distant stroke", {
		"water+gravity": "bolt", "gravity+water": "bolt", "earth+gravity": "bolt",
		"gravity+earth": "bolt", "air+gravity": "beam", "gravity+air": "bolt"})
	_shadow_plays(sense, me, idle, "save the long sideways gust for a drawing", {
		"air+gravity": "", "gravity+air": "bolt"})
	_shadow_plays(sense, me, shield, "a front Ward still leaves a mark overhead", {
		"water+gravity": "", "gravity+water": "bolt", "earth+gravity": "",
		"gravity+earth": "bolt", "air+gravity": "", "gravity+air": "bolt"})
	_shadow_plays(sense, me, idle.merged({"airborne": true}, true), "no stationary foot", none)
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "the runner jumped", none)
	for scene: Dictionary in [rush, runner, pen, writing, idle, shield]:
		_shadow_plays(sense, me, scene, "no unavailable ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "use the open ending")
				return plan
		return plain
	# The guarded target leaves one choice. When it lowers its shield, the
	# bot's real repeat filter can take the previously blocked order.
	t.eq(decide.call(BOOK.maelstrom, shield, "bolt").symbols, BOOK.deluge, "drop the water behind the Ward")
	t.eq(decide.call(BOOK.deluge, idle, "bolt").symbols, BOOK.maelstrom, "open the spiral when the Ward drops")
	t.eq(decide.call(BOOK.cairn, shield, "bolt").symbols, BOOK.meteor, "drop the stone behind the Ward")
	t.eq(decide.call(BOOK.meteor, idle, "bolt").symbols, BOOK.cairn, "build the mound when the Ward drops")
	t.eq(decide.call(BOOK.downburst, runner, "bolt").symbols, BOOK.topple, "tip a runner sideways")
	t.eq(decide.call(BOOK.topple, shield, "bolt").symbols, BOOK.downburst, "catch the guarded boots from above")
	t.eq(decide.call(BOOK.topple, shield, "beam"), plain, "no sideways gust through the Ward")
	t.eq(decide.call(["X"], writing, "bolt"), plain, "never invent a partner")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_gravity_reads_the_drawer_the_runner_and_the_fallen_body() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the runner appeared in the delayed view"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var pen := quiet.merged({"drawing": true}, true)
	var fallen := quiet.merged({"down": true}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"ice+gravity": "", "gravity+ice": "", "telekinesis+gravity": "",
		"gravity+telekinesis": "", "blades+gravity": "", "gravity+blades": ""}
	_shadow_plays(sense, me, rush, "a charge at the rim", {
		"ice+gravity": "nova", "gravity+ice": "burst", "telekinesis+gravity": "nova",
		"gravity+telekinesis": "nova", "blades+gravity": "nova", "gravity+blades": "nova"})
	_shadow_plays(sense, me, runner, "a moving target in the open", {
		"ice+gravity": "wall", "gravity+ice": "wall", "telekinesis+gravity": "wall",
		"gravity+telekinesis": "wall", "blades+gravity": "wall", "gravity+blades": "wall"})
	_shadow_plays(sense, me, quiet, "near enough to lay a line", {
		"ice+gravity": "", "gravity+ice": "bolt", "telekinesis+gravity": "beam",
		"gravity+telekinesis": "beam", "blades+gravity": "beam", "gravity+blades": "beam"})
	_shadow_plays(sense, me, pen, "the caster began drawing", {
		"gravity+telekinesis": "bolt", "gravity+blades": "beam"})
	_shadow_plays(sense, me, fallen, "the exposed body went down", {
		"gravity+telekinesis": "beam", "gravity+blades": "bolt"})
	_shadow_plays(sense, me, idle, "a distant still target", {
		"ice+gravity": "bolt", "gravity+ice": "bolt", "telekinesis+gravity": "bolt",
		"gravity+telekinesis": "bolt", "blades+gravity": "bolt", "gravity+blades": "bolt"})
	_shadow_plays(sense, me, shield, "a frontal Ward leaves the sky open", {
		"ice+gravity": "", "gravity+ice": "bolt", "telekinesis+gravity": "",
		"gravity+telekinesis": "bolt", "blades+gravity": "", "gravity+blades": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "the runner jumped", none)
	for scene: Dictionary in [rush, runner, quiet, pen, fallen, idle, shield]:
		_shadow_plays(sense, me, scene, "no unlisted ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.downspike, rush, "nova").symbols, BOOK.ice_bowl, "meet a rush with the sliding bowl")
	t.eq(decide.call(BOOK.ice_bowl, shield, "bolt").symbols, BOOK.downspike, "drop the spike above a Ward")
	t.eq(decide.call(BOOK.trawl, pen, "bolt").symbols, BOOK.palm_pin, "press a hand in motion")
	t.eq(decide.call(BOOK.palm_pin, idle, "bolt").symbols, BOOK.trawl, "free hand and open lane favour the unused order")
	t.eq(decide.call(BOOK.crease, fallen, "bolt").symbols, BOOK.guillotine, "falling edge on a downed opponent")
	t.eq(decide.call(BOOK.guillotine, idle, "bolt").symbols, BOOK.crease, "the upright target opens the unused seam")
	t.eq(decide.call(BOOK.ice_bowl, quiet, "beam"), plain, "no supported beam for this ice pair")
	t.eq(decide.call(["X"], runner, "wall"), plain, "no missing glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_space_opens_a_rear_exit_or_a_front_door_from_the_delayed_view() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"fire+space": "", "space+fire": "", "water+space": "",
		"space+water": "", "earth+space": "", "space+earth": ""}
	_shadow_plays(sense, me, rush, "encircle a rush or flare up behind it", {
		"fire+space": "nova", "space+fire": "burst", "water+space": "nova",
		"space+water": "nova", "earth+space": "nova", "space+earth": "nova"})
	_shadow_plays(sense, me, runner, "lead an incoming runner with a wall", {
		"fire+space": "wall", "space+fire": "wall", "water+space": "wall",
		"space+water": "wall", "earth+space": "wall", "space+earth": "wall"})
	_shadow_plays(sense, me, quiet, "cover the still target with a lane or a rear flame", {
		"fire+space": "", "space+fire": "bolt", "water+space": "beam",
		"space+water": "beam", "earth+space": "beam", "space+earth": "beam"})
	_shadow_plays(sense, me, idle, "a clear distant opening", {
		"fire+space": "bolt", "space+fire": "bolt", "water+space": "bolt",
		"space+water": "bolt", "earth+space": "bolt", "space+earth": "bolt"})
	_shadow_plays(sense, me, escape, "the distant runner outruns a fixed exit", {
		"fire+space": "bolt", "space+fire": "", "water+space": "",
		"space+water": "", "earth+space": "", "space+earth": ""})
	_shadow_plays(sense, me, shield, "a front Ward leaves the other angles open", {
		"fire+space": "", "space+fire": "bolt", "water+space": "",
		"space+water": "bolt", "earth+space": "", "space+earth": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no ground opening under a jumper", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, shield]:
		_shadow_plays(sense, me, scene, "no unsupported portal ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.backdraft, escape, "bolt").symbols, BOOK.ember_drop, "send fire at the runner")
	t.eq(decide.call(BOOK.ember_drop, shield, "bolt").symbols, BOOK.backdraft, "place a flame beyond the shield")
	t.eq(decide.call(BOOK.sinkdoor, shield, "bolt").symbols, BOOK.cascade, "falling water above a Ward")
	t.eq(decide.call(BOOK.cascade, quiet, "beam").symbols, BOOK.sinkdoor, "reuse the water hand with the unused order")
	t.eq(decide.call(BOOK.rubble_rain, shield, "bolt").symbols, BOOK.side_crush, "a slab from the side")
	t.eq(decide.call(BOOK.side_crush, runner, "wall").symbols, BOOK.rubble_rain, "choose the unused opening on his path")
	t.eq(decide.call(BOOK.ember_drop, quiet, "beam"), plain, "no fire gate as a bot beam")
	t.eq(decide.call(["X"], runner, "wall"), plain, "a missing glyph cannot be guessed")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_portal_direction_follows_the_open_lane_for_wind_ice_and_blades() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"air+space": "", "space+air": "", "ice+space": "",
		"space+ice": "", "blades+space": "", "space+blades": ""}
	_shadow_plays(sense, me, rush, "sweep across a rush", {
		"air+space": "nova", "space+air": "burst", "ice+space": "nova",
		"space+ice": "nova", "blades+space": "nova", "space+blades": "nova"})
	_shadow_plays(sense, me, runner, "lead an incoming runner with a wall", {
		"air+space": "wall", "space+air": "wall", "ice+space": "wall",
		"space+ice": "wall", "blades+space": "wall", "space+blades": "wall"})
	_shadow_plays(sense, me, quiet, "open a gate under a stationary rival", {
		"air+space": "bolt", "space+air": "bolt", "ice+space": "beam",
		"space+ice": "beam", "blades+space": "beam", "space+blades": "beam"})
	_shadow_plays(sense, me, idle, "a clear distant opening", {
		"air+space": "beam", "space+air": "bolt", "ice+space": "bolt",
		"space+ice": "bolt", "blades+space": "bolt", "space+blades": "bolt"})
	_shadow_plays(sense, me, escape, "the distant runner outruns a fixed exit", {
		"air+space": "", "space+air": "", "ice+space": "",
		"space+ice": "", "blades+space": "", "space+blades": ""})
	_shadow_plays(sense, me, shield, "a front Ward leaves the other angles open", {
		"air+space": "", "space+air": "bolt", "ice+space": "",
		"space+ice": "bolt", "blades+space": "", "space+blades": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no ground opening under a jumper", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, shield]:
		_shadow_plays(sense, me, scene, "no unsupported portal ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.flank_draught, idle, "beam").symbols, BOOK.sail_gate, "shepherd a distant target with a sustained gust")
	t.eq(decide.call(BOOK.sail_gate, shield, "bolt").symbols, BOOK.flank_draught, "push across the shield")
	t.eq(decide.call(BOOK.frozen_gate, shield, "bolt").symbols, BOOK.kneecap, "strike at a knee from the far side")
	t.eq(decide.call(BOOK.kneecap, quiet, "beam").symbols, BOOK.frozen_gate, "prepare the unused frozen gate")
	t.eq(decide.call(BOOK.cover_pass, shield, "bolt").symbols, BOOK.rear_edge, "whistle beyond a Ward")
	t.eq(decide.call(BOOK.rear_edge, runner, "wall").symbols, BOOK.cover_pass, "choose the unused opening on his path")
	t.eq(decide.call(BOOK.sail_gate, quiet, "beam"), plain, "no near air beam")
	t.eq(decide.call(["X"], runner, "wall"), plain, "a missing glyph cannot be guessed")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_hot_bronze_clay_and_stone_pick_the_offered_angle_and_footing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"fire+alchemy": "", "alchemy+fire": "", "water+alchemy": "",
		"alchemy+water": "", "earth+alchemy": "", "alchemy+earth": ""}
	_shadow_plays(sense, me, rush, "break the rush or anchor a stance at close range", {
		"fire+alchemy": "nova", "alchemy+fire": "burst", "water+alchemy": "nova",
		"alchemy+water": "burst", "earth+alchemy": "burst", "alchemy+earth": "nova"})
	_shadow_plays(sense, me, runner, "lead an incoming runner with a wall", {
		"fire+alchemy": "wall", "alchemy+fire": "", "water+alchemy": "wall",
		"alchemy+water": "wall", "earth+alchemy": "wall", "alchemy+earth": "wall"})
	_shadow_plays(sense, me, quiet, "work a stationary seam up close", {
		"fire+alchemy": "", "alchemy+fire": "beam", "water+alchemy": "beam",
		"alchemy+water": "beam", "earth+alchemy": "beam", "alchemy+earth": "beam"})
	_shadow_plays(sense, me, idle, "a clear distant opening", {
		"fire+alchemy": "bolt", "alchemy+fire": "bolt", "water+alchemy": "bolt",
		"alchemy+water": "bolt", "earth+alchemy": "bolt", "alchemy+earth": "bolt"})
	_shadow_plays(sense, me, escape, "only the fast bronze shots reach a distant runner", {
		"fire+alchemy": "bolt", "alchemy+fire": "bolt", "water+alchemy": "",
		"alchemy+water": "", "earth+alchemy": "", "alchemy+earth": ""})
	_shadow_plays(sense, me, shield, "the Ward rules out every direct alchemical approach", none)
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no floor patch on a jumper", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, shield]:
		_shadow_plays(sense, me, scene, "no unsupported alchemical ending", none, ["rune"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.bronze_rill, runner, "wall").symbols, BOOK.bronze_face, "cut across a runner with a hot face")
	t.eq(decide.call(BOOK.bronze_face, quiet, "beam").symbols, BOOK.bronze_rill, "melt a buckle along the exposed seam")
	t.eq(decide.call(BOOK.daub, rush, "nova").symbols, BOOK.clay, "soften what surrounds a rush")
	t.eq(decide.call(BOOK.clay, rush, "burst").symbols, BOOK.daub, "throw a fan of clay across his path")
	t.eq(decide.call(BOOK.petrify, rush, "burst").symbols, BOOK.fossil, "plant the boots before he collides")
	t.eq(decide.call(BOOK.fossil, rush, "nova").symbols, BOOK.petrify, "cut a circle of rough footing")
	t.eq(decide.call(BOOK.bronze_face, shield, "bolt"), plain, "no bronze shot through a Ward")
	t.eq(decide.call(BOOK.clay, escape, "bolt"), plain, "hold the bead against a distant runner")
	t.eq(decide.call(["S"], runner, "wall"), plain, "one glyph cannot make a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_birdlime_keeps_a_pursuer_but_uses_the_ray_at_duel_spacing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var foe := _shadow_lane(m, me)
	if foe.is_empty() or not t.check(sense != null, "a delayed sighting"):
		await Kit.close(self, m)
		return
	var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var radius := float(Tuning.value("lab.birdlime").nova_m)
	var spacing := float(Tuning.value("bot.tactics").duel_m)
	foe.pos = me.pos + axis * spacing
	foe.vel = Vector3.ZERO
	var at_rest := sense.now(me, foe)
	t.check(at_rest.close and at_rest.still and spacing > radius, "still, close and beyond the glue")
	var nova := {"telekinesis+alchemy":"nova"}
	var beam := {"telekinesis+alchemy":"beam"}
	var none := {"telekinesis+alchemy":""}
	_shadow_plays(sense, me, foe, "an idle wizard beyond the single disc", {
		"telekinesis+alchemy":"beam", "alchemy+telekinesis":"burst", "air+alchemy":"nova",
		"alchemy+ice":"nova", "ice+alchemy":"burst", "alchemy+air":"burst"})
	_shadow_plays(sense, me, foe, "a restricted hand cannot substitute a ray", none, ["nova"])
	_shadow_plays(sense, me, foe.merged({"ward":true}, true), "respect the shield", none)
	_shadow_plays(sense, me, foe.merged({"pos":me.pos + axis * (radius - 0.02) + UP * 0.5}, true), "flat torso gap", nova)
	_shadow_plays(sense, me, foe.merged({"pos":me.pos + axis * (radius + 0.02)}, true), "just beyond the edge", beam)
	_shadow_plays(sense, me, foe.merged({"vel":-axis * 1.0}, true), "a slow pursuer is closing", nova)
	_shadow_plays(sense, me, foe.merged({"vel":-axis * 3.4}, true), "the original rush", nova)
	_shadow_plays(sense, me, foe.merged({"vel":axis * 0.8}, true), "a slow retreat does not close the gap", beam)
	await Kit.close(self, m)


func test_birdlime_beam_adds_real_weight_beyond_the_idle_nova() -> void:
	var spacing := float(Tuning.value("bot.tactics").duel_m)
	for form: String in ["nova", "beam"]:
		var m := await duel()
		await lane(m, spacing, 5.0)
		var victim := m.wizard(1).f
		var who := victim.get_instance_id()
		var c := await cast_pair(m, BOOK.birdlime, form, victim.torso.global_position)
		if t.check(is_instance_valid(c) and c.source == m.wizard(0).f and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and c.spec.form == form and c.spec.subject == "telekinesis" and c.spec.payload == "alchemy", "a paid Birdlime " + form):
			var notes: Dictionary = c.told
			var radius := float(c.cfg.nova_m)
			if form == "nova":
				if t.check(await until(HZ, func(): return notes.has("landed")) and is_instance_valid(c), "the real disc opened"):
					var at: Vector3 = notes.landed
					t.check(at == notes.marker and c.flat_gap(victim, at) > radius, "the disc did not chase a distant wizard")
					await Kit.steps(self, 12)
					t.check(not notes.has("pressure") and not notes.has("glued"), "the wizard outside did not pay a delayed penalty")
			elif t.check(await until(HZ, func(): return notes.has("attached")) and is_instance_valid(c), "the ray delivered a load"):
				t.check(notes.get("pressure") == who and c.flat_gap(victim, c.feet_point()) > radius, "the intended rival is beyond Nova")
				if t.check(c.bonds.has(who), "this cast owns the bond"):
					var q: Dictionary = c.bonds[who]
					t.check(q.p == notes.contact and q.p.fighter == victim and q.load > 0.0 and not q.stock.is_empty(), "the struck limb carries the weight")
		if form == "beam" and m.court.caster.fire_held:
			m.court.caster.unpress(m.court.caster.fire_hand)
		await Kit.close(self, m)


func test_wind_frost_and_hand_orders_in_a_book_of_transmutations() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"air+alchemy": "", "alchemy+air": "", "ice+alchemy": "",
		"alchemy+ice": "", "telekinesis+alchemy": "", "alchemy+telekinesis": ""}
	_shadow_plays(sense, me, rush, "react at arm's length before leading the run", {
		"air+alchemy": "nova", "alchemy+air": "burst", "ice+alchemy": "burst",
		"alchemy+ice": "nova", "telekinesis+alchemy": "nova", "alchemy+telekinesis": "burst"})
	_shadow_plays(sense, me, runner, "strip a plate or catch a moving foot", {
		"air+alchemy": "bolt", "alchemy+air": "wall", "ice+alchemy": "wall",
		"alchemy+ice": "beam", "telekinesis+alchemy": "wall", "alchemy+telekinesis": "rune"})
	_shadow_plays(sense, me, quiet, "an exposed hand can be coated while it stays put", {
		"air+alchemy": "bolt", "alchemy+air": "", "ice+alchemy": "",
		"alchemy+ice": "", "telekinesis+alchemy": "beam", "alchemy+telekinesis": "beam"})
	_shadow_plays(sense, me, idle, "a stationary target beyond the gust", {
		"air+alchemy": "beam", "alchemy+air": "bolt", "ice+alchemy": "bolt",
		"alchemy+ice": "bolt", "telekinesis+alchemy": "bolt", "alchemy+telekinesis": "bolt"})
	_shadow_plays(sense, me, escape, "keep only the ranged shots on a distant runner", {
		"air+alchemy": "", "alchemy+air": "bolt", "ice+alchemy": "bolt",
		"alchemy+ice": "bolt", "telekinesis+alchemy": "bolt", "alchemy+telekinesis": "bolt"})
	_shadow_plays(sense, me, shield, "do not offer a transmutation through Ward", none)
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "no floor grip or curtain while airborne", {
		"air+alchemy": "bolt", "alchemy+air": "", "ice+alchemy": "",
		"alchemy+ice": "", "telekinesis+alchemy": "", "alchemy+telekinesis": ""})
	for scene: Dictionary in [rush, runner, quiet, idle, escape, shield, jumper]:
		_shadow_plays(sense, me, scene, "no unsupported raised ending", none, ["raise"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.plumage, idle, "beam").symbols, BOOK.winnow, "cut a thin panel along the beam")
	t.eq(decide.call(BOOK.winnow, runner, "wall").symbols, BOOK.plumage, "hang a feather curtain ahead of the runner")
	t.eq(decide.call(BOOK.glass_run, runner, "wall").symbols, BOOK.sight_glass, "put a pane in his line")
	t.eq(decide.call(BOOK.sight_glass, runner, "beam").symbols, BOOK.glass_run, "slick the floor he is crossing")
	t.eq(decide.call(BOOK.resin_crust, runner, "wall").symbols, BOOK.birdlime, "hold sticky rubble across his route")
	t.eq(decide.call(BOOK.birdlime, runner, "rune").symbols, BOOK.resin_crust, "catch a planted boot")
	t.eq(decide.call(BOOK.sight_glass, shield, "bolt"), plain, "let the Ward go")
	t.eq(decide.call(BOOK.resin_crust, jumper, "rune"), plain, "do not spend a rune under an airborne foe")
	t.eq(decide.call(["S"], runner, "wall"), plain, "one glyph cannot make a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_barbs_and_size_at_a_rush_a_wall_and_a_clear_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"blades+alchemy": "", "alchemy+blades": "", "fire+size": "",
		"size+fire": "", "water+size": "", "size+water": ""}
	t.check(not sense.now(me, runner).cornered, "the runner starts clear of a back wall")
	_shadow_plays(sense, me, rush, "a crossing at arm's reach", {
		"blades+alchemy": "nova", "alchemy+blades": "burst", "fire+size": "nova",
		"size+fire": "wall", "water+size": "burst", "size+water": "wall"})
	_shadow_plays(sense, me, runner, "catch feet on the move", {
		"blades+alchemy": "wall", "alchemy+blades": "wall", "fire+size": "wall",
		"size+fire": "wall", "water+size": "rune", "size+water": "wall"})
	_shadow_plays(sense, me, quiet, "hold a stream on a stationary body", {
		"blades+alchemy": "", "alchemy+blades": "", "fire+size": "beam",
		"size+fire": "beam", "water+size": "beam", "size+water": "beam"})
	for long_lane: Dictionary in [idle, escape]:
		_shadow_plays(sense, me, long_lane, "a long flight is available", {
			"blades+alchemy": "bolt", "alchemy+blades": "bolt", "fire+size": "bolt",
			"size+fire": "bolt", "water+size": "bolt", "size+water": "bolt"})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "the runner has left the ground", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "no opening through a fresh Ward", none)
		_shadow_plays(sense, me, scene, "no committed coat attack", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.bristle, rush, "nova").symbols, BOOK.steel_seam, "sew the shins at close range")
	t.eq(decide.call(BOOK.bonfire, rush, "nova").symbols, BOOK.fuelwood, "lead with flame in a crush")
	# Both orders offer this ending. The live reader avoids the recent fire-first play.
	t.eq(decide.call(BOOK.fuelwood, runner, "wall").symbols, BOOK.bonfire, "switch to a growing ridge")
	t.eq(decide.call(BOOK.engulf, runner, "rune").symbols, BOOK.waterline, "wet the step")
	t.eq(decide.call(BOOK.waterline, runner, "wall").symbols, BOOK.engulf, "grow a tide across the lane")
	t.eq(decide.call(BOOK.bristle, quiet, "raise"), plain, "open ground lacks a backstop")
	t.eq(decide.call(BOOK.fuelwood, shield, "bolt"), plain, "respect the Ward at range")
	t.eq(decide.call(BOOK.engulf, jumper, "rune"), plain, "save the trap for a planted foot")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one glyph cannot make a pair")
	await _shadow_corner(m, me, runner)
	_shadow_plays(sense, me, runner, "a real backstop changes the second choice", {
		"blades+alchemy": "wall", "alchemy+blades": "raise"})
	_shadow_plays(sense, me, quiet, "no need to run into the barbed face", {"alchemy+blades": "raise"})
	_shadow_plays(sense, me, jumper, "airborne behind the backstop", none)
	_shadow_plays(sense, me, runner.merged({"ward": true}, true), "a guarded corner", none)
	t.eq(decide.call(BOOK.steel_seam, runner, "raise").symbols, BOOK.bristle, "meet a backed-up runner with a post")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_size_in_the_wind_the_ice_the_grip_and_the_edge() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"air+size": "", "size+air": "", "ice+size": "",
		"telekinesis+size": "", "size+telekinesis": "", "blades+size": ""}
	_shadow_plays(sense, me, rush, "change a short fan or the pressure at its centre", {
		"air+size": "burst", "size+air": "bolt", "ice+size": "burst",
		"telekinesis+size": "burst", "size+telekinesis": "bolt", "blades+size": "nova"})
	_shadow_plays(sense, me, runner, "a planted foot can meet a wall or spring a trap", {
		"air+size": "wall", "size+air": "wall", "ice+size": "rune",
		"telekinesis+size": "wall", "size+telekinesis": "wall", "blades+size": "rune"})
	_shadow_plays(sense, me, quiet, "the moving seam can hold a stationary target", {
		"air+size": "bolt", "size+air": "beam", "ice+size": "beam",
		"telekinesis+size": "beam", "size+telekinesis": "beam", "blades+size": "beam"})
	for long_lane: Dictionary in [idle, escape]:
		_shadow_plays(sense, me, long_lane, "enough space for the larger front to grow", {
			"air+size": "beam", "size+air": "bolt", "ice+size": "bolt",
			"telekinesis+size": "bolt", "size+telekinesis": "bolt", "blades+size": "bolt"})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "nothing to plant at a runner in flight", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "respect the fresh Ward", none)
		_shadow_plays(sense, me, scene, "save the coat for a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.broad_front, rush, "burst").symbols, BOOK.crate_wake, "catch the close approach")
	t.eq(decide.call(BOOK.crate_wake, escape, "bolt").symbols, BOOK.broad_front, "send the growing gust")
	t.eq(decide.call(BOOK.icicle, quiet, "beam").symbols, BOOK.rime_puck, "ice before size makes the shell")
	# Both orders offer a trap. The fresh choice should be the older growing icicle.
	t.eq(decide.call(BOOK.rime_puck, runner, "rune").symbols, BOOK.icicle, "keep the older reverse available")
	t.eq(decide.call(BOOK.giant_palm, rush, "burst").symbols, BOOK.palm_press, "shrink first on contact")
	t.eq(decide.call(BOOK.palm_press, runner, "wall").symbols, BOOK.giant_palm, "the reverse can take the next wall")
	t.eq(decide.call(BOOK.tailoring, rush, "nova").symbols, BOOK.tailoring, "cut the close circle")
	t.eq(decide.call(BOOK.palm_press, shield, "bolt"), plain, "no opening at range")
	t.eq(decide.call(BOOK.tailoring, jumper, "rune"), plain, "no trap without a planted foot")
	t.eq(decide.call(BOOK.crate_wake, idle, "burst"), plain, "the short fan does not reach")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_size_at_the_bone_the_blade_the_spark_and_the_lens() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"necromancy+size": "", "size+necromancy": "", "size+blades": "",
		"lightning+size": "", "size+lightning": "", "levitation+size": ""}
	_shadow_plays(sense, me, rush, "a close approach wants an immediate counter", {
		"necromancy+size": "nova", "size+necromancy": "burst", "size+blades": "burst",
		"lightning+size": "nova", "size+lightning": "burst", "levitation+size": "burst"})
	_shadow_plays(sense, me, runner, "a wardless runner can meet a barrier or trigger", {
		"necromancy+size": "rune", "size+necromancy": "wall", "size+blades": "wall",
		"lightning+size": "wall", "size+lightning": "rune", "levitation+size": "wall"})
	_shadow_plays(sense, me, quiet, "the near body is still", {
		"necromancy+size": "beam", "size+necromancy": "beam", "size+blades": "beam",
		"lightning+size": "beam", "size+lightning": "beam", "levitation+size": "beam"})
	for long_lane: Dictionary in [idle, escape]:
		_shadow_plays(sense, me, long_lane, "no short cones across the long lane", {
			"necromancy+size": "bolt", "size+necromancy": "bolt", "size+blades": "bolt",
			"lightning+size": "bolt", "size+lightning": "bolt", "levitation+size": "bolt"})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "nothing to plant at a runner in flight", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "respect the fresh Ward", none)
		_shadow_plays(sense, me, scene, "save the coat for a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.behemoth, rush, "nova").symbols, BOOK.bone_porter, "sweep in front of the raised helper")
	t.eq(decide.call(BOOK.bone_porter, runner, "wall").symbols, BOOK.behemoth, "the larger order holds the next crossing")
	t.eq(decide.call(BOOK.tailoring, rush, "burst").symbols, BOOK.waxing, "swing the growing blades")
	t.eq(decide.call(BOOK.waxing, runner, "rune").symbols, BOOK.tailoring, "the previous blade first order still catches feet")
	t.eq(decide.call(BOOK.spark_fork, rush, "nova").symbols, BOOK.felled_tree, "a close lightning ring")
	t.eq(decide.call(BOOK.felled_tree, runner, "rune").symbols, BOOK.spark_fork, "step into the charged mark")
	t.eq(decide.call(BOOK.hanging_lens, quiet, "beam").symbols, BOOK.hanging_lens, "tow a clear lens")
	t.eq(decide.call(BOOK.hanging_lens, shield, "bolt"), plain, "never plant the lens through a fresh ward")
	t.eq(decide.call(BOOK.bone_porter, jumper, "rune"), plain, "a flying step cannot spring the grave")
	t.eq(decide.call(BOOK.spark_fork, idle, "burst"), plain, "short cones cannot reach a distant rival")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_size_drawing_well_pitch_gate_and_school_parade() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"size+gravity": "", "sound+size": "", "size+sound": "",
		"space+size": "", "size+space": "", "illusion+size": ""}
	_shadow_plays(sense, me, rush, "an oncoming threat is close", {
		"size+gravity": "nova", "sound+size": "burst", "size+sound": "nova",
		"space+size": "burst", "size+space": "burst", "illusion+size": "burst"})
	_shadow_plays(sense, me, runner, "choose a crossing on the ground", {
		"size+gravity": "rune", "sound+size": "wall", "size+sound": "rune",
		"space+size": "wall", "size+space": "wall", "illusion+size": "rune"})
	_shadow_plays(sense, me, quiet, "hold a beam or mark the standing ground", {
		"size+gravity": "beam", "sound+size": "beam", "size+sound": "beam",
		"space+size": "bolt", "size+space": "beam", "illusion+size": "beam"})
	_shadow_plays(sense, me, idle, "beyond close reach", {
		"size+gravity": "bolt", "sound+size": "bolt", "size+sound": "bolt",
		"space+size": "bolt", "size+space": "bolt", "illusion+size": "bolt"})
	_shadow_plays(sense, me, escape, "a distant runner will have left the fixed spot", {
		"size+gravity": "bolt", "sound+size": "bolt", "size+sound": "bolt",
		"space+size": "", "size+space": "bolt", "illusion+size": "bolt"})
	_shadow_plays(sense, me, shield, "only the alternate aperture can avoid that front guard", {
		"size+gravity": "", "sound+size": "", "size+sound": "",
		"space+size": "bolt", "size+space": "", "illusion+size": ""})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "a crossing has no grounded footfall", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene, "the sleeve needs a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.plummet_bulk, runner, "rune").symbols, BOOK.drawing_well, "bring the runner to the well")
	t.eq(decide.call(BOOK.pitchglass, runner, "wall").symbols, BOOK.downbeat, "weight the sound lane")
	t.eq(decide.call(BOOK.downbeat, runner, "rune").symbols, BOOK.pitchglass, "set off a pitch change underfoot")
	var gate_bolt: Dictionary = decide.call(BOOK.sleeve_gate, shield, "bolt")
	t.eq(gate_bolt.symbols, BOOK.warp_weft, "other side of the guard")
	t.eq(decide.call(BOOK.warp_weft, quiet, "beam").symbols, BOOK.sleeve_gate, "draw a sustained opening at a still target")
	# Both orders offer a running Rune. Choose the unique Nova first so the live repeat rule selects the other order.
	t.eq(decide.call(BOOK.lens_parade, rush, "nova").symbols, BOOK.looming, "the close Nova belongs to Size first")
	t.eq(decide.call(BOOK.lens_parade, runner, "rune").symbols, BOOK.lens_parade, "place a figure on the running line")
	t.eq(decide.call(BOOK.looming, rush, "burst").symbols, BOOK.lens_parade, "a close fan requires Illusion first")
	t.eq(decide.call(BOOK.downbeat, shield, "bolt"), plain, "both tonal orders stop for this Ward")
	t.eq(decide.call(BOOK.pitchglass, jumper, "rune"), plain, "a floating foot cannot spring the tone")
	t.eq(decide.call(BOOK.lens_parade, escape, "burst"), plain, "too far for a fan")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	# The pair request and permitted charge display are the only route selectors.
	var normal := Vector3(1.25, 3.5, -2.0)
	var age := 0.32
	var step := axis.cross(Vector3.UP)
	var pace := idle.merged({"vel": step + Vector3.UP * 1.7}, true)
	var lead := float(m.bot.brain.rank.lead_k)
	var foot: Vector3 = idle.pos + step * (age + Tuning.f("combo.space_exit_telegraph_s")) * lead
	foot.y = float(me.floor_y)
	var bolt_point := sense.gate_target(normal, gate_bolt, "space", "bolt", me, pace, age)
	t.check(bolt_point.is_equal_approx(foot), "aim for the visible footfall at the chime, without airborne lead")
	t.eq(sense.gate_target(normal, gate_bolt, "size", "bolt", me, pace, age), normal, "different visible school keeps normal aim")
	t.eq(sense.gate_target(normal, gate_bolt, "space", "wall", me, pace, age), normal, "different ending keeps normal aim")
	t.eq(sense.gate_target(normal, gate_bolt, "space", "bolt", me, {}, age), normal, "no target behind cover")
	t.eq(sense.gate_target(normal, plain, "space", "bolt", me, pace, age), normal, "plain spell has no gate aim")
	var crossing := runner.merged({"vel": step * 2.6, "ward": true}, true)
	var gate_wall: Dictionary = decide.call(BOOK.warp_weft, crossing, "wall")
	t.eq(gate_wall.symbols, BOOK.warp_weft, "request the running gate in the right order")
	var wall_point := sense.gate_target(normal, gate_wall, "space", "wall", me, crossing, age)
	var wait := maxf(Tuning.f("combo.space_exit_telegraph_s"), float(Tuning.value("lab.warp_weft").arm_s))
	foot = runner.pos + step * 2.6 * (age + wait) * lead
	foot.y = float(me.floor_y)
	t.check(wall_point.is_equal_approx(foot), "place the side opening across the visible run, beyond a defensive wall")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_size_looming_a_wager_lamps_and_alchemy() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var none := {"size+illusion": "", "chaos+size": "", "size+chaos": "",
		"light+size": "", "size+light": "", "alchemy+size": ""}
	_shadow_plays(sense, me, rush, "an oncoming threat is close", {
		"size+illusion": "nova", "chaos+size": "burst", "size+chaos": "nova",
		"light+size": "burst", "size+light": "burst", "alchemy+size": "burst"})
	_shadow_plays(sense, me, runner, "choose a crossing on the ground", {
		"size+illusion": "rune", "chaos+size": "wall", "size+chaos": "rune",
		"light+size": "wall", "size+light": "rune", "alchemy+size": "wall"})
	_shadow_plays(sense, me, quiet, "hold a beam on a still opponent", {
		"size+illusion": "beam", "chaos+size": "beam", "size+chaos": "beam",
		"light+size": "beam", "size+light": "beam", "alchemy+size": "beam"})
	_shadow_plays(sense, me, idle, "beyond close reach", {
		"size+illusion": "bolt", "chaos+size": "bolt", "size+chaos": "bolt",
		"light+size": "bolt", "size+light": "bolt", "alchemy+size": "bolt"})
	_shadow_plays(sense, me, escape, "only a travelling bolt or light ray can reach the far runner", {
		"size+illusion": "bolt", "chaos+size": "bolt", "size+chaos": "bolt",
		"light+size": "bolt", "size+light": "bolt", "alchemy+size": "bolt"})
	_shadow_plays(sense, me, shield, "front guards deny all ordinary attack plans", {
		"size+illusion": "", "chaos+size": "", "size+chaos": "",
		"light+size": "", "size+light": "", "alchemy+size": ""})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "a crossing has no grounded footfall", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene, "no offensive choice disguised as a coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.lens_parade, rush, "nova").symbols, BOOK.looming, "watch the close approach behind tall images")
	t.eq(decide.call(BOOK.prismatic_wager, runner, "wall").symbols, BOOK.wild_draft, "make the crossing the wager")
	t.eq(decide.call(BOOK.wild_draft, runner, "rune").symbols, BOOK.prismatic_wager, "hold the roll for a footfall")
	t.eq(decide.call(BOOK.penlight, runner, "wall").symbols, BOOK.lopsided, "spread the light across a running lane")
	t.eq(decide.call(BOOK.lopsided, runner, "rune").symbols, BOOK.penlight, "change the light with the range of the trigger")
	t.eq(decide.call(BOOK.rubber_carom, runner, "wall").symbols, BOOK.rubber_carom, "leave a yielding wall across the route")
	t.eq(decide.call(BOOK.wild_draft, shield, "bolt"), plain, "neither wager beats a ready Ward")
	t.eq(decide.call(BOOK.penlight, jumper, "rune"), plain, "no light trigger without a landing")
	t.eq(decide.call(BOOK.rubber_carom, escape, "burst"), plain, "too far for the short fan")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_stock_for_a_prop_trees_and_a_floating_shadow() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	# Spend actual nearby loose stock in this isolated yard before
	# offering a single bench. Merely considering a cast may not take it.
	var fuel := Shelf.nearest(m.court, me.pos, false)
	for _piece in 64:
		if fuel.is_empty() or not Shelf.take(fuel):
			break
		fuel = Shelf.nearest(m.court, me.pos, false)
	if not t.check(fuel.is_empty(), "no available wood, iron or cloth left nearby"):
		await Kit.close(self,m)
		return
	var barren := {"animation+size": "", "size+animation": ""}
	for view: Dictionary in [rush, runner, quiet, idle]:
		_shadow_plays(sense,me,view,"nothing to animate",barren)
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.89, 0.73, 0.43)
	var base: Vector3 = m.wizard(1).f.torso.global_position.slide(UP) - axis.cross(UP) * 1.87   # (the other side of the lane is behind the court's low wall: he rightly cannot reach it)
	var bench := Breakable.make(m.court, "env_bench", "wood", base, 0.0, slab, UP * 0.37, [], {}, false)
	await Kit.steps(self,3)
	var item := Shelf.nearest(m.court, me.pos, false)
	if not t.check(not item.is_empty() and item.body == bench, "a reachable bench in this exact yard"):
		await Kit.close(self,m)
		return
	bench.set_meta(&"cover", true)
	t.check(Shelf.nearest(m.court, me.pos, false).is_empty(), "a leased cover piece cannot be taken for a spell")
	_shadow_plays(sense, me, runner, "occupied furniture", barren)
	bench.remove_meta(&"cover")
	var none := {"size+alchemy": "", "nature+size": "", "size+nature": "",
		"animation+size": "", "size+animation": "", "levitation+shadow": ""}
	_shadow_plays(sense, me, rush, "an oncoming threat is close", {
		"size+alchemy": "nova", "nature+size": "burst", "size+nature": "nova",
		"animation+size": "burst", "size+animation": "burst", "levitation+shadow": "burst"})
	_shadow_plays(sense, me, runner, "choose a crossing on the ground", {
		"size+alchemy": "rune", "nature+size": "wall", "size+nature": "rune",
		"animation+size": "wall", "size+animation": "rune", "levitation+shadow": "wall"})
	_shadow_plays(sense, me, quiet, "hold a beam on a still opponent", {
		"size+alchemy": "beam", "nature+size": "beam", "size+nature": "beam",
		"animation+size": "beam", "size+animation": "beam", "levitation+shadow": "beam"})
	_shadow_plays(sense, me, idle, "beyond close reach", {
		"size+alchemy": "bolt", "nature+size": "bolt", "size+nature": "bolt",
		"animation+size": "bolt", "size+animation": "bolt", "levitation+shadow": "bolt"})
	_shadow_plays(sense, me, escape, "wait for a steady target before lofting the bench or the moon", {
		"size+alchemy": "bolt", "nature+size": "bolt", "size+nature": "bolt",
		"animation+size": "", "size+animation": "", "levitation+shadow": ""})
	_shadow_plays(sense, me, shield, "front guards deny all ordinary attack plans", {
		"size+alchemy": "", "nature+size": "", "size+nature": "",
		"animation+size": "", "size+animation": "", "levitation+shadow": ""})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "a crossing has no grounded footfall", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene, "no offensive choice disguised as a coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.rubber_carom, rush, "nova").symbols, BOOK.springstep, "the personal spring opens at close range")
	t.eq(decide.call(BOOK.heartwood, runner, "wall").symbols, BOOK.hare_snare, "aim the snare across the run")
	t.eq(decide.call(BOOK.hare_snare, runner, "rune").symbols, BOOK.heartwood, "grow from a footfall")
	t.eq(decide.call(BOOK.marching_prop, runner, "wall").symbols, BOOK.giant_prop, "let a runner meet a tall prop")
	t.eq(decide.call(BOOK.giant_prop, runner, "rune").symbols, BOOK.marching_prop, "animate a prop on the trigger")
	t.eq(decide.call(BOOK.blind_moon, runner, "wall").symbols, BOOK.blind_moon, "raise the shadow across the runner")
	t.eq(decide.call(BOOK.hare_snare, shield, "bolt"), plain, "a Ward defends both tree orders")
	t.eq(decide.call(BOOK.marching_prop, jumper, "rune"), plain, "nothing at the feet while in the air")
	t.eq(decide.call(BOOK.blind_moon, escape, "bolt").symbols, BOOK.smoke_lid, "the runner escapes the moon, choose the opposite order")
	sense.home.set_meta(&"bot_pair_menu", ["levitation+shadow"])
	t.eq(decide.call(BOOK.blind_moon, escape, "bolt"), plain, "a fast runner escapes the moon")
	sense.home.remove_meta(&"bot_pair_menu")
	t.check(is_instance_valid(bench) and not bench.broken and Shelf.take(item), "planning left the same prop available")
	t.check(Shelf.nearest(m.court, me.pos, false).is_empty(), "the last available bench was consumed")
	t.eq(decide.call(BOOK.giant_prop, runner, "wall"), plain, "the absent bench cannot be spent twice")
	t.eq(decide.call(BOOK.marching_prop, runner, "rune"), plain, "both orders require a real prop")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_smoke_tooth_and_iron_against_a_moving_rival() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var turned := quiet.merged({"facing": atan2(axis.x, axis.z)}, true)
	var back := idle.merged({"facing": atan2(axis.x, axis.z)}, true)
	var forgotten := back.duplicate()
	forgotten.erase("facing")
	var none := {"shadow+levitation": "", "shadow+psychic": "", "shadow+lightning": "",
		"lightning+shadow": "", "metal+shadow": "", "shadow+metal": ""}
	_shadow_plays(sense, me, rush, "close contact turns to a ring or a fan", {
		"shadow+levitation": "nova", "shadow+psychic": "burst", "shadow+lightning": "nova",
		"lightning+shadow": "burst", "metal+shadow": "burst", "shadow+metal": "burst"})
	_shadow_plays(sense, me, runner, "make the lane itself hazardous", {
		"shadow+levitation": "rune", "shadow+psychic": "wall", "shadow+lightning": "rune",
		"lightning+shadow": "wall", "metal+shadow": "wall", "shadow+metal": "rune"})
	_shadow_plays(sense, me, quiet, "no whispers from the front", {
		"shadow+levitation": "beam", "shadow+psychic": "", "shadow+lightning": "beam",
		"lightning+shadow": "beam", "metal+shadow": "beam", "shadow+metal": "beam"})
	_shadow_plays(sense, me, turned, "track the turned head by the observed bearing", {"shadow+psychic": "beam"})
	_shadow_plays(sense, me, back, "a turned head at range", {"shadow+psychic": "bolt"})
	_shadow_plays(sense, me, forgotten, "unknown bearing does not mean back turned", {"shadow+psychic": ""})
	_shadow_plays(sense, me, idle, "a distant viewer has time to turn", {
		"shadow+levitation": "bolt", "shadow+psychic": "", "shadow+lightning": "bolt",
		"lightning+shadow": "bolt", "metal+shadow": "bolt", "shadow+metal": "bolt"})
	_shadow_plays(sense, me, shield, "the Ward cuts the line", none)
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "even the fast target needs a footprint", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper, turned, back]:
		_shadow_plays(sense, me, scene, "the sleeve needs a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.blind_moon, runner, "rune").symbols, BOOK.smoke_lid, "veil the next step")
	t.eq(decide.call(BOOK.blind_spot, turned, "beam").symbols, BOOK.whisper_back, "the back is turned")
	t.eq(decide.call(BOOK.ion_thread, runner, "rune").symbols, BOOK.cloud_spark, "hide the charged footfall")
	t.eq(decide.call(BOOK.cloud_spark, runner, "wall").symbols, BOOK.ion_thread, "draw the charged fence")
	t.eq(decide.call(BOOK.iron_mark, runner, "wall").symbols, BOOK.iron_soot, "cover a crossing in filings")
	t.eq(decide.call(BOOK.iron_soot, runner, "rune").symbols, BOOK.iron_mark, "tag the boot for later")
	t.eq(decide.call(BOOK.whisper_back, quiet, "beam"), plain, "a facing target hears the warning")
	t.eq(decide.call(BOOK.whisper_back, forgotten, "bolt"), plain, "no offscreen mind reading")
	t.eq(decide.call(BOOK.iron_soot, shield, "bolt"), plain, "a Ward defends both iron orders")
	t.eq(decide.call(BOOK.cloud_spark, jumper, "rune"), plain, "an airborne leg cannot spring this trap")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_shade_decisions_use_the_actual_floor_and_current_arm() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	runner.open_cut = true
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var clean := runner.merged({"open_cut": false}, true)
	var clean_rush := rush.merged({"open_cut": false}, true)
	var none := {"shadow+necromancy": "", "necromancy+shadow": "", "shadow+life": "",
		"life+shadow": "", "shadow+blood": "", "blood+shadow": ""}
	_shadow_plays(sense, me, rush, "close contact with a cut", {
		"shadow+necromancy": "nova", "necromancy+shadow": "burst", "shadow+life": "nova",
		"life+shadow": "burst", "shadow+blood": "burst", "blood+shadow": "burst"})
	_shadow_plays(sense, me, runner, "a running rival in an empty lane", {
		"shadow+necromancy": "wall", "necromancy+shadow": "wall", "shadow+life": "rune",
		"life+shadow": "wall", "shadow+blood": "rune", "blood+shadow": "wall"})
	_shadow_plays(sense, me, quiet, "resting near the caster", {
		"shadow+necromancy": "beam", "necromancy+shadow": "beam", "shadow+life": "beam",
		"life+shadow": "beam", "shadow+blood": "beam", "blood+shadow": "beam"})
	_shadow_plays(sense, me, idle, "a distant wound", {
		"shadow+necromancy": "bolt", "necromancy+shadow": "bolt", "shadow+life": "bolt",
		"life+shadow": "bolt", "shadow+blood": "bolt", "blood+shadow": "bolt"})
	_shadow_plays(sense, me, clean, "a dark nick needs a visible cut", {"shadow+blood": "", "blood+shadow": "wall"})
	_shadow_plays(sense, me, shield, "the Ward cuts the line", none)
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "no running step in the air", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper, clean]:
		_shadow_plays(sense, me, scene, "the sleeve needs a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.wraith, rush, "burst").symbols, BOOK.shadow_hands, "hands rise from the rival's own shadow")
	t.eq(decide.call(BOOK.dusk_moss, runner, "rune").symbols, BOOK.night_vine, "a snare takes the crossing")
	t.eq(decide.call(BOOK.night_vine, runner, "wall").symbols, BOOK.dusk_moss, "moss grows over the lane")
	t.eq(decide.call(BOOK.red_shutter, runner, "rune").symbols, BOOK.dark_bleed, "use a visible cut")
	t.eq(decide.call(BOOK.dark_bleed, clean, "wall").symbols, BOOK.red_shutter, "switch to the eye shot without a cut")
	t.eq(decide.call(BOOK.dark_bleed, clean, "rune"), plain, "clean skin gives no bleeding trap")
	t.eq(decide.call(BOOK.night_vine, shield, "bolt"), plain, "a Ward defends both living orders")
	t.eq(decide.call(BOOK.wraith, runner, "rune"), plain, "no spent or imaginary remains")
	var staff_side := CastBody.side_of(m.bot.input.wand_hand())
	var arm: VoxelPart = m.wizard(1).f.arm[staff_side].fore
	var before := arm.artery
	arm.artery = 1.0
	_shadow_plays(sense, me, runner, "only Blood first needs the paying arm", {"blood+shadow": "", "shadow+blood": "rune"})
	t.eq(decide.call(BOOK.red_shutter, clean_rush, "burst"), plain, "no safe payment and no enemy wound")
	arm.artery = before
	var donor := m.wizard(0).f
	var part: VoxelPart = donor.by_name.forearmL
	var kept := PackedInt32Array()
	for i in part.fx.size():
		if part.alive[i] and part.fy[i] <= 3:
			kept.append(i)
	donor.sever(part, {"removed":[], "severed":[]}, kept, true)
	part.freeze = true
	part.global_position = (runner.pos as Vector3).slide(UP) + UP*0.24 + axis.cross(UP)*1.27
	await Kit.steps(self,3)
	const Remains := preload("res://scripts/duel/pairs/bone_hands.gd")
	# Keep just the forearm if the model also separated a child hand.
	for segment: VoxelPart in donor.parts:
		if segment != part and segment.severed:
			Remains.spend({"part":segment,"piece":null})
	var stocked := runner.duplicate()
	t.check(part.severed and sense.now(me,stocked).wraith_stock,"a real separated forearm is still available")
	_shadow_plays(sense, me, stocked, "the rune has a body to borrow", {"shadow+necromancy": "rune"})
	t.eq(decide.call(BOOK.shadow_hands, stocked, "rune").symbols, BOOK.wraith, "the cast can spend real remains")
	t.check(not part.has_meta(&"ossuary_spent"), "planning alone leaves the forearm free")
	t.check(Remains.spend({"part":part,"piece":null}), "the body can actually be spent")
	_shadow_plays(sense, me, stocked, "the only forearm has been spent", {"shadow+necromancy": "wall"})
	t.eq(decide.call(BOOK.wraith, stocked, "rune"), plain, "spent remains do not come back for the next plan")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_shadow_binds_the_wand_and_pools_below_a_shield() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var aloft := idle.merged({"airborne": true}, true)
	var floating_guard := shield.merged({"airborne": true}, true)
	var none := {"shadow+arcane": "", "arcane+shadow": "", "shadow+time": "",
		"time+shadow": "", "gravity+shadow": "", "shadow+gravity": ""}
	_shadow_plays(sense, me, rush, "rings and fans at arm's length", {
		"shadow+arcane": "nova", "arcane+shadow": "burst", "shadow+time": "nova",
		"time+shadow": "burst", "gravity+shadow": "burst", "shadow+gravity": "burst"})
	_shadow_plays(sense, me, runner, "a passing rival in a clear lane", {
		"shadow+arcane": "rune", "arcane+shadow": "wall", "shadow+time": "rune",
		"time+shadow": "wall", "gravity+shadow": "wall", "shadow+gravity": "rune"})
	_shadow_plays(sense, me, quiet, "track his stationary hand", {
		"shadow+arcane": "beam", "arcane+shadow": "beam", "shadow+time": "beam",
		"time+shadow": "beam", "gravity+shadow": "beam", "shadow+gravity": "beam"})
	_shadow_plays(sense, me, idle, "a distant target", {
		"shadow+arcane": "bolt", "arcane+shadow": "bolt", "shadow+time": "bolt",
		"time+shadow": "bolt", "gravity+shadow": "bolt", "shadow+gravity": "bolt"})
	_shadow_plays(sense, me, shield, "only a falling smoke marker can pass the front", {
		"shadow+arcane": "", "arcane+shadow": "", "shadow+time": "",
		"time+shadow": "", "gravity+shadow": "bolt", "shadow+gravity": ""})
	_shadow_plays(sense, me, aloft, "gravity needs accessible low ground", {"gravity+shadow": "", "shadow+gravity": "bolt"})
	_shadow_plays(sense, me, floating_guard, "the guard and a jump meet both counters", none)
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "a crossing needs a grounded runner", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper, shield, aloft]:
		_shadow_plays(sense, me, scene, "the sleeve needs a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.blind_ribbon, runner, "rune").symbols, BOOK.dark_wand, "a trap at the drawing hand")
	t.eq(decide.call(BOOK.dark_wand, runner, "wall").symbols, BOOK.blind_ribbon, "a band over the crossing")
	t.eq(decide.call(BOOK.still_smoke, runner, "rune").symbols, BOOK.held_strike, "save the blow for his next stroke")
	t.eq(decide.call(BOOK.held_strike, runner, "wall").symbols, BOOK.still_smoke, "park a screen on the line")
	t.eq(decide.call(BOOK.dark_well, shield, "bolt").symbols, BOOK.heavy_smoke, "land under the guard")
	t.eq(decide.call(BOOK.heavy_smoke, aloft, "bolt").symbols, BOOK.dark_well, "pull from the flank while ground is out of reach")
	t.eq(decide.call(BOOK.blind_ribbon, shield, "bolt"), plain, "no bind through a front guard")
	t.eq(decide.call(BOOK.heavy_smoke, floating_guard, "bolt"), plain, "no damaging choice in this hand")
	t.eq(decide.call(BOOK.held_strike, jumper, "rune"), plain, "do not bury the hold under a jump")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_shadow_hears_a_false_step_and_follows_a_silent_double() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var aloft := idle.merged({"airborne": true}, true)
	var none := {"sound+shadow": "", "shadow+sound": "", "space+shadow": "",
		"shadow+space": "", "illusion+shadow": "", "shadow+illusion": ""}
	_shadow_plays(sense, me, rush, "a close fan or a ring", {
		"sound+shadow": "nova", "shadow+sound": "burst", "space+shadow": "nova",
		"shadow+space": "burst", "illusion+shadow": "burst", "shadow+illusion": "burst"})
	_shadow_plays(sense, me, runner, "a runner enters a curtain or steps on a trap", {
		"sound+shadow": "rune", "shadow+sound": "wall", "space+shadow": "rune",
		"shadow+space": "rune", "illusion+shadow": "wall", "shadow+illusion": "rune"})
	_shadow_plays(sense, me, quiet, "a stationary rival in reach", {
		"sound+shadow": "beam", "shadow+sound": "beam", "space+shadow": "beam",
		"shadow+space": "beam", "illusion+shadow": "beam", "shadow+illusion": "beam"})
	_shadow_plays(sense, me, idle, "the far end of the hall", {
		"sound+shadow": "bolt", "shadow+sound": "bolt", "space+shadow": "bolt",
		"shadow+space": "bolt", "illusion+shadow": "bolt", "shadow+illusion": "bolt"})
	_shadow_plays(sense, me, shield, "no lane against a ready guard", none)
	_shadow_plays(sense, me, aloft, "no safe portal under a jumping rival", {"shadow+space": "", "space+shadow": "bolt"})
	var jumper := runner.merged({"airborne": true}, true)
	_shadow_plays(sense, me, jumper, "a crossing needs a grounded runner", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper, shield, aloft]:
		_shadow_plays(sense, me, scene, "a robe needs a defensive choice", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.mute, runner, "rune").symbols, BOOK.mirror_puff, "turn his footsteps against him")
	t.eq(decide.call(BOOK.mirror_puff, runner, "wall").symbols, BOOK.mute, "screen the crossing with silence")
	t.eq(decide.call(BOOK.shade_step, rush, "nova").symbols, BOOK.cloud_pipe, "send the bank out around the guard")
	t.eq(decide.call(BOOK.cloud_pipe, rush, "burst").symbols, BOOK.shade_step, "push him through his own shadow")
	t.eq(decide.call(BOOK.doppelganger, runner, "wall").symbols, BOOK.fog_troupe, "send false shapes down the lane")
	t.eq(decide.call(BOOK.fog_troupe, runner, "rune").symbols, BOOK.doppelganger, "steal a shadow from the next footfall")
	t.eq(decide.call(BOOK.mute, shield, "bolt"), plain, "no clear shot with this hand")
	t.eq(decide.call(BOOK.fog_troupe, shield, "bolt"), plain, "do not assume a phantom penetrates a guard")
	t.eq(decide.call(BOOK.shade_step, jumper, "rune"), plain, "no trap for a jump")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_shadow_changes_order_for_a_chase_or_a_close_pass() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the delayed observer has a lane"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var still := runner.merged({"vel": Vector3.ZERO}, true)
	var rush := still.merged({"pos": me.pos + axis * 2.6}, true)
	var far := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var jump := runner.merged({"airborne": true}, true)
	var none := {"shadow+chaos": "", "chaos+shadow": "", "shadow+light": "",
		"light+shadow": "", "shadow+alchemy": "", "alchemy+shadow": ""}
	_shadow_plays(sense, me, rush, "a close fan or a ring", {
		"shadow+chaos": "burst", "chaos+shadow": "nova", "shadow+light": "burst",
		"light+shadow": "nova", "shadow+alchemy": "burst", "alchemy+shadow": "nova"})
	_shadow_plays(sense, me, runner, "move through a trap, screen or dust fan", {
		"shadow+chaos": "rune", "chaos+shadow": "wall", "shadow+light": "wall",
		"light+shadow": "wall", "shadow+alchemy": "rune", "alchemy+shadow": "burst"})
	_shadow_plays(sense, me, still, "hold a line to the stationary body", {
		"shadow+chaos": "beam", "chaos+shadow": "beam", "shadow+light": "beam",
		"light+shadow": "beam", "shadow+alchemy": "beam", "alchemy+shadow": "beam"})
	var rays := _shadow_plays(sense, me, far, "a distant moving target", {
		"shadow+chaos": "bolt", "chaos+shadow": "bolt", "shadow+light": "bolt",
		"light+shadow": "bolt", "shadow+alchemy": "bolt", "alchemy+shadow": "bolt"})
	for key: String in rays:
		t.eq(bool(rays[key].get("instant", false)), key == "light+shadow", "only a known light needle needs no lead")
	_shadow_plays(sense, me, jump, "do not set a foot trap or low burst for a jump", none)
	for seen: Dictionary in [rush, runner, still, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "keep the charge against a guard", none)
		_shadow_plays(sense, me, seen, "no attack drawn as a protective coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "the book limits the ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.dusk_draw, runner, "rune").symbols, BOOK.twilight_lottery, "lay a hidden payload underfoot")
	t.eq(decide.call(BOOK.twilight_lottery, runner, "wall").symbols, BOOK.dusk_draw, "roll a shadow screen")
	t.eq(decide.call(BOOK.dark_adapt, rush, "burst").symbols, BOOK.blackout, "make a close threat turn away")
	t.eq(decide.call(BOOK.blackout, rush, "nova").symbols, BOOK.dark_adapt, "prepare wide pupils for a second light")
	t.eq(decide.call(BOOK.charcoal_dust, runner, "rune").symbols, BOOK.charcoal_print, "leave a brittle print")
	t.eq(decide.call(BOOK.charcoal_print, runner, "burst").symbols, BOOK.charcoal_dust, "drop dust in the runner's path")
	t.eq(decide.call(BOOK.dusk_draw, jump, "wall"), plain, "a runner needs the ground")
	t.eq(decide.call(BOOK.blackout, far.merged({"ward": true}, true), "bolt"), plain, "the pane still stands")
	t.eq(decide.call(["crescent"], runner, "rune"), plain, "one glyph cannot order a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_shadows_need_a_prop_for_the_rising_copy() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the delayed observer has a lane"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.93, 0.78, 0.44)
	var at: Vector3 = (me.pos as Vector3).slide(UP) + Vector3.BACK * 1.9
	var seat := Breakable.make(m.court, "env_bench", "wood", at, 0.0, shape, UP * 0.39, [], {}, false)
	await Kit.steps(self, 3)
	t.check(is_instance_valid(seat), "a real prop within reach")
	t.eq(Pairs.forms_of(["Y"]), ["tether"], "the plain Nature tether stays separate")
	t.eq(Pairs.in_book(BOOK.nightshade, ["tether"]), ["nature+"], "neither order takes the tether")
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var still := runner.merged({"vel": Vector3.ZERO}, true)
	var rush := still.merged({"pos": me.pos + axis * 2.6}, true)
	var far := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var jump := runner.merged({"airborne": true}, true)
	var none := {"shadow+nature": "", "nature+shadow": "", "shadow+animation": "",
		"animation+shadow": "", "shadow+beasts": "", "beasts+shadow": ""}
	_shadow_plays(sense, me, rush, "a close fan or a ring", {
		"shadow+nature": "burst", "nature+shadow": "nova", "shadow+animation": "burst",
		"animation+shadow": "nova", "shadow+beasts": "burst", "beasts+shadow": "nova"})
	_shadow_plays(sense, me, runner, "a runner calls for a trap or screen", {
		"shadow+nature": "rune", "nature+shadow": "wall", "shadow+animation": "wall",
		"animation+shadow": "wall", "shadow+beasts": "rune", "beasts+shadow": "rune"})
	_shadow_plays(sense, me, still, "hold a line to the stationary body", {
		"shadow+nature": "beam", "nature+shadow": "beam", "shadow+animation": "beam",
		"animation+shadow": "beam", "shadow+beasts": "beam", "beasts+shadow": "beam"})
	_shadow_plays(sense, me, far, "a distant moving target", {
		"shadow+nature": "bolt", "nature+shadow": "bolt", "shadow+animation": "bolt",
		"animation+shadow": "bolt", "shadow+beasts": "bolt", "beasts+shadow": "bolt"})
	_shadow_plays(sense, me, jump, "do not set a foot trap or low burst for a jump", none)
	for seen: Dictionary in [rush, runner, still, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "keep the charge against a guard", none)
		_shadow_plays(sense, me, seen, "no attack drawn as a protective coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "the book limits the ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.bramble_hide, runner, "rune").symbols, BOOK.nightshade, "force the poison trap")
	t.eq(decide.call(BOOK.nightshade, runner, "wall").symbols, BOOK.bramble_hide, "force the hedge")
	t.eq(decide.call(BOOK.prop_shadow, rush, "burst").symbols, BOOK.cloth_wake, "wake cloth")
	t.eq(decide.call(BOOK.cloth_wake, rush, "nova").symbols, BOOK.prop_shadow, "raise furniture shadows")
	t.eq(decide.call(BOOK.smoke_foldling, rush, "burst").symbols, BOOK.dusk_hound, "two hounds")
	t.eq(decide.call(BOOK.dusk_hound, rush, "nova").symbols, BOOK.smoke_foldling, "a ring of cover")
	t.eq(decide.call(BOOK.nightshade, jump, "rune"), plain, "the runner needs the ground")
	t.eq(decide.call(BOOK.prop_shadow, far.merged({"ward": true}, true), "bolt"), plain, "wait for the pane to fall")
	t.eq(decide.call(["Y"], runner, "rune"), plain, "a single Nature glyph has no pair attack")
	var reserved := []
	for item: Node in Breakable.all + Breakable.pieces:
		if is_instance_valid(item) and m.court.is_ancestor_of(item) and not item.has_meta(&"ord_woken_prop"):
			reserved.append(item)
			item.set_meta(&"ord_woken_prop", self)
	_shadow_plays(sense, me, rush, "no unclaimed prop", {"animation+shadow": "", "shadow+animation": "burst"})
	t.eq(decide.call(BOOK.prop_shadow, rush, "nova"), plain, "no furniture to wake")
	for item: Node in reserved:
		item.remove_meta(&"ord_woken_prop")
	t.eq(decide.call(BOOK.cloth_wake, rush, "nova").symbols, BOOK.prop_shadow, "the same stock becomes usable again")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_necromancy_chooses_a_charge_or_a_carrier_for_the_same_book() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the delayed observer has a lane"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var still := runner.merged({"vel": Vector3.ZERO}, true)
	var rush := still.merged({"pos": me.pos + axis * 2.6}, true)
	var far := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var jump := runner.merged({"airborne": true}, true)
	var none := {"lightning+necromancy": "", "necromancy+lightning": "", "levitation+necromancy": "",
		"necromancy+levitation": "", "metal+necromancy": "", "necromancy+metal": ""}
	_shadow_plays(sense, me, rush, "a close fan or a ring", {
		"lightning+necromancy": "nova", "necromancy+lightning": "burst", "levitation+necromancy": "nova",
		"necromancy+levitation": "nova", "metal+necromancy": "burst", "necromancy+metal": "nova"})
	_shadow_plays(sense, me, runner, "put the threat across a grounded runner", {
		"lightning+necromancy": "wall", "necromancy+lightning": "wall", "levitation+necromancy": "wall",
		"necromancy+levitation": "rune", "metal+necromancy": "wall", "necromancy+metal": "wall"})
	_shadow_plays(sense, me, still, "hold a line to the stationary body", {
		"lightning+necromancy": "beam", "necromancy+lightning": "beam", "levitation+necromancy": "beam",
		"necromancy+levitation": "beam", "metal+necromancy": "beam", "necromancy+metal": "beam"})
	var shots := _shadow_plays(sense, me, far, "a distant moving target", {
		"lightning+necromancy": "bolt", "necromancy+lightning": "bolt", "levitation+necromancy": "bolt",
		"necromancy+levitation": "bolt", "metal+necromancy": "bolt", "necromancy+metal": "bolt"})
	for key: String in shots:
		t.eq(bool(shots[key].get("instant", false)), key == "lightning+necromancy", "only the chain needs no lead")
	_shadow_plays(sense, me, jump, "save a low attack for a grounded runner", none)
	for seen: Dictionary in [rush, runner, still, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "keep the charge against a guard", none)
		_shadow_plays(sense, me, seen, "no attack drawn as a protective coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "the book limits the ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.galvanism, rush, "nova").symbols, BOOK.grave_current, "charge a circle of bodies")
	t.eq(decide.call(BOOK.grave_current, rush, "burst").symbols, BOOK.galvanism, "send a fan of charged bones")
	t.eq(decide.call(BOOK.hoist, runner, "wall").symbols, BOOK.air_skeleton, "prepare an overhead watcher")
	t.eq(decide.call(BOOK.air_skeleton, runner, "rune").symbols, BOOK.hoist, "lift by the collar")
	t.eq(decide.call(BOOK.scavenger, rush, "burst").symbols, BOOK.iron_hunter, "seed the rush with iron")
	t.eq(decide.call(BOOK.iron_hunter, rush, "nova").symbols, BOOK.scavenger, "gather iron for an armoured guard")
	t.eq(decide.call(BOOK.galvanism, jump, "wall"), plain, "a runner needs the ground")
	t.eq(decide.call(BOOK.hoist, far.merged({"ward": true}, true), "bolt"), plain, "the pane still stands")
	t.eq(decide.call(["star"], runner, "wall"), plain, "one glyph cannot order a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_necromancy_offers_two_distinct_replies_per_book() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the delayed observer has a lane"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var still := runner.merged({"vel": Vector3.ZERO}, true)
	var rush := still.merged({"pos": me.pos + axis * 2.6}, true)
	var far := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var jump := runner.merged({"airborne": true}, true)
	var none := {"necromancy+psychic": "", "psychic+necromancy": "", "necromancy+life": "",
		"life+necromancy": "", "necromancy+blood": "", "blood+necromancy": ""}
	_shadow_plays(sense, me, rush, "a close fan or a ring", {
		"necromancy+psychic": "nova", "psychic+necromancy": "burst", "necromancy+life": "burst",
		"life+necromancy": "nova", "necromancy+blood": "burst", "blood+necromancy": "burst"})
	_shadow_plays(sense, me, runner, "put the threat across a grounded runner", {
		"necromancy+psychic": "wall", "psychic+necromancy": "wall", "necromancy+life": "rune",
		"life+necromancy": "wall", "necromancy+blood": "rune", "blood+necromancy": "wall"})
	_shadow_plays(sense, me, still, "hold a line to the stationary body", {
		"necromancy+psychic": "beam", "psychic+necromancy": "beam", "necromancy+life": "beam",
		"life+necromancy": "beam", "necromancy+blood": "beam", "blood+necromancy": "beam"})
	var shots := _shadow_plays(sense, me, far, "a distant moving target", {
		"necromancy+psychic": "bolt", "psychic+necromancy": "bolt", "necromancy+life": "bolt",
		"life+necromancy": "bolt", "necromancy+blood": "bolt", "blood+necromancy": "bolt"})
	for key: String in shots:
		t.eq(bool(shots[key].get("instant", false)), false, "these physical carriers need a lead")
	_shadow_plays(sense, me, jump, "save a low attack for a grounded runner", none)
	for seen: Dictionary in [rush, runner, still, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "keep the charge against a guard", none)
		_shadow_plays(sense, me, seen, "no attack drawn as a protective coat", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "the book limits the ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.gaze_puppet, rush, "nova").symbols, BOOK.hand_puppet, "reach all around with the hand")
	t.eq(decide.call(BOOK.hand_puppet, rush, "burst").symbols, BOOK.gaze_puppet, "catch a facing rush")
	t.eq(decide.call(BOOK.burial, runner, "rune").symbols, BOOK.overgrowth, "wait for a step")
	t.eq(decide.call(BOOK.overgrowth, runner, "wall").symbols, BOOK.burial, "seal a crossing")
	t.eq(decide.call(BOOK.ghoul, runner, "rune").symbols, BOOK.bone_splinter, "put a claw underfoot")
	t.eq(decide.call(BOOK.bone_splinter, runner, "wall").symbols, BOOK.ghoul, "spend blood on a curtain")
	t.eq(decide.call(BOOK.hand_puppet, rush.merged({"facing": runner.facing + PI}, true), "burst"), plain, "the eyes turned away")
	t.eq(decide.call(["star"], runner, "wall"), plain, "one glyph cannot order a pair")
	var owner := m.wizard(1).f
	var reserve := owner.blood
	owner.blood = float(Tuning.value("pairs.blood_bot").reserve) - 1.0
	t.eq(decide.call(BOOK.bone_splinter, runner, "wall"), plain, "the hand cannot afford this order")
	t.eq(decide.call(BOOK.ghoul, runner, "rune").symbols, BOOK.bone_splinter, "the reversed order needs no cut")
	owner.blood = reserve
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_bones_steady_ground_and_time_read_the_same_live_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var guard := far.merged({"ward": true}, true)
	var none := {"necromancy+arcane": "", "arcane+necromancy": "", "necromancy+time": "",
		"time+necromancy": "", "necromancy+gravity": "", "gravity+necromancy": ""}
	_shadow_plays(sense, me, rush, "read a charge before a crossing", {
		"necromancy+arcane": "nova", "arcane+necromancy": "nova", "necromancy+time": "nova",
		"time+necromancy": "burst", "necromancy+gravity": "nova", "gravity+necromancy": "nova"})
	_shadow_plays(sense, me, runner, "a runner gives away the next step", {
		"necromancy+arcane": "wall", "arcane+necromancy": "burst", "necromancy+time": "rune",
		"time+necromancy": "wall", "necromancy+gravity": "wall", "gravity+necromancy": "wall"})
	_shadow_plays(sense, me, rest, "pin the lane after the target stops", {
		"necromancy+arcane": "beam", "arcane+necromancy": "beam", "necromancy+time": "beam",
		"time+necromancy": "beam", "necromancy+gravity": "beam", "gravity+necromancy": "beam"})
	_shadow_plays(sense, me, far, "send a bolt at a distant target", {
		"necromancy+arcane": "bolt", "arcane+necromancy": "bolt", "necromancy+time": "bolt",
		"time+necromancy": "bolt", "necromancy+gravity": "bolt", "gravity+necromancy": "bolt"})
	_shadow_plays(sense, me, guard, "only falling bones can bypass a frontal guard",
		none.merged({"gravity+necromancy": "bolt"}, true))
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "save the ground trap", none)
	_shadow_plays(sense, me, far.merged({"vel": runner.vel}, true), "wait for the distant runner to stop",
		{"necromancy+gravity": "", "gravity+necromancy": ""})
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen, "no reason to coat a melee hand", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.ivory_frame, runner, "wall").symbols, BOOK.gravepost, "plant the heavy defender")
	t.eq(choose.call(BOOK.gravepost, runner, "burst").symbols, BOOK.ivory_frame, "build a brittle frame")
	t.eq(choose.call(BOOK.rewind, runner, "rune").symbols, BOOK.tracker, "haunt the feet")
	t.eq(choose.call(BOOK.tracker, runner, "wall").symbols, BOOK.rewind, "lift the fallen bones")
	t.eq(choose.call(BOOK.walking_well, guard, "bolt").symbols, BOOK.bone_hail, "come down behind the guard")
	t.eq(choose.call(BOOK.walking_well, guard.merged({"airborne": true}, true), "bolt"), plain, "no grounded target")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_bone_can_be_spent_on_ground_disguise_or_sound() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"necromancy+alchemy": "", "alchemy+necromancy": "", "necromancy+illusion": "",
		"illusion+necromancy": "", "necromancy+sound": "", "sound+necromancy": ""}
	_shadow_plays(sense, me, rush, "choose the close counter first", {
		"necromancy+alchemy": "burst", "alchemy+necromancy": "nova", "necromancy+illusion": "nova",
		"illusion+necromancy": "nova", "necromancy+sound": "nova", "sound+necromancy": "nova"})
	_shadow_plays(sense, me, runner, "use the order that controls a crossing", {
		"necromancy+alchemy": "wall", "alchemy+necromancy": "rune", "necromancy+illusion": "rune",
		"illusion+necromancy": "wall", "necromancy+sound": "wall", "sound+necromancy": "burst"})
	_shadow_plays(sense, me, rest, "watch the stationary caster", {
		"necromancy+alchemy": "beam", "alchemy+necromancy": "beam", "necromancy+illusion": "beam",
		"illusion+necromancy": "beam", "necromancy+sound": "beam", "sound+necromancy": "beam"})
	_shadow_plays(sense, me, far, "lead the distant shot", {
		"necromancy+alchemy": "bolt", "alchemy+necromancy": "bolt", "necromancy+illusion": "bolt",
		"illusion+necromancy": "bolt", "necromancy+sound": "bolt", "sound+necromancy": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "do not spend on a frontal guard", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.boneyard, runner, "wall").symbols, BOOK.calcify, "turn the crossing into bone")
	t.eq(choose.call(BOOK.calcify, runner, "rune").symbols, BOOK.boneyard, "wake the path underfoot")
	t.eq(choose.call(BOOK.false_muster, runner, "rune").symbols, BOOK.borrowed_robe, "a guard wearing the summoner's gear")
	t.eq(choose.call(BOOK.borrowed_robe, runner, "wall").symbols, BOOK.false_muster, "a real threat among false ones")
	t.eq(choose.call(BOOK.rattle, runner, "wall").symbols, BOOK.clatter, "let the dead sound the crossing")
	t.eq(choose.call(BOOK.clatter, runner, "burst").symbols, BOOK.rattle, "shake a runner's skeleton")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_the_bone_lesson_reads_a_step_a_gaze_and_a_real_prop() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"necromancy+nature": "", "nature+necromancy": "", "necromancy+light": "",
		"light+necromancy": "", "necromancy+animation": "", "animation+necromancy": ""}
	_shadow_plays(sense, me, rush, "turn the oncoming rush", {
		"necromancy+nature": "nova", "nature+necromancy": "burst", "necromancy+light": "nova",
		"light+necromancy": "nova", "necromancy+animation": "nova", "animation+necromancy": "nova"})
	_shadow_plays(sense, me, runner, "follow the feet on a crossing", {
		"necromancy+nature": "rune", "nature+necromancy": "wall", "necromancy+light": "wall",
		"light+necromancy": "rune", "necromancy+animation": "wall", "animation+necromancy": "burst"})
	_shadow_plays(sense, me, rest, "stay on a planted target", {
		"necromancy+nature": "beam", "nature+necromancy": "beam", "necromancy+light": "beam",
		"light+necromancy": "beam", "necromancy+animation": "beam", "animation+necromancy": "beam"})
	var distant := _shadow_plays(sense, me, far, "read the distant runner", {
		"necromancy+nature": "bolt", "nature+necromancy": "bolt", "necromancy+light": "bolt",
		"light+necromancy": "bolt", "necromancy+animation": "bolt", "animation+necromancy": "bolt"})
	t.check(distant.get("light+necromancy", {}).get("instant", false), "the flash does not lead its target")
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "hold off against a guard", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.grave_jaw, runner, "rune").symbols, BOOK.grave_pollen, "seed a cloud before the step")
	t.eq(choose.call(BOOK.grave_pollen, runner, "wall").symbols, BOOK.grave_jaw, "block the stride with a flower")
	t.eq(choose.call(BOOK.xray, runner, "wall").symbols, BOOK.stare, "put the stare in the way")
	t.eq(choose.call(BOOK.stare, runner, "rune").symbols, BOOK.xray, "reveal the runner's break")
	t.eq(choose.call(BOOK.usurp, runner, "wall").symbols, BOOK.wielded, "let the dead take up a tool")
	t.eq(choose.call(BOOK.wielded, runner, "burst").symbols, BOOK.usurp, "seize moving props")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_hatched_bird_a_roll_and_a_water_line_have_distinct_openings() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"necromancy+beasts": "", "beasts+necromancy": "", "necromancy+chaos": "",
		"chaos+necromancy": "", "water+beasts": "", "beasts+water": ""}
	_shadow_plays(sense, me, rush, "read a rush before the runner leaves", {
		"necromancy+beasts": "nova", "beasts+necromancy": "nova", "necromancy+chaos": "nova",
		"chaos+necromancy": "nova", "water+beasts": "nova", "beasts+water": "burst"})
	_shadow_plays(sense, me, runner, "anticipate a landing", {
		"necromancy+beasts": "wall", "beasts+necromancy": "rune", "necromancy+chaos": "wall",
		"chaos+necromancy": "burst", "water+beasts": "rune", "beasts+water": "wall"})
	_shadow_plays(sense, me, rest, "face a still opponent", {
		"necromancy+beasts": "beam", "beasts+necromancy": "beam", "necromancy+chaos": "beam",
		"chaos+necromancy": "beam", "water+beasts": "beam", "beasts+water": "beam"})
	_shadow_plays(sense, me, far, "track a distant target", {
		"necromancy+beasts": "bolt", "beasts+necromancy": "bolt", "necromancy+chaos": "bolt",
		"chaos+necromancy": "bolt", "water+beasts": "bolt", "beasts+water": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "save the summon against a raised guard", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.deathmark, runner, "wall").symbols, BOOK.carrion, "guard a crossing against scavengers")
	t.eq(choose.call(BOOK.carrion, runner, "rune").symbols, BOOK.deathmark, "set a bite at the next footfall")
	t.eq(choose.call(BOOK.grave_draw, runner, "wall").symbols, BOOK.lottery_bones, "stand the dead along the crossing")
	t.eq(choose.call(BOOK.lottery_bones, runner, "burst").symbols, BOOK.grave_draw, "name a landing for the roll")
	t.eq(choose.call(BOOK.leapfrog, runner, "rune").symbols, BOOK.eel, "mark a pool on the path")
	t.eq(choose.call(BOOK.eel, runner, "wall").symbols, BOOK.leapfrog, "send a bouncing threat across it")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_bone_portal_a_size_change_and_a_dive_read_their_openings() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"space+necromancy": "", "telekinesis+space": "", "size+beasts": "",
		"beasts+size": "", "air+beasts": "", "beasts+air": ""}
	_shadow_plays(sense, me, rush, "choose an answer to the close rush", {
		"space+necromancy": "nova", "telekinesis+space": "nova", "size+beasts": "burst",
		"beasts+size": "nova", "air+beasts": "nova", "beasts+air": "burst"})
	_shadow_plays(sense, me, runner, "read a crossing", {
		"space+necromancy": "wall", "telekinesis+space": "rune", "size+beasts": "wall",
		"beasts+size": "rune", "air+beasts": "rune", "beasts+air": "wall"})
	_shadow_plays(sense, me, rest, "face a planted foe", {
		"space+necromancy": "beam", "telekinesis+space": "beam", "size+beasts": "beam",
		"beasts+size": "beam", "air+beasts": "beam", "beasts+air": "beam"})
	_shadow_plays(sense, me, far, "lead at distance", {
		"space+necromancy": "bolt", "telekinesis+space": "bolt", "size+beasts": "bolt",
		"beasts+size": "bolt", "air+beasts": "bolt", "beasts+air": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "a clear frontal guard holds the charge", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	# The portal and wrist spell share Space, but their other signs
	# differ. Require both real signs and reject each incomplete hand.
	t.eq(choose.call(BOOK.pickpocket, runner, "wall"), plain, "no bones in a wrist-only hand")
	t.eq(choose.call(BOOK.remote_raise, runner, "rune"), plain, "no pull in a bone-only hand")
	t.eq(choose.call(BOOK.remote_raise, runner, "wall").symbols, BOOK.remote_raise, "open the long gate")
	t.eq(choose.call(BOOK.pickpocket, runner, "rune").symbols, BOOK.pickpocket, "catch a hand crossing the line")
	t.eq(choose.call(BOOK.size_thief, runner, "wall").symbols, BOOK.wyrm, "give the wyrm room")
	t.eq(choose.call(BOOK.wyrm, runner, "rune").symbols, BOOK.size_thief, "wait for a footfall to steal height")
	t.eq(choose.call(BOOK.stoop, runner, "rune").symbols, BOOK.gull, "cut across the wind")
	t.eq(choose.call(BOOK.gull, runner, "wall").symbols, BOOK.stoop, "dive behind cover")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_summon_behind_cover_or_meet_a_runner_on_the_ice() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"earth+beasts": "", "beasts+earth": "", "ice+beasts": "",
		"beasts+ice": "", "telekinesis+beasts": "", "beasts+telekinesis": ""}
	_shadow_plays(sense, me, rush, "meet the rush", {
		"earth+beasts": "nova", "beasts+earth": "burst", "ice+beasts": "burst",
		"beasts+ice": "nova", "telekinesis+beasts": "nova", "beasts+telekinesis": "nova"})
	_shadow_plays(sense, me, runner, "threaten the next step", {
		"earth+beasts": "rune", "beasts+earth": "wall", "ice+beasts": "rune",
		"beasts+ice": "wall", "telekinesis+beasts": "wall", "beasts+telekinesis": "rune"})
	_shadow_plays(sense, me, rest, "aim through the stationary target", {
		"earth+beasts": "beam", "beasts+earth": "beam", "ice+beasts": "beam",
		"beasts+ice": "beam", "telekinesis+beasts": "beam", "beasts+telekinesis": "beam"})
	_shadow_plays(sense, me, far, "watch the straight line at a distance", {
		"earth+beasts": "bolt", "beasts+earth": "bolt", "ice+beasts": "bolt",
		"beasts+ice": "bolt", "telekinesis+beasts": "bolt", "beasts+telekinesis": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "respect the guard before committing a summon", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.stone_box, runner, "rune").symbols, BOOK.mole, "let the mole follow a footfall")
	t.eq(choose.call(BOOK.mole, runner, "wall").symbols, BOOK.stone_box, "roll the cover into place")
	t.eq(choose.call(BOOK.skater, runner, "rune").symbols, BOOK.ice_egg, "prepare a real egg")
	t.eq(choose.call(BOOK.ice_egg, runner, "wall").symbols, BOOK.skater, "catch the edge of the skid")
	t.eq(choose.call(BOOK.retriever, runner, "wall").symbols, BOOK.falcon, "steer the bird on contact")
	t.eq(choose.call(BOOK.falcon, runner, "rune").symbols, BOOK.retriever, "fetch the wand on a crossing")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_biting_cloth_running_charge_and_iron_need_different_openings() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blades+beasts": "", "beasts+blades": "", "lightning+beasts": "",
		"beasts+lightning": "", "metal+beasts": "", "beasts+metal": ""}
	_shadow_plays(sense, me, rush, "read the charge", {
		"blades+beasts": "nova", "beasts+blades": "nova", "lightning+beasts": "nova",
		"beasts+lightning": "burst", "metal+beasts": "nova", "beasts+metal": "burst"})
	_shadow_plays(sense, me, runner, "catch the runner ahead", {
		"blades+beasts": "rune", "beasts+blades": "wall", "lightning+beasts": "rune",
		"beasts+lightning": "wall", "metal+beasts": "wall", "beasts+metal": "rune"})
	_shadow_plays(sense, me, rest, "watch a stationary rival", {
		"blades+beasts": "beam", "beasts+blades": "beam", "lightning+beasts": "beam",
		"beasts+lightning": "beam", "metal+beasts": "beam", "beasts+metal": "beam"})
	_shadow_plays(sense, me, far, "follow a distant target", {
		"blades+beasts": "bolt", "beasts+blades": "bolt", "lightning+beasts": "bolt",
		"beasts+lightning": "bolt", "metal+beasts": "bolt", "beasts+metal": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "no open angle into a ward", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.mantis, runner, "rune").symbols, BOOK.cloth_beast, "fold a real cut")
	t.eq(choose.call(BOOK.cloth_beast, runner, "wall").symbols, BOOK.mantis, "send a blade hunter")
	t.eq(choose.call(BOOK.feral_shock, runner, "rune").symbols, BOOK.static_fur, "make a sprint feed the charge")
	t.eq(choose.call(BOOK.static_fur, runner, "wall").symbols, BOOK.feral_shock, "trace a conducting route")
	t.eq(choose.call(BOOK.iron_beetle, runner, "wall").symbols, BOOK.iron_mite, "put a mite in the way")
	t.eq(choose.call(BOOK.iron_mite, runner, "rune").symbols, BOOK.iron_beetle, "hang weight from a crossing arm")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_leash_a_delayed_song_and_a_gravity_drop_read_the_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"arcane+beasts": "", "beasts+arcane": "", "time+beasts": "",
		"beasts+time": "", "gravity+beasts": "", "beasts+gravity": ""}
	_shadow_plays(sense, me, rush, "time the rush", {
		"arcane+beasts": "nova", "beasts+arcane": "nova", "time+beasts": "burst",
		"beasts+time": "nova", "gravity+beasts": "nova", "beasts+gravity": "nova"})
	_shadow_plays(sense, me, runner, "use the visible crossing", {
		"arcane+beasts": "wall", "beasts+arcane": "rune", "time+beasts": "rune",
		"beasts+time": "wall", "gravity+beasts": "wall", "beasts+gravity": "rune"})
	_shadow_plays(sense, me, rest, "take the stationary opening", {
		"arcane+beasts": "beam", "beasts+arcane": "beam", "time+beasts": "beam",
		"beasts+time": "beam", "gravity+beasts": "bolt", "beasts+gravity": "beam"})
	_shadow_plays(sense, me, far, "wait for the far mark", {
		"arcane+beasts": "bolt", "beasts+arcane": "bolt", "time+beasts": "bolt",
		"beasts+time": "bolt", "gravity+beasts": "beam", "beasts+gravity": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	var overhead := ["nova", "wall", "bolt", "beam"]
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "a guard screens the frontal attacks", none.merged({"gravity+beasts": overhead.pop_front()}, true))
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.locked_fold, runner, "wall").symbols, BOOK.white_leash, "guard the lane with a leash")
	t.eq(choose.call(BOOK.white_leash, runner, "rune").symbols, BOOK.locked_fold, "hold the shape under pressure")
	t.eq(choose.call(BOOK.mockingbird, runner, "rune").symbols, BOOK.quickling, "make the beast grow on a step")
	t.eq(choose.call(BOOK.quickling, runner, "wall").symbols, BOOK.mockingbird, "set the listener over the lane")
	t.eq(choose.call(BOOK.stargrains, runner, "wall").symbols, BOOK.rider, "drop the rider across a grounded rush")
	t.eq(choose.call(BOOK.rider, runner, "rune").symbols, BOOK.stargrains, "surround the crossing with motes")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_floating_shapes_a_tamer_and_a_transformation_compete_for_a_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"levitation+beasts": "", "beasts+levitation": "", "psychic+beasts": "",
		"beasts+psychic": "", "alchemy+beasts": "", "beasts+alchemy": ""}
	_shadow_plays(sense, me, rush, "sense a rush", {
		"levitation+beasts": "nova", "beasts+levitation": "nova", "psychic+beasts": "nova",
		"beasts+psychic": "burst", "alchemy+beasts": "nova", "beasts+alchemy": "burst"})
	_shadow_plays(sense, me, runner, "lead a running target", {
		"levitation+beasts": "wall", "beasts+levitation": "rune", "psychic+beasts": "wall",
		"beasts+psychic": "rune", "alchemy+beasts": "rune", "beasts+alchemy": "wall"})
	_shadow_plays(sense, me, rest, "control the stationary lane", {
		"levitation+beasts": "beam", "beasts+levitation": "beam", "psychic+beasts": "beam",
		"beasts+psychic": "beam", "alchemy+beasts": "beam", "beasts+alchemy": "beam"})
	_shadow_plays(sense, me, far, "lead at distance", {
		"levitation+beasts": "bolt", "beasts+levitation": "bolt", "psychic+beasts": "bolt",
		"beasts+psychic": "bolt", "alchemy+beasts": "bolt", "beasts+alchemy": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.juggler, runner, "wall").symbols, BOOK.paper_jelly, "let the jelly descend")
	t.eq(choose.call(BOOK.paper_jelly, runner, "rune").symbols, BOOK.juggler, "catch the first footfall")
	t.eq(choose.call(BOOK.panic_bite, runner, "wall").symbols, BOOK.tamer, "put the tamer on patrol")
	t.eq(choose.call(BOOK.tamer, runner, "rune").symbols, BOOK.panic_bite, "wait for a bite")
	t.eq(choose.call(BOOK.fish, runner, "rune").symbols, BOOK.scaled_awake, "seed a scale on the ground")
	t.eq(choose.call(BOOK.scaled_awake, runner, "wall").symbols, BOOK.fish, "cross the path with a fish")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_tail_a_blood_price_and_a_call_each_reward_a_different_order() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"life+beasts": "", "beasts+life": "", "blood+beasts": "",
		"beasts+blood": "", "sound+beasts": "", "beasts+sound": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"life+beasts": "nova", "beasts+life": "nova", "blood+beasts": "burst",
		"beasts+blood": "nova", "sound+beasts": "nova", "beasts+sound": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"life+beasts": "rune", "beasts+life": "wall", "blood+beasts": "wall",
		"beasts+blood": "rune", "sound+beasts": "wall", "beasts+sound": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"life+beasts": "beam", "beasts+life": "beam", "blood+beasts": "beam",
		"beasts+blood": "beam", "sound+beasts": "beam", "beasts+sound": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"life+beasts": "bolt", "beasts+life": "bolt", "blood+beasts": "bolt",
		"beasts+blood": "bolt", "sound+beasts": "bolt", "beasts+sound": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.mender, runner, "rune").symbols, BOOK.vine_tail, "wait for a tail to catch a runner")
	t.eq(choose.call(BOOK.vine_tail, runner, "wall").symbols, BOOK.mender, "guard the lane with the mender")
	t.eq(choose.call(BOOK.mosquito, runner, "wall").symbols, BOOK.blood_hound, "intercept a crossing with the hound")
	t.eq(choose.call(BOOK.blood_hound, runner, "rune").symbols, BOOK.mosquito, "feed on a footfall")
	t.eq(choose.call(BOOK.howler, runner, "wall").symbols, BOOK.bat, "fly the bat through the line")
	t.eq(choose.call(BOOK.bat, runner, "rune").symbols, BOOK.howler, "set a howler at the next step")
	var owner := m.wizard(1).f
	var saved_blood := owner.blood
	owner.blood = float(Tuning.value("pairs.blood_bot").reserve) - 1.0
	t.eq(choose.call(BOOK.mosquito, runner, "wall"), plain, "do not spend the last blood on a hound")
	t.eq(choose.call(BOOK.blood_hound, runner, "rune").symbols, BOOK.mosquito, "the reversed order is affordable")
	owner.blood = saved_blood
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_hunters_hide_in_the_wound_the_ground_and_the_light() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"illusion+beasts": "", "beasts+illusion": "", "nature+beasts": "",
		"beasts+nature": "", "light+beasts": "", "beasts+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"illusion+beasts": "nova", "beasts+illusion": "nova", "nature+beasts": "nova",
		"beasts+nature": "burst", "light+beasts": "nova", "beasts+light": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"illusion+beasts": "wall", "beasts+illusion": "rune", "nature+beasts": "wall",
		"beasts+nature": "rune", "light+beasts": "wall", "beasts+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"illusion+beasts": "beam", "beasts+illusion": "beam", "nature+beasts": "beam",
		"beasts+nature": "beam", "light+beasts": "beam", "beasts+light": "beam"})
	var distant := _shadow_plays(sense, me, far, "a clear shot at range", {
		"illusion+beasts": "bolt", "beasts+illusion": "bolt", "nature+beasts": "bolt",
		"beasts+nature": "bolt", "light+beasts": "bolt", "beasts+light": "bolt"})
	t.check(distant.get("light+beasts", {}).get("instant", false), "the lure is a ray of light")
	t.check(not distant.get("beasts+light", {}).get("instant", false), "the flying body takes time to travel")
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.flanker, runner, "wall").symbols, BOOK.shuffle_pack, "exchange behind an image")
	t.eq(choose.call(BOOK.shuffle_pack, runner, "rune").symbols, BOOK.flanker, "show the decoy at the wound")
	t.eq(choose.call(BOOK.root_lurker, runner, "wall").symbols, BOOK.thorn_ball, "roll through a gap")
	t.eq(choose.call(BOOK.thorn_ball, runner, "rune").symbols, BOOK.root_lurker, "wait under a footstep")
	t.eq(choose.call(BOOK.firefly, runner, "wall").symbols, BOOK.moths, "light the route")
	t.eq(choose.call(BOOK.moths, runner, "rune").symbols, BOOK.firefly, "set a flying light at a crossing")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_the_book_reads_a_real_prop_the_available_pack_and_the_fated_landing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"animation+beasts": "", "beasts+animation": "", "chaos+beasts": "",
		"beasts+chaos": "", "time+chaos": "", "space+gravity": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"animation+beasts": "nova", "beasts+animation": "nova", "chaos+beasts": "nova",
		"beasts+chaos": "burst", "time+chaos": "nova", "space+gravity": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"animation+beasts": "wall", "beasts+animation": "rune", "chaos+beasts": "burst",
		"beasts+chaos": "rune", "time+chaos": "rune", "space+gravity": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"animation+beasts": "beam", "beasts+animation": "beam", "chaos+beasts": "beam",
		"beasts+chaos": "beam", "time+chaos": "beam", "space+gravity": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"animation+beasts": "bolt", "beasts+animation": "bolt", "chaos+beasts": "bolt",
		"beasts+chaos": "bolt", "time+chaos": "bolt", "space+gravity": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.herder, runner, "wall").symbols, BOOK.pop_up, "keep the press in place")
	t.eq(choose.call(BOOK.pop_up, runner, "rune").symbols, BOOK.herder, "drive a real object toward the step")
	t.eq(choose.call(BOOK.paper_menagerie, runner, "burst").symbols, BOOK.wild_deck, "throw from the deck")
	t.eq(choose.call(BOOK.wild_deck, runner, "rune").symbols, BOOK.paper_menagerie, "land the paper pack")
	t.eq(choose.call(BOOK.reprise, runner, "rune").symbols, BOOK.fate, "declare a result at the landing")
	t.eq(choose.call(BOOK.freefall, runner, "rune").symbols, BOOK.undertow_gate, "pull from behind cover")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_hot_double_and_two_cold_mirages_offer_different_counters() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"fire+illusion": "", "illusion+fire": "", "water+illusion": "",
		"illusion+water": "", "ice+illusion": "", "illusion+ice": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"fire+illusion": "nova", "illusion+fire": "nova", "water+illusion": "nova",
		"illusion+water": "burst", "ice+illusion": "nova", "illusion+ice": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"fire+illusion": "wall", "illusion+fire": "rune", "water+illusion": "rune",
		"illusion+water": "wall", "ice+illusion": "wall", "illusion+ice": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"fire+illusion": "beam", "illusion+fire": "beam", "water+illusion": "beam",
		"illusion+water": "beam", "ice+illusion": "beam", "illusion+ice": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"fire+illusion": "bolt", "illusion+fire": "bolt", "water+illusion": "bolt",
		"illusion+water": "bolt", "ice+illusion": "bolt", "illusion+ice": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.false_fire, runner, "wall").symbols, BOOK.heat_double, "move a heat image across the lane")
	t.eq(choose.call(BOOK.heat_double, runner, "rune").symbols, BOOK.false_fire, "hide the real flame")
	t.eq(choose.call(BOOK.mirror_spring, runner, "rune").symbols, BOOK.false_floor, "keep the dry ground ambiguous")
	t.eq(choose.call(BOOK.false_floor, runner, "wall").symbols, BOOK.mirror_spring, "wait for a reflection")
	t.eq(choose.call(BOOK.false_frost, runner, "wall").symbols, BOOK.frost_mirage, "draw a frosted screen")
	t.eq(choose.call(BOOK.frost_mirage, runner, "rune").symbols, BOOK.false_frost, "choose a false step")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_cast_shadow_a_shift_in_the_air_and_a_feint_target_the_crossing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"earth+illusion": "", "illusion+earth": "", "air+illusion": "",
		"illusion+air": "", "blades+illusion": "", "illusion+blades": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"earth+illusion": "nova", "illusion+earth": "nova", "air+illusion": "nova",
		"illusion+air": "burst", "blades+illusion": "burst", "illusion+blades": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"earth+illusion": "wall", "illusion+earth": "rune", "air+illusion": "wall",
		"illusion+air": "rune", "blades+illusion": "wall", "illusion+blades": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"earth+illusion": "beam", "illusion+earth": "beam", "air+illusion": "beam",
		"illusion+air": "beam", "blades+illusion": "beam", "illusion+blades": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"earth+illusion": "bolt", "illusion+earth": "bolt", "air+illusion": "bolt",
		"illusion+air": "bolt", "blades+illusion": "bolt", "illusion+blades": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.false_cover, runner, "wall").symbols, BOOK.left_behind, "lead the image away")
	t.eq(choose.call(BOOK.left_behind, runner, "rune").symbols, BOOK.false_cover, "place a tempting shelter")
	t.eq(choose.call(BOOK.cross_gust, runner, "wall").symbols, BOOK.wind_chaff, "guard a crossing with a gust")
	t.eq(choose.call(BOOK.wind_chaff, runner, "rune").symbols, BOOK.cross_gust, "mark a false turn")
	t.eq(choose.call(BOOK.feint, runner, "wall").symbols, BOOK.fleeing_cut, "make a cut lead the eye")
	t.eq(choose.call(BOOK.fleeing_cut, runner, "rune").symbols, BOOK.feint, "hide the blade behind a feint")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_an_image_can_throw_off_weight_current_or_aim() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"telekinesis+illusion": "", "illusion+telekinesis": "", "lightning+illusion": "",
		"illusion+lightning": "", "metal+illusion": "", "illusion+metal": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"telekinesis+illusion": "nova", "illusion+telekinesis": "nova", "lightning+illusion": "nova",
		"illusion+lightning": "burst", "metal+illusion": "burst", "illusion+metal": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"telekinesis+illusion": "wall", "illusion+telekinesis": "rune", "lightning+illusion": "wall",
		"illusion+lightning": "rune", "metal+illusion": "wall", "illusion+metal": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"telekinesis+illusion": "beam", "illusion+telekinesis": "beam", "lightning+illusion": "beam",
		"illusion+lightning": "beam", "metal+illusion": "beam", "illusion+metal": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"telekinesis+illusion": "bolt", "illusion+telekinesis": "bolt", "lightning+illusion": "bolt",
		"illusion+lightning": "bolt", "metal+illusion": "bolt", "illusion+metal": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.phantom_volley, runner, "wall").symbols, BOOK.false_weight, "hide the load")
	t.eq(choose.call(BOOK.false_weight, runner, "rune").symbols, BOOK.phantom_volley, "launch a volley at the landing")
	t.eq(choose.call(BOOK.late_arc, runner, "wall").symbols, BOOK.false_current, "conceal the true path")
	t.eq(choose.call(BOOK.false_current, runner, "rune").symbols, BOOK.late_arc, "catch the next step with an arc")
	t.eq(choose.call(BOOK.hollow_wand, runner, "wall").symbols, BOOK.listing_shot, "tilt the crossing")
	t.eq(choose.call(BOOK.listing_shot, runner, "rune").symbols, BOOK.hollow_wand, "find an opening in the hand")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_clap_a_fog_bank_and_a_tremor_take_different_paths() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"fire+sound": "", "sound+fire": "", "water+sound": "",
		"sound+water": "", "earth+sound": "", "sound+earth": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"fire+sound": "nova", "sound+fire": "nova", "water+sound": "nova",
		"sound+water": "burst", "earth+sound": "burst", "sound+earth": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"fire+sound": "wall", "sound+fire": "rune", "water+sound": "rune",
		"sound+water": "wall", "earth+sound": "wall", "sound+earth": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"fire+sound": "beam", "sound+fire": "beam", "water+sound": "beam",
		"sound+water": "beam", "earth+sound": "beam", "sound+earth": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"fire+sound": "bolt", "sound+fire": "bolt", "water+sound": "bolt",
		"sound+water": "bolt", "earth+sound": "bolt", "sound+earth": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.fire_front, runner, "wall").symbols, BOOK.thunderclap, "send the clap through the fire")
	t.eq(choose.call(BOOK.thunderclap, runner, "rune").symbols, BOOK.fire_front, "catch a footfall with heat")
	t.eq(choose.call(BOOK.fogbank, runner, "rune").symbols, BOOK.water_hammer, "wait for a wet step")
	t.eq(choose.call(BOOK.water_hammer, runner, "wall").symbols, BOOK.fogbank, "draw a line of fog")
	t.eq(choose.call(BOOK.ground_wave, runner, "wall").symbols, BOOK.tremor, "shake an occupied crossing")
	t.eq(choose.call(BOOK.tremor, runner, "rune").symbols, BOOK.ground_wave, "set a wave on the ground")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_moving_sound_and_a_cut_can_start_from_the_same_rush() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"air+sound": "", "sound+air": "", "telekinesis+sound": "",
		"sound+telekinesis": "", "blades+sound": "", "sound+blades": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"air+sound": "nova", "sound+air": "nova", "telekinesis+sound": "burst",
		"sound+telekinesis": "nova", "blades+sound": "burst", "sound+blades": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"air+sound": "wall", "sound+air": "rune", "telekinesis+sound": "wall",
		"sound+telekinesis": "rune", "blades+sound": "wall", "sound+blades": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"air+sound": "beam", "sound+air": "beam", "telekinesis+sound": "beam",
		"sound+telekinesis": "beam", "blades+sound": "beam", "sound+blades": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"air+sound": "bolt", "sound+air": "bolt", "telekinesis+sound": "bolt",
		"sound+telekinesis": "bolt", "blades+sound": "bolt", "sound+blades": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.brace_break, runner, "wall").symbols, BOOK.thin_boom, "hold the pressure line")
	t.eq(choose.call(BOOK.thin_boom, runner, "rune").symbols, BOOK.brace_break, "turn a landing into an opening")
	t.eq(choose.call(BOOK.tremor_hand, runner, "wall").symbols, BOOK.clapstones, "clap at a crossing")
	t.eq(choose.call(BOOK.clapstones, runner, "rune").symbols, BOOK.tremor_hand, "wait for the next step")
	t.eq(choose.call(BOOK.sawtooth, runner, "wall").symbols, BOOK.siren, "line up a ringing cut")
	t.eq(choose.call(BOOK.siren, runner, "rune").symbols, BOOK.sawtooth, "lay the edge underfoot")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_the_chaos_order_sets_up_or_follows_a_hit() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"fire+chaos": "", "chaos+fire": "", "ice+chaos": "",
		"chaos+ice": "", "water+chaos": "", "chaos+water": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"fire+chaos": "nova", "chaos+fire": "nova", "ice+chaos": "nova",
		"chaos+ice": "burst", "water+chaos": "burst", "chaos+water": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"fire+chaos": "wall", "chaos+fire": "rune", "ice+chaos": "wall",
		"chaos+ice": "rune", "water+chaos": "wall", "chaos+water": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"fire+chaos": "beam", "chaos+fire": "beam", "ice+chaos": "beam",
		"chaos+ice": "beam", "water+chaos": "beam", "chaos+water": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"fire+chaos": "bolt", "chaos+fire": "bolt", "ice+chaos": "bolt",
		"chaos+ice": "bolt", "water+chaos": "bolt", "chaos+water": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.fuel_roll, runner, "wall").symbols, BOOK.prism_fire, "prepare the flame")
	t.eq(choose.call(BOOK.prism_fire, runner, "rune").symbols, BOOK.fuel_roll, "read the fuel on a step")
	t.eq(choose.call(BOOK.frost_draw, runner, "wall").symbols, BOOK.prism_core, "show the core in the lane")
	t.eq(choose.call(BOOK.prism_core, runner, "rune").symbols, BOOK.frost_draw, "let the runner draw the effect")
	t.eq(choose.call(BOOK.pool_reading, runner, "wall").symbols, BOOK.tide_dice, "place a tide across the path")
	t.eq(choose.call(BOOK.tide_dice, runner, "rune").symbols, BOOK.pool_reading, "read the pool on entry")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_the_chaos_draw_responds_to_rubble_hands_and_air() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"earth+chaos": "", "chaos+earth": "", "telekinesis+chaos": "",
		"chaos+telekinesis": "", "air+chaos": "", "chaos+air": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"earth+chaos": "nova", "chaos+earth": "nova", "telekinesis+chaos": "burst",
		"chaos+telekinesis": "nova", "air+chaos": "burst", "chaos+air": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"earth+chaos": "wall", "chaos+earth": "rune", "telekinesis+chaos": "wall",
		"chaos+telekinesis": "rune", "air+chaos": "wall", "chaos+air": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"earth+chaos": "beam", "chaos+earth": "beam", "telekinesis+chaos": "beam",
		"chaos+telekinesis": "beam", "air+chaos": "beam", "chaos+air": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"earth+chaos": "bolt", "chaos+earth": "bolt", "telekinesis+chaos": "bolt",
		"chaos+telekinesis": "bolt", "air+chaos": "bolt", "chaos+air": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.solid_cast, runner, "wall").symbols, BOOK.die_rubble, "roll the stone line")
	t.eq(choose.call(BOOK.die_rubble, runner, "rune").symbols, BOOK.solid_cast, "land a solid outcome")
	t.eq(choose.call(BOOK.hem_draw, runner, "wall").symbols, BOOK.painted_hand, "move a held threat")
	t.eq(choose.call(BOOK.painted_hand, runner, "rune").symbols, BOOK.hem_draw, "wait for the step")
	t.eq(choose.call(BOOK.backdraft_lots, runner, "wall").symbols, BOOK.wind_draw, "spread a gust at the crossing")
	t.eq(choose.call(BOOK.wind_draw, runner, "rune").symbols, BOOK.backdraft_lots, "turn on the next step")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_the_growing_lane_meets_a_runner_in_six_ways() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"earth+nature": "", "nature+earth": "", "telekinesis+nature": "",
		"nature+telekinesis": "", "air+nature": "", "nature+air": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"earth+nature": "nova", "nature+earth": "nova", "telekinesis+nature": "burst",
		"nature+telekinesis": "nova", "air+nature": "burst", "nature+air": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"earth+nature": "wall", "nature+earth": "rune", "telekinesis+nature": "wall",
		"nature+telekinesis": "rune", "air+nature": "wall", "nature+air": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"earth+nature": "beam", "nature+earth": "beam", "telekinesis+nature": "beam",
		"nature+telekinesis": "beam", "air+nature": "beam", "nature+air": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"earth+nature": "bolt", "nature+earth": "bolt", "telekinesis+nature": "bolt",
		"nature+telekinesis": "bolt", "air+nature": "bolt", "nature+air": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.root_jack, runner, "wall").symbols, BOOK.seam_roots, "raise the seam at the crossing")
	t.eq(choose.call(BOOK.seam_roots, runner, "rune").symbols, BOOK.root_jack, "let roots lever the ground")
	t.eq(choose.call(BOOK.root_gate, runner, "wall").symbols, BOOK.graft, "let the graft meet the step")
	t.eq(choose.call(BOOK.graft, runner, "rune").symbols, BOOK.root_gate, "lay a living gate")
	t.eq(choose.call(BOOK.springpost, runner, "wall").symbols, BOOK.thistledown, "blow seeds across the path")
	t.eq(choose.call(BOOK.thistledown, runner, "rune").symbols, BOOK.springpost, "notice the next footfall")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_each_blade_and_the_cold_grip_can_intercept_a_running_target() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"blades+chaos": "", "chaos+blades": "", "blades+nature": "",
		"nature+blades": "", "ice+animation": "", "animation+ice": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blades+chaos": "nova", "chaos+blades": "nova", "blades+nature": "burst",
		"nature+blades": "nova", "ice+animation": "burst", "animation+ice": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blades+chaos": "wall", "chaos+blades": "rune", "blades+nature": "wall",
		"nature+blades": "rune", "ice+animation": "wall", "animation+ice": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blades+chaos": "beam", "chaos+blades": "beam", "blades+nature": "beam",
		"nature+blades": "beam", "ice+animation": "beam", "animation+ice": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blades+chaos": "bolt", "chaos+blades": "bolt", "blades+nature": "bolt",
		"nature+blades": "bolt", "ice+animation": "bolt", "animation+ice": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.whistling_draw, runner, "wall").symbols, BOOK.edge_lottery, "let the blade lead")
	t.eq(choose.call(BOOK.edge_lottery, runner, "rune").symbols, BOOK.whistling_draw, "draw the edge at the next step")
	t.eq(choose.call(BOOK.sawgrass, runner, "wall").symbols, BOOK.thorn_cuff, "catch a casting hand")
	t.eq(choose.call(BOOK.thorn_cuff, runner, "rune").symbols, BOOK.sawgrass, "hide the grass near the footfall")
	t.eq(choose.call(BOOK.glacier_heist, runner, "wall").symbols, BOOK.cold_shackle, "swing frozen cover across the lane")
	t.eq(choose.call(BOOK.cold_shackle, runner, "rune").symbols, BOOK.glacier_heist, "catch the step on ice")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_moving_cover_needs_an_actual_prop_to_order_a_strike() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"blades+animation": "", "animation+blades": "", "telekinesis+animation": "",
		"animation+telekinesis": "", "water+animation": "", "animation+water": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blades+animation": "nova", "animation+blades": "nova", "telekinesis+animation": "nova",
		"animation+telekinesis": "burst", "water+animation": "burst", "animation+water": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blades+animation": "wall", "animation+blades": "rune", "telekinesis+animation": "wall",
		"animation+telekinesis": "rune", "water+animation": "rune", "animation+water": "wall"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blades+animation": "beam", "animation+blades": "beam", "telekinesis+animation": "beam",
		"animation+telekinesis": "beam", "water+animation": "beam", "animation+water": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blades+animation": "bolt", "animation+blades": "bolt", "telekinesis+animation": "bolt",
		"animation+telekinesis": "bolt", "water+animation": "bolt", "animation+water": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.lost_blade, runner, "wall").symbols, BOOK.twin_halves, "cut across the path")
	t.eq(choose.call(BOOK.twin_halves, runner, "rune").symbols, BOOK.lost_blade, "lure with the dropped edge")
	t.eq(choose.call(BOOK.steered_prop, runner, "wall").symbols, BOOK.junk_heap, "slide the debris into place")
	t.eq(choose.call(BOOK.junk_heap, runner, "rune").symbols, BOOK.steered_prop, "take control on the next step")
	t.eq(choose.call(BOOK.puddle_drinker, runner, "rune").symbols, BOOK.barrel_skid, "set the barrel at the landing")
	t.eq(choose.call(BOOK.barrel_skid, runner, "wall").symbols, BOOK.puddle_drinker, "draw the water across the lane")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_reverse_order_is_chosen_for_a_specific_crossing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"water+nature": "", "ice+nature": "", "fire+animation": "",
		"earth+animation": "", "ice+sound": "", "levitation+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"water+nature": "nova", "ice+nature": "nova", "fire+animation": "nova",
		"earth+animation": "burst", "ice+sound": "burst", "levitation+light": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"water+nature": "rune", "ice+nature": "rune", "fire+animation": "rune",
		"earth+animation": "rune", "ice+sound": "wall", "levitation+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"water+nature": "beam", "ice+nature": "beam", "fire+animation": "beam",
		"earth+animation": "beam", "ice+sound": "beam", "levitation+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"water+nature": "bolt", "ice+nature": "bolt", "fire+animation": "bolt",
		"earth+animation": "bolt", "ice+sound": "bolt", "levitation+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.grove, runner, "rune").symbols, BOOK.rain_hedge, "grow across the wet path")
	t.eq(choose.call(BOOK.hoarfrost, runner, "rune").symbols, BOOK.seed_ice, "lay ice ready for the thaw")
	t.eq(choose.call(BOOK.firewood, runner, "rune").symbols, BOOK.cinder_chair, "ambush with burning furniture")
	t.eq(choose.call(BOOK.keystone, runner, "rune").symbols, BOOK.gargoyle, "wake a guard at the next step")
	t.eq(choose.call(BOOK.splinter, runner, "wall").symbols, BOOK.singing_shard, "sing through the ice")
	t.eq(choose.call(BOOK.sunmote, runner, "rune").symbols, BOOK.beacon, "lay the beacon")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_a_gate_an_illusion_and_the_high_drop_can_reach_a_runner() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blood+life": "", "space+illusion": "", "arcane+illusion": "",
		"illusion+arcane": "", "gravity+illusion": "", "illusion+gravity": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+life": "nova", "space+illusion": "nova", "arcane+illusion": "burst",
		"illusion+arcane": "nova", "gravity+illusion": "burst", "illusion+gravity": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+life": "rune", "space+illusion": "rune", "arcane+illusion": "wall",
		"illusion+arcane": "rune", "gravity+illusion": "wall", "illusion+gravity": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+life": "beam", "space+illusion": "beam", "arcane+illusion": "beam",
		"illusion+arcane": "beam", "gravity+illusion": "beam", "illusion+gravity": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+life": "bolt", "space+illusion": "bolt", "arcane+illusion": "bolt",
		"illusion+arcane": "bolt", "gravity+illusion": "bolt", "illusion+gravity": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	var sky := ["burst", "wall", "beam", "bolt"]
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "only a high drop passes the guard", none.merged({"gravity+illusion":sky.pop_front()}, true))
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.leech, runner, "rune").symbols, BOOK.blood_gift, "give up blood at the crossing")
	t.eq(choose.call(BOOK.shell_game, runner, "rune").symbols, BOOK.false_gate, "open with false exits")
	t.eq(choose.call(BOOK.perfect_quartet, runner, "wall").symbols, BOOK.glass_double, "interpose a double")
	t.eq(choose.call(BOOK.glass_double, runner, "rune").symbols, BOOK.perfect_quartet, "let the images surround the step")
	t.eq(choose.call(BOOK.false_wells, runner, "wall").symbols, BOOK.dust_drop, "drop dust from above")
	t.eq(choose.call(BOOK.dust_drop, runner, "rune").symbols, BOOK.false_wells, "lay a tempting well")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)


func test_false_gate_bolt_aims_for_visible_crossing_at_chime() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "visible crossing"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var far := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var plain := {"symbols": ["star"], "ending": "bolt"}
	m.casters[1].forms_allowed = ["bolt"]
	# A running foe makes the reverse order's stationary Bolt unavailable.
	var stride := axis.cross(Vector3.UP) * 2.9
	var crossing := far.merged({"vel":stride + Vector3.UP * 0.7}, true)
	var gate: Dictionary = plain
	for _attempt in 48:
		gate = sense.attack(me, crossing, BOOK.shell_game, plain)
		if gate != plain:
			break
	t.eq(gate.symbols, BOOK.false_gate, "False Gate at the crossing")
	var age := 0.26
	var normal := Vector3(1.0, 1.2, 3.0)
	var foot: Vector3 = far.pos + stride * (age + Tuning.f("combo.space_exit_telegraph_s")) * float(m.bot.brain.rank.lead_k)
	foot.y = float(me.floor_y)
	t.check(sense.gate_target(normal, gate, "space", "bolt", me, crossing, age).is_equal_approx(foot), "lead the visible footfall until the gate opens")
	t.eq(sense.gate_target(normal, gate, "illusion", "bolt", me, crossing, age), normal, "bad colour keeps the usual aim")
	t.eq(sense.gate_target(normal, gate, "space", "bolt", me, {}, age), normal, "no sight through cover")
	t.eq(sense.gate_target(normal, gate, "space", "beam", me, crossing, age), normal, "a beam keeps its own aim")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_lift_a_double_delay_a_step_or_steal_a_tell() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"levitation+illusion": "", "illusion+levitation": "", "time+illusion": "",
		"illusion+time": "", "life+illusion": "", "illusion+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"levitation+illusion": "nova", "illusion+levitation": "nova", "time+illusion": "nova",
		"illusion+time": "nova", "life+illusion": "burst", "illusion+life": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"levitation+illusion": "wall", "illusion+levitation": "rune", "time+illusion": "wall",
		"illusion+time": "rune", "life+illusion": "wall", "illusion+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"levitation+illusion": "beam", "illusion+levitation": "beam", "time+illusion": "beam",
		"illusion+time": "beam", "life+illusion": "beam", "illusion+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"levitation+illusion": "bolt", "illusion+levitation": "bolt", "time+illusion": "bolt",
		"illusion+time": "bolt", "life+illusion": "bolt", "illusion+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.hollow_steps, runner, "wall").symbols, BOOK.rising_double, "raise a decoy across the runner's line")
	t.eq(choose.call(BOOK.rising_double, runner, "rune").symbols, BOOK.hollow_steps, "put false steps under a boot")
	t.eq(choose.call(BOOK.shuffled_return, runner, "wall").symbols, BOOK.late_double, "draw out a late image")
	t.eq(choose.call(BOOK.late_double, runner, "rune").symbols, BOOK.shuffled_return, "shuffle the return path")
	t.eq(choose.call(BOOK.living_tell, runner, "wall").symbols, BOOK.borrowed_scars, "borrow a scar")
	t.eq(choose.call(BOOK.borrowed_scars, runner, "rune").symbols, BOOK.living_tell, "show the real target")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_answer_a_puppet_a_bad_dream_or_a_light_trick() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blood+illusion": "", "illusion+blood": "", "psychic+illusion": "",
		"illusion+psychic": "", "light+illusion": "", "illusion+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+illusion": "nova", "illusion+blood": "nova", "psychic+illusion": "burst",
		"illusion+psychic": "nova", "light+illusion": "burst", "illusion+light": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+illusion": "wall", "illusion+blood": "rune", "psychic+illusion": "wall",
		"illusion+psychic": "rune", "light+illusion": "wall", "illusion+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+illusion": "beam", "illusion+blood": "beam", "psychic+illusion": "beam",
		"illusion+psychic": "beam", "light+illusion": "beam", "illusion+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+illusion": "bolt", "illusion+blood": "bolt", "psychic+illusion": "bolt",
		"illusion+psychic": "bolt", "light+illusion": "bolt", "illusion+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.false_wounds, runner, "wall").symbols, BOOK.poppet, "put a poppet in their path")
	t.eq(choose.call(BOOK.poppet, runner, "rune").symbols, BOOK.false_wounds, "plant a false wound")
	t.eq(choose.call(BOOK.four_eyes, runner, "wall").symbols, BOOK.delusion, "send a delusion")
	t.eq(choose.call(BOOK.delusion, runner, "rune").symbols, BOOK.four_eyes, "watch their step")
	t.eq(choose.call(BOOK.last_flash, runner, "wall").symbols, BOOK.afterglow_decoy, "leave a decoy on their way")
	t.eq(choose.call(BOOK.afterglow_decoy, runner, "rune").symbols, BOOK.last_flash, "flash on the next step")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_find_the_live_footfall_bramble_or_gold_tile() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"sound+illusion": "", "illusion+sound": "", "nature+illusion": "",
		"illusion+nature": "", "alchemy+illusion": "", "illusion+alchemy": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"sound+illusion": "nova", "illusion+sound": "nova", "nature+illusion": "nova",
		"illusion+nature": "nova", "alchemy+illusion": "burst", "illusion+alchemy": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"sound+illusion": "wall", "illusion+sound": "rune", "nature+illusion": "wall",
		"illusion+nature": "rune", "alchemy+illusion": "wall", "illusion+alchemy": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"sound+illusion": "beam", "illusion+sound": "beam", "nature+illusion": "beam",
		"illusion+nature": "beam", "alchemy+illusion": "beam", "illusion+alchemy": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"sound+illusion": "bolt", "illusion+sound": "bolt", "nature+illusion": "bolt",
		"illusion+nature": "bolt", "alchemy+illusion": "bolt", "illusion+alchemy": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.silent_clap, runner, "wall").symbols, BOOK.own_replay, "leave false footfalls across the way")
	t.eq(choose.call(BOOK.own_replay, runner, "rune").symbols, BOOK.silent_clap, "wait for a step to clap")
	t.eq(choose.call(BOOK.late_briar, runner, "wall").symbols, BOOK.may_floor, "line the way with flowers")
	t.eq(choose.call(BOOK.may_floor, runner, "rune").symbols, BOOK.late_briar, "hide the last briar")
	t.eq(choose.call(BOOK.fool_plate, runner, "wall").symbols, BOOK.pyrite_floor, "show a trail of gold")
	t.eq(choose.call(BOOK.pyrite_floor, runner, "rune").symbols, BOOK.fool_plate, "prepare a brittle plate")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_give_the_prop_a_role_in_the_trick_or_the_wind() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"chaos+illusion": "", "illusion+chaos": "", "animation+illusion": "",
		"illusion+animation": "", "air+animation": "", "animation+air": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"chaos+illusion": "nova", "illusion+chaos": "nova", "animation+illusion": "nova",
		"illusion+animation": "nova", "air+animation": "burst", "animation+air": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"chaos+illusion": "wall", "illusion+chaos": "rune", "animation+illusion": "wall",
		"illusion+animation": "rune", "air+animation": "wall", "animation+air": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"chaos+illusion": "beam", "illusion+chaos": "beam", "animation+illusion": "beam",
		"illusion+animation": "beam", "air+animation": "beam", "animation+air": "bolt"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"chaos+illusion": "bolt", "illusion+chaos": "bolt", "animation+illusion": "bolt",
		"illusion+animation": "bolt", "air+animation": "bolt", "animation+air": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.painted_draw, runner, "wall").symbols, BOOK.crooked_tell, "bend the tell across the path")
	t.eq(choose.call(BOOK.crooked_tell, runner, "rune").symbols, BOOK.painted_draw, "wait for the next stroke")
	t.eq(choose.call(BOOK.still_life, runner, "wall").symbols, BOOK.borrowed_coat, "raise a borrowed coat")
	t.eq(choose.call(BOOK.borrowed_coat, runner, "rune").symbols, BOOK.still_life, "let the disguise spring")
	t.eq(choose.call(BOOK.lane_spinner, runner, "wall").symbols, BOOK.lane_spinner, "stand a row of turning tables in his way")
	t.eq(choose.call(BOOK.paper_kite, runner, "rune").symbols, BOOK.lane_spinner, "spin a prop into the next step")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_conductor_a_live_root_or_a_delayed_thunder_front() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"lightning+metal": "", "metal+lightning": "", "nature+lightning": "",
		"lightning+nature": "", "sound+lightning": "", "lightning+sound": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"lightning+metal": "nova", "metal+lightning": "nova", "nature+lightning": "nova",
		"lightning+nature": "nova", "sound+lightning": "burst", "lightning+sound": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"lightning+metal": "wall", "metal+lightning": "rune", "nature+lightning": "wall",
		"lightning+nature": "rune", "sound+lightning": "wall", "lightning+sound": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"lightning+metal": "beam", "metal+lightning": "beam", "nature+lightning": "beam",
		"lightning+nature": "beam", "sound+lightning": "beam", "lightning+sound": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"lightning+metal": "bolt", "metal+lightning": "bolt", "nature+lightning": "bolt",
		"lightning+nature": "bolt", "sound+lightning": "bolt", "lightning+sound": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.iron_rod, runner, "wall").symbols, BOOK.gilt_arc, "span the path with an arc")
	t.eq(choose.call(BOOK.gilt_arc, runner, "rune").symbols, BOOK.iron_rod, "prepare a rod")
	t.eq(choose.call(BOOK.copper_roots, runner, "wall").symbols, BOOK.sap_burst, "burst sap on their path")
	t.eq(choose.call(BOOK.sap_burst, runner, "rune").symbols, BOOK.copper_roots, "wake the roots")
	t.eq(choose.call(BOOK.rolling_boom, runner, "wall").symbols, BOOK.charged_sleeves, "send sound before static")
	t.eq(choose.call(BOOK.charged_sleeves, runner, "rune").symbols, BOOK.rolling_boom, "let the boom follow the bolt")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_lead_with_a_slug_a_ringing_plate_or_the_drumming_reeds() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"metal+nature": "", "nature+metal": "", "metal+sound": "",
		"sound+metal": "", "nature+sound": "", "sound+nature": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"metal+nature": "burst", "nature+metal": "nova", "metal+sound": "burst",
		"sound+metal": "nova", "nature+sound": "nova", "sound+nature": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"metal+nature": "wall", "nature+metal": "rune", "metal+sound": "wall",
		"sound+metal": "rune", "nature+sound": "wall", "sound+nature": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"metal+nature": "beam", "nature+metal": "beam", "metal+sound": "beam",
		"sound+metal": "beam", "nature+sound": "beam", "sound+nature": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"metal+nature": "bolt", "nature+metal": "bolt", "metal+sound": "bolt",
		"sound+metal": "bolt", "nature+sound": "bolt", "sound+nature": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.iron_briar, runner, "wall").symbols, BOOK.vine_leash, "tie metal to a support")
	t.eq(choose.call(BOOK.vine_leash, runner, "rune").symbols, BOOK.iron_briar, "raise iron briars")
	t.eq(choose.call(BOOK.ringing_iron, runner, "wall").symbols, BOOK.bronze_gong, "ring the loose plate")
	t.eq(choose.call(BOOK.bronze_gong, runner, "rune").symbols, BOOK.ringing_iron, "draw iron to the sound")
	t.eq(choose.call(BOOK.waking_wood, runner, "wall").symbols, BOOK.reed_drum, "drum among reeds")
	t.eq(choose.call(BOOK.reed_drum, runner, "rune").symbols, BOOK.waking_wood, "rouse the timber")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_turn_a_clock_back_or_grow_a_second_grip() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"space+time": "", "time+space": "", "gravity+time": "",
		"time+gravity": "", "life+time": "", "time+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"space+time": "nova", "time+space": "nova", "gravity+time": "nova",
		"time+gravity": "nova", "life+time": "burst", "time+life": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"space+time": "wall", "time+space": "rune", "gravity+time": "wall",
		"time+gravity": "rune", "life+time": "wall", "time+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"space+time": "beam", "time+space": "beam", "gravity+time": "beam",
		"time+gravity": "beam", "life+time": "beam", "time+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"space+time": "bolt", "time+space": "bolt", "gravity+time": "bolt",
		"time+gravity": "bolt", "life+time": "bolt", "time+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.slow_chute, runner, "wall").symbols, BOOK.recall, "recall the runner")
	t.eq(choose.call(BOOK.recall, runner, "rune").symbols, BOOK.slow_chute, "let the chute take the next step")
	t.eq(choose.call(BOOK.late_crush, runner, "wall").symbols, BOOK.dilation, "hold a slower line")
	t.eq(choose.call(BOOK.dilation, runner, "rune").symbols, BOOK.late_crush, "bring down the weight later")
	t.eq(choose.call(BOOK.green_hour, runner, "wall").symbols, BOOK.second_spring, "let a cut stem grow again")
	t.eq(choose.call(BOOK.second_spring, runner, "rune").symbols, BOOK.green_hour, "shelter the wounded")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_delay_the_fall_pay_blood_or_read_the_next_stroke() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"levitation+time": "", "time+levitation": "", "blood+time": "",
		"time+blood": "", "psychic+time": "", "time+psychic": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"levitation+time": "nova", "time+levitation": "nova", "blood+time": "nova",
		"time+blood": "nova", "psychic+time": "burst", "time+psychic": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"levitation+time": "wall", "time+levitation": "rune", "blood+time": "wall",
		"time+blood": "rune", "psychic+time": "wall", "time+psychic": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"levitation+time": "beam", "time+levitation": "beam", "blood+time": "beam",
		"time+blood": "beam", "psychic+time": "beam", "time+psychic": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"levitation+time": "bolt", "time+levitation": "bolt", "blood+time": "bolt",
		"time+blood": "bolt", "psychic+time": "bolt", "time+psychic": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.feather_clock, runner, "wall").symbols, BOOK.hanging_beat, "hang the step")
	t.eq(choose.call(BOOK.hanging_beat, runner, "rune").symbols, BOOK.feather_clock, "ease the fall")
	t.eq(choose.call(BOOK.hanging_drops, runner, "wall").symbols, BOOK.red_rebate, "refund only the blood just paid")
	t.eq(choose.call(BOOK.red_rebate, runner, "rune").symbols, BOOK.hanging_drops, "hang a trail above the rune")
	t.eq(choose.call(BOOK.foresight, runner, "wall").symbols, BOOK.hindsight, "read a finished sign")
	t.eq(choose.call(BOOK.hindsight, runner, "rune").symbols, BOOK.foresight, "watch the drawing in progress")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_hold_a_light_trail_or_repeat_a_fixed_strike() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"arcane+time": "", "time+arcane": "", "light+time": "",
		"time+light": "", "lightning+time": "", "time+lightning": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"arcane+time": "nova", "time+arcane": "nova", "light+time": "nova",
		"time+light": "nova", "lightning+time": "burst", "time+lightning": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"arcane+time": "wall", "time+arcane": "rune", "light+time": "wall",
		"time+light": "rune", "lightning+time": "wall", "time+lightning": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"arcane+time": "beam", "time+arcane": "beam", "light+time": "beam",
		"time+light": "beam", "lightning+time": "beam", "time+lightning": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"arcane+time": "bolt", "time+arcane": "bolt", "light+time": "bolt",
		"time+light": "bolt", "lightning+time": "bolt", "time+lightning": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.second_seal, runner, "wall").symbols, BOOK.backpull, "bring the runner back")
	t.eq(choose.call(BOOK.backpull, runner, "rune").symbols, BOOK.second_seal, "wait under a second seal")
	t.eq(choose.call(BOOK.amber_print, runner, "wall").symbols, BOOK.stale_light, "leave a trail of old light")
	t.eq(choose.call(BOOK.stale_light, runner, "rune").symbols, BOOK.amber_print, "fix the next image")
	t.eq(choose.call(BOOK.arc_cage, runner, "wall").symbols, BOOK.double_strike, "repeat one strike at the same spot")
	t.eq(choose.call(BOOK.double_strike, runner, "rune").symbols, BOOK.arc_cage, "trap a conductor on the next step")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_hold_the_thorn_rim_or_time_a_wound() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"time+nature": "", "nature+time": "", "time+metal": "",
		"metal+time": "", "alchemy+time": "", "time+alchemy": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"time+nature": "nova", "nature+time": "burst", "time+metal": "nova",
		"metal+time": "burst", "alchemy+time": "nova", "time+alchemy": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"time+nature": "rune", "nature+time": "wall", "time+metal": "wall",
		"metal+time": "rune", "alchemy+time": "wall", "time+alchemy": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"time+nature": "beam", "nature+time": "beam", "time+metal": "beam",
		"metal+time": "beam", "alchemy+time": "beam", "time+alchemy": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"time+nature": "bolt", "nature+time": "bolt", "time+metal": "bolt",
		"metal+time": "bolt", "alchemy+time": "bolt", "time+alchemy": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.growth_rings, runner, "rune").symbols, BOOK.thorn_year, "catch a runner on new thorns")
	t.eq(choose.call(BOOK.thorn_year, runner, "wall").symbols, BOOK.growth_rings, "set loose coils across the road")
	t.eq(choose.call(BOOK.stored_shove, runner, "wall").symbols, BOOK.lodestone_hour, "gather loose iron by the next step")
	t.eq(choose.call(BOOK.lodestone_hour, runner, "rune").symbols, BOOK.stored_shove, "delay the shove after contact")
	t.eq(choose.call(BOOK.rust_hour, runner, "wall").symbols, BOOK.rust_chain, "cross a line of linked fittings")
	t.eq(choose.call(BOOK.rust_chain, runner, "rune").symbols, BOOK.rust_hour, "age iron in the marked area")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_send_a_second_prop_or_delay_the_echo() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"time+animation": "", "animation+time": "", "time+sound": "",
		"sound+time": "", "light+space": "", "space+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"time+animation": "burst", "animation+time": "nova", "time+sound": "nova",
		"sound+time": "burst", "light+space": "nova", "space+light": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"time+animation": "wall", "animation+time": "rune", "time+sound": "rune",
		"sound+time": "wall", "light+space": "wall", "space+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"time+animation": "beam", "animation+time": "beam", "time+sound": "beam",
		"sound+time": "beam", "light+space": "beam", "space+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"time+animation": "bolt", "animation+time": "bolt", "time+sound": "bolt",
		"sound+time": "bolt", "light+space": "bolt", "space+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.second_charge, runner, "wall").symbols, BOOK.clockwork_swing, "swing a prop in slow time")
	t.eq(choose.call(BOOK.clockwork_swing, runner, "rune").symbols, BOOK.second_charge, "send a moving prop back in")
	t.eq(choose.call(BOOK.wall_return, runner, "rune").symbols, BOOK.amber_wave, "delay the sound in the marked area")
	t.eq(choose.call(BOOK.amber_wave, runner, "wall").symbols, BOOK.wall_return, "send an echo off the wall")
	t.eq(choose.call(BOOK.light_pipe, runner, "wall").symbols, BOOK.spotlight_exit, "put the exit in the spotlight")
	t.eq(choose.call(BOOK.spotlight_exit, runner, "rune").symbols, BOOK.light_pipe, "catch a runner in the light")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_pull_at_the_gate_or_disturb_the_view() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"levitation+space": "", "space+levitation": "", "psychic+space": "",
		"space+psychic": "", "blood+space": "", "space+blood": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"levitation+space": "nova", "space+levitation": "burst", "psychic+space": "burst",
		"space+psychic": "nova", "blood+space": "nova", "space+blood": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"levitation+space": "wall", "space+levitation": "rune", "psychic+space": "wall",
		"space+psychic": "rune", "blood+space": "wall", "space+blood": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"levitation+space": "beam", "space+levitation": "beam", "psychic+space": "beam",
		"space+psychic": "beam", "blood+space": "beam", "space+blood": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"levitation+space": "bolt", "space+levitation": "bolt", "psychic+space": "bolt",
		"space+psychic": "bolt", "blood+space": "bolt", "space+blood": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.lift_carry, runner, "wall").symbols, BOOK.sender_mine, "catch a runner on the gate")
	t.eq(choose.call(BOOK.sender_mine, runner, "rune").symbols, BOOK.lift_carry, "lift across the next step")
	t.eq(choose.call(BOOK.gaze_tunnel, runner, "wall").symbols, BOOK.swapped_eyes, "swap the sight line")
	t.eq(choose.call(BOOK.swapped_eyes, runner, "rune").symbols, BOOK.gaze_tunnel, "narrow the view near the mark")
	t.eq(choose.call(BOOK.wound_siphon, runner, "wall").symbols, BOOK.blood_return, "send blood through the gate")
	t.eq(choose.call(BOOK.blood_return, runner, "rune").symbols, BOOK.wound_siphon, "draw from the marked wound")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_open_a_hollow_or_crush_from_overhead() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"alchemy+space": "", "space+alchemy": "", "animation+space": "",
		"space+animation": "", "arcane+space": "", "space+arcane": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"alchemy+space": "burst", "space+alchemy": "nova", "animation+space": "nova",
		"space+animation": "burst", "arcane+space": "nova", "space+arcane": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"alchemy+space": "wall", "space+alchemy": "rune", "animation+space": "wall",
		"space+animation": "rune", "arcane+space": "wall", "space+arcane": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"alchemy+space": "beam", "space+alchemy": "beam", "animation+space": "beam",
		"space+animation": "beam", "arcane+space": "beam", "space+arcane": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"alchemy+space": "bolt", "space+alchemy": "bolt", "animation+space": "bolt",
		"space+animation": "bolt", "arcane+space": "bolt", "space+arcane": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.material_swap, runner, "wall").symbols, BOOK.hollow_cover, "open a hollow in the cover")
	t.eq(choose.call(BOOK.hollow_cover, runner, "rune").symbols, BOOK.material_swap, "swap material at the mark")
	t.eq(choose.call(BOOK.freight_gate, runner, "wall").symbols, BOOK.furniture_door, "turn furniture into a door")
	t.eq(choose.call(BOOK.furniture_door, runner, "rune").symbols, BOOK.freight_gate, "send stock through a gate")
	t.eq(choose.call(BOOK.implosion, runner, "wall").symbols, BOOK.overhead_slam, "drop force from the ceiling")
	t.eq(choose.call(BOOK.overhead_slam, runner, "rune").symbols, BOOK.implosion, "pull toward a fixed exit")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_cross_the_live_gate_or_catch_a_fall() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"lightning+space": "", "space+lightning": "", "metal+space": "",
		"space+metal": "", "nature+space": "", "space+nature": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"lightning+space": "nova", "space+lightning": "nova", "metal+space": "nova",
		"space+metal": "nova", "nature+space": "nova", "space+nature": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"lightning+space": "wall", "space+lightning": "rune", "metal+space": "wall",
		"space+metal": "rune", "nature+space": "wall", "space+nature": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"lightning+space": "beam", "space+lightning": "beam", "metal+space": "beam",
		"space+metal": "beam", "nature+space": "beam", "space+nature": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"lightning+space": "bolt", "space+lightning": "bolt", "metal+space": "bolt",
		"space+metal": "bolt", "nature+space": "bolt", "space+nature": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.ring_arc, runner, "wall").symbols, BOOK.limp_fall, "send a stunned foe through the air")
	t.eq(choose.call(BOOK.limp_fall, runner, "rune").symbols, BOOK.ring_arc, "lead the shock through a conductor")
	t.eq(choose.call(BOOK.plate_pass, runner, "wall").symbols, BOOK.iron_exit, "receive iron at the exit")
	t.eq(choose.call(BOOK.iron_exit, runner, "rune").symbols, BOOK.plate_pass, "pass a plate through the mark")
	t.eq(choose.call(BOOK.pantry_thorns, runner, "wall").symbols, BOOK.briar_cradle, "catch the fall in thorns")
	t.eq(choose.call(BOOK.briar_cradle, runner, "rune").symbols, BOOK.pantry_thorns, "send thorns through a nearby wall")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_move_through_a_pass_or_bind_a_foot() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"life+space": "", "space+life": "", "sound+space": "",
		"space+sound": "", "chaos+space": "", "space+chaos": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"life+space": "nova", "space+life": "nova", "sound+space": "nova",
		"space+sound": "nova", "chaos+space": "nova", "space+chaos": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"life+space": "wall", "space+life": "rune", "sound+space": "wall",
		"space+sound": "rune", "chaos+space": "burst", "space+chaos": "wall"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"life+space": "beam", "space+life": "beam", "sound+space": "beam",
		"space+sound": "beam", "chaos+space": "beam", "space+chaos": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"life+space": "bolt", "space+life": "bolt", "sound+space": "bolt",
		"space+sound": "bolt", "chaos+space": "bolt", "space+chaos": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.rim_vine, runner, "wall").symbols, BOOK.vine_pass, "open a passage of vines")
	t.eq(choose.call(BOOK.vine_pass, runner, "rune").symbols, BOOK.rim_vine, "snare one foot on the rim")
	t.eq(choose.call(BOOK.ear_boom, runner, "wall").symbols, BOOK.stride_fold, "displace a runner in the lane")
	t.eq(choose.call(BOOK.stride_fold, runner, "rune").symbols, BOOK.ear_boom, "deafen the side facing the ring")
	t.eq(choose.call(BOOK.lucky_exit, runner, "burst").symbols, BOOK.through_the_hat, "send a burst past the hat")
	t.eq(choose.call(BOOK.through_the_hat, runner, "wall").symbols, BOOK.lucky_exit, "keep a lucky exit open")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_gate_or_hold_the_landing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"beasts+space": "", "space+beasts": "", "arcane+levitation": "",
		"levitation+arcane": "", "life+levitation": "", "levitation+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"beasts+space": "nova", "space+beasts": "nova", "arcane+levitation": "nova",
		"levitation+arcane": "nova", "life+levitation": "burst", "levitation+life": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"beasts+space": "wall", "space+beasts": "rune", "arcane+levitation": "wall",
		"levitation+arcane": "rune", "life+levitation": "wall", "levitation+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"beasts+space": "beam", "space+beasts": "beam", "arcane+levitation": "beam",
		"levitation+arcane": "beam", "life+levitation": "beam", "levitation+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"beasts+space": "bolt", "space+beasts": "bolt", "arcane+levitation": "bolt",
		"levitation+arcane": "bolt", "life+levitation": "bolt", "levitation+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.blink_beast, runner, "wall").symbols, BOOK.gullet, "catch a runner in the gullet")
	t.eq(choose.call(BOOK.gullet, runner, "rune").symbols, BOOK.blink_beast, "place a blinking hunter at the next step")
	t.eq(choose.call(BOOK.momentum_mine, runner, "wall").symbols, BOOK.adrift, "suspend the runner")
	t.eq(choose.call(BOOK.adrift, runner, "rune").symbols, BOOK.momentum_mine, "bank the charge at the mark")
	t.eq(choose.call(BOOK.seeking_pod, runner, "wall").symbols, BOOK.mooring, "bind a foot at the landing")
	t.eq(choose.call(BOOK.mooring, runner, "rune").symbols, BOOK.seeking_pod, "send a pod through the lane")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_play_a_charge_or_keep_weight_on_one_side() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"levitation+lightning": "", "lightning+levitation": "", "levitation+metal": "",
		"metal+levitation": "", "nature+levitation": "", "levitation+nature": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"levitation+lightning": "nova", "lightning+levitation": "nova", "levitation+metal": "nova",
		"metal+levitation": "nova", "nature+levitation": "burst", "levitation+nature": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"levitation+lightning": "wall", "lightning+levitation": "rune", "levitation+metal": "wall",
		"metal+levitation": "rune", "nature+levitation": "wall", "levitation+nature": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"levitation+lightning": "beam", "lightning+levitation": "beam", "levitation+metal": "beam",
		"metal+levitation": "beam", "nature+levitation": "beam", "levitation+nature": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"levitation+lightning": "bolt", "lightning+levitation": "bolt", "levitation+metal": "bolt",
		"metal+levitation": "bolt", "nature+levitation": "bolt", "levitation+nature": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.static_drift, runner, "wall").symbols, BOOK.sprite, "float a charge to a conductor")
	t.eq(choose.call(BOOK.sprite, runner, "rune").symbols, BOOK.static_drift, "draw a runner toward iron")
	t.eq(choose.call(BOOK.keel, runner, "wall").symbols, BOOK.iron_lift, "lift a plate in the chase")
	t.eq(choose.call(BOOK.iron_lift, runner, "rune").symbols, BOOK.keel, "make the struck limb swing")
	t.eq(choose.call(BOOK.wind_burr, runner, "wall").symbols, BOOK.treetop, "grow a treetop in the lane")
	t.eq(choose.call(BOOK.treetop, runner, "rune").symbols, BOOK.wind_burr, "place a burr at the next footfall")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_nerve_or_raise_a_vine() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"lightning+psychic": "", "psychic+lightning": "", "metal+psychic": "",
		"psychic+metal": "", "nature+psychic": "", "psychic+nature": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"lightning+psychic": "nova", "psychic+lightning": "nova", "metal+psychic": "nova",
		"psychic+metal": "nova", "nature+psychic": "nova", "psychic+nature": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"lightning+psychic": "wall", "psychic+lightning": "rune", "metal+psychic": "wall",
		"psychic+metal": "rune", "nature+psychic": "wall", "psychic+nature": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"lightning+psychic": "beam", "psychic+lightning": "beam", "metal+psychic": "beam",
		"psychic+metal": "beam", "nature+psychic": "beam", "psychic+nature": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"lightning+psychic": "bolt", "psychic+lightning": "bolt", "metal+psychic": "bolt",
		"psychic+metal": "bolt", "nature+psychic": "bolt", "psychic+nature": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.startled_release, runner, "wall").symbols, BOOK.nerve_tic, "trip an exposed target")
	t.eq(choose.call(BOOK.nerve_tic, runner, "rune").symbols, BOOK.startled_release, "startle an attacker before release")
	t.eq(choose.call(BOOK.iron_mind, runner, "wall").symbols, BOOK.shell_shock, "strike worn metal")
	t.eq(choose.call(BOOK.shell_shock, runner, "rune").symbols, BOOK.iron_mind, "make a runner carry iron")
	t.eq(choose.call(BOOK.gaze_vine, runner, "wall").symbols, BOOK.lotus, "catch an onlooker at the flower")
	t.eq(choose.call(BOOK.lotus, runner, "rune").symbols, BOOK.gaze_vine, "put a vine across an aiming lane")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_gaze_or_drum_a_lane() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"psychic+sound": "", "sound+psychic": "", "levitation+psychic": "",
		"psychic+levitation": "", "levitation+sound": "", "sound+levitation": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"psychic+sound": "nova", "sound+psychic": "nova", "levitation+psychic": "nova",
		"psychic+levitation": "nova", "levitation+sound": "nova", "sound+levitation": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"psychic+sound": "wall", "sound+psychic": "rune", "levitation+psychic": "wall",
		"psychic+levitation": "rune", "levitation+sound": "wall", "sound+levitation": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"psychic+sound": "beam", "sound+psychic": "beam", "levitation+psychic": "beam",
		"psychic+levitation": "beam", "levitation+sound": "beam", "sound+levitation": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"psychic+sound": "bolt", "sound+psychic": "bolt", "levitation+psychic": "bolt",
		"psychic+levitation": "bolt", "levitation+sound": "bolt", "sound+levitation": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.wrong_foot, runner, "wall").symbols, BOOK.ringing_gaze, "interrupt a watcher")
	t.eq(choose.call(BOOK.ringing_gaze, runner, "rune").symbols, BOOK.wrong_foot, "catch a foot at the next step")
	t.eq(choose.call(BOOK.gaze_lift, runner, "wall").symbols, BOOK.sky_mirror, "bend the next shot")
	t.eq(choose.call(BOOK.sky_mirror, runner, "rune").symbols, BOOK.gaze_lift, "lift an opponent on the line")
	t.eq(choose.call(BOOK.standing_wave, runner, "wall").symbols, BOOK.hanging_drum, "float a drum in the lane")
	t.eq(choose.call(BOOK.hanging_drum, runner, "rune").symbols, BOOK.standing_wave, "pin near a surface")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_deliver_a_current_or_test_the_plate() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"arcane+lightning": "", "lightning+arcane": "", "arcane+metal": "",
		"metal+arcane": "", "arcane+sound": "", "sound+arcane": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"arcane+lightning": "nova", "lightning+arcane": "nova", "arcane+metal": "nova",
		"metal+arcane": "nova", "arcane+sound": "burst", "sound+arcane": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"arcane+lightning": "wall", "lightning+arcane": "rune", "arcane+metal": "wall",
		"metal+arcane": "rune", "arcane+sound": "rune", "sound+arcane": "wall"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"arcane+lightning": "beam", "lightning+arcane": "beam", "arcane+metal": "beam",
		"metal+arcane": "beam", "arcane+sound": "beam", "sound+arcane": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"arcane+lightning": "bolt", "lightning+arcane": "bolt", "arcane+metal": "bolt",
		"metal+arcane": "bolt", "arcane+sound": "bolt", "sound+arcane": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.even_current, runner, "wall").symbols, BOOK.dry_arc, "start a dry discharge")
	t.eq(choose.call(BOOK.dry_arc, runner, "rune").symbols, BOOK.even_current, "keep the current on one path")
	t.eq(choose.call(BOOK.plate_borer, runner, "wall").symbols, BOOK.repelling_palm, "check a plate at the crossing")
	t.eq(choose.call(BOOK.repelling_palm, runner, "rune").symbols, BOOK.plate_borer, "expose a seam")
	t.eq(choose.call(BOOK.tuned_wave, runner, "rune").symbols, BOOK.helm_knock, "knock the helmet")
	t.eq(choose.call(BOOK.helm_knock, runner, "wall").symbols, BOOK.tuned_wave, "tune a rigid piece")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_slit_or_raise_a_cage() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"arcane+light": "", "light+arcane": "", "arcane+psychic": "",
		"psychic+arcane": "", "arcane+nature": "", "nature+arcane": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"arcane+light": "nova", "light+arcane": "nova", "arcane+psychic": "nova",
		"psychic+arcane": "nova", "arcane+nature": "nova", "nature+arcane": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"arcane+light": "wall", "light+arcane": "rune", "arcane+psychic": "wall",
		"psychic+arcane": "rune", "arcane+nature": "wall", "nature+arcane": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"arcane+light": "beam", "light+arcane": "beam", "arcane+psychic": "beam",
		"psychic+arcane": "beam", "arcane+nature": "beam", "nature+arcane": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"arcane+light": "bolt", "light+arcane": "bolt", "arcane+psychic": "bolt",
		"psychic+arcane": "bolt", "arcane+nature": "bolt", "nature+arcane": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.pinhole, runner, "wall").symbols, BOOK.afterspot, "expose the next position")
	t.eq(choose.call(BOOK.afterspot, runner, "rune").symbols, BOOK.pinhole, "guard a narrow angle")
	t.eq(choose.call(BOOK.clear_mind, runner, "wall").symbols, BOOK.thought_jolt, "break a held thought")
	t.eq(choose.call(BOOK.thought_jolt, runner, "rune").symbols, BOOK.clear_mind, "clear the next step")
	t.eq(choose.call(BOOK.burrow, runner, "wall").symbols, BOOK.root_cage, "grow a breakable cage")
	t.eq(choose.call(BOOK.root_cage, runner, "rune").symbols, BOOK.burrow, "follow a runner under cover")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_living_anchor_or_bind_a_wound() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"life+lightning": "", "lightning+life": "", "life+metal": "",
		"metal+life": "", "life+nature": "", "nature+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"life+lightning": "nova", "lightning+life": "nova", "life+metal": "nova",
		"metal+life": "nova", "life+nature": "burst", "nature+life": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"life+lightning": "wall", "lightning+life": "rune", "life+metal": "wall",
		"metal+life": "rune", "life+nature": "wall", "nature+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"life+lightning": "beam", "lightning+life": "beam", "life+metal": "beam",
		"metal+life": "beam", "life+nature": "beam", "nature+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"life+lightning": "bolt", "lightning+life": "bolt", "life+metal": "bolt",
		"metal+life": "bolt", "life+nature": "bolt", "nature+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.triage_arc, runner, "wall").symbols, BOOK.wake_vine, "shock a wet runner at the vine")
	t.eq(choose.call(BOOK.wake_vine, runner, "rune").symbols, BOOK.triage_arc, "route a spark to a wound")
	t.eq(choose.call(BOOK.bone_pin, runner, "wall").symbols, BOOK.magnet_root, "tug a piece of metal")
	t.eq(choose.call(BOOK.magnet_root, runner, "rune").symbols, BOOK.bone_pin, "pin a fitting to a living limb")
	t.eq(choose.call(BOOK.bark_splint, runner, "wall").symbols, BOOK.drag_root, "stop a jump at the root")
	t.eq(choose.call(BOOK.drag_root, runner, "rune").symbols, BOOK.bark_splint, "bind the planted leg")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_seeing_breathing_or_hearing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"life+light": "", "light+life": "", "life+psychic": "",
		"psychic+life": "", "life+sound": "", "sound+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"life+light": "nova", "light+life": "burst", "life+psychic": "burst",
		"psychic+life": "nova", "life+sound": "nova", "sound+life": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"life+light": "wall", "light+life": "rune", "life+psychic": "wall",
		"psychic+life": "rune", "life+sound": "wall", "sound+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"life+light": "beam", "light+life": "beam", "life+psychic": "beam",
		"psychic+life": "beam", "life+sound": "beam", "sound+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"life+light": "bolt", "light+life": "bolt", "life+psychic": "bolt",
		"psychic+life": "bolt", "life+sound": "bolt", "sound+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.sunfed, runner, "wall").symbols, BOOK.sunflower, "force a runner to turn from the bloom")
	t.eq(choose.call(BOOK.sunflower, runner, "rune").symbols, BOOK.sunfed, "plant the sprout in bright ground")
	t.eq(choose.call(BOOK.calm, runner, "wall").symbols, BOOK.poppy, "hang pollen above a rushing face")
	t.eq(choose.call(BOOK.poppy, runner, "rune").symbols, BOOK.calm, "watch the approaching eyes")
	t.eq(choose.call(BOOK.steady_hum, runner, "wall").symbols, BOOK.listening_vine, "trace the runner by footfall")
	t.eq(choose.call(BOOK.listening_vine, runner, "rune").symbols, BOOK.steady_hum, "brace against a dazing rush")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_conduction_lodging_or_briars() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blood+lightning": "", "lightning+blood": "", "blood+metal": "",
		"metal+blood": "", "blood+nature": "", "nature+blood": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+lightning": "nova", "lightning+blood": "nova", "blood+metal": "nova",
		"metal+blood": "nova", "blood+nature": "burst", "nature+blood": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+lightning": "wall", "lightning+blood": "rune", "blood+metal": "wall",
		"metal+blood": "rune", "blood+nature": "wall", "nature+blood": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+lightning": "beam", "lightning+blood": "beam", "blood+metal": "beam",
		"metal+blood": "beam", "blood+nature": "beam", "nature+blood": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+lightning": "bolt", "lightning+blood": "bolt", "blood+metal": "bolt",
		"metal+blood": "bolt", "blood+nature": "bolt", "nature+blood": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.crimson_chain, runner, "wall").symbols, BOOK.wound_spark, "discharge through one wound")
	t.eq(choose.call(BOOK.wound_spark, runner, "rune").symbols, BOOK.crimson_chain, "link the fresh cuts")
	t.eq(choose.call(BOOK.blood_thread, runner, "wall").symbols, BOOK.thorn_crown, "disarm a metal wand")
	t.eq(choose.call(BOOK.thorn_crown, runner, "rune").symbols, BOOK.blood_thread, "pull a lodged slug")
	t.eq(choose.call(BOOK.red_hedge, runner, "wall").symbols, BOOK.wound_briar, "catch the bleeding runner")
	t.eq(choose.call(BOOK.wound_briar, runner, "rune").symbols, BOOK.red_hedge, "guard the crossing with a hedge")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_with_eyes_wounds_or_a_pulse() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.merge({"facing": atan2(-axis.x, -axis.z), "open_cut": true}, true)
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blood+light": "", "light+blood": "", "blood+psychic": "",
		"psychic+blood": "", "blood+sound": "", "sound+blood": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+light": "nova", "light+blood": "burst", "blood+psychic": "burst",
		"psychic+blood": "nova", "blood+sound": "nova", "sound+blood": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+light": "wall", "light+blood": "rune", "blood+psychic": "rune",
		"psychic+blood": "wall", "blood+sound": "wall", "sound+blood": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+light": "beam", "light+blood": "beam", "blood+psychic": "beam",
		"psychic+blood": "beam", "blood+sound": "beam", "sound+blood": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+light": "bolt", "light+blood": "bolt", "blood+psychic": "bolt",
		"psychic+blood": "bolt", "blood+sound": "bolt", "sound+blood": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var clean := runner.merged({"open_cut": false}, true)
	_shadow_plays(sense, me, clean, "the last visible cut closed", {
		"blood+light": "wall", "light+blood": "", "blood+psychic": "rune", "psychic+blood": ""})
	var away := runner.merged({"facing": atan2(axis.x, axis.z)}, true)
	_shadow_plays(sense, me, away, "the visible opponent turns away", {
		"blood+light": "", "light+blood": "rune", "blood+psychic": "", "psychic+blood": ""})
	var side := CastBody.side_of(m.inputs[1].wand_hand())
	var fore: VoxelPart = m.wizard(1).f.arm[side].fore
	var old_flow := fore.bleed
	fore.bleed = float(Tuning.value("pairs.blood_bot").forearm_flow) + 0.01
	_shadow_plays(sense, me, runner, "a bleeding wand arm cannot pay Blood first", {
		"blood+light": "", "light+blood": "rune", "blood+psychic": "", "psychic+blood": "wall", "blood+sound": ""})
	fore.bleed = old_flow
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.luminous_blood, runner, "wall").symbols, BOOK.red_veil, "obscure the gaze")
	t.eq(choose.call(BOOK.red_veil, runner, "rune").symbols, BOOK.luminous_blood, "reveal an open cut")
	t.eq(choose.call(BOOK.swoon, runner, "rune").symbols, BOOK.frenzy, "meet the stare")
	t.eq(choose.call(BOOK.frenzy, runner, "wall").symbols, BOOK.swoon, "catch a bleeding glance")
	t.eq(choose.call(BOOK.red_tide, runner, "wall").symbols, BOOK.heart_drum, "track the pulse")
	t.eq(choose.call(BOOK.heart_drum, runner, "rune").symbols, BOOK.red_tide, "raise the fallen blood")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_flash_a_conductor_or_a_growing_strip() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner["facing"] = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"light+lightning": "", "lightning+light": "", "light+metal": "",
		"metal+light": "", "light+nature": "", "nature+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"light+lightning": "nova", "lightning+light": "nova", "light+metal": "nova",
		"metal+light": "nova", "light+nature": "burst", "nature+light": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"light+lightning": "wall", "lightning+light": "rune", "light+metal": "wall",
		"metal+light": "rune", "light+nature": "wall", "nature+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"light+lightning": "beam", "lightning+light": "beam", "light+metal": "beam",
		"metal+light": "beam", "light+nature": "beam", "nature+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"light+lightning": "bolt", "lightning+light": "bolt", "light+metal": "bolt",
		"metal+light": "bolt", "light+nature": "bolt", "nature+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	_shadow_plays(sense, me, runner.merged({"facing": atan2(axis.x, axis.z)}, true), "only the watcher sees the sunstrip", {
		"light+nature": "wall", "nature+light": ""})
	_shadow_plays(sense, me, rest.merged({"airborne": true}, true), "a floating target avoids the floor flash", {
		"nature+light": ""})
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.arc_eye, runner, "wall").symbols, BOOK.ion_channel, "guide a discharge along the crossing")
	t.eq(choose.call(BOOK.ion_channel, runner, "rune").symbols, BOOK.arc_eye, "watch the second flash")
	t.eq(choose.call(BOOK.mirror_slug, runner, "wall").symbols, BOOK.compass, "turn worn iron")
	t.eq(choose.call(BOOK.compass, runner, "rune").symbols, BOOK.mirror_slug, "place a mirror by a light")
	t.eq(choose.call(BOOK.sunstrip, runner, "wall").symbols, BOOK.phototropism, "draw out the shoots")
	t.eq(choose.call(BOOK.phototropism, runner, "rune").symbols, BOOK.sunstrip, "meet the runner's gaze")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_the_watchers_wet_lane_or_bleeding_target() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.merge({"facing": atan2(-axis.x, -axis.z)}, true)
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	_shadow_plays(sense, me, runner, "dry ground cannot support a flash", {"sound+light": ""})
	for lane_: Dictionary in [rush, runner, far]:
		pairs_of(m).water_floor.lay((lane_.pos as Vector3).slide(UP), 0.84, 2.0)
	var none := {"light+psychic": "", "psychic+light": "", "light+sound": "",
		"sound+light": "", "blood+levitation": "", "levitation+blood": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"light+psychic": "nova", "psychic+light": "burst", "light+sound": "burst",
		"sound+light": "nova", "blood+levitation": "nova", "levitation+blood": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"light+psychic": "wall", "psychic+light": "rune", "light+sound": "wall",
		"sound+light": "rune", "blood+levitation": "wall", "levitation+blood": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"light+psychic": "beam", "psychic+light": "beam", "light+sound": "beam",
		"sound+light": "beam", "blood+levitation": "beam", "levitation+blood": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"light+psychic": "bolt", "psychic+light": "bolt", "light+sound": "bolt",
		"sound+light": "bolt", "blood+levitation": "bolt", "levitation+blood": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	_shadow_plays(sense, me, runner.merged({"facing": atan2(axis.x, axis.z)}, true), "mental choices need a live gaze", {
		"light+psychic": "", "psychic+light": ""})
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.open_eye, runner, "wall").symbols, BOOK.fixation, "catch a stare")
	t.eq(choose.call(BOOK.fixation, runner, "rune").symbols, BOOK.open_eye, "clear the mind")
	t.eq(choose.call(BOOK.water_flash, runner, "wall").symbols, BOOK.sniper_shatter, "shatter across the crossing")
	t.eq(choose.call(BOOK.sniper_shatter, runner, "rune").symbols, BOOK.water_flash, "flash on wet ground")
	t.eq(choose.call(BOOK.blood_bubble, runner, "wall").symbols, BOOK.head_rush, "raise pressure on upper cuts")
	t.eq(choose.call(BOOK.head_rush, runner, "rune").symbols, BOOK.blood_bubble, "suspend the blood")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_from_marks_wounds_restore_or_a_gravity_trap() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner["open_cut"] = true
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"arcane+blood": "", "blood+arcane": "", "arcane+life": "",
		"life+arcane": "", "arcane+gravity": "", "gravity+arcane": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"arcane+blood": "nova", "blood+arcane": "burst", "arcane+life": "burst",
		"life+arcane": "nova", "arcane+gravity": "nova", "gravity+arcane": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"arcane+blood": "rune", "blood+arcane": "wall", "arcane+life": "rune",
		"life+arcane": "wall", "arcane+gravity": "wall", "gravity+arcane": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"arcane+blood": "beam", "blood+arcane": "beam", "arcane+life": "beam",
		"life+arcane": "beam", "arcane+gravity": "beam", "gravity+arcane": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"arcane+blood": "bolt", "blood+arcane": "bolt", "arcane+life": "bolt",
		"life+arcane": "bolt", "arcane+gravity": "bolt", "gravity+arcane": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var clean := runner.merged({"open_cut": false}, true)
	_shadow_plays(sense, me, clean, "the opponent has no visible cut", {
		"arcane+blood": "", "blood+arcane": "wall"})
	var side := CastBody.side_of(m.inputs[1].wand_hand())
	var fore: VoxelPart = m.wizard(1).f.arm[side].fore
	var old_flow := fore.bleed
	fore.bleed = float(Tuning.value("pairs.blood_bot").forearm_flow) + 0.01
	_shadow_plays(sense, me, runner, "the sigil requires a healthy wand arm", {
		"blood+arcane": "", "arcane+blood": "rune"})
	fore.bleed = old_flow
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.blood_sigil, runner, "rune").symbols, BOOK.force_press, "press an open cut")
	t.eq(choose.call(BOOK.force_press, runner, "wall").symbols, BOOK.blood_sigil, "stamp for the next shot")
	t.eq(choose.call(BOOK.life_seal, runner, "rune").symbols, BOOK.force_brace, "brace under pressure")
	t.eq(choose.call(BOOK.force_brace, runner, "wall").symbols, BOOK.life_seal, "seal the wound")
	t.eq(choose.call(BOOK.drive_down, runner, "wall").symbols, BOOK.snap_well, "draw them back")
	t.eq(choose.call(BOOK.snap_well, runner, "rune").symbols, BOOK.drive_down, "break the upper deck")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_the_lens_a_guard_or_a_better_draw() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(0.45, 0.64, 0.46)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "ac_low_wall", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.38, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"arcane+alchemy": "", "alchemy+arcane": "", "arcane+animation": "",
		"animation+arcane": "", "arcane+chaos": "", "chaos+arcane": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"arcane+alchemy": "burst", "alchemy+arcane": "nova", "arcane+animation": "nova",
		"animation+arcane": "burst", "arcane+chaos": "nova", "chaos+arcane": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"arcane+alchemy": "rune", "alchemy+arcane": "wall", "arcane+animation": "rune",
		"animation+arcane": "wall", "arcane+chaos": "wall", "chaos+arcane": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"arcane+alchemy": "beam", "alchemy+arcane": "beam", "arcane+animation": "beam",
		"animation+arcane": "beam", "arcane+chaos": "beam", "chaos+arcane": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"arcane+alchemy": "bolt", "alchemy+arcane": "bolt", "arcane+animation": "bolt",
		"animation+arcane": "bolt", "arcane+chaos": "bolt", "chaos+arcane": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.gem_seal, runner, "rune").symbols, BOOK.emerald_lens, "focus the lens")
	t.eq(choose.call(BOOK.emerald_lens, runner, "wall").symbols, BOOK.gem_seal, "press the seal")
	t.eq(choose.call(BOOK.force_ram, runner, "rune").symbols, BOOK.force_guard, "use a moving guard")
	t.eq(choose.call(BOOK.force_guard, runner, "wall").symbols, BOOK.force_ram, "drive a prop")
	t.eq(choose.call(BOOK.high_draw, runner, "wall").symbols, BOOK.sure_hand, "keep the force contact")
	t.eq(choose.call(BOOK.sure_hand, runner, "rune").symbols, BOOK.high_draw, "draw the stronger body")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_by_spilled_blood_and_wand_arm_cost() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner["open_cut"] = true
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"blood+gravity": "", "gravity+blood": "", "blood+alchemy": "",
		"alchemy+blood": "", "blood+animation": "", "animation+blood": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+gravity": "nova", "gravity+blood": "nova", "blood+alchemy": "nova",
		"alchemy+blood": "nova", "blood+animation": "nova", "animation+blood": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+gravity": "wall", "gravity+blood": "rune", "blood+alchemy": "wall",
		"alchemy+blood": "rune", "blood+animation": "wall", "animation+blood": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+gravity": "beam", "gravity+blood": "beam", "blood+alchemy": "beam",
		"alchemy+blood": "beam", "blood+animation": "beam", "animation+blood": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+gravity": "bolt", "gravity+blood": "bolt", "blood+alchemy": "bolt",
		"alchemy+blood": "bolt", "blood+animation": "bolt", "animation+blood": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var clean := runner.merged({"open_cut": false}, true)
	_shadow_plays(sense, me, clean, "no cut to feed the living pool", {
		"blood+animation": "wall", "animation+blood": ""})
	var side := CastBody.side_of(m.inputs[1].wand_hand())
	var fore: VoxelPart = m.wizard(1).f.arm[side].fore
	var old_flow := fore.bleed
	fore.bleed = float(Tuning.value("pairs.blood_bot").forearm_flow) + 0.01
	_shadow_plays(sense, me, runner, "decline a dangerous price while bleeding", {
		"blood+gravity": "", "gravity+blood": "", "blood+alchemy": "", "alchemy+blood": "rune",
		"blood+animation": "", "animation+blood": "rune"})
	fore.bleed = old_flow
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.pooling, runner, "wall").symbols, BOOK.blood_wells, "draw to the pool")
	t.eq(choose.call(BOOK.blood_wells, runner, "rune").symbols, BOOK.pooling, "punish the lower wound")
	t.eq(choose.call(BOOK.bloodstone, runner, "wall").symbols, BOOK.ruby, "focus the beam")
	t.eq(choose.call(BOOK.ruby, runner, "rune").symbols, BOOK.bloodstone, "solidify the spill")
	t.eq(choose.call(BOOK.risen_pool, runner, "wall").symbols, BOOK.red_springs, "wake the bench")
	t.eq(choose.call(BOOK.red_springs, runner, "rune").symbols, BOOK.risen_pool, "raise the spill")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_by_the_price_or_take_the_crossing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"blood+chaos": "", "chaos+blood": "", "life+gravity": "",
		"gravity+life": "", "life+alchemy": "", "alchemy+life": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"blood+chaos": "nova", "chaos+blood": "nova", "life+gravity": "nova",
		"gravity+life": "nova", "life+alchemy": "nova", "alchemy+life": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"blood+chaos": "wall", "chaos+blood": "rune", "life+gravity": "wall",
		"gravity+life": "rune", "life+alchemy": "wall", "alchemy+life": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"blood+chaos": "beam", "chaos+blood": "beam", "life+gravity": "beam",
		"gravity+life": "beam", "life+alchemy": "beam", "alchemy+life": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"blood+chaos": "bolt", "chaos+blood": "bolt", "life+gravity": "bolt",
		"gravity+life": "bolt", "life+alchemy": "bolt", "alchemy+life": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var side := CastBody.side_of(m.inputs[1].wand_hand())
	var fore: VoxelPart = m.wizard(1).f.arm[side].fore
	var old_flow := fore.bleed
	fore.bleed = float(Tuning.value("pairs.blood_bot").forearm_flow) + 0.01
	_shadow_plays(sense, me, runner, "neither draw can use a bleeding wand arm", {
		"blood+chaos": "", "chaos+blood": "", "life+gravity": "wall", "gravity+life": "rune",
		"life+alchemy": "wall", "alchemy+life": "rune"})
	fore.bleed = old_flow
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.blood_bid, runner, "wall").symbols, BOOK.wound_draw, "favor a wound")
	t.eq(choose.call(BOOK.wound_draw, runner, "rune").symbols, BOOK.blood_bid, "limit the bid")
	t.eq(choose.call(BOOK.vine_curtain, runner, "wall").symbols, BOOK.heavy_gourd, "weigh down the limb")
	t.eq(choose.call(BOOK.heavy_gourd, runner, "rune").symbols, BOOK.vine_curtain, "catch the crossing")
	t.eq(choose.call(BOOK.rawhide, runner, "wall").symbols, BOOK.light_hide, "lighten the metal")
	t.eq(choose.call(BOOK.light_hide, runner, "rune").symbols, BOOK.rawhide, "tighten the hide")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_between_living_wood_chaos_and_ballast() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty(), "a movable prop is in plain view"):
		await Kit.close(self, m)
		return
	var none := {"life+animation": "", "animation+life": "", "life+chaos": "",
		"chaos+life": "", "gravity+alchemy": "", "alchemy+gravity": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"life+animation": "nova", "animation+life": "burst", "life+chaos": "nova",
		"chaos+life": "burst", "gravity+alchemy": "nova", "alchemy+gravity": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"life+animation": "wall", "animation+life": "rune", "life+chaos": "wall",
		"chaos+life": "rune", "gravity+alchemy": "wall", "alchemy+gravity": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"life+animation": "beam", "animation+life": "beam", "life+chaos": "beam",
		"chaos+life": "beam", "gravity+alchemy": "beam", "alchemy+gravity": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"life+animation": "bolt", "animation+life": "bolt", "life+chaos": "bolt",
		"chaos+life": "bolt", "gravity+alchemy": "bolt", "alchemy+gravity": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.green_wood, runner, "wall").symbols, BOOK.wicker, "wake the wicker")
	t.eq(choose.call(BOOK.wicker, runner, "rune").symbols, BOOK.green_wood, "bank off wood")
	t.eq(choose.call(BOOK.growing_lot, runner, "wall").symbols, BOOK.late_bloom, "wait for bloom")
	t.eq(choose.call(BOOK.late_bloom, runner, "rune").symbols, BOOK.growing_lot, "draw a living lot")
	t.eq(choose.call(BOOK.plumb_well, runner, "wall").symbols, BOOK.plumb_drop, "drop the lead")
	t.eq(choose.call(BOOK.plumb_drop, runner, "rune").symbols, BOOK.plumb_well, "bend passing shots")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_falling_prop_a_late_draw_or_iron() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"gravity+animation": "", "animation+gravity": "", "gravity+chaos": "",
		"chaos+gravity": "", "alchemy+animation": "", "animation+alchemy": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"gravity+animation": "nova", "animation+gravity": "nova", "gravity+chaos": "nova",
		"chaos+gravity": "nova", "alchemy+animation": "nova", "animation+alchemy": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"gravity+animation": "wall", "animation+gravity": "rune", "gravity+chaos": "wall",
		"chaos+gravity": "rune", "alchemy+animation": "wall", "animation+alchemy": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"gravity+animation": "beam", "animation+gravity": "beam", "gravity+chaos": "beam",
		"chaos+gravity": "beam", "alchemy+animation": "beam", "animation+alchemy": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"gravity+animation": "bolt", "animation+gravity": "bolt", "gravity+chaos": "bolt",
		"chaos+gravity": "bolt", "alchemy+animation": "bolt", "animation+alchemy": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.heavy_walk, runner, "wall").symbols, BOOK.prop_drop, "drop the prop")
	t.eq(choose.call(BOOK.prop_drop, runner, "rune").symbols, BOOK.heavy_walk, "slow the crossing")
	t.eq(choose.call(BOOK.falling_lot, runner, "wall").symbols, BOOK.last_colour, "wait for the reveal")
	t.eq(choose.call(BOOK.last_colour, runner, "rune").symbols, BOOK.falling_lot, "roll an overhead strike")
	t.eq(choose.call(BOOK.iron_coat, runner, "wall").symbols, BOOK.iron_march, "wake an iron bench")
	t.eq(choose.call(BOOK.iron_march, runner, "rune").symbols, BOOK.iron_coat, "plate a loose object")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_turn_a_piece_into_a_bomb_or_turn_the_room() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"alchemy+chaos": "", "chaos+alchemy": "", "animation+chaos": "",
		"chaos+animation": "", "levitation+gravity": "", "gravity+levitation": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"alchemy+chaos": "nova", "chaos+alchemy": "burst", "animation+chaos": "nova",
		"chaos+animation": "burst", "levitation+gravity": "nova", "gravity+levitation": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"alchemy+chaos": "wall", "chaos+alchemy": "rune", "animation+chaos": "wall",
		"chaos+animation": "rune", "levitation+gravity": "wall", "gravity+levitation": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"alchemy+chaos": "beam", "chaos+alchemy": "beam", "animation+chaos": "beam",
		"chaos+animation": "beam", "levitation+gravity": "beam", "gravity+levitation": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"alchemy+chaos": "bolt", "chaos+alchemy": "bolt", "animation+chaos": "bolt",
		"chaos+animation": "bolt", "levitation+gravity": "bolt", "gravity+levitation": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.patchwork, runner, "wall").symbols, BOOK.volatile, "light one fuse")
	t.eq(choose.call(BOOK.volatile, runner, "rune").symbols, BOOK.patchwork, "change one patch")
	t.eq(choose.call(BOOK.spinning_prop, runner, "wall").symbols, BOOK.lucky_prop, "wake an uncertain prop")
	t.eq(choose.call(BOOK.lucky_prop, runner, "rune").symbols, BOOK.spinning_prop, "roll a wooden prop")
	t.eq(choose.call(BOOK.flip_drop, runner, "wall").symbols, BOOK.carousel, "swing a rival")
	t.eq(choose.call(BOOK.carousel, runner, "rune").symbols, BOOK.flip_drop, "flip and drop")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_pick_a_lift_by_the_landing() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"levitation+alchemy": "", "alchemy+levitation": "", "levitation+animation": "",
		"animation+levitation": "", "levitation+chaos": "", "chaos+levitation": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"levitation+alchemy": "nova", "alchemy+levitation": "nova", "levitation+animation": "nova",
		"animation+levitation": "nova", "levitation+chaos": "nova", "chaos+levitation": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"levitation+alchemy": "wall", "alchemy+levitation": "rune", "levitation+animation": "wall",
		"animation+levitation": "rune", "levitation+chaos": "wall", "chaos+levitation": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"levitation+alchemy": "beam", "alchemy+levitation": "beam", "levitation+animation": "beam",
		"animation+levitation": "beam", "levitation+chaos": "beam", "chaos+levitation": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"levitation+alchemy": "bolt", "alchemy+levitation": "bolt", "levitation+animation": "bolt",
		"animation+levitation": "bolt", "levitation+chaos": "bolt", "chaos+levitation": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.springboard, runner, "wall").symbols, BOOK.steel_disc, "drop the steel")
	t.eq(choose.call(BOOK.steel_disc, runner, "rune").symbols, BOOK.springboard, "lay a spring")
	t.eq(choose.call(BOOK.twin_fall, runner, "wall").symbols, BOOK.ceiling_drop, "animate a ceiling ambush")
	t.eq(choose.call(BOOK.ceiling_drop, runner, "rune").symbols, BOOK.twin_fall, "split a fall")
	t.eq(choose.call(BOOK.light_lot, runner, "wall").symbols, BOOK.orb_wheel, "spin a lifted burden")
	t.eq(choose.call(BOOK.orb_wheel, runner, "rune").symbols, BOOK.light_lot, "draw a lighter burden")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_conduct_a_lift_material_or_live_prop() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var pin := BoxShape3D.new()
	pin.size = Vector3(0.21, 0.24, 0.22)
	Breakable.make(m.court, "ac_low_wall", "iron", me.pos + (runner.pos - me.pos).normalized() * 1.47 + Vector3.BACK * 0.11, 0.0, pin, Vector3.ZERO, [], {}, false, 0.31)
	var none := {"lightning+gravity": "", "gravity+lightning": "", "lightning+alchemy": "",
		"alchemy+lightning": "", "lightning+animation": "", "animation+lightning": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"lightning+gravity": "nova", "gravity+lightning": "burst", "lightning+alchemy": "nova",
		"alchemy+lightning": "burst", "lightning+animation": "nova", "animation+lightning": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"lightning+gravity": "wall", "gravity+lightning": "rune", "lightning+alchemy": "wall",
		"alchemy+lightning": "rune", "lightning+animation": "wall", "animation+lightning": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"lightning+gravity": "beam", "gravity+lightning": "beam", "lightning+alchemy": "beam",
		"alchemy+lightning": "beam", "lightning+animation": "beam", "animation+lightning": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"lightning+gravity": "bolt", "gravity+lightning": "bolt", "lightning+alchemy": "bolt",
		"alchemy+lightning": "bolt", "lightning+animation": "bolt", "animation+lightning": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		var sky := "burst" if seen == rush else ("rune" if seen == runner else ("beam" if seen == rest else "bolt"))
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "a frontal guard leaves the sky open", none.merged({"gravity+lightning": sky}, true))
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.tall_strike, runner, "wall").symbols, BOOK.pull_chain, "draw along a link")
	t.eq(choose.call(BOOK.pull_chain, runner, "rune").symbols, BOOK.tall_strike, "strike from above")
	t.eq(choose.call(BOOK.gold_press, runner, "wall").symbols, BOOK.gold_trail, "leave a gold trail")
	t.eq(choose.call(BOOK.gold_trail, runner, "rune").symbols, BOOK.gold_press, "press a conductive plate")
	t.eq(choose.call(BOOK.spark_skip, runner, "wall").symbols, BOOK.live_conductor, "wake metal")
	t.eq(choose.call(BOOK.live_conductor, runner, "rune").symbols, BOOK.spark_skip, "skip a current")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_chain_a_draw_or_bind_a_fitting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"lightning+chaos": "", "chaos+lightning": "", "metal+gravity": "",
		"gravity+metal": "", "metal+alchemy": "", "alchemy+metal": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"lightning+chaos": "nova", "chaos+lightning": "burst", "metal+gravity": "nova",
		"gravity+metal": "nova", "metal+alchemy": "nova", "alchemy+metal": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"lightning+chaos": "wall", "chaos+lightning": "rune", "metal+gravity": "wall",
		"gravity+metal": "rune", "metal+alchemy": "wall", "alchemy+metal": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"lightning+chaos": "beam", "chaos+lightning": "beam", "metal+gravity": "beam",
		"gravity+metal": "beam", "metal+alchemy": "beam", "alchemy+metal": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"lightning+chaos": "bolt", "chaos+lightning": "bolt", "metal+gravity": "bolt",
		"gravity+metal": "bolt", "metal+alchemy": "bolt", "alchemy+metal": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.charged_lots, runner, "wall").symbols, BOOK.prismatic_chain, "split a contact")
	t.eq(choose.call(BOOK.prismatic_chain, runner, "rune").symbols, BOOK.charged_lots, "choose a charged body")
	t.eq(choose.call(BOOK.iron_press, runner, "wall").symbols, BOOK.sinker, "pull down a weight")
	t.eq(choose.call(BOOK.sinker, runner, "rune").symbols, BOOK.iron_press, "drop a press")
	t.eq(choose.call(BOOK.twin_clasp, runner, "wall").symbols, BOOK.gate_latch, "latch a crossing")
	t.eq(choose.call(BOOK.gate_latch, runner, "rune").symbols, BOOK.twin_clasp, "bind one piece")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_turn_a_plate_or_drop_a_light() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var pin := BoxShape3D.new()
	pin.size = Vector3(0.21, 0.24, 0.22)
	Breakable.make(m.court, "ac_low_wall", "iron", me.pos + (runner.pos - me.pos).normalized() * 1.47 + Vector3.BACK * 0.11, 0.0, pin, Vector3.ZERO, [], {}, false, 0.31)
	var none := {"metal+animation": "", "animation+metal": "", "metal+chaos": "",
		"chaos+metal": "", "light+gravity": "", "gravity+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"metal+animation": "nova", "animation+metal": "nova", "metal+chaos": "nova",
		"chaos+metal": "nova", "light+gravity": "nova", "gravity+light": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"metal+animation": "wall", "animation+metal": "rune", "metal+chaos": "wall",
		"chaos+metal": "rune", "light+gravity": "wall", "gravity+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"metal+animation": "beam", "animation+metal": "beam", "metal+chaos": "beam",
		"chaos+metal": "beam", "light+gravity": "beam", "gravity+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"metal+animation": "bolt", "animation+metal": "bolt", "metal+chaos": "bolt",
		"chaos+metal": "bolt", "light+gravity": "bolt", "gravity+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		var sky := "burst" if seen == rush else ("rune" if seen == runner else ("beam" if seen == rest else "bolt"))
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "a frontal guard leaves the sky open", none.merged({"gravity+light": sky}, true))
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.iron_guard, runner, "wall").symbols, BOOK.rebel_plate, "wake the fitting")
	t.eq(choose.call(BOOK.rebel_plate, runner, "rune").symbols, BOOK.iron_guard, "march a guard")
	t.eq(choose.call(BOOK.pilgrim_iron, runner, "wall").symbols, BOOK.scrap_lots, "scatter uncertain scraps")
	t.eq(choose.call(BOOK.scrap_lots, runner, "rune").symbols, BOOK.pilgrim_iron, "draw an iron shape")
	t.eq(choose.call(BOOK.falling_star, runner, "wall").symbols, BOOK.tidal_joint, "catch the joint")
	t.eq(choose.call(BOOK.tidal_joint, runner, "rune").symbols, BOOK.falling_star, "fall from the sky")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_decide_between_a_reflection_a_lamp_and_a_flash() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"light+alchemy": "", "alchemy+light": "", "light+animation": "",
		"animation+light": "", "light+chaos": "", "chaos+light": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"light+alchemy": "nova", "alchemy+light": "burst", "light+animation": "nova",
		"animation+light": "nova", "light+chaos": "burst", "chaos+light": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"light+alchemy": "wall", "alchemy+light": "rune", "light+animation": "wall",
		"animation+light": "rune", "light+chaos": "wall", "chaos+light": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"light+alchemy": "beam", "alchemy+light": "beam", "light+animation": "beam",
		"animation+light": "beam", "light+chaos": "beam", "chaos+light": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"light+alchemy": "bolt", "alchemy+light": "bolt", "light+animation": "bolt",
		"animation+light": "bolt", "light+chaos": "bolt", "chaos+light": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.silvering, runner, "wall").symbols, BOOK.glance, "bank a ray")
	t.eq(choose.call(BOOK.glance, runner, "rune").symbols, BOOK.silvering, "silver the patch")
	t.eq(choose.call(BOOK.lamp_guard, runner, "wall").symbols, BOOK.light_puppet, "wake the light")
	t.eq(choose.call(BOOK.light_puppet, runner, "rune").symbols, BOOK.lamp_guard, "raise a moving lamp")
	t.eq(choose.call(BOOK.white_blink, runner, "wall").symbols, BOOK.spectrum_lot, "split a light contact")
	t.eq(choose.call(BOOK.spectrum_lot, runner, "rune").symbols, BOOK.white_blink, "blink on release")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_bring_the_hedge_to_a_fall() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"nature+gravity": "", "gravity+nature": "", "nature+alchemy": "",
		"alchemy+nature": "", "nature+animation": "", "animation+nature": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"nature+gravity": "nova", "gravity+nature": "nova", "nature+alchemy": "nova",
		"alchemy+nature": "nova", "nature+animation": "nova", "animation+nature": "burst"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"nature+gravity": "wall", "gravity+nature": "rune", "nature+alchemy": "wall",
		"alchemy+nature": "rune", "nature+animation": "wall", "animation+nature": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"nature+gravity": "beam", "gravity+nature": "beam", "nature+alchemy": "beam",
		"alchemy+nature": "beam", "nature+animation": "beam", "animation+nature": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"nature+gravity": "bolt", "gravity+nature": "bolt", "nature+alchemy": "bolt",
		"alchemy+nature": "bolt", "nature+animation": "bolt", "animation+nature": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.timber_fall, runner, "wall").symbols, BOOK.knee_root, "root the step")
	t.eq(choose.call(BOOK.knee_root, runner, "rune").symbols, BOOK.timber_fall, "drop timber")
	t.eq(choose.call(BOOK.living_pier, runner, "wall").symbols, BOOK.bark_boots, "bark the boot")
	t.eq(choose.call(BOOK.bark_boots, runner, "rune").symbols, BOOK.living_pier, "grow a living pier")
	t.eq(choose.call(BOOK.hedge_charge, runner, "wall").symbols, BOOK.rooted_guard, "wake a rooted guard")
	t.eq(choose.call(BOOK.rooted_guard, runner, "rune").symbols, BOOK.hedge_charge, "charge with a hedge")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_spot_a_glance_or_scatter_a_handful() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.merge({"facing": atan2(-axis.x, -axis.z)}, true)
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"nature+chaos": "", "chaos+nature": "", "psychic+gravity": "",
		"gravity+psychic": "", "psychic+alchemy": "", "alchemy+psychic": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"nature+chaos": "nova", "chaos+nature": "burst", "psychic+gravity": "burst",
		"gravity+psychic": "nova", "psychic+alchemy": "nova", "alchemy+psychic": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"nature+chaos": "wall", "chaos+nature": "rune", "psychic+gravity": "wall",
		"gravity+psychic": "rune", "psychic+alchemy": "wall", "alchemy+psychic": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"nature+chaos": "beam", "chaos+nature": "beam", "psychic+gravity": "beam",
		"gravity+psychic": "beam", "psychic+alchemy": "beam", "alchemy+psychic": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"nature+chaos": "bolt", "chaos+nature": "bolt", "psychic+gravity": "bolt",
		"gravity+psychic": "bolt", "psychic+alchemy": "bolt", "alchemy+psychic": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		var sky := "nova" if seen == rush else ("rune" if seen == runner else ("beam" if seen == rest else "bolt"))
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "a frontal guard leaves the sky open", none.merged({"gravity+psychic": sky}, true))
		_shadow_plays(sense, me, seen.merged({"facing": atan2(axis.x, axis.z)}, true), "a turned head cannot be burdened", {"psychic+gravity": ""})
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.running_lot, runner, "wall").symbols, BOOK.soil_lot, "cast the soil lot")
	t.eq(choose.call(BOOK.soil_lot, runner, "rune").symbols, BOOK.running_lot, "start a running lot")
	t.eq(choose.call(BOOK.pink_ripple, runner, "wall").symbols, BOOK.heavy_head, "weigh the head")
	t.eq(choose.call(BOOK.heavy_head, runner, "rune").symbols, BOOK.pink_ripple, "call the ripple")
	t.eq(choose.call(BOOK.mercury_cuff, runner, "wall").symbols, BOOK.marble_gaze, "meet a marble gaze")
	t.eq(choose.call(BOOK.marble_gaze, runner, "rune").symbols, BOOK.mercury_cuff, "fasten a mercury cuff")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_read_the_eyes_or_listen_for_the_bell() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.merge({"facing": atan2(-axis.x, -axis.z)}, true)
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"psychic+animation": "", "animation+psychic": "", "psychic+chaos": "",
		"chaos+psychic": "", "sound+gravity": "", "gravity+sound": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"psychic+animation": "nova", "animation+psychic": "burst", "psychic+chaos": "burst",
		"chaos+psychic": "nova", "sound+gravity": "nova", "gravity+sound": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"psychic+animation": "wall", "animation+psychic": "rune", "psychic+chaos": "wall",
		"chaos+psychic": "rune", "sound+gravity": "wall", "gravity+sound": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"psychic+animation": "beam", "animation+psychic": "beam", "psychic+chaos": "beam",
		"chaos+psychic": "beam", "sound+gravity": "beam", "gravity+sound": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"psychic+animation": "bolt", "animation+psychic": "bolt", "psychic+chaos": "bolt",
		"chaos+psychic": "bolt", "sound+gravity": "bolt", "gravity+sound": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen.merged({"facing": atan2(axis.x, axis.z)}, true), "a turned gaze cannot be targeted", {"psychic+animation": "", "psychic+chaos": ""})
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.unwatched, runner, "wall").symbols, BOOK.evil_eye, "meet the evil eye")
	t.eq(choose.call(BOOK.evil_eye, runner, "rune").symbols, BOOK.unwatched, "move while unseen")
	t.eq(choose.call(BOOK.view_lot, runner, "wall").symbols, BOOK.mind_lot, "choose the mental lot")
	t.eq(choose.call(BOOK.mind_lot, runner, "rune").symbols, BOOK.view_lot, "take a view")
	t.eq(choose.call(BOOK.fault_bell, runner, "wall").symbols, BOOK.double_beat, "double the beat")
	t.eq(choose.call(BOOK.double_beat, runner, "rune").symbols, BOOK.fault_bell, "ring the fault bell")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_choose_a_ringing_prop_or_a_chaotic_echo() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var prop_shape := BoxShape3D.new()
	prop_shape.size = Vector3(1.6, 0.5, 0.42)
	var foot := (me.pos as Vector3).slide(UP)
	Breakable.make(m.court, "env_bench", "wood", foot - axis * 1.2, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	Breakable.make(m.court, "env_bench", "wood", (runner.pos as Vector3).slide(UP) + Vector3.BACK * 1.1, 0.0, prop_shape, UP * 0.25, [], {}, false, 0.31)
	if not t.check(not stock.nearest(m.court, me.pos, false).is_empty() and not stock.nearest(m.court, runner.pos, false).is_empty(), "visible stock at the caster and the mark"):
		await Kit.close(self, m)
		return
	var none := {"sound+alchemy": "", "alchemy+sound": "", "sound+animation": "",
		"animation+sound": "", "sound+chaos": "", "chaos+sound": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"sound+alchemy": "nova", "alchemy+sound": "nova", "sound+animation": "nova",
		"animation+sound": "burst", "sound+chaos": "burst", "chaos+sound": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"sound+alchemy": "wall", "alchemy+sound": "rune", "sound+animation": "wall",
		"animation+sound": "rune", "sound+chaos": "wall", "chaos+sound": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"sound+alchemy": "beam", "alchemy+sound": "beam", "sound+animation": "beam",
		"animation+sound": "beam", "sound+chaos": "beam", "chaos+sound": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"sound+alchemy": "bolt", "alchemy+sound": "bolt", "sound+animation": "bolt",
		"animation+sound": "bolt", "sound+chaos": "bolt", "chaos+sound": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.bell_shirt, runner, "wall").symbols, BOOK.chime_lane, "chime the lane")
	t.eq(choose.call(BOOK.chime_lane, runner, "rune").symbols, BOOK.bell_shirt, "ring the shirt")
	t.eq(choose.call(BOOK.prop_blast, runner, "wall").symbols, BOOK.dance, "make the props dance")
	t.eq(choose.call(BOOK.dance, runner, "rune").symbols, BOOK.prop_blast, "blast a loose prop")
	t.eq(choose.call(BOOK.last_crash, runner, "wall").symbols, BOOK.tone_lot, "choose a tone")
	t.eq(choose.call(BOOK.tone_lot, runner, "rune").symbols, BOOK.last_crash, "call the last crash")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)

func test_send_a_newt_or_a_fire_dog() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "the bot sees the lane through its own eyes"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	var rush := runner.merged({"pos": me.pos + axis * 2.6}, true)
	var rest := runner.merged({"vel": Vector3.ZERO}, true)
	var far := rest.merged({"pos": me.pos + axis * 8.4}, true)
	var none := {"beasts+fire": "", "fire+beasts": ""}
	_shadow_plays(sense, me, rush, "meet the rushing foe", {
		"beasts+fire": "nova", "fire+beasts": "nova"})
	_shadow_plays(sense, me, runner, "place a threat on the next step", {
		"beasts+fire": "wall", "fire+beasts": "rune"})
	_shadow_plays(sense, me, rest, "take a still target", {
		"beasts+fire": "beam", "fire+beasts": "beam"})
	_shadow_plays(sense, me, far, "a clear shot at range", {
		"beasts+fire": "bolt", "fire+beasts": "bolt"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "wait for a grounded crossing", none)
	for seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, seen.merged({"ward": true}, true), "wait for the guard to drop", none)
		_shadow_plays(sense, me, seen, "respect the book", none, ["imbue"])
	# In a three-ending book even a nearby bench cannot spend a missing Bolt.
	var thorn_forms := ["burst", "beam", "imbue"]
	_shadow_plays(sense, me, rush, "scatter burning thorns at a rush", {"fire+nature": "burst"}, thorn_forms)
	_shadow_plays(sense, me, rest, "lash the stationary foe", {"fire+nature": "beam"}, thorn_forms)
	_shadow_plays(sense, me, runner, "button a coat against a charging foe", {"fire+nature": "imbue"}, thorn_forms)
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no coat for a leaping wizard", {"fire+nature": ""}, thorn_forms)
	for thorn_seen: Dictionary in [rush, runner, rest, far]:
		_shadow_plays(sense, me, thorn_seen.merged({"ward": true}, true), "keep the thorns sheathed", {"fire+nature": ""}, thorn_forms)
		_shadow_plays(sense, me, thorn_seen, "respect a book of walls", {"fire+nature": ""}, ["wall"])
	_shadow_plays(sense, me, rush.merged({"down": true}, true), "retain the original snare on a fallen foe", {"fire+nature": "bolt"})
	var plain := {"symbols": ["square"], "ending": "rune"}
	var choose := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var pick := sense.attack(me, foe, hand, plain)
			if pick != plain:
				t.eq(pick.ending, ending, "use precisely the requested form")
				return pick
		return plain
	t.eq(choose.call(BOOK.hearth_hound, runner, "wall").symbols, BOOK.ash_newt, "send the newt")
	t.eq(choose.call(BOOK.ash_newt, runner, "rune").symbols, BOOK.hearth_hound, "call a hound")
	t.eq(choose.call(["star"], runner, "wall"), plain, "no invented glyph")
	m.casters[1].forms_allowed = []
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


## See where the real planner puts reaction delay versus flight lead.
## The two orders use the same schools but only one has travel time.
func _light_aim(m: DuelMatch, sense: Sense, me: Dictionary, foe: Dictionary, ray: Array, shot: Array) -> void:
	m.casters[1].forms_allowed = ["bolt"]
	var orders := {}
	var plain := {"symbols": [ray[0]], "ending": "bolt"}
	for i in 64:
		var plan := sense.attack(me, foe, ray, plain)
		if plan.symbols != ray and plan.symbols != shot:
			continue
		var instant: bool = plan.symbols == ray
		if orders.has(instant):
			continue
		orders[instant] = true
		var school := String(GlyphBank.school_entry(plan.symbols[0]).id)
		var speed := BotAim.bolt_speed(school, plan, null)
		t.eq(is_inf(speed), instant, "flight estimate follows the first glyph of " + str(plan.symbols))
		if instant:
			t.eq(plan.get("instant_subject", ""), "light", "only a matching light ray skips flight")
		else:
			t.check(speed > 0.0 and not plan.has("instant_subject"), "a travelling bolt keeps its lead")
		if orders.size() == 2:
			break
	t.eq(orders.size(), 2, "the planner draws both orders with the same two symbols")


func test_light_flashes_pools_and_scrap_follow_the_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "light is in the wide book"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	runner.erase("facing")
	var look := atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 3.0, "facing": look}, true)
	var distant := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var drafter := distant.merged({"vel": Vector3.ZERO, "drawing": true}, true)
	var no_play := {"fire+light": "", "water+light": "", "light+water": "",
		"air+metal": "", "earth+light": "", "light+earth": ""}
	_shadow_plays(sense, me, rush, "watching inside the ring", {
		"fire+light": "nova", "water+light": "nova", "light+water": "nova",
		"air+metal": "nova", "earth+light": "nova", "light+earth": "nova"})
	_shadow_plays(sense, me, rush.merged({"facing": look + PI}, true), "a turned back at close range", {
		"fire+light": "", "water+light": "wall", "earth+light": "wall"})
	_shadow_plays(sense, me, rush.merged({"flames": true}, true), "a burning hem in reach", {"fire+light": "burst"})
	_shadow_plays(sense, me, runner.merged({"flames": true}, true), "outside the short fan", {
		"fire+light": "", "water+light": "wall", "light+water": "wall",
		"air+metal": "wall", "earth+light": "wall", "light+earth": "wall"})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no ground crossing", no_play)
	var picks := _shadow_plays(sense, me, drafter, "a dry distant caster", {
		"fire+light": "bolt", "water+light": "bolt", "light+water": "bolt",
		"air+metal": "beam", "earth+light": "bolt", "light+earth": "bolt"})
	for key: String in ["light+water", "light+earth"]:
		t.check(picks.get(key, {}).get("instant", false), key + " reaches its aim directly")
	for key: String in ["fire+light", "water+light", "earth+light"]:
		t.check(not picks.get(key, {}).get("instant", false), key + " still travels")
	_shadow_plays(sense, me, drafter, "a short cone cannot replace the jet", {"air+metal": ""}, ["bolt"])
	_shadow_plays(sense, me, runner.merged({"vel": Vector3.ZERO}, true), "a still target within the gust", {
		"air+metal": "bolt", "light+earth": "", "earth+light": ""})
	_shadow_plays(sense, me, distant, "a wall-only book still screens the approach", {"light+earth": "wall"}, ["wall"])
	for scene: Dictionary in [rush, drafter, runner]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "wait for the guard", no_play)
	var near_pen := runner.merged({"drawing": true, "vel": Vector3.ZERO}, true)
	_shadow_plays(sense, me, near_pen, "a dry pen", {"fire+light": "bolt"})
	pairs_of(m).water_floor.lay((near_pen.pos as Vector3).slide(UP), 0.86, 2.0)
	_shadow_plays(sense, me, near_pen, "the real puddle changes the fire choice", {
		"fire+light": "", "water+light": "bolt", "light+water": "bolt"})
	_light_aim(m, sense, me, drafter, BOOK.heat_mirage, BOOK.rainbow)
	await Kit.close(self, m)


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


func test_light_wakes_hands_and_blades_follow_the_sighting() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "light is in the wide book"):
		await Kit.close(self, m)
		return
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).normalized()
	runner.erase("facing")
	var look := atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 3.0, "facing": look}, true)
	var distant := runner.merged({"pos": me.pos + axis * 9.0}, true)
	var drafter := distant.merged({"vel": Vector3.ZERO, "drawing": true, "facing": look}, true)
	var no_play := {"air+light": "", "light+air": "", "telekinesis+light": "",
		"light+telekinesis": "", "blades+light": "", "light+blades": ""}
	_shadow_plays(sense, me, rush, "a watcher rushing into the ring", {
		"air+light": "nova", "light+air": "nova", "telekinesis+light": "nova",
		"light+telekinesis": "nova", "blades+light": "nova", "light+blades": "nova"})
	_shadow_plays(sense, me, rush.merged({"facing": look + PI}, true), "looking away", {
		"telekinesis+light": "", "light+telekinesis": "nova", "blades+light": "nova"})
	_shadow_plays(sense, me, runner, "outside the short sweep with no reported gaze", {
		"air+light": "bolt", "light+air": "wall", "telekinesis+light": "",
		"light+telekinesis": "", "blades+light": "wall", "light+blades": "wall"})
	_shadow_plays(sense, me, runner.merged({"facing": look}, true), "watching the approach", {
		"telekinesis+light": "burst", "light+telekinesis": ""})
	_shadow_plays(sense, me, runner.merged({"airborne": true}, true), "no ground crossing", no_play)
	var picks := _shadow_plays(sense, me, distant, "speed beyond the short lane", {
		"air+light": "beam", "light+air": "bolt", "telekinesis+light": "",
		"light+telekinesis": "bolt", "blades+light": "bolt", "light+blades": "bolt"})
	for key: String in ["light+air", "light+telekinesis", "light+blades"]:
		t.check(picks.get(key, {}).get("instant", false), key + " skips flight prediction")
	t.check(picks.get("light+telekinesis", {}).get("arm", false), "the needle aims at the reported casting arm")
	t.check(picks.get("blades+light", {}).get("high", false) and not picks.get("blades+light", {}).get("instant", false),
		"the flying blade aims high and keeps its lead")
	_shadow_plays(sense, me, distant, "the cloud still travels in a bolt-only book", {"air+light": "bolt"}, ["bolt"])
	_shadow_plays(sense, me, distant, "screen the approach in a wall-only book", {
		"light+air": "wall", "blades+light": "wall", "light+blades": "wall"}, ["wall"])
	_shadow_plays(sense, me, distant.merged({"airborne": true}, true), "no updraft under a distant leap", {
		"light+air": "", "air+light": "", "light+telekinesis": "bolt"})
	_shadow_plays(sense, me, drafter, "steady distant watcher", {
		"air+light": "", "telekinesis+light": "bolt", "light+blades": "beam"})
	_shadow_plays(sense, me, drafter, "a brief cut without a beam", {"light+blades": "bolt"}, ["bolt"])
	var near_pen := drafter.merged({"pos": runner.pos}, true)
	picks = _shadow_plays(sense, me, near_pen, "hold light on a steady casting hand", {
		"telekinesis+light": "beam", "light+telekinesis": "beam", "light+blades": "beam"})
	t.check(picks.get("light+telekinesis", {}).get("arm", false), "a held pinch also follows the sleeve")
	_shadow_plays(sense, me, near_pen.merged({"vel": runner.vel}, true), "a moving hand breaks the surgical opening", {
		"telekinesis+light": "burst", "light+telekinesis": "beam", "light+blades": "wall"})
	for scene: Dictionary in [rush, drafter, runner, near_pen]:
		_shadow_plays(sense, me, scene.merged({"ward": true}, true), "wait for the guard", no_play)
	_light_aim(m, sense, me, drafter, BOOK.wand_pinch, BOOK.shutter)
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


func test_stones_pressure_time_and_overhead_bulk_in_both_directions() -> void:
	var m := await _thinker()
	var sense: Sense = m.bot._pairs
	var me := BotEyes.self_state(m.wizard(1), m.casters[1])
	var runner := _shadow_lane(m, me)
	if runner.is_empty() or not t.check(sense != null, "runner observed by the bot"):
		await Kit.close(self, m)
		return
	m.bot._seen["incoming"] = []
	var axis := ((runner.pos as Vector3) - (me.pos as Vector3)).slide(UP).normalized()
	runner.facing = atan2(-axis.x, -axis.z)
	var rush := runner.merged({"pos": me.pos + axis * 2.7}, true)
	var quiet := runner.merged({"vel": Vector3.ZERO}, true)
	var idle := quiet.merged({"pos": me.pos + axis * 8.4}, true)
	var escape := runner.merged({"pos": me.pos + axis * 8.4}, true)
	var shield := idle.merged({"ward": true}, true)
	var jumper := runner.merged({"airborne": true}, true)
	var none := {"earth+size": "", "size+earth": "", "size+arcane": "",
		"time+size": "", "size+time": "", "gravity+size": ""}
	_shadow_plays(sense, me, rush, "a close group is in reach", {
		"earth+size": "nova", "size+earth": "burst", "size+arcane": "burst",
		"time+size": "burst", "size+time": "burst", "gravity+size": "nova"})
	_shadow_plays(sense, me, runner, "sprint across the mark", {
		"earth+size": "rune", "size+earth": "wall", "size+arcane": "wall",
		"time+size": "rune", "size+time": "wall", "gravity+size": "wall"})
	_shadow_plays(sense, me, quiet, "steady hand and measured distance", {
		"earth+size": "beam", "size+earth": "beam", "size+arcane": "beam",
		"time+size": "beam", "size+time": "beam", "gravity+size": "beam"})
	_shadow_plays(sense, me, idle, "only a long line reaches the foe", {
		"earth+size": "bolt", "size+earth": "bolt", "size+arcane": "bolt",
		"time+size": "bolt", "size+time": "bolt", "gravity+size": "bolt"})
	_shadow_plays(sense, me, escape, "avoid overhead drops on a distant runner", {
		"earth+size": "bolt", "size+earth": "bolt", "size+arcane": "bolt",
		"time+size": "bolt", "size+time": "bolt", "gravity+size": ""})
	_shadow_plays(sense, me, shield, "gravity can descend over a front Ward",
		none.merged({"gravity+size": "bolt"}, true))
	_shadow_plays(sense, me, jumper, "no standing foot to mark", none)
	for scene: Dictionary in [rush, runner, quiet, idle, escape, jumper]:
		_shadow_plays(sense, me, scene, "save the coat for a defensive choice", none, ["imbue"])
		_shadow_plays(sense, me, scene.merged({"airborne":true},true), "no ground under the mark", {"gravity+size":""})
		_shadow_plays(sense, me, scene.merged({"ward":true},true), "respect the front Ward",
			{"earth+size":"", "size+earth":"", "size+arcane":"", "time+size":"", "size+time":""})
	var plain := {"symbols": ["square"], "ending": "rune"}
	var decide := func(hand: Array, foe: Dictionary, ending: String) -> Dictionary:
		m.casters[1].forms_allowed = [ending]
		for _attempt in 48:
			var plan := sense.attack(me, foe, hand, plain)
			if plan != plain:
				t.eq(plan.ending, ending, "commit to a permitted ending")
				return plan
		return plain
	t.eq(decide.call(BOOK.moraine, runner, "rune").symbols, BOOK.battlement, "put a section under the crossing")
	t.eq(decide.call(BOOK.battlement, runner, "wall").symbols, BOOK.moraine, "roll into the crossing")
	t.eq(decide.call(BOOK.ar_bigfoot, runner, "wall").symbols, BOOK.inflate, "expand through the crossing")
	t.eq(decide.call(BOOK.echo_scale, runner, "rune").symbols, BOOK.amber_hem, "set a pocket of slow time")
	t.eq(decide.call(BOOK.amber_hem, runner, "wall").symbols, BOOK.echo_scale, "leave a later echo")
	t.eq(decide.call(BOOK.plummet_bulk, shield, "bolt").symbols, BOOK.plummet_bulk, "drop over a frontal guard")
	t.eq(decide.call(BOOK.moraine, jumper, "rune"), plain, "no trap in open air")
	t.eq(decide.call(BOOK.plummet_bulk, jumper, "wall"), plain, "no drop on a flying foe")
	t.eq(decide.call(BOOK.amber_hem, escape, "burst"), plain, "short spray cannot reach a distant runner")
	t.eq(decide.call(["less_than"], runner, "wall"), plain, "one mark cannot complete a pair")
	m.casters[1].forms_allowed = []
	await Kit.close(self, m)
