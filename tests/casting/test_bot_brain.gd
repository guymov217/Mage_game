extends OrdanTest
## The tier table, decision latency and the seeded aim model are pure.


func test_academy_ranks_and_beginner() -> void:
	var table: Dictionary = Tuning.value("bot.tiers")
	var novice: Dictionary = Tuning.value("bot.beginner")
	eq(Tuning.i("bot.levels"), 5)
	eq(Tuning.i("bot.default_tier"), 2)
	for key: String in table:
		eq(table[key].size(), Tuning.i("bot.levels"), key)
		check(novice.has(key), "the beginner needs " + key)
	for i in range(2, Tuning.i("bot.levels") + 1):
		var prev := BotBrain.tier(table, i - 1)
		var curr := BotBrain.tier(table, i)
		for key: String in ["reaction_s", "aim_error_deg", "noise", "think_s"]:
			at_most(curr[key], prev[key], key)
		for key: String in ["lead_k", "speed_k", "read_p", "ward_p", "dodge_p", "schools", "turn_deg_s"]:
			at_least(curr[key], prev[key], key)
		for form in prev.forms:
			check(curr.forms.has(form), form)


func test_reaction_never_beats_the_eye() -> void:
	var floor_s := Tuning.f("bot.read_floor_s")
	near(BotBrain.delay_s({"reaction_s": 0.0}, floor_s), floor_s, 1e-6)
	for i in Tuning.i("bot.levels"):
		var row := BotBrain.tier(Tuning.value("bot.tiers"), i + 1)
		at_least(BotBrain.delay_s(row, floor_s), floor_s)
		at_least(BotBrain.delay_s(row, floor_s), float(row.reaction_s))


func test_aim_is_seeded_and_has_the_tiers_spread() -> void:
	for i in Tuning.i("bot.levels"):
		var row := BotBrain.tier(Tuning.value("bot.tiers"), i + 1)
		var a := BotBrain.new(row, {}, 482)
		var b := BotBrain.new(row, {}, 482)
		var ss := 0.0
		var n := 1024
		for j in n:
			var err := a.aim_error()
			eq(err, b.aim_error())
			ss += err.length_squared()
		var rms := rad_to_deg(sqrt(ss / (2.0 * n)))
		near(rms, float(row.aim_error_deg), float(row.aim_error_deg) * 0.08, "angular s.d.")


func test_decisions_use_the_snapshot_and_legal_options() -> void:
	var tactics: Dictionary = Tuning.value("bot.tactics")
	var me := {"pos": Vector3.ZERO, "mana": 0.0, "can_echo": false, "airborne": false, "down": false,
		"can_dash": false, "can_ward": true}
	var foe := {"pos": Vector3.FORWARD * 12.0, "down": false, "ward": false, "drawing": true}
	for i in Tuning.i("bot.levels"):
		var row := BotBrain.tier(Tuning.value("bot.tiers"), i + 1)
		var brain := BotBrain.new(row, tactics, 127)
		var symbols := GlyphBank.mvp_symbols()
		me.mana = 0.0
		check(brain.attack(me, foe, symbols).is_empty(), "rests at range when empty")
		if row.aim_arms:
			var nearby := foe.duplicate()
			nearby.pos = Vector3.FORWARD * float(tactics.burst_m) * 0.5
			check(brain.attack(me, nearby, symbols).is_empty(), "a trained caster lets mana recover even in burst range")
		me.mana = Tuning.f("mana.max")
		for trial in 32:
			var recipe := brain.attack(me, foe, symbols)
			check(row.forms.has(recipe.ending))
			for glyph in recipe.symbols:
				check(symbols.slice(0, int(row.schools)).has(glyph))
			check(row.chains or recipe.symbols.size() == 1)
			check(row.hold_charge or recipe.delay == 0.0)
			check(brain.defend(me, "aimed") in ["", "ward"])
