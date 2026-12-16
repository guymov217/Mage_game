extends OrdanTest
## Independent verification of the spell grammar and the caster's resources against docs/DESIGN.md (not against the
## builder's tests). RecognitionResults are built here from scratch (grammar unit tests may skip drawing).
## Run: godot --headless --path . --script res://tests/casting/verify_grammar_run.gd
## A FAIL names the doc rule the implementation breaks; report() lines are measured numbers.

const Q := RecognitionResult.Quality
const S := RecognitionResult.Size
const V := RecognitionResult.Speed
const P := RecognitionResult.Polarity


# ------------------------------------------------------------------ builders (independent of tests/casting/spell_examples.gd)

func _g(symbol: String, school: String, polarity: int = 0, dots: int = 0, loops: int = 0, conf: float = 0.8,
		ru: String = "", ruc: float = 0.0) -> RecognitionResult.Glyph:
	var g := RecognitionResult.Glyph.new()
	g.symbol = symbol
	g.school = school
	g.polarity = polarity
	g.dots = dots
	g.loops = loops
	g.confidence = conf
	g.runner_up = ru
	g.runner_up_confidence = ruc
	return g


## quality is what a doc-faithful recognizer would set: the doc's bands on the subject's accuracy.
func _r(glyphs: Array, ending: String, size: int = S.MEDIUM, speed: int = V.MEDIUM, charge_s: float = 0.0,
		acc: float = 0.8) -> RecognitionResult:
	var r := RecognitionResult.new()
	for g: RecognitionResult.Glyph in glyphs:
		g.confidence = acc
		r.glyphs.append(g)
	r.ending = ending
	r.size_class = size
	r.speed_class = speed
	r.charge_s = charge_s
	r.duration_s = 0.6 + maxf(charge_s, 0.0)
	r.accuracy = acc
	var close := glyphs.size() > 0 and Grammar.has_close_second(glyphs[0])
	r.quality = Grammar.quality_band(acc, close)
	r.perfect = acc > 0.85
	return r


func _ctx(stance: String = CastContext.CROUCHING) -> CastContext:
	var c := CastContext.new()
	c.stance = stance
	return c


func _fire_bolt(size: int = S.SMALL, speed: int = V.MEDIUM, charge_s: float = 0.0, acc: float = 0.8) -> RecognitionResult:
	return _r([_g("M", "fire")], "bolt", size, speed, charge_s, acc)


func _mom(s: SpellSpec) -> float:
	return float(Grammar.extras(s).get("momentum", 0.0))


## Two earlier casts of other schools, each released so that the next stroke starts 0.4 s later (inside 0.2..0.8):
## the stroke composed at ctx.now = 11.8 with duration 0.5 is the 3rd link of a rhythm chain.
func _prime_crescendo(ctx: CastContext) -> void:
	ctx.recent_casts.clear()
	ctx.recent_casts.append({"school": "water", "form": "bolt", "time": 10.0, "start": 9.5, "crescendo": false, "echo": false})
	ctx.recent_casts.append({"school": "earth", "form": "bolt", "time": 10.9, "start": 10.4, "crescendo": false, "echo": false})
	ctx.now = 11.8


# ------------------------------------------------------------------ 1. the 12 doc examples ("דוגמאות לקסמים משולבים")

func test_v01_twelve_examples_match_doc_words() -> void:
	var c := _ctx(CastContext.STANDING)
	# 1. M small, flick = fast fire bolt
	var e1 := Grammar.compose(_r([_g("M", "fire")], "bolt", S.SMALL, V.FAST), c)
	var e1m := Grammar.compose(_r([_g("M", "fire")], "bolt", S.SMALL, V.MEDIUM), c)
	eq([e1.subject, e1.form, e1.payload], ["fire", "bolt", ""], "ex1 parts")
	check(e1.speed_mps > e1m.speed_mps, "ex1 a fast flick is faster than a medium one")
	# 2. M large, 1 s hold, flick = heavy slow fireball with a wide explosion
	var e2 := Grammar.compose(_r([_g("M", "fire")], "bolt", S.LARGE, V.MEDIUM, 1.0), c)
	check(e2.mass_kg > e1.mass_kg and e2.speed_mps < e1.speed_mps and e2.radius_m > e1.radius_m, "ex2 heavy, slow, wide")
	near(e2.charge, 1.0 + 1.5 * 1.0 / 1.2, 1e-4, "ex2 charge after 1 s of 1.2 s (1..2.5)")
	# 3. wave , Z, horizontal line = electrified water wall
	var e3 := Grammar.compose(_r([_g("wave", "water"), _g("Z", "lightning")], "wall"), c)
	eq([e3.subject, e3.payload, e3.form], ["water", "lightning", "wall"], "ex3 parts")
	check(e3.wet > 0.0 and e3.charge_e > 0.0, "ex3 wet and electrified")
	# 4. square, raise = stone pillar that launches whoever stands on it
	var e4 := Grammar.compose(_r([_g("square", "earth")], "raise"), c)
	eq([e4.subject, e4.form], ["earth", "raise"], "ex4 parts")
	check(e4.push > 0.0, "ex4 launches (push > 0)")
	# 5. reversed square, raise = pit: the ground goes down instead of up
	var e5 := Grammar.compose(_r([_g("square", "earth", P.REVERSED)], "raise"), c)
	check(e5.push < 0.0, "ex5 sinks (push < 0)")
	eq(e5.polarity, P.REVERSED, "ex5 polarity")
	# 6. spiral , M, no ending = firestorm cone in front of the body
	var e6 := Grammar.compose(_r([_g("spiral", "air"), _g("M", "fire")], "burst"), c)
	eq([e6.subject, e6.payload, e6.form], ["air", "fire", "burst"], "ex6 parts")
	check(e6.heat > 0.0 and e6.push > 0.0, "ex6 fire that pushes")
	eq(e6.combo, "Firestorm", "ex6 combo")
	# 7. triangle, two dots in the middle, flick = three ice shards in a fan
	var e7 := Grammar.compose(_r([_g("triangle", "ice", P.NORMAL, 2)], "bolt", S.SMALL), c)
	var e7one := Grammar.compose(_r([_g("triangle", "ice")], "bolt", S.SMALL), c)
	eq(e7.copies, 3, "ex7 three shards")
	check(e7.spread_deg > 0.0, "ex7 a fan")
	check(e7.power < e7one.power, "ex7 each copy weaker (doc: כל אחד חלש יותר)")
	eq(e7.damage_kind, "stab", "ex7 shards stab")
	# 8. star, raise = a skeleton from each corpse or severed limb in range (cap: 2 summons)
	var e8 := Grammar.compose(_r([_g("star", "necromancy")], "raise"), c)
	check(bool(Grammar.extras(e8).get("summon", false)), "ex8 summons")
	# 9. star , square, raise = bone and stone golem
	var e9 := Grammar.compose(_r([_g("star", "necromancy"), _g("square", "earth")], "raise"), c)
	eq([e9.subject, e9.payload, e9.combo], ["necromancy", "earth", "Bone and Stone"], "ex9 parts")
	# 10. infinity, stay aimed = beam of pure force that pushes over time
	var e10 := Grammar.compose(_r([_g("infinity", "arcane")], "beam"), c)
	eq([e10.subject, e10.form], ["arcane", "beam"], "ex10 parts")
	check(e10.push > 0.0 and e10.duration_s > 0.0, "ex10 pushes over time")
	# 11. wave, circle around, two loops = water aura for 8 s
	var e11 := Grammar.compose(_r([_g("wave", "water", P.NORMAL, 0, 2)], "nova"), c)
	near(e11.duration_s, 8.0, 1e-4, "ex11 8 s")
	check(e11.wet > 0.0, "ex11 wet (puts out fire)")
	# 12. triangle, stab down = ice trap that freezes
	var e12 := Grammar.compose(_r([_g("triangle", "ice")], "rune"), c)
	eq(e12.form, "rune", "ex12 form")
	check(e12.heat < 0.0, "ex12 freezes")
	for s: SpellSpec in [e1, e2, e3, e4, e5, e6, e7, e8, e9, e10, e11, e12]:
		report("example %-24s power %.3f radius %.2f speed %.1f mass %.2f cost %.2f" % [s.name, s.power, s.radius_m, s.speed_mps, s.mass_kg, s.mana_cost])


# ------------------------------------------------------------------ 2. cost ("עלות קסם")

func test_v02_cost_anchors() -> void:
	var c := _ctx()
	var small := Grammar.compose(_fire_bolt(S.SMALL), c)
	near(small.mana_cost, 12.0, 0.6, "a small fire bolt costs ~12")
	# large, fully charged fireball with a payload: fire then air (and fire then water) as a bolt
	var big := Grammar.compose(_r([_g("M", "fire"), _g("spiral", "air")], "bolt", S.LARGE, V.MEDIUM, 1.2), c)
	near(big.mana_cost, 70.0, 7.0, "a large charged fireball with a payload costs ~70")
	var literal := 12.0 * 2.5 * Tuning.f("casting.charge_power_max") * 1.4
	report("anchor small bolt %.2f; large charged fireball+payload %.2f; doc formula taken literally (charge 2.5) %.2f" % [small.mana_cost, big.mana_cost, literal])


func test_v03_cost_factors() -> void:
	var c := _ctx()
	var m := Grammar.compose(_fire_bolt(S.MEDIUM), c)
	var l := Grammar.compose(_fire_bolt(S.LARGE), c)
	var sm := Grammar.compose(_fire_bolt(S.SMALL), c)
	near(m.mana_cost / sm.mana_cost, 1.6, 1e-4, "size medium x1.6")
	near(l.mana_cost / sm.mana_cost, 2.5, 1e-4, "size large x2.5")
	var pay := Grammar.compose(_r([_g("M", "fire"), _g("wave", "water")], "bolt", S.SMALL), c)
	near(pay.mana_cost / sm.mana_cost, 1.4, 1e-4, "payload x1.4")
	var three := Grammar.compose(_r([_g("M", "fire", P.NORMAL, 2)], "bolt", S.SMALL), c)
	near(three.mana_cost / sm.mana_cost, 3.0, 1e-4, "copies x3")
	var water := Grammar.compose(_r([_g("wave", "water")], "bolt", S.SMALL), _ctx(CastContext.IN_WATER))
	var water_dry := Grammar.compose(_r([_g("wave", "water")], "bolt", S.SMALL), _ctx())
	near(water.mana_cost / water_dry.mana_cost, 0.75, 1e-4, "in water, water spells 25% cheaper")


# ------------------------------------------------------------------ 3. order ("הסדר קובע")

func test_v04_order_rule_air_fire_vs_fire_air() -> void:
	var c := _ctx()
	var af := Grammar.compose(_r([_g("spiral", "air"), _g("M", "fire")], "burst"), c)
	var fa := Grammar.compose(_r([_g("M", "fire"), _g("spiral", "air")], "burst"), c)
	var fire_only := Grammar.compose(_r([_g("M", "fire")], "burst"), c)
	eq([af.subject, af.payload], ["air", "fire"], "air then fire: air is the body")
	eq([fa.subject, fa.payload], ["fire", "air"], "fire then air: fire is the body")
	check(af.heat > 0.0 and af.push > 0.0, "air then fire = fire cone that also pushes")
	check(af.radius_m > fire_only.radius_m, "air then fire = a WIDE fire cone")
	var bc: Dictionary = Grammar.extras(fa)["contact"]
	check(float(bc["push"]) > 0.0, "fire then air: the blast wave is on contact")
	check(af.to_dict() != fa.to_dict(), "order changes the spell")
	check(af.name != fa.name, "the two orders are different spells but get the same name ('%s' / '%s')" % [af.name, fa.name])


# ------------------------------------------------------------------ 4. the x2 cap ("תקרה אחת לכל הקסם", "ערימת מתאמים")

func test_v05_channel_cap_power() -> void:
	var base := Grammar.compose(_fire_bolt(S.SMALL), _ctx())
	var c := _ctx(CastContext.STANDING)
	c.siphon = true
	_prime_crescendo(c)
	var r := _fire_bolt(S.SMALL)
	r.duration_s = 0.5
	var stacked := Grammar.compose(r, c)
	check(bool(Grammar.extras(stacked)["crescendo"]), "crescendo primed")
	at_most(stacked.power / base.power, 2.0 + 1e-6, "standing + crescendo + siphon power over base")
	report("stacked channels power ratio %.3f (channels %.3f)" % [stacked.power / base.power, float(Grammar.extras(stacked)["channels"])])


## Running is a channel ("רץ: הקליע מקבל את התנע שלך") and momentum sets the damage (SpellSpec.mass_kg), so the cap
## must hold for momentum too: "כל הערוצים ביחד לא יכולים להעלות קסם ליותר מפי 2 מהבסיס שלו".
func test_v06_channel_cap_momentum_running() -> void:
	var r := _fire_bolt(S.LARGE, V.MEDIUM, 1.0)
	r.duration_s = 0.5
	var base := Grammar.compose(r, _ctx())
	var c := _ctx(CastContext.RUNNING)
	c.caster_velocity = Vector3(0, 0, -6.0)
	c.aim_dir = Vector3(0, 0, -1)
	c.siphon = true
	_prime_crescendo(c)
	var run := Grammar.compose(r, c)
	var ratio := _mom(run) / _mom(base)
	report("running 6 m/s + crescendo + siphon on a large charged fire bolt: momentum %.1f vs base %.1f = x%.2f; power x%.2f; speed %.1f vs %.1f" % [
		_mom(run), _mom(base), ratio, run.power / base.power, run.speed_mps, base.speed_mps])
	at_most(ratio, 2.0 + 1e-6, "momentum over base with every channel stacked (cap x2)")
	var c2 := _ctx(CastContext.RUNNING)
	c2.caster_velocity = Vector3(0, 0, -6.0)
	c2.aim_dir = Vector3(0, 0, -1)
	_prime_crescendo(c2)
	var run2 := Grammar.compose(r, c2)
	var c3 := _ctx(CastContext.RUNNING)
	c3.caster_velocity = Vector3(0, 0, -6.0)
	c3.aim_dir = Vector3(0, 0, -1)
	var run3 := Grammar.compose(r, c3)
	report("momentum over base: running+crescendo x%.2f (channels reported %.2f, capped %s); running alone x%.2f" % [
		_mom(run2) / _mom(base), float(Grammar.extras(run2)["channels"]), str(Grammar.extras(run2)["channels_capped"]), _mom(run3) / _mom(base)])
	at_most(_mom(run2) / _mom(base), 2.0 + 1e-6, "running + crescendo momentum over base (cap x2)")


# ------------------------------------------------------------------ 5. failure ("כשל הטלה")

func test_v07_failure_bands() -> void:
	eq(Grammar.quality_band(0.66, false), Q.CLEAN, "0.66 clean")
	eq(Grammar.quality_band(0.60, true), Q.MIXTURE, "0.60 with a close second = mixture")
	eq(Grammar.quality_band(0.44, true), Q.CRUMBLE, "0.44 crumbles even with a close second")
	eq(Grammar.quality_band(0.31, false), Q.CRUMBLE, "0.31 crumbles")
	eq(Grammar.quality_band(0.29, false), Q.BACKFIRE, "0.29 backfires")
	var c := _ctx()
	var clean := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.8), c)
	var crumble := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.4), c)
	near(crumble.power / clean.power, 0.5, 1e-4, "crumble: half effect")
	near(crumble.mana_cost, clean.mana_cost, 1e-4, "crumble: full cost")
	var back := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.2), c)
	check(back.backfire, "below 0.3 backfires")
	near(back.power / clean.power, 0.25, 1e-4, "backfire: a quarter of the power")
	eq(back.form, "burst", "backfire explodes at the wand tip")
	check(bool(Grammar.extras(back).get("wand_damage", false)), "the wand loses voxels")
	# mixture: the two closest symbols combine and it is a discovery
	var mg := _g("M", "fire", P.NORMAL, 0, 0, 0.55, "wave", 0.5)
	var mr := _r([mg], "bolt", S.SMALL, V.MEDIUM, 0.0, 0.55)
	var mix := Grammar.compose(mr, c)
	eq(mix.quality, Q.MIXTURE, "mixture quality")
	eq([mix.subject, mix.payload], ["fire", "water"], "mixture combines the two closest symbols")
	check(bool(Grammar.extras(mix).get("discovery", false)), "mixture is a discovery")
	# 0.45-0.65 with no close second: never 'nothing'
	var lone := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.55), c)
	check(lone != null and lone.quality != Q.CLEAN, "0.55 with no close second is not clean (got %d)" % lone.quality)


func test_v08_perfect_casual_and_ranked() -> void:
	var c := _ctx()
	var normal := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.8), c)
	var p86 := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.86), c)
	check(p86.perfect, "0.86 casual is perfect")
	near(p86.mana_cost / normal.mana_cost, 0.7, 1e-4, "perfect: 30% off")
	var rk := _ctx()
	rk.ranked = true
	var r88 := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.88), rk)
	check(not r88.perfect, "0.88 ranked is not perfect")
	near(r88.mana_cost, normal.mana_cost, 1e-4, "ranked 0.88 pays full")
	var r91 := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.91), rk)
	check(r91.perfect, "0.91 ranked is perfect")
	near(r91.mana_cost / normal.mana_cost, 0.7, 1e-4, "ranked perfect: 30% off")
	near(r91.power, normal.power, 1e-4, "ranked: a discount, never power")


## "מעל 0.85" / "מעל 0.9": above, not at.
func test_v09_perfect_threshold_is_strictly_above() -> void:
	var c := _ctx()
	var r := _fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.85)
	r.perfect = true            # a recognizer that marks >= 0.85
	var s := Grammar.compose(r, c)
	check(not s.perfect, "accuracy exactly 0.85 is not 'above 0.85'")
	var rk := _ctx()
	rk.ranked = true
	var r2 := _fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.9)
	r2.perfect = true
	check(not Grammar.compose(r2, rk).perfect, "ranked: accuracy exactly 0.9 is not 'above 0.9'")


# ------------------------------------------------------------------ 6. price: repeat tax, spark floor, debt

func test_v10_repeat_tax() -> void:
	var c := _ctx()
	var r := _r([_g("M", "fire")], "burst", S.SMALL)
	var costs: Array[float] = []
	for t: float in [0.0, 1.0, 2.0, 3.0]:
		c.now = t
		c.mana = 100.0
		var s := Grammar.compose(r, c)
		costs.append(s.mana_cost)
		c.record(s, r)
	near(costs[1] / costs[0], 1.3, 1e-4, "2nd same school+form within 4 s: +30%")
	report("repeat tax: burst costs %s (ratios %.3f %.3f %.3f)" % [str(costs), costs[1] / costs[0], costs[2] / costs[0], costs[3] / costs[0]])
	var c2 := _ctx()
	c2.now = 0.0
	var s0 := Grammar.compose(r, c2)
	c2.record(s0, r)
	c2.now = 4.01
	near(Grammar.compose(r, c2).mana_cost, s0.mana_cost, 1e-4, "after 4 s no tax")
	c2.now = 2.0
	var other_form := Grammar.compose(_r([_g("M", "fire")], "bolt", S.SMALL), c2)
	near(other_form.mana_cost, Grammar.compose(_r([_g("M", "fire")], "bolt", S.SMALL), _ctx()).mana_cost, 1e-4, "another form: no tax")
	var other_school := Grammar.compose(_r([_g("wave", "water")], "burst", S.SMALL), c2)
	near(other_school.mana_cost, Grammar.compose(_r([_g("wave", "water")], "burst", S.SMALL), _ctx()).mana_cost, 1e-4, "another school: no tax")


func test_v11_debt_becomes_blood_debt() -> void:
	var c := _ctx()
	c.mana = 5.0
	var s := Grammar.compose(_fire_bolt(S.SMALL), c)
	near(s.mana_cost, 12.0, 0.01, "the spell still costs its price")
	near(s.blood_debt, 7.0, 0.01, "the shortfall is blood debt")
	var pool := ManaPool.new()
	pool.mana = 5.0
	near(pool.spend(s), 7.0, 0.01, "spend returns the debt")
	near(pool.mana, 0.0, 1e-6, "mana emptied, never negative")
	var c0 := _ctx()
	c0.mana = 0.0
	var s0 := Grammar.compose(_fire_bolt(S.SMALL), c0)
	near(s0.blood_debt, s0.mana_cost, 1e-4, "mana exactly 0: the whole bolt is debt")
	var ce := _ctx()
	ce.mana = 12.0
	near(Grammar.compose(_fire_bolt(S.SMALL), ce).blood_debt, 0.0, 1e-6, "mana exactly the cost: no debt")


func test_v12_spark_floor_at_zero_mana() -> void:
	var c := _ctx()
	c.mana = 0.0
	var s := Grammar.compose(_r([_g("M", "fire")], "burst", S.SMALL), c)
	check(s != null, "a small burst is always castable")
	near(s.mana_cost, 0.0, 1e-6, "spark pays no mana")
	near(s.blood_debt, 0.0, 1e-6, "spark is not debt")
	check(s.focus_cost > 0.0, "spark is paid in focus")


## The spark is "even at ZERO mana a small burst is always castable"; with mana left, "a spell that costs more than the
## mana left still goes out and the difference is taken from the body" (הטלה בחוב).
func test_v13_spark_floor_only_at_zero_mana() -> void:
	var r := _r([_g("M", "fire", P.NORMAL, 2)], "burst", S.SMALL, V.MEDIUM, 1.2)   # small, fully charged, 3 copies
	var full := _ctx()
	var priced := Grammar.compose(r, full)
	var c := _ctx()
	c.mana = priced.mana_cost - 1.0
	var s := Grammar.compose(r, c)
	report("small charged 3-copy burst: %.2f mana at full mana; at %.2f mana: mana_cost %.2f, debt %.2f, focus %.2f, spark %s, power %.3f (vs %.3f)" % [
		priced.mana_cost, c.mana, s.mana_cost, s.blood_debt, s.focus_cost, str(Grammar.extras(s).get("spark", false)), s.power, priced.power])
	check(s.mana_cost > 0.0, "with %.1f mana left, a %.1f-mana spell must pay mana (debt rule), not go out free as a spark" % [c.mana, priced.mana_cost])
	var pool := ManaPool.new()
	pool.mana = c.mana
	pool.spend(s)
	check(pool.mana < 1.0, "after casting it the caster should not still hold %.1f mana" % pool.mana)


func test_v14_burning_costs_focus_on_the_spark_too() -> void:
	var r := _r([_g("M", "fire")], "burst", S.SMALL)
	var c := _ctx()
	c.mana = 0.0
	var cold := Grammar.compose(r, c)
	c.burning = true
	var hot := Grammar.compose(r, c)
	report("spark focus: not burning %.2f, burning %.2f (drawing drain itself is paid by ManaPool.step)" % [cold.focus_cost, hot.focus_cost])
	at_least(hot.focus_cost, cold.focus_cost * 1.2 - 1e-4, "burning: every non-water/ice spell costs 20% more focus (spark is paid in focus)")


# ------------------------------------------------------------------ 7. resources ("המספרים הפותחים")

func test_v15_mana_regen_delay_and_rate() -> void:
	var pool := ManaPool.new()
	var dt := 1.0 / 120.0
	for k in 120:
		pool.step(dt)
	var spec := SpellSpec.new()
	spec.mana_cost = 40.0
	pool.spend(spec)
	near(pool.mana, 60.0, 1e-4, "spent 40")
	for k in 119:
		pool.step(dt)
	near(pool.mana, 60.0, 1e-3, "no regen during the first second")
	for k in 61:
		pool.step(dt)
	near(pool.mana, 64.0, 0.05, "8/s after 1 s: +4 at 1.5 s")
	for k in 60:
		pool.step(dt)
	near(pool.mana, 68.0, 0.05, "+8 at 2 s")
	for k in 1200:
		pool.step(dt)
	near(pool.mana, 100.0, 1e-6, "capped at 100")
	# random tick sizes give the same timeline
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var p2 := ManaPool.new()
	p2.spend(spec)
	var t := 0.0
	while t < 2.5:
		var d := rng.randf_range(0.001, 0.05)
		d = minf(d, 2.5 - t)
		p2.step(d)
		t += d
	near(p2.mana, 60.0 + 8.0 * 1.5, 0.01, "random ticks: 1.5 s of regen after 2.5 s")


func test_v16_focus_regen_and_drain() -> void:
	var pool := ManaPool.new()
	pool.focus = 50.0
	pool.begin_draw()
	for k in 120:
		pool.step(1.0 / 120.0)
	near(pool.focus, 40.0, 1e-3, "drawing drains 10/s")
	pool.end_draw()
	for k in 120:
		pool.step(1.0 / 120.0)
	near(pool.focus, 60.0, 1e-3, "20/s when not drawing")


func test_v17_cancel_refunds_30_percent() -> void:
	var pool := ManaPool.new()
	var est := SpellSpec.new()
	est.mana_cost = 40.0
	var lost := pool.cancel(est)
	near(lost, 28.0, 1e-4, "70% lost")
	near(pool.mana, 72.0, 1e-4, "30% of the spell's mana comes back")
	check(pool.focus < 100.0, "a cancel costs focus")


# ------------------------------------------------------------------ 8. homing (seal R, "קסמים עוקבים")

func test_v18_homing_penalties() -> void:
	var r := _fire_bolt(S.SMALL)
	r.duration_s = 0.5
	var plain := Grammar.compose(r, _ctx())
	var hc := _ctx()
	hc.homing = true
	var h := Grammar.compose(r, hc)
	check(h.homing, "homing flag")
	near(h.power / plain.power, 0.75, 1e-4, "-25% power")
	near(h.speed_mps / plain.speed_mps, 0.7, 1e-4, "-30% speed")
	var rp := _fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.95)
	var hp := Grammar.compose(rp, hc)
	near(hp.mana_cost, h.mana_cost, 1e-4, "no Perfect cast bonus")
	var cc := _ctx()
	cc.homing = true
	_prime_crescendo(cc)
	var hcres := Grammar.compose(r, cc)
	check(not bool(Grammar.extras(hcres)["crescendo"]), "no crescendo bonus")
	near(hcres.power, h.power, 1e-4, "no crescendo power")


func test_v19_crescendo_rules() -> void:
	var r := _fire_bolt(S.SMALL)
	r.duration_s = 0.5
	var c := _ctx()
	_prime_crescendo(c)
	var s := Grammar.compose(r, c)
	check(bool(Grammar.extras(s)["crescendo"]), "3 schools in rhythm: crescendo")
	near(s.power / Grammar.compose(r, _ctx()).power, 1.25, 1e-4, "+25%")
	# same school twice in the chain: no crescendo
	var c2 := _ctx()
	_prime_crescendo(c2)
	c2.recent_casts[1]["school"] = "fire"
	check(not bool(Grammar.extras(Grammar.compose(r, c2))["crescendo"]), "different schools only")
	# 0.7 s gap: casual yes, ranked no (0.2..0.6)
	var c3 := _ctx()
	_prime_crescendo(c3)
	c3.now = 11.6 + 0.0
	c3.recent_casts[1]["time"] = 10.4   # next start = 11.6 - 0.5 = 11.1 -> gap 0.7
	c3.recent_casts[1]["start"] = 9.9   # 9.9 - 10.0 ... first gap must stay in window: make first cast earlier
	c3.recent_casts[0]["time"] = 9.5
	c3.recent_casts[0]["start"] = 9.0
	check(bool(Grammar.extras(Grammar.compose(r, c3))["crescendo"]), "0.7 s gap is in the casual window")
	c3.ranked = true
	check(not bool(Grammar.extras(Grammar.compose(r, c3))["crescendo"]), "0.7 s gap is outside the ranked window")


# ------------------------------------------------------------------ 9. Echo

func test_v20_echo() -> void:
	var c := _ctx()
	var r := _fire_bolt(S.SMALL)
	c.now = 0.0
	var s := Grammar.compose(r, c)
	c.record(s, r)
	var e := RecognitionResult.new()
	e.echo = true
	c.now = 5.0
	var es := Grammar.compose(e, c)
	check(es != null, "echo repeats the last spell")
	near(es.power / s.power, 0.6, 1e-4, "at 60% power")
	eq(es.name, s.name, "same spell")
	c.record(es, e)
	c.now = 10.0
	check(Grammar.compose(e, c) == null, "no two Echoes in a row")


# ------------------------------------------------------------------ 10. edge cases

func test_v21_no_glyphs_and_unknown_school() -> void:
	var c := _ctx()
	var empty := RecognitionResult.new()
	empty.ending = "bolt"
	empty.quality = Q.CLEAN
	var s := Grammar.compose(empty, c)
	check(s != null, "an empty stroke is never 'nothing' (a malfunction)")
	check(s.backfire, "empty stroke backfires")
	report("empty stroke: subject %s form %s power %.3f mana %.2f" % [s.subject, s.form, s.power, s.mana_cost])
	var unk := Grammar.compose(_r([_g("zzz", "nope")], "bolt"), c)
	check(unk.backfire, "unknown school and symbol backfires")
	var by_symbol := Grammar.compose(_r([_g("M", "nope")], "bolt"), c)
	eq(by_symbol.subject, "fire", "unknown school id, known symbol -> looked up")
	var bad_payload := Grammar.compose(_r([_g("M", "fire"), _g("zzz", "nope")], "bolt", S.SMALL), c)
	eq(bad_payload.payload, "", "unknown payload dropped")
	var bad_ending := Grammar.compose(_r([_g("M", "fire")], "zigzag"), c)
	eq(bad_ending.form, "burst", "unknown ending -> burst")


## [builder correction, see the casting/grammar report] The doc allows a third symbol only after mastering the first two
## ("הסדר קובע: סמל שלישי מותר רק אחרי שליטה בשני הראשונים"). The original check asked a caster with no mastery for a
## changed spell, which the doc forbids; it now asks a caster who mastered water and lightning (CastContext.mastered),
## and checks that without mastery the third symbol, and the dots inside its line, change nothing.
func test_v22_three_glyphs() -> void:
	var c := _ctx()
	var two := Grammar.compose(_r([_g("wave", "water"), _g("Z", "lightning")], "bolt"), c)
	var three := Grammar.compose(_r([_g("wave", "water"), _g("Z", "lightning"), _g("M", "fire")], "bolt"), c)
	var m := _ctx()
	m.mastered = ["water", "lightning"]
	var three_m := Grammar.compose(_r([_g("wave", "water"), _g("Z", "lightning"), _g("M", "fire")], "bolt"), m)
	report("third glyph: 2-glyph %s cost %.2f / 3-glyph %s cost %.2f (no mastery; identical dict: %s) / mastered %s cost %.2f" % [
		two.name, two.mana_cost, three.name, three.mana_cost, str(two.to_dict() == three.to_dict()), three_m.name, three_m.mana_cost])
	check(two.to_dict() != three_m.to_dict(), "a third symbol (an in-stroke modifier, 'סמל שלישי') changes nothing at all")
	check(two.to_dict() == three.to_dict(), "without mastery of the first two, a third symbol is not read")
	# the unread third glyph's dots do not count either (loops sit before the ending and stay the stroke's)
	var three_dots := Grammar.compose(_r([_g("wave", "water"), _g("Z", "lightning"), _g("M", "fire", P.NORMAL, 2, 1)], "bolt"), c)
	eq(three_dots.copies, 1, "an unread third glyph's dots make no copies")
	report("third glyph with 2 dots + 1 loop: copies %d bounces %d (school '%s' ignored)" % [three_dots.copies, three_dots.bounces, "fire"])


func test_v23_copies_and_charge_bounds() -> void:
	var c := _ctx()
	for pair: Array in [[-1, 1], [0, 1], [1, 2], [2, 3], [3, 3], [5, 3]]:
		var s := Grammar.compose(_r([_g("M", "fire", P.NORMAL, int(pair[0]))], "bolt", S.SMALL), c)
		eq(s.copies, int(pair[1]), "dots %d -> copies" % int(pair[0]))
	var split := Grammar.compose(_r([_g("M", "fire", P.NORMAL, 2), _g("wave", "water", P.NORMAL, 2)], "bolt", S.SMALL), c)
	eq(split.copies, 3, "dots on two glyphs still cap at 3")
	for pair: Array in [[-3.0, 1.0], [0.0, 1.0], [0.6, 1.75], [1.2, 2.5], [10.0, 2.5]]:
		var s := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, float(pair[0])), c)
		near(s.charge, float(pair[1]), 1e-4, "charge_s %.1f" % float(pair[0]))
	var ten := Grammar.compose(_fire_bolt(S.LARGE, V.MEDIUM, 10.0), c)
	var full := Grammar.compose(_fire_bolt(S.LARGE, V.MEDIUM, 1.2), c)
	near(ten.mana_cost, full.mana_cost, 1e-4, "10 s hold costs the same as a full charge")
	near(ten.power, full.power, 1e-4, "10 s hold is a full charge")
	# size / speed / quality out of range clamp
	var r := _fire_bolt(S.SMALL)
	r.size_class = 9
	r.speed_class = -4
	r.quality = 17
	var odd := Grammar.compose(r, c)
	check(odd != null and odd.size_class == S.LARGE, "size class clamps")


func test_v24_negative_times() -> void:
	var c := _ctx()
	c.burning = true
	c.now = -50.0
	var r := _fire_bolt(S.SMALL)
	r.duration_s = -5.0
	var s := Grammar.compose(r, c)
	at_least(s.focus_cost, 0.0, "a negative duration must not make focus cost negative")
	var pool := ManaPool.new()
	pool.spend(s)
	at_most(pool.focus, Tuning.f("focus.max"), "focus never above its max")
	report("negative duration while burning: focus_cost %.2f, pool focus after spend %.2f" % [s.focus_cost, pool.focus])
	var p2 := ManaPool.new()
	p2.mana = 50.0
	p2.step(-1.0)
	near(p2.mana, 50.0, 1e-6, "negative dt ignored")


func test_v25_nan_safety() -> void:
	var c := _ctx()
	var r := _fire_bolt(S.SMALL)
	r.charge_s = NAN
	var s := Grammar.compose(r, c)
	check(not is_nan(s.power) and not is_nan(s.mana_cost), "NaN charge_s: power %s cost %s" % [str(s.power), str(s.mana_cost)])
	var pool := ManaPool.new()
	pool.spend(s)
	check(not is_nan(pool.mana), "a NaN cost must not poison the pool (mana %s)" % str(pool.mana))
	var p2 := ManaPool.new()
	p2.step(NAN)
	p2.step(1.0)
	check(not is_nan(p2.mana) and not is_nan(p2.time), "step(NaN) must not poison the pool (mana %s time %s)" % [str(p2.mana), str(p2.time)])
	var r2 := _fire_bolt(S.SMALL)
	r2.accuracy = NAN
	var c2 := _ctx()
	c2.head_hit = true
	var s2 := Grammar.compose(r2, c2)
	check(s2 != null and not is_nan(s2.power), "NaN accuracy with a head hit")


func test_v26_determinism_and_no_mutation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var syms := [["M", "fire"], ["wave", "water"], ["square", "earth"], ["spiral", "air"], ["triangle", "ice"], ["Z", "lightning"],
		["C", "telekinesis"], ["star", "necromancy"], ["infinity", "arcane"]]
	var forms := ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue"]
	var mismatches := 0
	for k in 300:
		var a: Array = syms[rng.randi_range(0, syms.size() - 1)]
		var gl: Array = [_g(a[0], a[1], rng.randi_range(0, 2), rng.randi_range(0, 3), rng.randi_range(0, 2))]
		if rng.randf() < 0.5:
			var b: Array = syms[rng.randi_range(0, syms.size() - 1)]
			gl.append(_g(b[0], b[1]))
		var r := _r(gl, forms[rng.randi_range(0, forms.size() - 1)], rng.randi_range(0, 2), rng.randi_range(0, 2),
			rng.randf_range(0.0, 1.5), rng.randf_range(0.1, 1.0))
		var c := _ctx([CastContext.STANDING, CastContext.RUNNING, CastContext.CROUCHING, CastContext.AIRBORNE, CastContext.IN_WATER][rng.randi_range(0, 4)])
		c.mana = rng.randf_range(0.0, 100.0)
		c.homing = rng.randf() < 0.2
		var before := r.to_dict()
		var mana_before := c.mana
		var s1 := Grammar.compose(r, c)
		var s2 := Grammar.compose(r, c)
		var c3 := _ctx(c.stance)
		c3.mana = c.mana
		c3.homing = c.homing
		var s3 := Grammar.compose(r, c3)
		if s1.to_dict() != s2.to_dict() or s1.to_dict() != s3.to_dict() or str(Grammar.extras(s1)) != str(Grammar.extras(s2)):
			mismatches += 1
		check(r.to_dict() == before, "compose must not mutate the RecognitionResult")
		check(c.mana == mana_before and c.recent_casts.is_empty(), "compose must not mutate the context")
		check(s1.power <= Tuning.f("casting.channel_power_cap") * Tuning.f("casting.charge_power_max") * 1.2 + 1e-4, "power bounded")
	eq(mismatches, 0, "identical input -> identical dict (300 random spells)")


func test_v27_blood_school_casts_with_blood() -> void:
	var c := _ctx()
	var blood := Grammar.compose(_r([_g("drop", "blood")], "bolt", S.SMALL), c)
	var fire := Grammar.compose(_fire_bolt(S.SMALL), c)
	report("blood bolt: mana %.2f debt %.2f power %.3f (fire bolt power %.3f)" % [blood.mana_cost, blood.blood_debt, blood.power, fire.power])
	check(blood.blood_debt > 0.0 or blood.mana_cost == 0.0, "blood school: 'הטלה בדם במקום במאנה' (paid in blood, not mana)")
	near(blood.power / fire.power, 1.5, 1e-3, "blood school: 'קסם חזק פי 1.5'")


## "ספאם של Burst" is closed by the repeat tax; the spark floor must not reopen it. Spam small fire bursts every 0.5 s
## through Grammar.cast with a live ManaPool, starting at 30 mana, and see what the spam costs.
func test_v28_spark_floor_vs_repeat_tax() -> void:
	var pool := ManaPool.new()
	pool.mana = 30.0
	var ctx := _ctx()
	var r := _r([_g("M", "fire")], "burst", S.SMALL)
	r.duration_s = 0.3
	var free_with_mana := 0
	var lines: PackedStringArray = []
	for k in 8:
		var m0 := pool.mana
		var s := Grammar.cast(r, ctx, pool)
		var spark := bool(Grammar.extras(s).get("spark", false))
		if spark and m0 > 0.5:
			free_with_mana += 1
		lines.append("t=%.1f mana %.2f->%.2f focus %.1f price %.2f spark %s" % [pool.time, m0, pool.mana, pool.focus, float(Grammar.extras(s)["cost_parts"]["repeat"]) * 8.4, str(spark)])
		for j in 60:
			pool.step(1.0 / 120.0)
	report("burst spam from 30 mana: " + "; ".join(lines))
	eq(free_with_mana, 0, "small bursts that went out free (spark) while the caster still held mana")


func test_v29_wall_and_summon_caps() -> void:
	var c := _ctx()
	c.active_walls = 2
	var w := Grammar.compose(_r([_g("square", "earth")], "wall"), c)
	eq(int(Grammar.extras(w).get("topples_walls", -1)), 1, "a third wall topples the first")
	c.active_summons = 2
	var sk := Grammar.compose(_r([_g("star", "necromancy")], "raise"), c)
	eq(int(Grammar.extras(sk).get("max_summons", -1)), 2, "at most two summons")
	eq(int(Grammar.extras(sk).get("replaces_summons", -1)), 1, "a third summon replaces one")


## Quality comes from the recognizer; the grammar re-bands it only under a head hit. Observed, not judged.
func test_v30_quality_trust_probe() -> void:
	var c := _ctx()
	var far := _g("M", "fire", P.NORMAL, 0, 0, 0.55, "wave", 0.1)
	var r := _r([far], "bolt", S.SMALL, V.MEDIUM, 0.0, 0.55)
	r.quality = Q.MIXTURE
	var s := Grammar.compose(r, c)
	var r2 := _fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.2)
	r2.quality = Q.CLEAN
	var a := Grammar.compose(r2, c)
	var hh := _ctx()
	hh.head_hit = true
	var b := Grammar.compose(r2, hh)
	report("MIXTURE from the recognizer with a far runner-up (0.55 vs 0.1): grammar quality %d payload '%s'" % [s.quality, s.payload])
	report("CLEAN at accuracy 0.2: quality %d without a head hit, %d with one (penalty is only 0.1)" % [a.quality, b.quality])
	var hp := _ctx()
	hp.homing = true
	var p := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM, 0.0, 0.95), hp)
	report("homing + accuracy 0.95: spec.perfect %s, cost %.2f" % [str(p.perfect), p.mana_cost])
