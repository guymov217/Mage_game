extends OrdanTest
## Knockback's model on numbers (scripts/spells/knockback_model.gd, docs/tech/knockback.md section 2): how hard from the spell's
## momentum, per-school push, falloff, caps, Ward, air, perfect only outside ranked, tiers. The bodies: tests/test_ordan_knockback.gd.

const M := 59.3   # (a wizard, kg: docs/tech/knockback.md)


func _dv(J: float, school: String, air := false, ward := 1.0) -> float:
	return KnockbackModel.soft_dv(KnockbackModel.hit_P(J, KnockbackModel.school_k(school), air, ward) / M)


func _raw(J: float, school: String, air := false) -> float:
	return KnockbackModel.hit_P(J, KnockbackModel.school_k(school), air) / M


func _hardness(school: String) -> float:
	return float((Grammar.school(school).get("element", {}) as Dictionary).get("hardness", 0.3))


func test_push_grows_with_momentum_and_tiers_follow() -> void:
	var small := _dv(0.5 * 1.0 * 22.0 * 1.15, "fire")
	var medium := _dv(0.5 * 1.8 * 30.0 * 1.15, "fire")
	var great := _dv(0.5 * 3.2 * 30.0 * 2.875, "fire")
	check(small < medium and medium < great, "push grows with momentum (%.2f < %.2f < %.2f)" % [small, medium, great])
	eq(KnockbackModel.tier_of(small), KnockbackModel.ROCK, "a small fire bolt rocks him (%.2f m/s)" % small)
	eq(KnockbackModel.tier_of(medium), KnockbackModel.STAGGER, "a medium one staggers him (%.2f)" % medium)
	eq(KnockbackModel.tier_of(great), KnockbackModel.FLY, "a great charged one sends him flying (%.2f)" % great)
	near(small, 0.49, 0.01, "small fire bolt dv (doc 2.5)")
	near(medium, 1.20, 0.01, "medium fire bolt dv")
	near(great, 5.35, 0.01, "great charged fire bolt dv")
	eq(KnockbackModel.tier_for(_raw(62.1, "water"), 1.75, false, true), KnockbackModel.STAGGER, "a medium water bolt staggers him (the school pushes further, not a tier higher)")
	# Size and charge are in the momentum: the same speed, more matter or more power, more push.
	check(_dv(0.5 * 3.2 * 30.0, "fire") > _dv(0.5 * 1.8 * 30.0, "fire"), "a bigger spell pushes more")
	check(_dv(0.5 * 1.8 * 30.0 * 2.5, "fire") > _dv(0.5 * 1.8 * 30.0, "fire"), "a charged spell pushes more")


func test_school_push() -> void:
	near(KnockbackModel.school_k("air"), 2.5, 1e-4, "air x2.5")
	near(KnockbackModel.school_k("water"), 1.75, 1e-4, "water x1.75")
	near(KnockbackModel.school_k("earth"), 1.45, 1e-4, "earth x1.45")
	near(KnockbackModel.school_k("fire"), 1.15, 1e-4, "fire x1.15")
	near(KnockbackModel.school_k("ice"), 1.15, 1e-4, "ice x1.15")
	near(KnockbackModel.school_k(""), 1.0, 1e-4, "no school (a falling column): its momentum alone")
	# Air and water push more than they hurt: per unit of hardness (the blow's damage) they push far more than fire or ice.
	for s in ["air", "water"]:
		check(KnockbackModel.school_k(s) / _hardness(s) > 3.0 * KnockbackModel.school_k("fire") / _hardness("fire"), "%s pushes more than its damage" % s)
	# The executor's factor wins over the school's, a pull is negative, a perfect cast pushes more outside ranked only.
	var ev := HitEvent.new()
	ev.school = "fire"
	near(KnockbackModel.event_k(ev), 1.15, 1e-4, "unset: the school's own")
	KnockbackModel.set_push(ev, KnockbackModel.push_scale(0.1 + 1.0, false))   # (fire then air: the payload's push)
	near(KnockbackModel.event_k(ev), 1.0 + 1.5 * 1.1, 1e-4, "an air payload pushes (fire then air)")
	near(KnockbackModel.push_scale(-1.0, false), -2.5, 1e-4, "a reversed air glyph pulls")
	near(KnockbackModel.push_scale(0.1, true, false), 1.15 * Tuning.f("knockback.perfect_push"), 1e-4, "perfect, unranked: more")
	near(KnockbackModel.push_scale(0.1, true, true), 1.15, 1e-4, "perfect, ranked: a discount only, never power")


func test_blast_falloff() -> void:
	var r := 2.4
	var last := INF
	for i in 13:
		var d := r * float(i) / 12.0
		var P := KnockbackModel.blast_P(24.0, 1.15, d, r)
		check(P <= last, "a blast's push falls off with distance (%.2f m: %.1f)" % [d, P])
		last = P
	eq(KnockbackModel.blast_P(24.0, 1.15, r, r), 0.0, "nothing at its radius")
	eq(KnockbackModel.blast_P(24.0, 1.15, 3.0, r), 0.0, "nor past it")
	near(KnockbackModel.soft_dv(KnockbackModel.blast_P(24.0, 1.15, 0.5, r) / M), 2.58, 0.01, "Burst M at 0.5 m (doc 2.5)")
	eq(KnockbackModel.tier_of(KnockbackModel.soft_dv(KnockbackModel.blast_P(24.0, 1.15, 0.5, r) / M)), KnockbackModel.DOWN, "Burst M at 0.5 m knocks him down")
	eq(KnockbackModel.tier_of(KnockbackModel.soft_dv(KnockbackModel.blast_P(24.0, 1.15, 1.5, r) / M)), KnockbackModel.STAGGER, "and at 1.5 m staggers")


func test_caps_ward_air() -> void:
	var s: Array = Tuning.arr("knockback.dv_soft")
	near(KnockbackModel.soft_dv(3.0), 3.0, 1e-6, "under the soft cap: as it is")
	near(KnockbackModel.soft_dv(float(s[0]) + 1.0), float(s[0]) + float(s[1]), 1e-6, "past it: only a share counts")
	near(KnockbackModel.soft_dv(100.0), float(s[2]), 1e-6, "never past the cap")
	near(KnockbackModel.soft_dv(-100.0), -float(s[2]), 1e-6, "a pull too")
	near(_dv(1000.0, "earth"), float(s[2]), 1e-6, "a great earth bolt hits the cap")
	near(_dv(31.0, "fire", false, Tuning.f("defense.ward_push")) / _dv(31.0, "fire"), 0.5, 1e-4, "the Ward lets half through")
	near(_dv(31.0, "fire", true) / _dv(31.0, "fire"), Tuning.f("knockback.air_k"), 1e-4, "in the air he is pushed x air_k")
	var t: Array = Tuning.arr("knockback.tier_dv")
	eq([KnockbackModel.tier_of(0.0), KnockbackModel.tier_of(float(t[0])), KnockbackModel.tier_of(float(t[1])), KnockbackModel.tier_of(float(t[2]))],
		[KnockbackModel.ROCK, KnockbackModel.STAGGER, KnockbackModel.DOWN, KnockbackModel.FLY], "the tier thresholds")
	eq(KnockbackModel.tier_of(-6.0), KnockbackModel.FLY, "a pull's tier by its size")


## Fairness (docs/tech/knockback.md 2.4): only the spell's own momentum knocks him down. An uncharged medium bolt of any school
## is a stagger, standing or in a jump; the school's extra push and the jump carry him further within it (and may lift a rock
## to a stagger); a great charged bolt still throws, a close Burst still knocks down; a stagger's push is held to a step or two.
func test_tiers_are_fair() -> void:
	var P := func(J: float, s: String, air := false) -> int:
		return KnockbackModel.tier_for(_raw(J, s, air), KnockbackModel.school_k(s), air, true)
	for c in [[31.0, "fire"], [24.8, "air"], [49.7, "ice"], [62.1, "water"], [86.9, "earth"]]:
		eq(P.call(float(c[0]), String(c[1])), KnockbackModel.STAGGER, "a medium %s bolt standing: a stagger" % c[1])
		eq(P.call(float(c[0]), String(c[1]), true), KnockbackModel.STAGGER, "a medium %s bolt in a jump: a stagger (further)" % c[1])
	eq(P.call(10.1, "air"), KnockbackModel.ROCK, "a small air bolt standing: a rock")
	eq(P.call(10.1, "air", true), KnockbackModel.STAGGER, "a small air bolt in the air: a stagger (the school lifts a rock)")
	eq(P.call(138.0, "fire"), KnockbackModel.FLY, "a great charged fire bolt still throws")
	eq(P.call(110.4, "air"), KnockbackModel.FLY, "a great charged air bolt still throws (a knockdown's momentum, lifted one step by the school)")
	eq(P.call(10.1 * 2.0, "water"), KnockbackModel.STAGGER, "the school never lifts a stagger to a knockdown")
	var burst := KnockbackModel.blast_P(24.0, 1.15, 0.5, 2.4) / M
	eq(KnockbackModel.tier_for(burst, 1.15, false, false), KnockbackModel.DOWN, "a Burst at 0.5 m still knocks him down (a blast sweeps all of him)")
	near(KnockbackModel.tier_cap(_dv(62.1, "water"), KnockbackModel.STAGGER), Tuning.f("knockback.stagger_dv_max"), 1e-6, "a stagger's push is held to a step or two")
	near(KnockbackModel.tier_cap(5.0, KnockbackModel.FLY), 5.0, 1e-6, "a throw's is not")
