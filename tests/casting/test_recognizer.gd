extends OrdanTest
## The recognizer against drawn strokes (docs/DESIGN.md build step 3: "6 סמלים מזוהים ב-95% מ-100 ציורים מוקלטים").
## Every stroke is DRAWN by StrokeSynth (a human-like hand with seeded noise) and read by Recognizer.recognize, as a bot
## or a player would cast. Until the 100-drawings-per-symbol library from ten people exists (build step 5), these are the
## numbers; the same suites run on recorded strokes once user://strokes/ fills up (glyph lab, R).
##   (a) symbols: each of the 7 MVP symbols >= quality.recognition_target top-1 on 100 drawings, with a random MVP
##       ending and either drawing direction; all launch symbols reported (17 with the blades)
##   (b) pairs: the mean $Q score gap between the drawn symbol and every other symbol on 100 glyph drawings each >=
##       quality.symbol_pair_gap (FAIL for MVP pairs, reported for the rest)
##   (c) endings: burst, bolt, beam, wall, rune each >= 90% on 140 drawings (7 MVP symbols x 20); raise, nova, imbue
##       reported (best effort in the MVP)

const DRAWINGS := 100
const MVP_ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]
const ALL_ENDINGS := ["burst", "bolt", "beam", "wall", "rune", "raise", "nova", "imbue"]
const ENDING_TARGET := 0.9
const ENDING_DRAWINGS := 20

var rec: Recognizer


func _rec() -> Recognizer:
	if rec == null:
		rec = Recognizer.new()
	return rec


func test_symbols_top1() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20260301)
	var target := Tuning.f("quality.recognition_target")
	var mvp := GlyphBank.mvp_symbols()
	var all_ok := 0
	var all_n := 0
	var lines: Array = []
	for sym: String in GlyphBank.launch_symbols():
		var ok := 0
		var confusions: Dictionary = {}
		for i in DRAWINGS:
			var e: String = MVP_ENDINGS[i % MVP_ENDINGS.size()]
			var st := synth.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
			var res := r.recognize(st)
			var got := res.glyphs[0].symbol if not res.glyphs.is_empty() else "(none)"
			if got == sym:
				ok += 1
			else:
				confusions[got] = int(confusions.get(got, 0)) + 1
		var rate := float(ok) / DRAWINGS
		all_ok += ok
		all_n += DRAWINGS
		if mvp.has(sym):
			at_least(rate, target, "%s top-1" % sym)
		lines.append("%-10s %s %5.1f%%  %s" % [sym, "MVP" if mvp.has(sym) else "   ", rate * 100.0, _top(confusions, 3)])
	report("(a) symbol top-1, %d drawings each (random MVP ending, either direction):" % DRAWINGS)
	for l: String in lines:
		report("    " + l)
	report("    all %d: %.1f%%" % [GlyphBank.launch_symbols().size(), 100.0 * all_ok / all_n])


func test_symbol_pair_gaps() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20260302)
	var syms := GlyphBank.launch_symbols()
	var mvp := GlyphBank.mvp_symbols()
	var gap_min := Tuning.f("quality.symbol_pair_gap")
	# mean over drawings of A of (score(A) - score(B)), exact scores of every label
	var sum: Dictionary = {}
	for a: String in syms:
		for i in DRAWINGS:
			var st := synth.draw({"symbol": a, "ending": "burst", "polarity": "random_direction"})
			var f := StrokeFeatures.new(st)
			var cloud := QPointRecognizer.make_cloud(f.path(f.first_k, f.last_k)["pts"])
			var sc: Dictionary = r.q.recognize_cloud(cloud, {"labels": syms, "exhaustive": true})["scores"]
			var sa: float = sc.get(a, 0.0)
			for b: String in syms:
				if b != a:
					var key := a + ">" + b
					sum[key] = float(sum.get(key, 0.0)) + sa - float(sc.get(b, 0.0))
	var pairs: Array = []
	for ia in syms.size():
		for ib in range(ia + 1, syms.size()):
			var a2: String = syms[ia]
			var b2: String = syms[ib]
			var g := minf(float(sum[a2 + ">" + b2]), float(sum[b2 + ">" + a2])) / DRAWINGS
			pairs.append([g, a2, b2])
			if mvp.has(a2) and mvp.has(b2):
				at_least(g, gap_min, "MVP pair %s/%s mean score gap" % [a2, b2])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var below := 0
	for p: Array in pairs:
		if float(p[0]) < gap_min:
			below += 1
	report("(b) pair gaps (mean score of the drawn symbol minus the other, worse direction), %d glyph drawings each:" % DRAWINGS)
	report("    pairs below %.2f: %d of %d; the 12 closest:" % [gap_min, below, pairs.size()])
	for k in mini(12, pairs.size()):
		var p2: Array = pairs[k]
		var tag := "MVP" if mvp.has(p2[1]) and mvp.has(p2[2]) else ""
		report("    %-10s %-10s %.3f %s" % [p2[1], p2[2], p2[0], tag])
	var worst_mvp: Array = []
	for p3: Array in pairs:
		if mvp.has(p3[1]) and mvp.has(p3[2]):
			worst_mvp = p3
			break
	if not worst_mvp.is_empty():
		report("    closest MVP pair: %s/%s %.3f" % [worst_mvp[1], worst_mvp[2], worst_mvp[0]])


func test_endings() -> void:
	var r := _rec()
	var synth := StrokeSynth.new(20260303)
	var mvp := GlyphBank.mvp_symbols()
	report("(c) endings, %d drawings each (%d MVP symbols x %d, either direction):" % [mvp.size() * ENDING_DRAWINGS, mvp.size(), ENDING_DRAWINGS])
	for e: String in ALL_ENDINGS:
		var ok := 0
		var sym_ok := 0
		var n := 0
		var confusions: Dictionary = {}
		for sym: String in mvp:
			for i in ENDING_DRAWINGS:
				var st := synth.draw({"symbol": sym, "ending": e, "polarity": "random_direction"})
				var res := r.recognize(st)
				n += 1
				if res.ending == e:
					ok += 1
				else:
					confusions[res.ending] = int(confusions.get(res.ending, 0)) + 1
				if not res.glyphs.is_empty() and res.glyphs[0].symbol == sym:
					sym_ok += 1
		var rate := float(ok) / n
		var solid := MVP_ENDINGS.has(e)
		if solid:
			at_least(rate, ENDING_TARGET, "ending %s" % e)
		report("    %-6s %s %5.1f%%  (symbol %5.1f%%)  %s" % [e, "MVP " if solid else "best", rate * 100.0, 100.0 * sym_ok / n, _top(confusions, 3)])


static func _top(d: Dictionary, k: int) -> String:
	var items: Array = []
	for key: String in d.keys():
		items.append([int(d[key]), key])
	items.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
	var parts: PackedStringArray = []
	for i in mini(k, items.size()):
		parts.append("%s x%d" % [items[i][1], items[i][0]])
	return ("<- " + ", ".join(parts)) if not parts.is_empty() else ""
