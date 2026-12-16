extends OrdanTest
## The caster's resources (docs/DESIGN.md "מאנה, ריכוז וסיכון", build-order step 7): mana and focus timelines, debt,
## cancel, tremor, and the whole release step (Grammar.cast: compose, pay, remember). Tick-based at the physics rate.

const Ex := preload("res://tests/casting/spell_examples.gd")
const TICK := 1.0 / 120.0


func _run(pool: ManaPool, seconds: float, dt: float = TICK) -> void:
	var n := int(round(seconds / dt))
	for k in n:
		pool.step(dt)


func _spec(cost: float, focus: float = 0.0) -> SpellSpec:
	var s := SpellSpec.new()
	s.mana_cost = cost
	s.focus_cost = focus
	return s


func test_starting_numbers() -> void:
	var pool := ManaPool.new()
	near(pool.mana, 100.0, 1e-6, "mana 100")
	near(pool.focus, 100.0, 1e-6, "focus 100")
	_run(pool, 1.0)
	near(pool.mana, 100.0, 1e-6, "full stays full")


func test_mana_timeline() -> void:
	var pool := ManaPool.new()
	pool.spend(_spec(40.0))
	near(pool.mana, 60.0, 1e-6, "paid")
	_run(pool, 0.5)
	near(pool.mana, 60.0, 1e-4, "no regen for a second after a cast")
	_run(pool, 0.5)
	near(pool.mana, 60.0, 1e-3, "still nothing at 1.0 s")
	_run(pool, 1.0)
	near(pool.mana, 68.0, 1e-3, "8 per second after that")
	_run(pool, 10.0)
	near(pool.mana, 100.0, 1e-6, "capped at 100")
	report("mana after a 40 cast: t=1 %.1f, t=2 68.0, full at t=6" % 60.0)


func test_regen_is_tick_independent() -> void:
	var a := ManaPool.new()
	var b := ManaPool.new()
	a.spend(_spec(50.0))
	b.spend(_spec(50.0))
	_run(a, 2.5, TICK)
	_run(b, 2.5, 0.25)
	near(a.mana, b.mana, 1e-3, "120 Hz and 4 Hz agree")
	near(a.mana, 50.0 + 8.0 * 1.5, 1e-3, "1.5 s of regen")


func test_final_test_doubles_regen() -> void:
	var pool := ManaPool.new()
	pool.final_test = true
	pool.spend(_spec(50.0))
	_run(pool, 2.0)
	near(pool.mana, 50.0 + 8.0 * Tuning.f("duel.final_test_mana_regen"), 1e-3, "x2 in the final test")


func test_ward_blocks_mana_regen() -> void:
	var pool := ManaPool.new()
	pool.spend(_spec(50.0))
	pool.ward_up = true
	_run(pool, 3.0)
	near(pool.mana, 50.0, 1e-6, "no regen while the Ward is held")
	pool.ward_up = false
	_run(pool, 1.0)
	near(pool.mana, 58.0, 1e-3, "regen resumes")


func test_focus_timeline() -> void:
	var pool := ManaPool.new()
	pool.begin_draw()
	_run(pool, 2.0)
	near(pool.focus, 80.0, 1e-3, "drawing drains 10 per second")
	pool.end_draw()
	_run(pool, 0.5)
	near(pool.focus, 90.0, 1e-3, "20 per second when not drawing")
	_run(pool, 1.0)
	near(pool.focus, 100.0, 1e-6, "capped")
	pool.begin_draw()
	_run(pool, 3.0)
	pool.end_draw()
	pool.bleeding = true
	_run(pool, 1.0)
	near(pool.focus, 70.0 + 20.0 * Tuning.f("focus.bleeding_regen"), 1e-3, "bleeding slows focus regen")


func test_hits_and_falls_drain_focus() -> void:
	var pool := ManaPool.new()
	pool.hit()
	near(pool.focus, 100.0 - Tuning.f("focus.hit_drain"), 1e-6, "a hit")
	pool.fall()
	near(pool.focus, 100.0 - Tuning.f("focus.hit_drain") - Tuning.f("focus.fall_drain"), 1e-6, "a fall")
	pool.hit(100.0)
	near(pool.focus, 0.0, 1e-6, "never below zero")


func test_low_focus_tremor() -> void:
	var pool := ManaPool.new()
	near(pool.tremor(), 0.0, 1e-6, "steady at 100")
	pool.focus = Tuning.f("focus.low_tremor_below")
	near(pool.tremor(), 0.0, 1e-6, "steady at the threshold")
	pool.focus = Tuning.f("focus.low_tremor_below") * 0.5
	near(pool.tremor(), 0.5, 1e-6, "half way down")
	pool.focus = 0.0
	near(pool.tremor(), 1.0, 1e-6, "full tremor at zero")
	near(pool.tremor_amplitude(), Tuning.f("focus.tremor_amplitude_frac"), 1e-9, "amplitude in screen heights")


func test_spend_honours_debt() -> void:
	var pool := ManaPool.new()
	pool.mana = 30.0
	var debt := pool.spend(_spec(46.75, 2.0))
	near(debt, 16.75, 1e-4, "the shortfall")
	near(pool.mana, 0.0, 1e-6, "mana empty")
	near(pool.focus, 98.0, 1e-6, "focus paid")
	near(pool.blood_debt_total, 16.75, 1e-4, "kept for the round")


func test_cancel_refund() -> void:
	var pool := ManaPool.new()
	var lost := pool.cancel(_spec(40.0))
	near(lost, 40.0 * (1.0 - Tuning.f("casting.cancel_mana_refund")), 1e-6, "30% of the mana comes back")
	near(pool.mana, 72.0, 1e-6, "mana")
	near(pool.focus, 100.0 - Tuning.f("casting.cancel_focus_cost"), 1e-6, "every cancel costs focus")
	pool.mana = 10.0
	near(pool.cancel(_spec(40.0)), 10.0, 1e-6, "a cancel never goes into debt")
	near(pool.mana, 0.0, 1e-6, "empty")
	near(pool.blood_debt_total, 0.0, 1e-6, "no blood")


func test_beam_drain() -> void:
	var pool := ManaPool.new()
	pool.mana = 5.0
	near(pool.drain(3.0), 0.0, 1e-6, "affordable")
	near(pool.drain(3.0), 1.0, 1e-6, "the shortfall ends the beam")
	near(pool.mana, 0.0, 1e-6, "empty")


func test_cast_end_to_end() -> void:
	var pool := ManaPool.new()
	var ctx := CastContext.new()
	var bolt := Ex.result([Ex.glyph("M", "fire")], "bolt", RecognitionResult.Size.SMALL)
	var costs: Array[float] = []
	var focus_at_release: Array[float] = []
	for k in 3:
		pool.begin_draw()
		_run(pool, 0.6)
		focus_at_release.append(pool.focus)
		var s := Grammar.cast(bolt, ctx, pool)
		costs.append(s.mana_cost)
		_run(pool, 0.4)
	near(costs[0], 12.0, 1e-4, "first bolt")
	near(costs[1], 12.0 * 1.3, 1e-4, "repeat tax")
	near(costs[2], 12.0 * 1.69, 1e-4, "repeat tax again")
	near(pool.mana, 100.0 - (12.0 + 15.6 + 20.28), 1e-3, "paid, no regen yet (each cast resets the delay)")
	near(focus_at_release[2], 94.0, 1e-3, "0.6 s of drawing drained 6 focus")
	near(pool.focus, 100.0, 1e-3, "0.4 s without drawing refilled it")
	eq(ctx.recent_casts.size(), 3, "remembered")
	near(ctx.now, pool.time - 0.4, 1e-6, "ctx time synced from the pool at release")
	# a spell nobody can afford: debt bleeds, the spark floor stays free of mana
	pool.mana = 0.0
	var big := Grammar.cast(Ex.result([Ex.glyph("square", "earth")], "bolt", RecognitionResult.Size.LARGE), ctx, pool)
	near(big.blood_debt, big.mana_cost, 1e-4, "cast in debt")
	near(pool.blood_debt_total, big.mana_cost, 1e-4, "the pool took the same debt")
	var focus_before := pool.focus
	var spark := Grammar.cast(Ex.result([Ex.glyph("spiral", "air")], "burst", RecognitionResult.Size.SMALL), ctx, pool)
	check(bool(Grammar.extras(spark)["spark"]), "spark")
	near(pool.focus, maxf(0.0, focus_before - Tuning.f("focus.spark_cost")), 1e-4, "paid in focus")
	near(pool.blood_debt_total, big.mana_cost, 1e-4, "no new debt")


func test_spend_and_step_guards() -> void:
	var pool := ManaPool.new()
	var bad := _spec(NAN, -10.0)
	near(pool.spend(bad), 0.0, 1e-6, "a NaN cost takes nothing")
	near(pool.mana, 100.0, 1e-6, "mana stays a number")
	near(pool.focus, 100.0, 1e-6, "a negative focus cost never lifts focus past its max")
	pool.step(NAN)
	pool.step(INF)
	check(is_finite(pool.time) and is_finite(pool.mana), "NaN / infinite ticks are ignored")
	pool.focus = 50.0
	pool.spend(_spec(0.0, INF))
	near(pool.focus, 50.0, 1e-6, "an infinite focus cost is ignored")
