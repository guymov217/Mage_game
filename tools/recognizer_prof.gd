extends SceneTree
## Recognizer round 2: profile recognize() (best of 3 passes) and live():
##   godot --headless --path . --script res://tools/recognizer_prof.gd -- <synth|pen|v2> <n per symbol> [seed] [max_starts per_label shortlist runner_starts]
## v2: the verifier-2 hand (tests/casting/verify2_hand.gd) on the builder's own dev people and seeds (424242, 3990000+)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hand: String = a[0] if a.size() > 0 else "synth"
	var n := int(a[1]) if a.size() > 1 else 5
	var synth := StrokeSynth.new(161)
	var reps := 1
	var ph = load("res://tests/casting/pen_hand.gd").new(161)
	var v2 = load("res://tests/casting/verify2_hand.gd")
	var v2_people: Array = v2.make_people(20, 424242)
	var rec := Recognizer.new()
	if a.size() > 3:
		rec.q.max_starts = int(a[3])
	if a.size() > 4:
		rec.q.per_label = int(a[4])
	if a.size() > 5:
		rec.q.shortlist = int(a[5])
	if a.size() > 6:
		rec.q.runner_starts = int(a[6])
	var strokes: Array = []
	var endings := ["burst", "bolt", "beam", "wall", "rune"]
	for sym: String in GlyphBank.launch_symbols():
		for i in n:
			if hand == "v2":
				var sd := 3990000 + GlyphBank.launch_symbols().find(sym) * 1000 + i
				strokes.append(v2.draw(v2_people[i % 20], {"syms": [sym], "ending": endings[i % 5]}, sd)["stroke"])
			elif hand == "synth":
				strokes.append(synth.draw({"symbol": sym, "ending": endings[i % 5], "polarity": "random_direction"}))
			else:
				strokes.append(ph.draw({"symbol": sym, "ending": endings[i % 5]}))
	for k in 8:
		rec.recognize(strokes[k])
	var times: Array = []
	var q := rec.q
	var best_m := INF
	for rep in 3:
		var tt: Array = []
		q.stats_matches = 0
		q.stats_cloud_calls = 0
		q.stats_inner = 0
		rec.stats_searches = 0
		rec.stats_search_us = 0
		rec.stats_pruned = 0
		q.stats_skipped = 0
		for st: Stroke in strokes:
			rec.recognize(st)
			tt.append(float(rec.last_us) / 1000.0)
		var mm := 0.0
		for t: float in tt:
			mm += t
		mm /= tt.size()
		if mm < best_m:
			best_m = mm
			times = tt
	times.sort()
	var m := best_m
	var ns := strokes.size()
	print("recognize mean %.2f ms median %.2f p95 %.2f max %.2f | per stroke: searches %.1f (%.2f ms), matches %.1f, greedy %.1f, inner %.0f" % [m, times[times.size() / 2], times[int(times.size() * 0.95)], times[times.size() - 1],
		float(rec.stats_searches) / ns, float(rec.stats_search_us) / 1000.0 / ns, float(q.stats_matches) / ns, float(q.stats_cloud_calls) / ns, float(q.stats_inner) / ns])
	var t1 := Time.get_ticks_usec()
	var nets: Array = []
	for st3: Stroke in strokes:
		nets.append(Stroke.from_net(st3.to_net(), 900.0))
	var t2 := Time.get_ticks_usec()
	for st4: Stroke in nets:
		StrokeFeatures.new(st4)
	var t3 := Time.get_ticks_usec()
	print("net round trip %.2f ms, StrokeFeatures %.2f ms" % [float(t2 - t1) / 1000.0 / ns, float(t3 - t2) / 1000.0 / ns])
	var lt := Time.get_ticks_usec()
	for st2: Stroke in strokes:
		rec.live(st2)
	print("per stroke: pruned searches %.2f, skipped labels %.2f" % [float(rec.stats_pruned) / ns, float(q.stats_skipped) / ns])
	print("live %.2f ms" % (float(Time.get_ticks_usec() - lt) / 1000.0 / ns))
	print(OS.get_processor_name(), " load: ", FileAccess.get_file_as_string("/proc/loadavg"))
	quit()
