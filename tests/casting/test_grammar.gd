extends OrdanTest
## The spell grammar (docs/DESIGN.md "דקדוק הקסמים", build-order step 4: "בדיקה יחידה מפיקה את 12 קסמי הדוגמה מהמסמך")
## and the casting rules around it (step 7: failure bands, stance, cancel; "עלות קסם", "קסמים עוקבים", "בדיקת חורים").
## RecognitionResults are built by hand here: this is the one suite allowed to skip drawing.

const Ex := preload("res://tests/casting/spell_examples.gd")

const Q := RecognitionResult.Quality
const S := RecognitionResult.Size
const V := RecognitionResult.Speed
const P := RecognitionResult.Polarity


func _ctx(stance: String = CastContext.STANDING) -> CastContext:
	var c := CastContext.new()
	c.stance = stance
	return c


func _example(id: int) -> RecognitionResult:
	for e: Dictionary in Ex.all():
		if int(e["id"]) == id:
			return e["r"]
	return null


func _spell(id: int, ctx: CastContext = null) -> SpellSpec:
	return Grammar.compose(_example(id), ctx if ctx != null else _ctx())


func _ex(spec: SpellSpec) -> Dictionary:
	return Grammar.extras(spec)


func _fire_bolt(size: int = 0, speed: int = 2, charge_s: float = 0.0) -> RecognitionResult:
	return Ex.result([Ex.glyph("M", "fire")], "bolt", size, speed, charge_s)


# ------------------------------------------------------------------ the 12 doc examples

func test_example_01_small_m_flick_fast_fire_bolt() -> void:
	var s := _spell(1)
	eq(s.subject, "fire", "subject")
	eq(s.payload, "", "no payload")
	eq(s.form, "bolt", "form")
	eq(s.name, "Fire Lance", "name")
	eq(s.damage_kind, "burn", "fire burns")
	near(s.heat, 1.0, 1e-6, "heat")
	eq(s.copies, 1, "copies")
	at_least(s.speed_mps, 0.9 * float(Tuning.arr("spell.bolt_speed_mps")[V.FAST]), "fast")
	check(not s.backfire and s.quality == Q.CLEAN, "clean cast")


func test_example_02_big_m_hold_flick_heavy_slow_fireball() -> void:
	var a := _spell(1)
	var b := _spell(2)
	eq(b.subject, "fire", "subject")
	eq(b.form, "bolt", "form")
	eq(b.size_class, S.LARGE, "large")
	near(b.charge, 1.0 + 1.5 * (1.0 / 1.2), 1e-4, "1 s of 1.2 s charge")
	check(b.radius_m > a.radius_m * 2.0, "wide explosion: radius %.2f vs %.2f" % [b.radius_m, a.radius_m])
	check(b.mass_kg > a.mass_kg * 5.0, "heavy: mass %.2f vs %.2f" % [b.mass_kg, a.mass_kg])
	check(b.speed_mps < a.speed_mps * 0.5, "slow: speed %.2f vs %.2f" % [b.speed_mps, a.speed_mps])
	check(b.power > a.power, "stronger")
	check(float(_ex(b)["momentum"]) > float(_ex(a)["momentum"]), "more momentum")
	check(b.mana_cost > a.mana_cost * 3.0, "costs much more")


func test_example_03_wave_z_line_electrified_water_wall() -> void:
	var s := _spell(3)
	eq(s.subject, "water", "subject")
	eq(s.payload, "lightning", "payload")
	eq(s.form, "wall", "form")
	eq(s.combo, "Charged", "combo")
	eq(s.name, "Charged Wall", "name")
	near(s.wet, 1.0, 1e-6, "wet")
	near(s.charge_e, 1.0, 1e-6, "electrified")
	at_least(s.duration_s, 1.0, "a wall stays")
	eq(s.speed_mps, 0.0, "a wall does not fly")


func test_example_04_square_raise_stone_pillar_launches() -> void:
	var s := _spell(4)
	eq(s.subject, "earth", "subject")
	eq(s.form, "raise", "form")
	eq(s.name, "Stone Rising", "name")
	eq(s.polarity, P.NORMAL, "rises")
	check(s.push > 0.0, "launches whoever stands on it (push %.2f)" % s.push)
	check(s.speed_mps > 0.0 and s.mass_kg > 0.0, "a heavy pillar rising fast")
	eq(s.damage_kind, "blunt", "stone is blunt")
	check(not _ex(s).get("summon", false), "a pillar is not a summon")


func test_example_05_reversed_square_raise_pit() -> void:
	var pillar := _spell(4)
	var pit := _spell(5)
	eq(pit.subject, "earth", "subject")
	eq(pit.form, "raise", "form")
	eq(pit.polarity, P.REVERSED, "reversed")
	check(pit.push < 0.0, "the ground sinks instead of rising (push %.2f)" % pit.push)
	eq(pit.name, "Stone Pit", "name")
	near(pit.mana_cost, pillar.mana_cost, 1e-6, "same price as the pillar")


func test_example_06_spiral_m_burst_firestorm_cone() -> void:
	var s := _spell(6)
	eq(s.subject, "air", "air carries")
	eq(s.payload, "fire", "fire on contact")
	eq(s.form, "burst", "no ending = burst")
	eq(s.combo, "Firestorm", "combo")
	eq(s.name, "Firestorm Burst", "name")
	check(s.heat > 0.5, "burns")
	check(s.push > 0.5, "and pushes")
	check(String(_ex(s).get("order_rule", "")).contains("wide fire cone"), "order rule: wind carrying flames")
	check(s.radius_m > Tuning.f("spell.radius_m.burst") * float(Tuning.arr("spell.size_radius")[S.MEDIUM]), "wide cone")


func test_example_07_triangle_two_dots_flick_three_ice_shards() -> void:
	var s := _spell(7)
	var one := Grammar.compose(Ex.result([Ex.glyph("triangle", "ice")], "bolt", S.SMALL), _ctx())
	eq(s.subject, "ice", "subject")
	eq(s.form, "bolt", "form")
	eq(s.copies, 3, "three shards")
	check(s.spread_deg > 0.0, "in a fan")
	near(s.power, one.power * Tuning.f("casting.dot_copy_power"), 1e-6, "each shard weaker")
	eq(s.damage_kind, "stab", "shards stab")
	near(s.heat, -1.0, 1e-6, "cold")
	near(s.mana_cost, one.mana_cost * 3.0, 1e-6, "cost x copies")


func test_example_08_star_raise_skeletons() -> void:
	var s := _spell(8)
	eq(s.subject, "necromancy", "subject")
	eq(s.form, "raise", "form")
	eq(s.payload, "", "no payload")
	eq(s.name, "Bone Rising", "name")
	check(bool(_ex(s).get("summon", false)), "a summon")
	eq(int(_ex(s).get("max_summons", 0)), Tuning.i("duel.max_summons"), "summons cap")


func test_example_09_star_square_raise_bone_and_stone_golem() -> void:
	var s := _spell(9)
	eq(s.subject, "necromancy", "subject")
	eq(s.payload, "earth", "payload")
	eq(s.form, "raise", "form")
	eq(s.combo, "Bone and Stone", "combo")
	eq(s.name, "Bone and Stone Rising", "name")
	check(bool(_ex(s).get("summon", false)), "a summon")
	eq(s.damage_kind, "blunt", "a stone golem hits blunt")
	check(s.mana_cost > _spell(8).mana_cost, "the payload costs more")


func test_example_10_infinity_beam_pure_force() -> void:
	var s := _spell(10)
	eq(s.subject, "arcane", "subject")
	eq(s.form, "beam", "form")
	eq(s.name, "Arcane Ray", "name")
	check(s.push > 0.0, "pushes")
	eq(s.damage_kind, "blunt", "pure force")
	near(s.heat, 0.0, 1e-6, "no element")
	check(s.duration_s > 0.0, "held over time")
	check(float(_ex(s).get("beam_mana_per_s", 0.0)) > 0.0, "drains mana while held")
	eq(s.speed_mps, 0.0, "not a missile")


func test_example_11_wave_nova_two_loops_water_aura_8s() -> void:
	var s := _spell(11)
	eq(s.subject, "water", "subject")
	eq(s.form, "nova", "form")
	near(s.duration_s, 8.0, 1e-6, "8 seconds")
	near(s.wet, 1.0, 1e-6, "puts out fire")
	eq(s.name, "Water Nova", "name")


func test_example_12_triangle_stab_down_ice_snare() -> void:
	var s := _spell(12)
	eq(s.subject, "ice", "subject")
	eq(s.form, "rune", "form")
	eq(s.name, "Frost Snare", "name")
	near(s.heat, -1.0, 1e-6, "freezes")
	check(s.duration_s > 0.0, "waits on the ground")


func test_examples_table() -> void:
	for e: Dictionary in Ex.all():
		var s := Grammar.compose(e["r"], _ctx())
		check(s != null, "example %d composed" % int(e["id"]))
		report("%2d %-24s %-6s %-11s %-10s pow %.2f r %.2f v %5.1f m %5.2f cost %5.1f" % [int(e["id"]), s.name, s.form, s.subject,
			s.payload if s.payload != "" else "-", s.power, s.radius_m, s.speed_mps, s.mass_kg, s.mana_cost])


# ------------------------------------------------------------------ cost ("עלות קסם")

func test_cost_anchors() -> void:
	var small := Grammar.compose(_fire_bolt(S.SMALL, V.MEDIUM), _ctx())
	var big := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("spiral", "air")], "bolt", S.LARGE, V.MEDIUM,
		Tuning.f("casting.full_charge_s")), _ctx())
	near(small.mana_cost, 12.0, 12.0 * 0.15, "a small fire Bolt costs about 12")
	near(big.mana_cost, 70.0, 70.0 * 0.15, "a large charged fireball with a payload costs about 70")
	report("cost anchors: small fire bolt %.2f (doc ~12), large fully charged fireball + air payload %.2f (doc ~70)" % [small.mana_cost, big.mana_cost])
	var ex2 := _spell(2)
	report("example 2 (large, 1 s hold, no payload): %.2f" % ex2.mana_cost)


func test_cost_formula_factors() -> void:
	var base := Grammar.compose(_fire_bolt(S.SMALL), _ctx()).mana_cost
	near(Grammar.compose(_fire_bolt(S.MEDIUM), _ctx()).mana_cost, base * 1.6, 1e-4, "medium x1.6")
	near(Grammar.compose(_fire_bolt(S.LARGE), _ctx()).mana_cost, base * 2.5, 1e-4, "large x2.5")
	var burst := Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst", S.SMALL), _ctx())
	near(burst.mana_cost, base * float(Grammar.ending("burst")["cost"]), 1e-4, "form cost")
	var with_payload := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("wave", "water")], "bolt", S.SMALL), _ctx())
	var steam_tier := float(Grammar.extras(with_payload)["cost_parts"]["tier"])
	near(with_payload.mana_cost, base * 1.4 * steam_tier, 1e-4, "payload x1.4 (x the pair's tier, rule 11)")
	eq(with_payload.combo, "Steam", "fire + water = steam")
	eq(with_payload.name, "Steam Lance", "the doc's own example name")


func test_repeat_tax() -> void:
	var ctx := _ctx()
	var costs: Array[float] = []
	for t in [0.0, 1.0, 2.0]:
		ctx.now = t
		var s := Grammar.compose(_fire_bolt(), ctx)
		costs.append(s.mana_cost)
		ctx.record(s, _fire_bolt())
	near(costs[0], 12.0, 1e-4, "first")
	near(costs[1], 12.0 * 1.3, 1e-4, "second within 4 s: +30%")
	near(costs[2], 12.0 * 1.3 * 1.3, 1e-4, "third: +30% again")
	ctx.now = 2.5
	near(Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst", S.SMALL), ctx).mana_cost, 12.0 * 0.7, 1e-4, "another form is not taxed")
	near(Grammar.compose(Ex.result([Ex.glyph("triangle", "ice")], "bolt", S.SMALL), ctx).mana_cost, 12.0, 1e-4, "another school is not taxed")
	ctx.now = 6.5
	near(Grammar.compose(_fire_bolt(), ctx).mana_cost, 12.0, 1e-4, "after the window the price is back")


func test_debt() -> void:
	var ctx := _ctx()
	ctx.mana = 10.0
	var s := Grammar.compose(_example(2), ctx)
	check(s != null, "a spell that costs more than the mana left still goes out")
	near(s.blood_debt, s.mana_cost - 10.0, 1e-4, "the shortfall becomes blood debt")
	var pool := ManaPool.new()
	pool.mana = 10.0
	near(pool.spend(s), s.mana_cost - 10.0, 1e-4, "the pool returns the same debt")
	near(pool.mana, 0.0, 1e-6, "mana is empty")
	ctx.mana = 100.0
	eq(Grammar.compose(_example(2), ctx).blood_debt, 0.0, "no debt when affordable")


func test_spark_floor() -> void:
	var ctx := _ctx()
	ctx.mana = 0.0
	var spark := Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst", S.SMALL), ctx)
	check(bool(_ex(spark)["spark"]), "a small burst at zero mana is a spark")
	eq(spark.mana_cost, 0.0, "paid in focus, not mana")
	eq(spark.blood_debt, 0.0, "no debt")
	near(spark.focus_cost, Tuning.f("focus.spark_cost"), 1e-6, "focus.spark_cost")
	var bolt := Grammar.compose(_fire_bolt(), ctx)
	check(not bool(_ex(bolt)["spark"]), "a bolt is not a spark")
	near(bolt.blood_debt, bolt.mana_cost, 1e-6, "a bolt at zero mana is cast in debt")
	var big := Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst", S.LARGE), ctx)
	check(not bool(_ex(big)["spark"]) and big.blood_debt > 0.0, "a large burst is not a spark")
	ctx.mana = 100.0
	check(not bool(_ex(Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst", S.SMALL), ctx))["spark"]), "with mana it is a normal burst")


func test_burning_costs_focus() -> void:
	var ctx := _ctx()
	ctx.burning = true
	var r := _fire_bolt()
	r.duration_s = 0.6
	near(Grammar.compose(r, ctx).focus_cost, Tuning.f("focus.burning_extra") * 0.6 * Tuning.f("focus.drain_drawing_per_s"), 1e-6, "fire costs 20% more focus")
	var w := Ex.result([Ex.glyph("wave", "water")], "bolt", S.SMALL)
	w.duration_s = 0.6
	eq(Grammar.compose(w, ctx).focus_cost, 0.0, "water does not")
	var i := Ex.result([Ex.glyph("triangle", "ice")], "bolt", S.SMALL)
	i.duration_s = 0.6
	eq(Grammar.compose(i, ctx).focus_cost, 0.0, "ice does not")
	ctx.burning = false
	eq(Grammar.compose(r, ctx).focus_cost, 0.0, "not burning: no extra")


# ------------------------------------------------------------------ order, polarity, adverbs

func test_order_matters() -> void:
	var air_fire := Grammar.compose(Ex.result([Ex.glyph("spiral", "air"), Ex.glyph("M", "fire")], "burst"), _ctx())
	var fire_air := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("spiral", "air")], "burst"), _ctx())
	eq(air_fire.combo, fire_air.combo, "same pair, same combo word")
	eq(air_fire.subject, "air", "air first is the body")
	eq(fire_air.subject, "fire", "fire first is the body")
	eq(air_fire.damage_kind, "push", "wind carrying flames pushes")
	eq(fire_air.damage_kind, "burn", "a fireball burns")
	var af := _ex(air_fire)
	var fa := _ex(fire_air)
	check(float(af["body"]["push"]) > 0.5 and float(af["contact"]["heat"]) > 0.5, "air then fire: the body pushes, the contact burns")
	check(float(fa["body"]["heat"]) > 0.5 and float(fa["contact"]["push"]) > 0.5, "fire then air: the body burns, the contact blasts")
	check(air_fire.radius_m > fire_air.radius_m, "air first is the wider cone")
	check(String(af.get("order_rule", "")).contains("cone"), "order rule air->fire")
	check(String(fa.get("order_rule", "")).contains("blast wave"), "order rule fire->air")
	var fb := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("spiral", "air")], "bolt"), _ctx())
	var ab := Grammar.compose(Ex.result([Ex.glyph("spiral", "air"), Ex.glyph("M", "fire")], "bolt"), _ctx())
	check(fb.mass_kg > ab.mass_kg, "a fireball has more body than a gust")
	near(float(_ex(fb)["cost_parts"]["base"]), 12.0, 1e-6, "rule 11: fire then air pays fire's base (the dearer)")
	near(float(_ex(ab)["cost_parts"]["base"]), 12.0, 1e-6, "rule 11: air then fire pays fire's base too, never air's 9")


## DESIGN "מטריצת השילובים" rule 11 (approved by Guy): the base is the dearest drawn school; a control-tier reaction
## pays combo.tier_cost_control; a plain one pays nothing more.
func test_combo_cost_rule11() -> void:
	for pair: Array in [["air", "time"], ["time", "air"], ["water", "earth"], ["earth", "water"], ["fire", "ice"]]:
		var a := String(pair[0])
		var b := String(pair[1])
		var spec := Grammar.compose(Ex.result([Ex.glyph(String(Grammar.school(a)["symbol"]), a), Ex.glyph(String(Grammar.school(b)["symbol"]), b)], "bolt", S.SMALL), _ctx())
		var parts: Dictionary = _ex(spec)["cost_parts"]
		var dear := maxf(float(Grammar.school(a)["base_cost"]), float(Grammar.school(b)["base_cost"]))
		near(float(parts["base"]), dear, 1e-6, "%s then %s: the base is the dearer school's" % [a, b])
		var tier := String(Grammar.matrix_entry(a, b).get("tier", "plain"))
		var want := Tuning.f("combo.tier_cost_control") if tier == "control" else 1.0
		near(float(parts["tier"]), want, 1e-6, "%s then %s: tier %s" % [a, b, tier])
	var solo := Grammar.compose(Ex.result([Ex.glyph("spiral", "air")], "bolt", S.SMALL), _ctx())
	near(float(_ex(solo)["cost_parts"]["tier"]), 1.0, 1e-6, "a single school pays no tier")
	near(float(_ex(solo)["cost_parts"]["base"]), 9.0, 1e-6, "a single air bolt keeps air's own base")


func test_polarity_flips() -> void:
	var rev := Grammar.compose(Ex.result([Ex.glyph("M", "fire", P.REVERSED)], "bolt"), _ctx())
	near(rev.heat, -1.0, 1e-6, "reversed fire is cold")
	eq(rev.name, "Inverse Fire Lance", "name")
	var gust := Grammar.compose(Ex.result([Ex.glyph("spiral", "air")], "burst"), _ctx())
	var vacuum := Grammar.compose(Ex.result([Ex.glyph("spiral", "air", P.REVERSED)], "burst"), _ctx())
	check(gust.push > 0.0 and vacuum.push < 0.0, "reversed spiral = a vacuum that pulls")
	var mir := Grammar.compose(Ex.result([Ex.glyph("spiral", "air", P.MIRRORED)], "burst"), _ctx())
	check(mir.push < 0.0, "a mirrored glyph also flips")


func test_loops_duration_and_bounces() -> void:
	var w0 := Grammar.compose(Ex.result([Ex.glyph("square", "earth")], "wall"), _ctx())
	var w2 := Grammar.compose(Ex.result([Ex.glyph("square", "earth", P.NORMAL, 0, 2)], "wall"), _ctx())
	near(w2.duration_s, w0.duration_s * 2.0, 1e-6, "two loops = a wall that lasts x2")
	var b2 := Grammar.compose(Ex.result([Ex.glyph("M", "fire", P.NORMAL, 0, 2)], "bolt"), _ctx())
	eq(b2.bounces, 2, "loops on a missile are bounces")
	eq(w2.bounces, 0, "walls do not bounce")


func test_speed_class_and_arc() -> void:
	var slow := Grammar.compose(_fire_bolt(S.SMALL, V.SLOW), _ctx())
	var fast := Grammar.compose(_fire_bolt(S.SMALL, V.FAST), _ctx())
	check(fast.speed_mps > slow.speed_mps, "a fast stroke flies faster")
	check(float(_ex(fast)["momentum"]) > float(_ex(slow)["momentum"]), "and hits harder")
	var r := _fire_bolt()
	r.arc = true
	check(Grammar.compose(r, _ctx()).arc, "released above the crosshair: an arc")


func test_charge_range() -> void:
	near(Grammar.compose(_fire_bolt(0, 1, 0.0), _ctx()).charge, 1.0, 1e-6, "no hold")
	near(Grammar.compose(_fire_bolt(0, 1, 5.0), _ctx()).charge, Tuning.f("casting.charge_power_max"), 1e-6, "full charge caps")


func test_school_from_symbol() -> void:
	var r := Ex.result([Ex.glyph("M", "")], "bolt")
	eq(Grammar.compose(r, _ctx()).subject, "fire", "M is fire even when the glyph left its school empty")


func test_deterministic() -> void:
	for e: Dictionary in Ex.all():
		var a := Grammar.compose(e["r"], _ctx()).to_dict()
		var b := Grammar.compose(e["r"], _ctx()).to_dict()
		eq(JSON.stringify(a), JSON.stringify(b), "example %d same twice" % int(e["id"]))


# ------------------------------------------------------------------ quality ("כשל הטלה")

func test_failure_bands() -> void:
	eq(Grammar.quality_band(0.9, false), Q.CLEAN, "0.9")
	eq(Grammar.quality_band(0.65, false), Q.CLEAN, "0.65")
	eq(Grammar.quality_band(0.55, true), Q.MIXTURE, "0.55 with a second symbol: the two closest mix")
	eq(Grammar.quality_band(0.55, false), Q.CRUMBLE, "0.55 with no other symbol at all (nothing to mix with)")
	eq(Grammar.quality_band(0.4, true), Q.CRUMBLE, "0.4")
	eq(Grammar.quality_band(0.29, true), Q.BACKFIRE, "0.29")


func test_mixture_is_a_discovery() -> void:
	var r := Ex.result([Ex.glyph("M", "fire", P.NORMAL, 0, 0, 0.55, "spiral", 0.5)], "burst")
	r.quality = Q.MIXTURE
	var s := Grammar.compose(r, _ctx())
	eq(s.quality, Q.MIXTURE, "mixture")
	eq(s.subject, "fire", "the best match is the subject")
	eq(s.payload, "air", "the runner-up joins it")
	eq(s.combo, "Firestorm", "a real combination")
	check(bool(_ex(s).get("discovery", false)), "flagged as a discovery")
	var clean := Grammar.compose(Ex.result([Ex.glyph("M", "fire")], "burst"), _ctx())
	near(s.power, clean.power, 1e-6, "full power")


func test_crumble_half_effect_full_cost() -> void:
	var clean := Grammar.compose(_fire_bolt(), _ctx())
	var r := _fire_bolt()
	r.quality = Q.CRUMBLE
	r.accuracy = 0.4
	var s := Grammar.compose(r, _ctx())
	near(s.power, clean.power * Tuning.f("quality.crumble_power"), 1e-6, "half effect")
	near(s.mana_cost, clean.mana_cost, 1e-6, "full cost")
	check(not s.backfire, "it still goes out")


func test_backfire_explodes_on_caster() -> void:
	var clean := Grammar.compose(_fire_bolt(), _ctx())
	var r := _fire_bolt()
	r.quality = Q.BACKFIRE
	r.accuracy = 0.2
	var s := Grammar.compose(r, _ctx())
	check(s.backfire, "backfire")
	check(bool(_ex(s)["wand_damage"]), "the wand loses voxels")
	near(s.power, clean.power * Tuning.f("quality.backfire_power"), 1e-6, "quarter power")
	eq(s.form, "burst", "explodes at the wand tip")
	eq(String(_ex(s)["intended_form"]), "bolt", "what was meant is kept")
	near(s.mana_cost, clean.mana_cost, 1e-6, "paid in full")
	var nothing := RecognitionResult.new()
	var n := Grammar.compose(nothing, _ctx())
	check(n != null and n.backfire, "an unreadable stroke never does nothing: it backfires")
	eq(n.subject, Grammar.FALLBACK_SCHOOL, "as raw force")
	var stab := Ex.result([Ex.glyph("M", "fire"), Ex.glyph("infinity", "arcane")], "bolt")
	stab.quality = Q.BACKFIRE
	var st := Grammar.compose(stab, _ctx())
	check(not st.backfire and st.quality == Q.CRUMBLE, "an Arcane payload stabilizes: no backfire")


func test_head_hit_is_less_forgiving() -> void:
	var ctx := _ctx()
	ctx.head_hit = true
	var r := Ex.result([Ex.glyph("M", "fire", P.NORMAL, 0, 0, 0.7, "spiral", 0.65)], "bolt")
	r.accuracy = 0.7
	eq(Grammar.compose(r, _ctx()).quality, Q.CLEAN, "0.7 is clean")
	eq(Grammar.compose(r, ctx).quality, Q.MIXTURE, "0.7 after a head hit mixes")
	var alone := Ex.result([Ex.glyph("M", "fire", P.NORMAL, 0, 0, 0.7)], "bolt")
	alone.accuracy = 0.7
	eq(Grammar.compose(alone, ctx).quality, Q.CRUMBLE, "no close second: crumbles")
	var p := _fire_bolt()
	p.accuracy = 0.9
	p.perfect = true
	check(Grammar.compose(p, _ctx()).perfect, "0.9 is perfect")
	check(not Grammar.compose(p, ctx).perfect, "not after a head hit")


func test_perfect_discount_and_ranked() -> void:
	var plain := Grammar.compose(_fire_bolt(), _ctx())
	var r := _fire_bolt()
	r.accuracy = 0.87
	r.perfect = true
	var casual := Grammar.compose(r, _ctx())
	check(casual.perfect, "0.87 is perfect outside ranked")
	near(casual.mana_cost, plain.mana_cost * Tuning.f("quality.perfect_cost"), 1e-6, "30% discount")
	var rctx := _ctx()
	rctx.ranked = true
	check(not Grammar.compose(r, rctx).perfect, "ranked needs 0.9")
	r.accuracy = 0.92
	var ranked := Grammar.compose(r, rctx)
	check(ranked.perfect, "0.92 is perfect in ranked")
	near(ranked.mana_cost, plain.mana_cost * Tuning.f("quality.perfect_cost"), 1e-6, "ranked: the discount")
	# even if perfect power is tuned up, ranked never gets it
	var entry: Dictionary = Tuning._table["quality.perfect_power"]
	var old: Variant = entry["value"]
	entry["value"] = 1.3
	var casual_up := Grammar.compose(r, _ctx())
	var ranked_up := Grammar.compose(r, rctx)
	entry["value"] = old
	near(casual_up.power, plain.power * 1.3, 1e-6, "casual perfect power follows the knob")
	near(ranked_up.power, plain.power, 1e-6, "ranked: discount only, never power")


# ------------------------------------------------------------------ channels ("הטלה מעבר לשרביט", "החלטות על הערוצים")

func test_stance_channel() -> void:
	var standing := Grammar.compose(_fire_bolt(), _ctx(CastContext.STANDING))
	var still := Grammar.compose(_fire_bolt(), _ctx(CastContext.CROUCHING))
	near(standing.power, still.power * Tuning.f("casting.standing_power"), 1e-6, "standing +15%")
	eq(String(_ex(still)["launch"]), "low", "crouching: low along the floor")
	var air := _ctx(CastContext.AIRBORNE)
	eq(String(_ex(Grammar.compose(_fire_bolt(), air))["launch"]), "diagonal_down", "airborne: diagonal down")
	check(bool(_ex(Grammar.compose(Ex.result([Ex.glyph("spiral", "air")], "burst"), air))["lift_caster"]), "an airborne burst lifts you")
	check(not bool(_ex(Grammar.compose(_fire_bolt(), air))["lift_caster"]), "an airborne bolt does not")
	var run := _ctx(CastContext.RUNNING)
	run.caster_velocity = Vector3(0, 0, -6)
	var ran := Grammar.compose(_fire_bolt(), run)
	near(ran.speed_mps, still.speed_mps + 6.0, 1e-4, "running: the missile carries your speed")
	run.aim_dir = Vector3(1, 0, 0)
	var side := Grammar.compose(_fire_bolt(), run)
	near(side.speed_mps, still.speed_mps, 1e-4, "running sideways adds nothing along the aim")
	check((_ex(side)["carry_lateral"] as Vector3).is_equal_approx(Vector3(0, 0, -6)), "the sideways part is carried separately")
	var wet := _ctx(CastContext.IN_WATER)
	var w := Ex.result([Ex.glyph("wave", "water")], "bolt", S.SMALL)
	near(Grammar.compose(w, wet).mana_cost, Grammar.compose(w, _ctx()).mana_cost * 0.75, 1e-6, "in water: water spells 25% cheaper")
	near(Grammar.compose(_fire_bolt(), wet).mana_cost, standing.mana_cost, 1e-6, "but not fire")


## A rhythm chain: casts of `schools` at release times, each started `gap` s after the previous release.
func _chain(ctx: CastContext, schools: Array, gap: float, t0: float = 10.0) -> SpellSpec:
	var symbols := {"fire": "M", "water": "wave", "earth": "square", "air": "spiral", "ice": "triangle"}
	var t := t0
	var last: SpellSpec = null
	for k in schools.size():
		var r := Ex.result([Ex.glyph(symbols[schools[k]], schools[k])], "bolt", S.SMALL)
		r.duration_s = 0.5
		if k > 0:
			t += gap + r.duration_s
		ctx.now = t
		last = Grammar.compose(r, ctx)
		ctx.record(last, r)
	return last


func test_crescendo_rhythm() -> void:
	var ctx := _ctx(CastContext.RUNNING)
	var third := _chain(ctx, ["fire", "water", "earth"], 0.4)
	check(bool(_ex(third)["crescendo"]), "three schools in rhythm: crescendo")
	var plain := Grammar.compose(Ex.result([Ex.glyph("square", "earth")], "bolt", S.SMALL), _ctx(CastContext.RUNNING))
	near(third.power, plain.power * Tuning.f("casting.crescendo_power"), 1e-6, "the third +25%")
	check(not bool(_ex(_chain(_ctx(), ["fire", "water", "fire"], 0.4))["crescendo"]), "a repeated school breaks the chain")
	check(not bool(_ex(_chain(_ctx(), ["fire", "water", "earth"], 1.0))["crescendo"]), "too slow: no beat")
	check(not bool(_ex(_chain(_ctx(), ["fire", "water", "earth"], 0.1))["crescendo"]), "too fast: no beat")
	var ranked := _ctx()
	ranked.ranked = true
	check(not bool(_ex(_chain(ranked, ["fire", "water", "earth"], 0.7))["crescendo"]), "ranked window ends at 0.6 s")
	check(bool(_ex(_chain(_ctx(), ["fire", "water", "earth"], 0.7))["crescendo"]), "casual window reaches 0.8 s")
	# after a crescendo: 1.5 s without one
	var c2 := _ctx()
	_chain(c2, ["fire", "water", "earth"], 0.3)
	var again := _chain(c2, ["air", "ice"], 0.3, c2.now + 0.8)
	check(not bool(_ex(again)["crescendo"]), "no crescendo right after one")


func test_channel_cap() -> void:
	var ctx := _ctx(CastContext.STANDING)
	ctx.siphon = true
	var third := _chain(ctx, ["fire", "water", "earth"], 0.4)
	var ex := _ex(third)
	check(bool(ex["crescendo"]), "crescendo in the stack")
	var raw := Tuning.f("casting.standing_power") * Tuning.f("casting.crescendo_power") * Tuning.f("casting.siphon_volume")
	near(float(ex["channels"]), raw, 1e-6, "standing x crescendo x siphon before the cap")
	check(bool(ex["channels_capped"]), "over the cap")
	var base := Grammar.compose(Ex.result([Ex.glyph("square", "earth")], "bolt", S.SMALL), _ctx(CastContext.RUNNING))
	near(third.power, base.power * Tuning.f("casting.channel_power_cap"), 1e-6, "all channels together: at most x2 the base")
	near(third.mana_cost, 14.0 * Tuning.f("casting.siphon_mana"), 1e-6, "siphon: half mana")


func test_homing_penalties() -> void:
	var ctx := _ctx()
	ctx.homing = true
	var plain := Grammar.compose(_fire_bolt(), _ctx())
	var hom := Grammar.compose(_fire_bolt(), ctx)
	check(hom.homing, "homing")
	near(hom.power, plain.power * Tuning.f("homing.power"), 1e-6, "power -25%")
	near(hom.speed_mps, plain.speed_mps * Tuning.f("homing.speed"), 1e-4, "speed -30%")
	var r := _fire_bolt()
	r.accuracy = 0.95
	r.perfect = true
	var hp := Grammar.compose(r, ctx)
	near(hp.mana_cost, hom.mana_cost, 1e-6, "no perfect discount")
	var chain_ctx := _ctx()
	_chain(chain_ctx, ["fire", "water"], 0.4)
	chain_ctx.homing = true
	var r3 := Ex.result([Ex.glyph("square", "earth")], "bolt", S.SMALL)
	r3.duration_s = 0.5
	chain_ctx.now += 0.9
	check(not bool(_ex(Grammar.compose(r3, chain_ctx))["crescendo"]), "no crescendo")


func test_echo() -> void:
	var ctx := _ctx()
	var echo := RecognitionResult.new()
	echo.echo = true
	check(Grammar.compose(echo, ctx) == null, "nothing to repeat yet")
	var first := Grammar.cast(_fire_bolt(), ctx)
	ctx.now += 2.0
	var again := Grammar.cast(echo, ctx)
	check(again != null, "echo repeats the last spell")
	eq(again.subject, "fire", "same school")
	near(again.power, first.power * Tuning.f("casting.echo_power"), 1e-6, "at 60%")
	check(bool(_ex(again)["echo"]), "flagged")
	ctx.now += 2.0
	check(Grammar.compose(echo, ctx) == null, "no two echoes in a row")
	ctx.homing = true
	Grammar.cast(_fire_bolt(), ctx)
	ctx.now += 2.0
	check(not Grammar.compose(echo, ctx).homing, "echo takes no seal")


func test_walls_cap() -> void:
	var ctx := _ctx()
	ctx.active_walls = 2
	var s := Grammar.compose(Ex.result([Ex.glyph("square", "earth")], "wall"), ctx)
	eq(int(_ex(s)["topples_walls"]), 1, "a third wall topples the first")
	var dotted := Grammar.compose(Ex.result([Ex.glyph("square", "earth", P.NORMAL, 3)], "wall"), _ctx())
	at_most(float(dotted.copies), float(Tuning.i("duel.max_walls")), "never more walls than the cap")
	var summ := _ctx()
	summ.active_summons = 2
	eq(int(_ex(Grammar.compose(_example(8), summ))["replaces_summons"]), 1, "a third summon replaces the oldest")
	var two := Grammar.compose(Ex.result([Ex.glyph("star", "necromancy", P.NORMAL, 1)], "raise"), _ctx())
	eq(int(_ex(two)["replaces_summons"]), 0, "two summons fit the cap")
	summ.active_summons = 1
	eq(int(_ex(Grammar.compose(Ex.result([Ex.glyph("star", "necromancy", P.NORMAL, 1)], "raise"), summ))["replaces_summons"]), 1, "each copy counts")


# ------------------------------------------------------------------ verifier findings (casting/grammar review)

## "תקרה אחת לכל הקסם": running is a channel, so the momentum obeys the same x2 cap as the power. The missile keeps the
## caster's speed; past the cap its mass gives way.
func test_running_momentum_under_the_cap() -> void:
	var r := _fire_bolt(S.LARGE, V.MEDIUM, 1.0)
	r.duration_s = 0.5
	var base := Grammar.compose(r, _ctx(CastContext.CROUCHING))
	var base_mom := float(_ex(base)["momentum"])
	var run := _ctx(CastContext.RUNNING)
	run.caster_velocity = Vector3(0, 0, -6)
	run.aim_dir = Vector3(0, 0, -1)
	var alone := Grammar.compose(r, run)
	near(alone.speed_mps, base.speed_mps + 6.0, 1e-4, "the missile carries the caster's speed")
	near(float(_ex(alone)["momentum"]) / base_mom, alone.speed_mps / base.speed_mps, 1e-4, "running alone: momentum x the carry")
	near(alone.mass_kg, base.mass_kg, 1e-4, "under the cap the mass is untouched")
	run.siphon = true
	var stacked := Grammar.compose(r, run)
	near(float(_ex(stacked)["momentum"]) / base_mom, Tuning.f("casting.channel_power_cap"), 1e-4, "carry x siphon: momentum capped at x2")
	near(stacked.power / base.power, Tuning.f("casting.channel_power_cap"), 1e-4, "power capped at x2")
	near(stacked.speed_mps, alone.speed_mps, 1e-4, "the cap takes mass, not speed")
	check(bool(_ex(stacked)["channels_capped"]), "reported as capped")
	near(float(_ex(stacked)["channels"]), Tuning.f("casting.siphon_volume") * float(_ex(stacked)["carry"]), 1e-4, "channels include the carry")
	var back := _ctx(CastContext.RUNNING)
	back.caster_velocity = Vector3(0, 0, 4)
	back.aim_dir = Vector3(0, 0, -1)
	var away := Grammar.compose(r, back)
	near(away.speed_mps, base.speed_mps - 4.0, 1e-4, "running away from the aim slows the missile")
	near(away.mass_kg, base.mass_kg, 1e-4, "and keeps its mass")
	check(float(_ex(away)["momentum"]) < base_mom, "so it hits softer")


## "רצפה של ניצוץ: גם במאנה אפס": the spark is the floor at zero mana; with mana left the debt rule applies.
func test_spark_only_at_zero_mana() -> void:
	var burst := Ex.result([Ex.glyph("M", "fire")], "burst", S.SMALL)
	var ctx := _ctx()
	ctx.mana = 5.0
	var debt := Grammar.compose(burst, ctx)
	check(not bool(_ex(debt)["spark"]), "5 mana left: not a spark")
	near(debt.mana_cost, 8.4, 1e-4, "pays its price")
	near(debt.blood_debt, 3.4, 1e-4, "the shortfall is debt")
	ctx.mana = Tuning.f("mana.spark_below") * 0.5
	check(bool(_ex(Grammar.compose(burst, ctx))["spark"]), "an empty-looking bar: spark")
	# the spark pays the burst's own factors in focus: the repeat tax follows it
	ctx.mana = 0.0
	ctx.now = 10.0
	ctx.recent_casts.append({"school": "fire", "form": "burst", "time": 9.5, "start": 9.2, "crescendo": false, "echo": false})
	var taxed := Grammar.compose(burst, ctx)
	check(bool(_ex(taxed)["spark"]), "still a spark")
	near(taxed.focus_cost, Tuning.f("focus.spark_cost") * (1.0 + Tuning.f("mana.repeat_tax")), 1e-4, "a repeated spark costs more focus")
	ctx.burning = true
	burst.duration_s = 0.0
	near(Grammar.compose(burst, ctx).focus_cost, taxed.focus_cost * (1.0 + Tuning.f("focus.burning_extra")), 1e-4, "burning: the spark costs 20% more focus")


## "סמל שלישי מותר רק אחרי שליטה בשני הראשונים": unread without mastery (school and dots), a second payload with it.
func test_third_glyph_needs_mastery() -> void:
	var two := Grammar.compose(Ex.result([Ex.glyph("wave", "water"), Ex.glyph("Z", "lightning")], "bolt"), _ctx())
	var r3 := Ex.result([Ex.glyph("wave", "water"), Ex.glyph("Z", "lightning"), Ex.glyph("M", "fire", P.NORMAL, 2, 1)], "bolt")
	var novice := Grammar.compose(r3, _ctx())
	eq(novice.name, two.name, "not read without mastery")
	eq(novice.copies, 1, "its dots make no copies")
	eq(novice.bounces, 1, "the loops before the ending still count")
	var m := _ctx()
	m.mastered = ["water", "lightning"]
	var master := Grammar.compose(r3, m)
	eq(String(_ex(master)["payload2"]), "fire", "read as a second payload")
	eq(master.name, "Charged Fire Lance", "its adjective joins the name")
	check(master.heat > two.heat, "fire joins the contact")
	eq(master.copies, 3, "its dots count once it is read")
	var half := _ctx()
	half.mastered = ["water"]
	eq(Grammar.compose(r3, half).name, two.name, "both of the first two must be mastered")


## "דם: הטלה בדם במקום במאנה / קסם חזק פי 1.5"; "אסכולת הדם עושה זאת בכוונה ובמחיר נמוך יותר".
func test_blood_school_pays_in_blood() -> void:
	var fire := Grammar.compose(_fire_bolt(), _ctx())
	var blood := Grammar.compose(Ex.result([Ex.glyph("drop", "blood")], "bolt", S.SMALL), _ctx())
	near(blood.power, fire.power * Tuning.f("blood.power"), 1e-6, "x1.5")
	eq(blood.mana_cost, 0.0, "no mana")
	near(blood.blood_debt, 12.0 * Tuning.f("blood.debt_rate"), 1e-6, "paid in blood, cheaper than debt")
	var pool := ManaPool.new()
	near(pool.spend(blood), blood.blood_debt, 1e-6, "the pool takes it as blood")
	near(pool.mana, 100.0, 1e-6, "mana untouched")
	var zero := _ctx()
	zero.mana = 0.0
	check(not bool(_ex(Grammar.compose(Ex.result([Ex.glyph("drop", "blood")], "burst", S.SMALL), zero))["spark"]), "blood is never a spark")


func test_order_names_differ() -> void:
	var af := Grammar.compose(Ex.result([Ex.glyph("spiral", "air"), Ex.glyph("M", "fire")], "burst"), _ctx())
	var fa := Grammar.compose(Ex.result([Ex.glyph("M", "fire"), Ex.glyph("spiral", "air")], "burst"), _ctx())
	eq(af.name, "Firestorm Burst", "air then fire: the firestorm cone")
	eq(fa.name, "Blastfire Burst", "fire then air: the blast")
	eq(af.combo, fa.combo, "one element interaction")


## "מעל 0.85 (בדירוג 0.9)": above, not at.
func test_perfect_is_above_the_threshold() -> void:
	var r := _fire_bolt()
	r.perfect = true
	r.accuracy = Tuning.f("quality.perfect_min")
	check(not Grammar.compose(r, _ctx()).perfect, "exactly 0.85 is not above")
	r.accuracy = Tuning.f("quality.perfect_min") + 0.001
	check(Grammar.compose(r, _ctx()).perfect, "0.851 is")
	var rk := _ctx()
	rk.ranked = true
	r.accuracy = Tuning.f("quality.perfect_min_ranked")
	check(not Grammar.compose(r, rk).perfect, "ranked: exactly 0.9 is not above")


## A broken or lying stroke never makes NaN or negative prices.
func test_sanitized_inputs() -> void:
	var clean := Grammar.compose(_fire_bolt(), _ctx())
	var r := _fire_bolt()
	r.charge_s = NAN
	r.duration_s = NAN
	r.accuracy = NAN
	var s := Grammar.compose(r, _ctx())
	near(s.power, clean.power, 1e-6, "NaN charge reads as no hold")
	near(s.mana_cost, clean.mana_cost, 1e-6, "and costs as no hold")
	var burn := _ctx()
	burn.burning = true
	var neg := _fire_bolt()
	neg.duration_s = -5.0
	eq(Grammar.compose(neg, burn).focus_cost, 0.0, "a negative drawing time costs no focus")
	var run := _ctx(CastContext.RUNNING)
	run.caster_velocity = Vector3(NAN, 0, 0)
	run.aim_dir = Vector3(INF, 0, 0)
	var rs := Grammar.compose(_fire_bolt(), run)
	check(is_finite(rs.speed_mps) and is_finite(rs.mass_kg), "a NaN velocity is ignored")


## A large stroke is a Great spell; the small and medium ones keep the plain name (data/interactions.json size_words).
func test_size_word_leads_the_name() -> void:
	eq(Grammar.spell_name("fire", "", "bolt", false, "", RecognitionResult.Size.LARGE), "Great Fire Lance", "large")
	eq(Grammar.spell_name("fire", "", "bolt", false, "", RecognitionResult.Size.MEDIUM), "Fire Lance", "medium")
	eq(Grammar.spell_name("fire", "", "bolt", false, "", RecognitionResult.Size.SMALL), "Fire Lance", "small")
	eq(Grammar.spell_name("earth", "", "raise", true, "", RecognitionResult.Size.LARGE), "Great Stone Pit", "large reversed")
	eq(Grammar.spell_name("fire", "", "bolt", true, "", RecognitionResult.Size.LARGE), "Great Inverse Fire Lance", "large inverse")
