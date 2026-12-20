extends OrdanTest
## The parts of a stroke around the glyph (docs/DESIGN.md "פרמטרי התנועה ומה כל אחד קובע", "כיול לשחקן הממוצע"):
## dots -> copies, a comma -> the next glyph, charge and beam holds, size / speed classes, arc, echo, loops, drawing
## direction (polarity), quality options, the network round trip and the time a reading takes. All strokes are drawn by
## StrokeSynth and read by Recognizer.recognize.
##   (d) dots, comma, charge, size, arc, echo (+ speed, beam hold, loops, polarity, quality options)
##   (e) Stroke.from_net(stroke.to_net()) reads the same: symbol, ending, size class; confidence within 0.03
##   (f) time per recognize() after warm-up, every launch symbol (the budget is 1 ms; reported)

const N := 30                    ## drawings per case
const RATE := 0.9                ## a stroke feature must be read right this often (synthetic hand)
const NET_CONF_TOL := 0.03
const TIME_SANITY_MS := 15.0     ## regression guard only; the 1 ms budget is reported, not enforced

var rec: Recognizer


func _rec() -> Recognizer:
	if rec == null:
		rec = Recognizer.new()
	return rec


## Fraction of N strokes for which check(res, spec, i) holds; spec_fn(i) -> the synth spec.
func _rate(seed_v: int, spec_fn: Callable, check_fn: Callable, n: int = N) -> float:
	var synth := StrokeSynth.new(seed_v)
	var ok := 0
	for i in n:
		var spec: Dictionary = spec_fn.call(i)
		var st := synth.draw(spec)
		var res := _rec().recognize(st, spec.get("opts", {}))
		if check_fn.call(res, spec, i):
			ok += 1
	return float(ok) / n


func _mvp(i: int) -> String:
	var m := GlyphBank.mvp_symbols()
	return m[i % m.size()]


func test_dots_make_copies() -> void:
	for dots in [1, 2]:
		var r := _rate(31 + dots, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": ["burst", "bolt", "wall"][i % 3], "dots": dots},
			func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].dots == int(s["dots"]) and res.glyphs[0].symbol == s["symbol"])
		at_least(r, RATE, "%d dot(s) -> %d copies" % [dots, dots + 1])
		report("(d) %d dot(s) -> dots=%d and the symbol: %.0f%%" % [dots, dots, r * 100.0])
	# an input layer that only reports motion: a dot is a time gap
	var r2 := _rate(35, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "dots": 1, "events": true},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].dots == 1)
	at_least(r2, RATE, "dot as a time gap (motion-only input)")
	# the cap
	var r3 := _rate(36, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "dots": 5},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].dots == Tuning.i("casting.max_copies"))
	at_least(r3, RATE, "dots capped at casting.max_copies")
	report("(d) dot as a time gap %.0f%%, 5 dots capped to %d: %.0f%%" % [r2 * 100.0, Tuning.i("casting.max_copies"), r3 * 100.0])


func test_comma_two_glyphs_in_order() -> void:
	var mvp := GlyphBank.mvp_symbols()
	var r := _rate(41, func(i: int) -> Dictionary: return {"symbols": [_mvp(i), mvp[(i / mvp.size() + i + 1) % mvp.size()]], "ending": ["burst", "bolt", "wall", "rune"][i % 4]},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs.size() == 2 and res.glyphs[0].symbol == s["symbols"][0] and res.glyphs[1].symbol == s["symbols"][1] and res.ending == s["ending"], 60)
	at_least(r, RATE, "comma -> subject then payload, and the ending")
	var r3 := _rate(42, func(i: int) -> Dictionary: return {"symbols": [_mvp(i), _mvp(i + 1), _mvp(i + 2)], "ending": "bolt"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs.size() == 3 and res.glyphs[2].symbol == s["symbols"][2])
	var r_ev := _rate(43, func(i: int) -> Dictionary: return {"symbols": [_mvp(i), _mvp(i + 3)], "events": true},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs.size() == 2 and res.glyphs[1].symbol == s["symbols"][1])
	at_least(r_ev, RATE, "comma as a time gap")
	report("(d) comma: two glyphs in order + ending %.0f%% (60), as a time gap %.0f%%; a third glyph (reported) %.0f%%" % [r * 100.0, r_ev * 100.0, r3 * 100.0])


func test_charge() -> void:
	var full := Tuning.f("casting.full_charge_s")
	for e: String in ["bolt", "wall", "burst"]:
		var r := _rate(51, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": e, "charge_s": 0.6, "hold_as_gap": i % 2 == 0},
			func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return absf(res.charge_s - 0.6) <= 0.12 and res.ending == e)
		at_least(r, RATE, "charge 0.6 s before %s" % e)
		report("(d) charge 0.6 s + %s -> 0.6 +- 0.12 s and the ending: %.0f%%" % [e, r * 100.0])
	var rc := _rate(52, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": "bolt", "charge_s": 2.0},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return is_equal_approx(res.charge_s, full))
	at_least(rc, RATE, "charge capped at casting.full_charge_s")
	var r0 := _rate(53, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": "bolt"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.charge_s < 0.12)
	at_least(r0, RATE, "no hold, no charge")


func test_beam_hold() -> void:
	var r := _rate(61, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": "beam", "beam_hold_s": 0.7},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.ending == "beam" and absf(res.beam_hold_s - 0.7) <= 0.12)
	at_least(r, RATE, "beam hold 0.7 s")
	report("(d) beam: hold 0.7 s read as beam with beam_hold_s 0.7 +- 0.12: %.0f%%" % (r * 100.0))


func test_size_classes() -> void:
	var cases := [[0.10, RecognitionResult.Size.SMALL], [0.25, RecognitionResult.Size.MEDIUM], [0.5, RecognitionResult.Size.LARGE]]
	var line := "(d) size:"
	for c: Array in cases:
		var r := _rate(71, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": ["burst", "bolt"][i % 2], "size": c[0]},
			func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.size_class == c[1])
		at_least(r, RATE, "size %.2f -> %s" % [c[0], RecognitionResult.Size.keys()[c[1]]])
		line += "  %.2f->%s %.0f%%" % [c[0], RecognitionResult.Size.keys()[c[1]], r * 100.0]
	report(line)


func test_speed_classes() -> void:
	var cases := [[0.6, RecognitionResult.Speed.SLOW], [1.4, RecognitionResult.Speed.MEDIUM], [2.8, RecognitionResult.Speed.FAST]]
	var line := "(d) speed:"
	for c: Array in cases:
		var r := _rate(81, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "speed": c[0]},
			func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.speed_class == c[1])
		at_least(r, RATE, "speed %.1f H/s -> %s" % [c[0], RecognitionResult.Speed.keys()[c[1]]])
		line += "  %.1f->%s %.0f%%" % [c[0], RecognitionResult.Speed.keys()[c[1]], r * 100.0]
	report(line)


func test_arc() -> void:
	var ra := _rate(91, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": ["burst", "bolt", "rune"][i % 3], "arc": true},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.arc)
	var rn := _rate(92, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": ["burst", "bolt", "rune"][i % 3], "arc": false},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return not res.arc)
	at_least(ra, RATE, "released above the crosshair -> arc")
	at_least(rn, RATE, "released on or below the crosshair -> no arc")
	report("(d) arc: above %.0f%%, not above %.0f%%" % [ra * 100.0, rn * 100.0])


func test_echo() -> void:
	var r := _rate(101, func(i: int) -> Dictionary: return {"ending": "echo"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.echo and res.glyphs.is_empty())
	eq(r, 1.0, "a press without drawing is an echo")
	var r2 := _rate(102, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "size": 0.1},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return not res.echo)
	eq(r2, 1.0, "a small glyph is not an echo")


func test_loops_reported() -> void:
	for nl in [1, 2]:
		var r := _rate(111 + nl, func(i: int) -> Dictionary: return {"symbol": _mvp(i), "ending": "bolt", "loops": nl},
			func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].loops == int(s["loops"]) and res.ending == "bolt")
		report("(d) %d modifier loop(s) before a bolt -> loops=%d (reported): %.0f%%" % [nl, nl, r * 100.0])
	# the glyph's own loops are not modifier loops
	var r0 := _rate(115, func(i: int) -> Dictionary: return {"symbol": ["spiral", "eye", "infinity", "omega"][i % 4], "ending": ["burst", "bolt"][i % 2]},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].loops == 0)
	at_least(r0, RATE, "a glyph's own loops do not count")


func test_polarity() -> void:
	var pol := ["wave", "spiral", "C", "M", "square", "triangle"]
	var rn := _rate(121, func(i: int) -> Dictionary: return {"symbol": pol[i % pol.size()], "polarity": "normal"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].polarity == RecognitionResult.Polarity.NORMAL)
	var rr := _rate(122, func(i: int) -> Dictionary: return {"symbol": pol[i % pol.size()], "polarity": "reversed"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].polarity == RecognitionResult.Polarity.REVERSED)
	# a player whose habit is the other way round: the same reversed drawing is their NORMAL
	var rh := _rate(123, func(i: int) -> Dictionary:
			var sym: String = pol[i % pol.size()]
			return {"symbol": sym, "polarity": "reversed", "opts": {"habit_winding": {sym: -GlyphBank.canonical_winding(sym)}}},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].polarity == RecognitionResult.Polarity.NORMAL)
	var mir := ["wave", "C", "spiral", "Z"]
	var rm := _rate(124, func(i: int) -> Dictionary: return {"symbol": mir[i % mir.size()], "polarity": "mirrored"},
		func(res: RecognitionResult, s: Dictionary, i: int) -> bool: return res.glyphs[0].polarity == RecognitionResult.Polarity.MIRRORED and res.glyphs[0].symbol == s["symbol"])
	at_least(rn, RATE, "drawn the habitual way -> NORMAL")
	at_least(rr, RATE, "drawn the other way round -> REVERSED")
	at_least(rh, RATE, "habit_winding flips what counts as reversed")
	report("(d) polarity: normal %.0f%%, reversed %.0f%%, reversed under the opposite habit -> NORMAL %.0f%%, mirrored (wave/C/spiral/Z) %.0f%%" % [rn * 100.0, rr * 100.0, rh * 100.0, rm * 100.0])


func test_quality_and_options() -> void:
	var synth := StrokeSynth.new(131)
	var r := _rec()
	var clean := 0
	var perfect := 0
	var off_ok := true
	var acc_ok := true
	var head_ok := true
	for i in N:
		var st := synth.draw({"symbol": _mvp(i), "ending": ["burst", "bolt"][i % 2], "noise": 0.5})
		var base := r.recognize(st)
		if base.quality == RecognitionResult.Quality.CLEAN:
			clean += 1
		if base.perfect:
			perfect += 1
		var off := r.recognize(st, {"off_hand": true})
		var expect := 1.0 - (1.0 - base.glyphs[0].confidence) * (1.0 + Tuning.f("casting.offhand_accuracy_penalty"))
		off_ok = off_ok and absf(off.accuracy - clampf(expect, 0.0, 1.0)) < 1e-4 and off.accuracy <= base.accuracy
		var acc := r.recognize(st, {"accessibility": true})
		acc_ok = acc_ok and acc.quality <= base.quality
		var head := r.recognize(st, {"head_hit": true})
		head_ok = head_ok and head.glyphs[0].confidence <= base.glyphs[0].confidence + 1e-6
	at_least(float(clean) / N, RATE, "careful drawings are CLEAN")
	check(off_ok, "the off hand: accuracy error grows by casting.offhand_accuracy_penalty")
	check(acc_ok, "accessibility never lowers the quality")
	check(head_ok, "a head hit never raises the confidence")
	report("(d) quality: careful drawings CLEAN %.0f%%, perfect %.0f%%" % [100.0 * clean / N, 100.0 * perfect / N])


func test_never_nothing() -> void:
	# scribbles: a random walk still names its closest symbol (with a low confidence), never an empty result
	var rng := RandomNumberGenerator.new()
	rng.seed = 141
	var r := _rec()
	var low := 0
	for i in 20:
		var st := Stroke.new()
		var p := Vector2(800, 450)
		var v := Vector2.RIGHT * 6.0
		for k in 120:
			v = v.rotated(rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.8, 1.2)
			v = v.limit_length(12.0)
			p += v
			st.add(p, float(k) / 120.0)
		st.released_at = 1.0
		var res := r.recognize(st)
		check(not res.glyphs.is_empty() and res.glyphs[0].symbol != "", "scribble %d named a symbol" % i)
		if res.quality != RecognitionResult.Quality.CLEAN:
			low += 1
	report("(d) 20 scribbles: all named a symbol; %d of 20 below CLEAN" % low)


func test_net_round_trip() -> void:
	var synth := StrokeSynth.new(151)
	var r := _rec()
	var syms := GlyphBank.launch_symbols()
	var endings := ["burst", "bolt", "beam", "wall", "rune"]
	var n := 100
	var same := 0
	var worst := 0.0
	var mism: Array = []
	for i in n:
		var spec := {"symbol": syms[i % syms.size()], "ending": endings[i % endings.size()], "polarity": "random_direction"}
		if i % 10 == 3:
			spec["dots"] = 1
		if i % 10 == 7:
			spec.erase("symbol")
			spec["symbols"] = [syms[i % syms.size()], syms[(i + 5) % syms.size()]]
		var st := synth.draw(spec)
		var a := r.recognize(st)
		var b := r.recognize(Stroke.from_net(st.to_net()))
		var ok := a.glyphs.size() == b.glyphs.size() and a.ending == b.ending and a.size_class == b.size_class
		var dc := 0.0
		if ok:
			for g in a.glyphs.size():
				ok = ok and a.glyphs[g].symbol == b.glyphs[g].symbol and a.glyphs[g].dots == b.glyphs[g].dots
				dc = maxf(dc, absf(a.glyphs[g].confidence - b.glyphs[g].confidence))
		if ok and dc <= NET_CONF_TOL:
			same += 1
		else:
			mism.append("%s+%s -> %s+%s dc %.3f" % [a.glyphs[0].symbol if not a.glyphs.is_empty() else "-", a.ending,
				b.glyphs[0].symbol if not b.glyphs.is_empty() else "-", b.ending, dc])
		if ok:
			worst = maxf(worst, dc)
	eq(same, n, "to_net round trip reads the same")
	report("(e) net round trip (Stroke.to_net, 64 points): %d of %d read the same (symbols, dots, ending, size class, confidence within %.2f); worst confidence change %.3f" % [same, n, NET_CONF_TOL, worst])
	for m: String in mism:
		report("    differs: " + m)
	# what reading the network form costs against every raw sample (the recognizer reads the network form by default)
	var synth2 := StrokeSynth.new(152)
	var agree := 0
	for i in n:
		var st2 := synth2.draw({"symbol": syms[i % syms.size()], "ending": endings[i % endings.size()], "polarity": "random_direction"})
		var full := r.recognize(st2, {"full_resolution": true})
		var net := r.recognize(st2)
		if full.glyphs[0].symbol == net.glyphs[0].symbol and full.ending == net.ending:
			agree += 1
	report("    the network form vs every raw sample: same symbol and ending in %d of %d" % [agree, n])


func test_timing() -> void:
	var synth := StrokeSynth.new(161)
	var r := _rec()
	var strokes: Array = []
	var endings := ["burst", "bolt", "beam", "wall", "rune"]
	for sym: String in GlyphBank.launch_symbols():
		for i in 5:
			strokes.append(synth.draw({"symbol": sym, "ending": endings[i], "polarity": "random_direction"}))
	for k in 8:
		r.recognize(strokes[k])   # warm-up
	var times: Array = []
	for st: Stroke in strokes:
		r.recognize(st)
		times.append(float(r.last_us) / 1000.0)
	times.sort()
	var mean := 0.0
	for t: float in times:
		mean += t
	mean /= times.size()
	var burst_mean := 0.0
	var burst_n := 0
	for k in strokes.size():
		if k % 5 == 0:
			r.recognize(strokes[k])
			burst_mean += float(r.last_us) / 1000.0
			burst_n += 1
	burst_mean /= burst_n
	var lt := Time.get_ticks_usec()
	for st2: Stroke in strokes:
		r.live(st2)
	var live_ms := float(Time.get_ticks_usec() - lt) / 1000.0 / strokes.size()
	at_most(mean, TIME_SANITY_MS, "mean ms per recognize (regression guard)")
	report("(f) recognize(), launch symbols x 5 endings after warm-up: mean %.2f ms, median %.2f, p95 %.2f, max %.2f; bursts %.2f ms; live() %.2f ms. Budget 1 ms: %s" % [
		mean, times[times.size() / 2], times[int(times.size() * 0.95)], times[times.size() - 1], burst_mean, live_ms,
		"met" if mean < 1.0 else "NOT met (GDScript $Q; see the recognizer report)"])


## Calibration ("כיול") belongs to one player: templates added to player A's Recognizer change A's readings only. The
## shared bank, player B's recognizer and any recognizer made later read exactly as before (the server reads every
## player's stroke again).
func test_calibration_is_per_player() -> void:
	var synth := StrokeSynth.new(77)
	var probe: Array = []
	for i in 12:
		probe.append(synth.draw({"symbol": "spiral", "ending": "burst", "polarity": "random_direction"}))
	var shared_before := GlyphBank.recognizer().template_count()
	var a := Recognizer.new()
	var b := Recognizer.new()
	var before: Array = []
	for st: Stroke in probe:
		var res := b.recognize(st)
		before.append([res.glyphs[0].symbol, snappedf(res.glyphs[0].confidence, 0.0001)])
	# player A "calibrates" C with five drawings that are really spirals
	for i in 5:
		var g: Dictionary = synth.glyph_path("spiral", 0.25, 1.0, "random_direction", 900.0)
		a.add_player_template("C", g["pts"])
	eq(a.player_template_count(), 5, "A's calibration templates")
	eq(GlyphBank.recognizer().template_count(), shared_before, "the shared bank is unchanged")
	var a_changed := 0
	var same_b := 0
	var same_new := 0
	var c := Recognizer.new()
	for k in probe.size():
		var st2: Stroke = probe[k]
		var rb := b.recognize(st2)
		var rc := c.recognize(st2)
		if [rb.glyphs[0].symbol, snappedf(rb.glyphs[0].confidence, 0.0001)] == before[k]:
			same_b += 1
		if [rc.glyphs[0].symbol, snappedf(rc.glyphs[0].confidence, 0.0001)] == before[k]:
			same_new += 1
		if a.recognize(st2).glyphs[0].symbol == "C":
			a_changed += 1
	eq(same_b, probe.size(), "player B reads exactly as before")
	eq(same_new, probe.size(), "a recognizer made afterwards reads exactly as before")
	check(a_changed > 0, "player A's own calibration changes A's readings")
	report("(g) calibration: A's 5 templates turn %d of %d of A's spirals into C; B and a new recognizer unchanged (%d, %d of %d)" % [a_changed, probe.size(), same_b, same_new, probe.size()])
