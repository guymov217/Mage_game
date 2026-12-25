extends OrdanTest
## Phase-2 verifier findings 1 and 2 ("כשל הטלה"; the phase gate "ציור עקום מוציא תערובת"): crooked strokes from seeds
## nobody chose, read against the MVP's symbols, fall in the doc's bands of their confidence:
## - a reading in 0.45..0.65 always has a second symbol (its runner-up, the nearest other symbol) and is a MIXTURE;
## - a reading never names a runner-up surer than itself (the ambiguity penalty judges both on the same scale);
## - a near tie of two well-drawn symbols is their mixture, never a crumble or a backfire of the one that ranked first;
## - crooked hands do mix (at noise 2.2..3.5 at least a tenth of the strokes), and clean hands never fail.

const SY := ["M", "wave", "square", "spiral", "triangle", "C"]


func _read(rec: Recognizer, sym: String, noise: float, sd: int) -> RecognitionResult:
	var st := StrokeSynth.new(sd).draw({"symbol": sym, "ending": "bolt", "noise": noise, "size": 0.25, "hz": 120, "screen": Vector2(1600, 900)})
	return rec.recognize(st, {"symbols": SY})   # the MVP's six symbols (data/schools.json mvp)


func test_crooked_strokes_mix_by_the_doc_table() -> void:
	var rec := Recognizer.new()
	var clean_min := Tuning.f("quality.clean_min")
	var mix_min := Tuning.f("quality.mixture_min")
	var crumble_min := Tuning.f("quality.crumble_min")
	for noise: float in [2.2, 2.8, 3.5]:
		var hist := [0, 0, 0, 0]
		var inverted := 0
		var band_alone := 0
		var off_band := 0
		var n := 48
		for k in n:
			var r := _read(rec, SY[k % 6], noise, 61000 + k + int(noise * 1000.0))
			var g := r.subject()
			hist[r.quality] += 1
			if g.runner_up != "" and g.runner_up_confidence > g.confidence + 1e-6:
				inverted += 1
			if g.confidence >= mix_min and g.confidence < clean_min and g.runner_up == "":
				band_alone += 1
			var want := Grammar.quality_band(g.confidence, Grammar.has_close_second(g))
			if r.unclear & RecognitionResult.UNCLEAR_ENDING:
				want = maxi(want, RecognitionResult.Quality.CRUMBLE)   # (the form itself was unsure: glyph_reading.md D1)
			if r.quality != want:
				off_band += 1
		report("noise %.1f, %d unpicked seeds: clean/mixture/crumble/backfire %s" % [noise, n, str(hist)])
		eq(inverted, 0, "noise %.1f: no reading names a runner-up surer than itself" % noise)
		eq(band_alone, 0, "noise %.1f: every reading in the mixture band has a second symbol to mix with" % noise)
		eq(off_band, 0, "noise %.1f: each quality is the doc band of its confidence" % noise)
		at_least(float(hist[1]), float(n) * 0.1, "noise %.1f: crooked strokes mix (the phase gate)" % noise)
	# clean hands, the same kind of seeds: never a failure
	var fails := 0
	for k in 24:
		var r := _read(rec, SY[k % 6], 0.5, 62000 + k)
		if r.quality != RecognitionResult.Quality.CLEAN:
			fails += 1
	eq(fails, 0, "clean hands (noise 0.5) never fail")
	check(crumble_min < mix_min, "the table's order")
