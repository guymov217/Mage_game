extends OrdanTest
## The combat rules the duel plays by, verified on the pure pieces (docs/DESIGN.md "מאנה, ריכוז וסיכון", "כשל הטלה",
## "פציעות משנות את ההטלה", "הגנה והתחמקות", "מבחן הסיום"; docs/tech/duel_core.md package B item 6): the rows test_ordan_mana
## does not reach in a running courtyard. Strokes are DRAWN (StrokeSynth) and read by the Recognizer; the Grammar composes
## them with the live CastContext. Every number comes from data/tuning.json.
##   mana     the regen starts mana.regen_delay_s after a cast at mana.regen_per_s, independent of the tick size; x
##            duel.final_test_mana_regen in the final test; none while the Ward is held or a spell waits charged
##   focus    drains focus.drain_drawing_per_s while drawing, refills focus.regen_per_s (x focus.bleeding_regen while
##            bleeding); hits drain focus.hit_drain x severity, a fall focus.fall_drain
##   cancel   casting.cancel_mana_refund of the estimate comes back, casting.cancel_focus_cost focus, never into debt
##   debt     a spell dearer than the mana left still goes out; the shortfall is the blood debt
##   failure  the four bands by confidence: clean / mixture / crumble / backfire
##   burning  every non-water/ice spell costs focus.burning_extra more focus; water and ice do not
##   stance   standing adds power over running (the "עמידה" channel)

const SCREEN := Vector2(1600, 900)


func _read(rec: Recognizer, sym: String, ending: String, noise: float, sd: int) -> RecognitionResult:
	var st := StrokeSynth.new(sd).draw({"symbol": sym, "ending": ending, "noise": noise, "size": 0.25, "hz": 120, "screen": SCREEN})
	return rec.recognize(st, {"symbols": ["M", "wave", "square", "spiral", "triangle", "C"]})


## Steps `p` for `s` seconds in ticks of `dt`.
func _run(p: ManaPool, s: float, dt: float) -> void:
	var n := int(round(s / dt))
	for i in n:
		p.step(dt)


func test_mana_regen_after_the_delay_at_its_rate_and_tick_free() -> void:
	var rate := Tuning.f("mana.regen_per_s")
	var delay := Tuning.f("mana.regen_delay_s")
	var got: Array[float] = []
	for dt: float in [1.0 / 120.0, 1.0 / 30.0, 0.1]:
		var p := ManaPool.new()
		p.mana = 0.0
		p.last_cast_time = 0.0
		_run(p, delay, dt)
		near(p.mana, 0.0, 1e-4, "dt %.4f: nothing comes back in the first %.1f s" % [dt, delay])
		_run(p, 2.0, dt)
		near(p.mana, 2.0 * rate, 0.05, "dt %.4f: then %.0f/s" % [dt, rate])
		got.append(p.mana)
	near(got[0], got[2], 0.05, "the timeline does not depend on the tick")
	# the final test doubles it ("חידוש המאנה מוכפל")
	var q := ManaPool.new()
	q.mana = 0.0
	q.last_cast_time = -10.0
	q.final_test = true
	_run(q, 1.0, 1.0 / 120.0)
	near(q.mana, rate * Tuning.f("duel.final_test_mana_regen"), 0.05, "final test: x%.1f" % Tuning.f("duel.final_test_mana_regen"))
	# capped at the max
	_run(q, 60.0, 0.1)
	near(q.mana, Tuning.f("mana.max"), 1e-4, "never past mana.max")


func test_no_mana_refill_under_the_ward_or_with_a_charged_spell() -> void:
	for flag: String in ["ward_up", "charged"]:
		var p := ManaPool.new()
		p.mana = 10.0
		p.last_cast_time = -10.0
		p.set(flag, true)
		_run(p, 3.0, 1.0 / 120.0)
		near(p.mana, 10.0, 1e-4, "%s: no refill" % flag)
		p.set(flag, false)
		_run(p, 1.0, 1.0 / 120.0)
		near(p.mana, 10.0 + Tuning.f("mana.regen_per_s"), 0.05, "%s lowered: the refill comes back at once (the delay counts from the cast)" % flag)


func test_focus_drains_drawing_refills_slower_bleeding_and_hits_and_falls_cost() -> void:
	var p := ManaPool.new()
	p.begin_draw()
	_run(p, 2.0, 1.0 / 120.0)
	near(p.focus, Tuning.f("focus.max") - 2.0 * Tuning.f("focus.drain_drawing_per_s"), 0.05, "drawing drains %.0f/s" % Tuning.f("focus.drain_drawing_per_s"))
	p.end_draw()
	var f0 := p.focus
	_run(p, 0.5, 1.0 / 120.0)
	near(p.focus - f0, 0.5 * Tuning.f("focus.regen_per_s"), 0.05, "refills %.0f/s when not drawing" % Tuning.f("focus.regen_per_s"))
	var b := ManaPool.new()
	b.focus = 0.0
	b.bleeding = true
	_run(b, 1.0, 1.0 / 120.0)
	near(b.focus, Tuning.f("focus.regen_per_s") * Tuning.f("focus.bleeding_regen"), 0.05, "bleeding: x%.2f" % Tuning.f("focus.bleeding_regen"))
	check(Tuning.f("focus.bleeding_regen") < 1.0, "bleeding is slower")
	var h := ManaPool.new()
	h.hit(1.0)
	near(h.focus, Tuning.f("focus.max") - Tuning.f("focus.hit_drain"), 1e-4, "a hit drains focus.hit_drain")
	var fl := ManaPool.new()
	fl.fall()
	near(fl.focus, Tuning.f("focus.max") - Tuning.f("focus.fall_drain"), 1e-4, "a fall drains focus.fall_drain")
	fl.focus = 1.0
	fl.hit(5.0)
	near(fl.focus, 0.0, 1e-6, "never below zero")


func test_cancel_refund_and_debt() -> void:
	var rec := Recognizer.new()
	var r := _read(rec, "M", "bolt", 0.4, 71001)
	var ctx := CastContext.new()
	var spec := Grammar.compose(r, ctx)
	check(spec != null and spec.mana_cost > 0.0, "a fire Bolt costs mana (%s)" % (str(spec.mana_cost) if spec != null else "none"))
	if spec == null:
		return
	var p := ManaPool.new()
	var lost := p.cancel(spec)
	near(lost, spec.mana_cost * (1.0 - Tuning.f("casting.cancel_mana_refund")), 1e-4, "a cancel loses all but the refund")
	near(p.focus, Tuning.f("focus.max") - Tuning.f("casting.cancel_focus_cost"), 1e-4, "and costs focus")
	var poor := ManaPool.new()
	poor.mana = 0.0
	near(poor.cancel(spec), 0.0, 1e-6, "a cancel never goes into debt")
	var d := ManaPool.new()
	d.mana = spec.mana_cost * 0.25
	var debt := d.spend(spec)
	near(debt, spec.mana_cost * 0.75, 1e-3, "short of mana: the spell goes out and the shortfall is blood debt")
	near(d.mana, 0.0, 1e-6, "the mana that was there is spent")


func test_failure_bands_by_confidence() -> void:
	var clean := Tuning.f("quality.clean_min")
	var mix := Tuning.f("quality.mixture_min")
	var crumble := Tuning.f("quality.crumble_min")
	check(crumble < mix and mix < clean, "the table's order")
	eq(Grammar.quality_band(clean + 0.01, false), RecognitionResult.Quality.CLEAN, "> clean_min: clean")
	eq(Grammar.quality_band((mix + clean) * 0.5, true), RecognitionResult.Quality.MIXTURE, "the middle band with a second: a mixture")
	eq(Grammar.quality_band((crumble + mix) * 0.5, false), RecognitionResult.Quality.CRUMBLE, "below the mixture: a crumble")
	eq(Grammar.quality_band(crumble - 0.01, false), RecognitionResult.Quality.BACKFIRE, "below the crumble: a backfire")


func test_burning_costs_focus_except_water_and_ice() -> void:
	var rec := Recognizer.new()
	for row: Array in [["M", "fire", true], ["square", "earth", true], ["wave", "water", false], ["triangle", "ice", false]]:
		var r := _read(rec, String(row[0]), "bolt", 0.4, 71100 + String(row[0]).length())
		var calm := Grammar.compose(r, CastContext.new())
		var hot_ctx := CastContext.new()
		hot_ctx.burning = true
		var hot := Grammar.compose(r, hot_ctx)
		if not check(calm != null and hot != null, "%s composes" % row[1]):
			continue
		eq(calm.subject, String(row[1]), "the drawn %s reads as %s" % [row[0], row[1]])
		if bool(row[2]):
			check(hot.focus_cost > calm.focus_cost + 1e-3, "burning: %s costs more focus (%.2f -> %.2f)" % [row[1], calm.focus_cost, hot.focus_cost])
		else:
			near(hot.focus_cost, calm.focus_cost, 1e-4, "burning: %s costs the same focus" % row[1])
		near(hot.mana_cost, calm.mana_cost, 1e-4, "burning never changes the mana (%s)" % row[1])


func test_standing_adds_power_over_running() -> void:
	var rec := Recognizer.new()
	var r := _read(rec, "M", "bolt", 0.4, 71201)
	var st := CastContext.new()
	st.stance = CastContext.STANDING
	var run := CastContext.new()
	run.stance = CastContext.RUNNING
	run.caster_velocity = Vector3(4.0, 0.0, 0.0)
	var a := Grammar.compose(r, st)
	var b := Grammar.compose(r, run)
	if not check(a != null and b != null, "composes"):
		return
	check(a.power > b.power, "standing (%.3f) is stronger than running (%.3f)" % [a.power, b.power])
	# the same stroke and context compose the same spell (deterministic)
	var a2 := Grammar.compose(r, st)
	near(a2.power, a.power, 1e-9, "the same stroke composes the same power")
	near(a2.mana_cost, a.mana_cost, 1e-9, "and the same cost")
