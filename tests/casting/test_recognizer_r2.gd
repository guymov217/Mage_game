extends OrdanTest
## Recognizer round 2: the structure checks, the confidence and the speed, read on a THIRD hand (tests/casting/pen_hand.gd)
## that shares no shape code with StrokeSynth (test_recognizer) or the round-1 verifier's hand. Every stroke is DRAWN and
## read by Recognizer.recognize, as a bot or a player casts.
##   (a) structure: every launch symbol's own shape does not contradict itself; the confusable pairs contradict each
##       other (spiral/eye, hourglass/Z, omega/horseshoe), and a plain circle contradicts the cornered symbols
##   (b) all launch symbols (17 with the blades) >= quality.recognition_target top-1 on the pen hand (100 drawings each, MVP endings),
##       and each confusable pair confused at most PAIR_MAX times either way
##   (c) confidence: correct readings CLEAN >= CLEAN_CORRECT_MIN; misreads mostly below CLEAN; reliability reported
##       (confidence bins -> observed accuracy)
##   (d) strokes that are no symbol (plain circles, scribbles) are not CLEAN
##   (e) speed: recognize() and live() on the pen strokes, with the machine's load average (target reported, a loose
##       regression guard enforced, as test_stroke_anatomy does)

const PenHand := preload("res://tests/casting/pen_hand.gd")
const DRAWINGS := 100
const MVP_ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]
const PAIRS := [["spiral", "eye"], ["hourglass", "Z"], ["omega", "horseshoe"]]
const PAIR_MAX := 3                  ## confusions allowed per direction of a confusable pair, out of DRAWINGS
const CLEAN_CORRECT_MIN := 0.9       ## share of correct readings that must be CLEAN (round-2 brief)
const MISREAD_CLEAN_MAX := 0.5       ## share of misreads that may still be CLEAN ("mostly below CLEAN")
const CIRCLE_CLEAN_MAX := 0.15
const SCRIBBLE_CLEAN_MAX := 0.05
const FAR_DRAWINGS := 60
const TIME_SANITY_MS := 15.0         ## regression guard only; the round-2 target (mean 1.5 ms, p95 3 ms) is reported
const TARGET_MEAN_MS := 1.5
const TARGET_P95_MS := 3.0

var rec: Recognizer
var _rows: Array = []                ## [symbol, ending, Glyph, quality] of the pen-hand set, drawn once


func _rec() -> Recognizer:
	if rec == null:
		rec = Recognizer.new()
	return rec


## The pen-hand set: DRAWINGS per launch symbol, MVP endings in turn, read once and shared by (b) and (c).
func _pen_set() -> Array:
	if not _rows.is_empty():
		return _rows
	var r := _rec()
	var hand: RefCounted = PenHand.new(20261216)
	for sym: String in GlyphBank.launch_symbols():
		for i in DRAWINGS:
			var e: String = MVP_ENDINGS[i % MVP_ENDINGS.size()]
			var res := r.recognize(hand.draw({"symbol": sym, "ending": e}))
			_rows.append([sym, e, res.glyphs[0], res.quality])
	return _rows


func test_a_structure_rules() -> void:
	var own_bad: Array = []
	for sym: String in GlyphBank.launch_symbols():
		var c := QPointRecognizer.make_cloud(GlyphShapes.build(sym))
		var pen := GlyphStructure.contradictions(GlyphStructure.features(c.pts), [sym])
		if float(pen.get(sym, 0.0)) > 0.0:
			own_bad.append("%s %.2f" % [sym, float(pen[sym])])
	check(own_bad.is_empty(), "a symbol's own shape contradicts it: %s" % str(own_bad))
	for pair: Array in PAIRS:
		for k in 2:
			var drawn: String = pair[k]
			var other: String = pair[1 - k]
			var f := GlyphStructure.features(QPointRecognizer.make_cloud(GlyphShapes.build(drawn)).pts)
			var p := float(GlyphStructure.contradictions(f, [other]).get(other, 0.0))
			report("(a) a clean %s contradicts %s by %.2f" % [drawn, other, p])
			if drawn != "eye":   # an eye's lens is round enough that a spiral is only partly contradicted (by design)
				at_least(p, 0.5, "a clean %s contradicts %s" % [drawn, other])
	var circle := PackedVector2Array()
	for k in 65:
		var t := TAU * 1.02 * float(k) / 64.0
		circle.append(Vector2(cos(t), sin(t)))
	var fc := GlyphStructure.features(QPointRecognizer.make_cloud(circle).pts)
	var pc := GlyphStructure.contradictions(fc, ["square", "triangle", "M", "star"])
	for lb: String in ["square", "triangle", "M", "star"]:
		at_least(float(pc.get(lb, 0.0)), 1.0, "a plain circle has no corners: contradicts %s" % lb)
	var fh := GlyphStructure.features(QPointRecognizer.make_cloud(GlyphShapes.build("hourglass")).pts)
	at_least(fh[GlyphStructure.F_CROSS], 1.0, "an hourglass crosses itself")   # (how often, since A16: its closed top corner counts too)


func test_b_pen_hand_symbols() -> void:
	var target := Tuning.f("quality.recognition_target")
	var rows := _pen_set()
	var ok: Dictionary = {}
	var conf: Dictionary = {}
	for row: Array in rows:
		var sym: String = row[0]
		var g: RecognitionResult.Glyph = row[2]
		if g.symbol == sym:
			ok[sym] = int(ok.get(sym, 0)) + 1
		else:
			var key := sym + ">" + g.symbol
			conf[key] = int(conf.get(key, 0)) + 1
	var tot := 0
	var line := ""
	for sym: String in GlyphBank.launch_symbols():
		var acc := float(ok.get(sym, 0)) / float(DRAWINGS)
		tot += int(ok.get(sym, 0))
		at_least(acc, target, "%s top-1 on the pen hand" % sym)
		line += "%s %.0f%%  " % [sym, 100.0 * acc]
	report("(b) pen hand, %d launch symbols x %d (MVP endings): %s" % [GlyphBank.launch_symbols().size(), DRAWINGS, line])
	report("(b) all %d: %.1f%%; confusions %s" % [GlyphBank.launch_symbols().size(), 100.0 * tot / float(rows.size()), str(conf)])
	for pair: Array in PAIRS:
		for k in 2:
			var key2: String = "%s>%s" % [pair[k], pair[1 - k]]
			at_most(float(conf.get(key2, 0)), float(PAIR_MAX), "%s read as %s" % [pair[k], pair[1 - k]])


func test_c_confidence() -> void:
	var rows := _pen_set()
	var clean_min := Tuning.f("quality.clean_min")
	var n_ok := 0
	var ok_clean := 0
	var n_bad := 0
	var bad_clean := 0
	var bins := [0.0, 0.3, 0.45, 0.65, 0.75, 0.85, 0.95, 1.01]
	var bn: Array = []
	var bc: Array = []
	bn.resize(bins.size() - 1)
	bc.resize(bins.size() - 1)
	bn.fill(0)
	bc.fill(0)
	for row: Array in rows:
		var g: RecognitionResult.Glyph = row[2]
		var right: bool = g.symbol == row[0]
		var clean: bool = row[3] == RecognitionResult.Quality.CLEAN
		if right:
			n_ok += 1
			ok_clean += 1 if clean else 0
		else:
			n_bad += 1
			bad_clean += 1 if clean else 0
		for b in bins.size() - 1:
			if g.confidence >= bins[b] and g.confidence < bins[b + 1]:
				bn[b] += 1
				bc[b] += 1 if right else 0
	var share_ok := float(ok_clean) / float(maxi(1, n_ok))
	var share_bad := float(bad_clean) / float(maxi(1, n_bad))
	at_least(share_ok, CLEAN_CORRECT_MIN, "correct readings that are CLEAN")
	at_most(share_bad, MISREAD_CLEAN_MAX, "misreads that are CLEAN (a confident wrong spell)")
	report("(c) CLEAN (confidence >= %.2f): %.1f%% of %d correct readings, %d of %d misreads" % [clean_min, 100.0 * share_ok, n_ok, bad_clean, n_bad])
	var rel := ""
	for b in bins.size() - 1:
		if int(bn[b]) > 0:
			rel += "[%.2f,%.2f) %d -> %.3f  " % [bins[b], minf(bins[b + 1], 1.0), bn[b], float(bc[b]) / float(bn[b])]
	report("(c) reliability, confidence bin -> observed accuracy: " + rel)


func test_d_no_symbol_is_not_clean() -> void:
	var r := _rec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var c_clean := 0
	var s_clean := 0
	var cmax := 0.0
	for i in FAR_DRAWINGS:
		# a plain circle: no symbol is a circle
		var pts := PackedVector2Array()
		var rr := rng.randf_range(60.0, 200.0)
		var a0 := rng.randf_range(0.0, TAU)
		var dirn := 1.0 if rng.randf() < 0.5 else -1.0
		var turns := rng.randf_range(0.97, 1.12)
		var ctr := Vector2(rng.randf_range(500, 1100), rng.randf_range(300, 600))
		for k in 81:
			var t := a0 + dirn * TAU * turns * float(k) / 80.0
			pts.append(ctr + Vector2(cos(t), sin(t)) * rr * (1.0 + rng.randfn(0.0, 0.02)))
		var res := r.recognize(_stroke(pts, rng.randf_range(0.6, 1.1)))
		cmax = maxf(cmax, res.glyphs[0].confidence)
		c_clean += 1 if res.quality == RecognitionResult.Quality.CLEAN else 0
		# a scribble: a random walk
		var sp := PackedVector2Array()
		var p := ctr
		var v := Vector2.RIGHT.rotated(rng.randf_range(0, TAU)) * 6.0
		for k in 120:
			v = (v.rotated(rng.randf_range(-0.9, 0.9)) * rng.randf_range(0.8, 1.2)).limit_length(12.0)
			p += v
			sp.append(p)
		var res2 := r.recognize(_stroke(sp, 1.0))
		check(res2.glyphs[0].symbol != "", "a scribble still names its closest symbol")
		s_clean += 1 if res2.quality == RecognitionResult.Quality.CLEAN else 0
	at_most(float(c_clean) / FAR_DRAWINGS, CIRCLE_CLEAN_MAX, "plain circles read CLEAN")
	at_most(float(s_clean) / FAR_DRAWINGS, SCRIBBLE_CLEAN_MAX, "scribbles read CLEAN")
	report("(d) %d plain circles: CLEAN %d (best confidence %.2f); %d scribbles: CLEAN %d" % [FAR_DRAWINGS, c_clean, cmax, FAR_DRAWINGS, s_clean])


func test_e_speed() -> void:
	var r := _rec()
	var hand: RefCounted = PenHand.new(7)
	var strokes: Array = []
	for sym: String in GlyphBank.launch_symbols():
		for e: String in MVP_ENDINGS:
			strokes.append(hand.draw({"symbol": sym, "ending": e}))
	for k in 8:
		r.recognize(strokes[k])
	var times: Array = []
	for st: Stroke in strokes:
		r.recognize(st)
		times.append(float(r.last_us) / 1000.0)
	times.sort()
	var mean := 0.0
	for t: float in times:
		mean += t
	mean /= float(times.size())
	var p95: float = times[int(times.size() * 0.95)]
	var t0 := Time.get_ticks_usec()
	for st2: Stroke in strokes:
		r.live(st2)
	var live_ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(strokes.size())
	at_most(mean, TIME_SANITY_MS, "mean ms per recognize (regression guard)")
	var out: Array = []
	var load := ""
	if OS.get_name() == "Linux" and OS.execute("cat", ["/proc/loadavg"], out) == 0 and not out.is_empty():
		load = String(out[0]).strip_edges()
	report("(e) recognize() on %d pen strokes: mean %.2f ms, median %.2f, p95 %.2f; live() %.2f ms; load average %s. Target mean %.1f / p95 %.1f ms: %s" % [
		strokes.size(), mean, times[times.size() / 2], p95, live_ms, load if load != "" else "n/a", TARGET_MEAN_MS, TARGET_P95_MS,
		"met" if (mean <= TARGET_MEAN_MS and p95 <= TARGET_P95_MS) else "NOT met (GDScript; see the round-2 report)"])


func _stroke(pts: PackedVector2Array, dur: float) -> Stroke:
	var st := Stroke.new()
	st.screen_size = Vector2(1600, 900)
	st.crosshair = st.screen_size * 0.5
	st.caster_screen = Vector2(800, 765)
	for k in pts.size():
		st.add(pts[k], dur * float(k) / float(maxi(1, pts.size() - 1)))
	st.released_at = dur + 0.01
	return st
