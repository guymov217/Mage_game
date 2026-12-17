extends SceneTree
## Recognizer round 2: run the recognizer over drawings of one hand model, write a CSV of readings (the before/after and
## calibration tables of the round-2 report were made with it; the CSV's gaps column is score;runner gap;cut gap)
##   godot --headless --path . --script res://tools/recognizer_eval.gd -- <hand: synth|vhand|pen> <n per symbol> <seed> <out.csv> [endings: mvp|burst] [sloppy]
##   env QKNOBS=max_starts,per_label,shortlist,runner_gap[,runner_starts] overrides the $Q speed knobs (experiments)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hand_id: String = a[0]
	var n := int(a[1])
	var sd := int(a[2])
	var out_path: String = a[3]
	var endings: Array = ["burst", "bolt", "beam", "wall", "rune"] if (a.size() < 5 or a[4] == "mvp") else ["burst"]
	var sloppy := float(a[5]) if a.size() > 5 else 1.0
	var syms: Array = GlyphBank.launch_symbols()
	var rec := Recognizer.new()
	rec.debug = true
	var kn := OS.get_environment("QKNOBS").split(",", false)
	if kn.size() >= 4:
		rec.q.max_starts = int(kn[0])
		rec.q.per_label = int(kn[1])
		rec.q.shortlist = int(kn[2])
		rec.q.runner_gap = float(kn[3])
	if kn.size() >= 5:
		rec.q.runner_starts = int(kn[4])
	var synth := StrokeSynth.new(sd)
	var vh: Object = null
	if hand_id == "vhand":
		vh = load("res://tests/casting/verify_recognizer_suite.gd").new()
		vh.rng.seed = sd
	var ph: Object = null
	if hand_id == "pen":
		ph = load("res://tests/casting/pen_hand.gd").new(sd)
	var lines: PackedStringArray = ["hand,sym,ending,i,got,conf,raw,runner,runner_conf,quality,us,got_ending,feat,gaps"]
	for sym: String in syms:
		for i in n:
			var e: String = endings[i % endings.size()]
			var st: Stroke
			if hand_id == "synth":
				st = synth.draw({"symbol": sym, "ending": e, "polarity": "random_direction", "noise": sloppy})
			elif hand_id == "vhand":
				st = vh._draw({"symbol": sym, "ending": e, "sloppy": sloppy})
			else:
				st = ph.draw({"symbol": sym, "ending": e, "sloppy": sloppy})
			var res := rec.recognize(st)
			var g: RecognitionResult.Glyph = res.glyphs[0] if not res.glyphs.is_empty() else RecognitionResult.Glyph.new()
			var feat: String = str(rec.last_debug.get("feat", "")).replace(",", ";")
			lines.append("%s,%s,%s,%d,%s,%.4f,%.4f,%s,%.4f,%d,%d,%s,%s,%s" % [hand_id, sym, e, i, g.symbol, g.confidence, float(rec.last_debug.get("raw", -1.0)), g.runner_up, g.runner_up_confidence, res.quality, rec.last_us, res.ending, feat, str(rec.last_debug.get("gaps", ""))])
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	quit()
