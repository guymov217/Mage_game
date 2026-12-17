extends SceneTree
## DEV SET for the builder (not the verifier's seeds): tests/casting/verify2_run.gd with its own people (424242) and
## drawing seeds (3xxxxxx). Used while tuning round 2b; the verifier's seeds are only read for the final numbers.
## VERIFIER 2 (independent check of recognizer round 2). Draws every stroke with tests/casting/verify2_hand.gd (a
## damped-spring pen following a moving equilibrium point, 20 simulated people, 60/144 Hz motion-only mouse events) and
## reads it with Recognizer.recognize(). Writes every reading to <out>/v2_results.json and grids of the misread drawings
## to <out>/v2_miss_*.png (cell index in v2_miss_index.txt), prints a summary.
##   godot --headless --path . --script res://tests/casting/verify2_run.gd -- <out_dir> [sections]
## sections (comma list, default all): sym16,mvp2,endings,charge,beam,chain,dots,slow,nonsym,timing,determinism
## A measurement, not a pass/fail suite (exit 0). Legibility review of the misread grids (2026-12-16, round 2 e33cbdc):
## 17 misread drawings were judged illegible/ambiguous and left out of the "legible-only" rates: sym16 wave 611038 611079,
## triangle 614052 614072 614092 (round-cornered, drop-like), horseshoe 618057, eye 619019 619041 619053 619059 619079
## 619093 (lower lid curls into the pupil: spiral-like); mvp2 wave 921078, triangle 924012 924032 924052 924079.

const Hand := preload("res://tests/casting/verify2_hand.gd")
const PEOPLE_SEED := 424242
const SEED_SYM16 := 3610000
const SEED_MVP2 := 3920000
const SEED_END := 3330000
const SEED_CHARGE := 3440000
const SEED_BEAM := 3450000
const SEED_CHAIN := 3550000
const SEED_DOTS := 3660000
const SEED_SLOW := 3770000
const SEED_NON := 3880000
const MVP_ENDINGS: Array[String] = ["burst", "bolt", "beam", "wall", "rune"]
const OTHER_ENDINGS: Array[String] = ["raise", "nova", "imbue"]
const CLEAN := 0

var rec: Recognizer
var people: Array
var records: Array = []
var out_dir := "user://"
var times_us: Array[int] = []


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://"
	var sections: Array = (args[1] if args.size() > 1 else "sym16,mvp2,endings,charge,beam,chain,dots,slow,nonsym,timing,determinism").split(",")
	people = Hand.make_people(20, PEOPLE_SEED)
	rec = Recognizer.new()
	print("load ", _loadavg())
	var t0 := Time.get_ticks_msec()
	if "sym16" in sections:
		_sym_set("sym16", Hand.LAUNCH_SYMS, 100, SEED_SYM16)
	if "mvp2" in sections:
		_sym_set("mvp2", Hand.MVP, 100, SEED_MVP2)
	if "endings" in sections:
		_endings()
	if "charge" in sections:
		_charge()
	if "beam" in sections:
		_beam()
	if "chain" in sections:
		_chain()
	if "dots" in sections:
		_dots()
	if "slow" in sections:
		_slow()
	if "nonsym" in sections:
		_nonsym()
	if "timing" in sections:
		_timing()
	if "determinism" in sections:
		_determinism()
	_summary()
	var f := FileAccess.open(out_dir.path_join("v2_results.json"), FileAccess.WRITE)
	var plain: Array = []
	for o: Dictionary in records:
		var c := o.duplicate()
		var sy: Array = o["syms"]
		if o["read"] != sy or o["q"] == CLEAN and str(o["set"]).begins_with("non_"):
			c["pts"] = (o["_stroke"] as Stroke).to_dict()["points"]
		c.erase("_stroke")
		plain.append(c)
	f.store_string(JSON.stringify(plain))
	f.close()
	print("load ", _loadavg(), "  total %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	quit(0)


func _loadavg() -> String:
	var f := FileAccess.open("/proc/loadavg", FileAccess.READ)
	return f.get_line().strip_edges() if f != null else "?"


func _read(st: Stroke) -> RecognitionResult:
	var t := Time.get_ticks_usec()
	var r := rec.recognize(st)
	times_us.append(Time.get_ticks_usec() - t)
	return r


func _rec_of(set_name: String, spec: Dictionary, person: int, seed_v: int, d: Dictionary, r: RecognitionResult) -> Dictionary:
	var syms: Array = spec.get("syms", [])
	var g := r.subject()
	var st: Stroke = d["stroke"]
	var gaps: Array = []
	for k in range(1, st.size()):
		var gp := st.times[k] - st.times[k - 1]
		if gp >= 0.1:
			gaps.append(snappedf(gp, 0.001))
	var read: Array = []
	var confs: Array = []
	for x in r.glyphs:
		read.append(x.symbol)
		confs.append(snappedf(x.confidence, 0.0001))
	return {"set": set_name, "syms": syms, "ending": spec.get("ending", "burst"), "person": person, "seed": seed_v,
		"read": read, "conf": confs, "sym": g.symbol if g != null else "", "c": snappedf(g.confidence, 0.0001) if g != null else 0.0,
		"runner": g.runner_up if g != null else "", "rc": snappedf(g.runner_up_confidence, 0.0001) if g != null else 0.0,
		"q": r.quality, "end": r.ending, "dots": g.dots if g != null else 0, "dots_all": _dots_of(r), "charge_s": snappedf(r.charge_s, 0.001),
		"beam_s": snappedf(r.beam_hold_s, 0.001), "pol": g.polarity if g != null else 0, "dur": snappedf(st.duration(), 0.001),
		"hold_end": snappedf(st.end_hold(), 0.001), "gaps": gaps, "intent": spec}


func _dots_of(r: RecognitionResult) -> Array:
	var a: Array = []
	for x in r.glyphs:
		a.append(x.dots)
	return a


func _one(set_name: String, spec: Dictionary, person: int, seed_v: int) -> Dictionary:
	var d: Dictionary = Hand.draw(people[person], spec, seed_v)
	var r := _read(d["stroke"])
	var o := _rec_of(set_name, spec, person, seed_v, d, r)
	o["_stroke"] = d["stroke"]
	o["us"] = times_us[times_us.size() - 1]
	records.append(o)
	return o


func _sym_set(set_name: String, syms: Array, n: int, base: int) -> void:
	for si in syms.size():
		for j in n:
			_one(set_name, {"syms": [syms[si]], "ending": "burst"}, j % 20, base + Hand.LAUNCH_SYMS.find(syms[si]) * 1000 + j)


func _endings() -> void:
	for ei in MVP_ENDINGS.size():
		for si in Hand.LAUNCH_SYMS.size():
			for j in 10:
				_one("endings", {"syms": [Hand.LAUNCH_SYMS[si]], "ending": MVP_ENDINGS[ei]}, (si * 7 + j * 3 + ei) % 20, SEED_END + ei * 100000 + si * 100 + j)
	for ei in OTHER_ENDINGS.size():
		for si in Hand.LAUNCH_SYMS.size():
			for j in 5:
				_one("endings_x", {"syms": [Hand.LAUNCH_SYMS[si]], "ending": OTHER_ENDINGS[ei]}, (si * 7 + j * 3 + ei) % 20, SEED_END + (ei + 10) * 100000 + si * 100 + j)


func _charge() -> void:
	var ends: Array[String] = ["burst", "bolt", "wall", "rune"]
	for si in Hand.LAUNCH_SYMS.size():
		for j in 8:
			var rng := RandomNumberGenerator.new()
			rng.seed = SEED_CHARGE + si * 100 + j
			var ch := rng.randf_range(0.5, 1.3)
			_one("charge", {"syms": [Hand.LAUNCH_SYMS[si]], "ending": ends[j % 4], "charge": ch}, (si * 3 + j) % 20, SEED_CHARGE + si * 100 + j)


func _beam() -> void:
	for j in 60:
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED_BEAM + j
		var b := rng.randf_range(0.42, 0.6)
		_one("beam_short", {"syms": [Hand.MVP[j % 6]], "ending": "beam", "beam": b}, j % 20, SEED_BEAM + j)


func _chain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED_CHAIN
	for j in 120:
		var s1: String = Hand.MVP[rng.randi_range(0, Hand.MVP.size() - 1)]
		var s2: String = Hand.MVP[rng.randi_range(0, Hand.MVP.size() - 1)] if j < 80 else Hand.LAUNCH_SYMS[rng.randi_range(0, Hand.LAUNCH_SYMS.size() - 1)]
		var e: String = MVP_ENDINGS[rng.randi_range(0, 4)]
		_one("chain2", {"syms": [s1, s2], "ending": e}, j % 20, SEED_CHAIN + 1000 + j)
	for j in 30:
		var t: Array = [Hand.MVP[rng.randi_range(0, Hand.MVP.size() - 1)], Hand.MVP[rng.randi_range(0, Hand.MVP.size() - 1)], Hand.MVP[rng.randi_range(0, Hand.MVP.size() - 1)]]
		_one("chain3", {"syms": t, "ending": MVP_ENDINGS[rng.randi_range(0, 4)]}, (j * 3) % 20, SEED_CHAIN + 5000 + j)


func _dots() -> void:
	for si in 6:
		for j in 20:
			var nd := 1 + j % 3
			_one("dots", {"syms": [Hand.MVP[si]], "ending": "burst" if j % 2 == 0 else "bolt", "dots": nd}, (si * 5 + j) % 20, SEED_DOTS + si * 100 + j)
			# the same with a longer motor stop (the pen then stands still ~0.15-0.28 s, inside the doc's 0.12-0.3 s dot)
			_one("dots_long", {"syms": [Hand.MVP[si]], "ending": "burst" if j % 2 == 0 else "bolt", "dots": nd, "dot_len": 0.3 + 0.08 * float(j % 4) / 3.0}, (si * 5 + j) % 20, SEED_DOTS + 50000 + si * 100 + j)


func _slow() -> void:
	for j in 30:
		_one("slow_dot", {"syms": [Hand.MVP[j % 6]], "ending": "burst", "dots": 1, "dot_len": 0.26, "tempo_scale": 0.3}, j % 20, SEED_SLOW + j)
	for j in 30:
		_one("slow_nodot", {"syms": [Hand.MVP[j % 6]], "ending": "burst", "tempo_scale": 0.3}, j % 20, SEED_SLOW + 500 + j)


func _nonsym() -> void:
	for kind in ["circle", "ellipse", "scribble"]:
		for j in 30:
			_one("non_" + kind, {"syms": [kind], "ending": "burst"}, j % 20, SEED_NON + ["circle", "ellipse", "scribble"].find(kind) * 1000 + j)


func _timing() -> void:
	# a clean timing pass: the 16-symbol set again (plain), recognize() and live() timed separately
	var ts: Array[int] = []
	var tl: Array[int] = []
	var tl_half: Array[int] = []
	var la0 := _loadavg()
	for si in 16:
		for j in 20:
			var d: Dictionary = Hand.draw(people[j], {"syms": [Hand.LAUNCH_SYMS[si]], "ending": MVP_ENDINGS[j % 5]}, SEED_SYM16 + si * 1000 + 500 + j)
			var st: Stroke = d["stroke"]
			var t := Time.get_ticks_usec()
			rec.recognize(st)
			ts.append(Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
			rec.live(st)
			tl.append(Time.get_ticks_usec() - t)
			var half := Stroke.new()
			half.screen_size = st.screen_size
			for k in st.size() / 2:
				half.add(st.points[k], st.times[k])
			t = Time.get_ticks_usec()
			rec.live(half)
			tl_half.append(Time.get_ticks_usec() - t)
	print("TIMING recognize() n=%d %s  load before %s after %s" % [ts.size(), _stats(ts), la0, _loadavg()])
	print("TIMING live(full) %s   live(half) %s" % [_stats(tl), _stats(tl_half)])
	print("TIMING all recognize() calls in this run n=%d %s" % [times_us.size(), _stats(times_us)])


func _stats(a: Array[int]) -> String:
	var s := a.duplicate()
	s.sort()
	var sum := 0
	for x in s:
		sum += x
	return "mean %.2f median %.2f p95 %.2f max %.2f ms" % [float(sum) / s.size() / 1000.0, s[s.size() / 2] / 1000.0, s[int(s.size() * 0.95)] / 1000.0, s[s.size() - 1] / 1000.0]


func _determinism() -> void:
	var r2 := Recognizer.new()
	var same := 0
	var diff := 0
	for o: Dictionary in records:
		if o["set"] != "sym16" and o["set"] != "endings":
			continue
		var d: Dictionary = Hand.draw(people[o["person"]], o["intent"], o["seed"])
		var a := JSON.stringify(rec.recognize(d["stroke"]).to_dict())
		var b := JSON.stringify(r2.recognize(o["_stroke"]).to_dict())
		var st_same := JSON.stringify((d["stroke"] as Stroke).to_dict()) == JSON.stringify((o["_stroke"] as Stroke).to_dict())
		if a == b and st_same:
			same += 1
		else:
			diff += 1
	print("DETERMINISM redraw + re-read (fresh Recognizer): %d identical, %d differ" % [same, diff])


func _summary() -> void:
	var miss: Array = []
	# per-set, per-symbol top-1
	for set_name in ["sym16", "mvp2", "endings", "charge", "dots", "slow_dot", "slow_nodot"]:
		var per := {}
		for o: Dictionary in records:
			if o["set"] != set_name:
				continue
			var s: String = (o["syms"] as Array)[0]
			if not per.has(s):
				per[s] = [0, 0]
			per[s][1] += 1
			if o["sym"] == s:
				per[s][0] += 1
			else:
				miss.append(o)
		if per.is_empty():
			continue
		var line := ""
		var tot := 0
		var ok := 0
		for s: String in per:
			line += "%s %d/%d  " % [s, per[s][0], per[s][1]]
			ok += per[s][0]
			tot += per[s][1]
		print("TOP1 %s: %.1f%% (%d/%d)  %s" % [set_name, 100.0 * ok / tot, ok, tot, line])
	# endings
	for set_name in ["endings", "endings_x", "charge", "dots", "chain2", "chain3", "beam_short"]:
		var per := {}
		for o: Dictionary in records:
			if o["set"] != set_name:
				continue
			var e: String = o["ending"]
			if not per.has(e):
				per[e] = [0, 0, {}]
			per[e][1] += 1
			if o["end"] == e:
				per[e][0] += 1
			else:
				per[e][2][o["end"]] = int(per[e][2].get(o["end"], 0)) + 1
		var line := ""
		for e: String in per:
			line += "%s %d/%d %s  " % [e, per[e][0], per[e][1], JSON.stringify(per[e][2])]
		if not per.is_empty():
			print("ENDING %s: %s" % [set_name, line])
	# misses grid
	_grid(miss, "v2_miss")
	for e in ["rune", "bolt", "wall", "beam", "burst", "raise", "imbue", "nova"]:
		var el: Array = []
		for o: Dictionary in records:
			if (o["set"] == "endings" or o["set"] == "endings_x") and o["ending"] == e and o["end"] != e:
				el.append(o)
		_grid(el, "v2_endmiss_" + e)
	# non symbols
	for k in ["non_circle", "non_ellipse", "non_scribble"]:
		var n := 0
		var c := 0
		var what := {}
		var clean_list: Array = []
		for o: Dictionary in records:
			if o["set"] == k:
				n += 1
				if o["q"] == CLEAN:
					c += 1
					what[o["sym"]] = int(what.get(o["sym"], 0)) + 1
					clean_list.append(o)
		if n > 0:
			print("NONSYM %s: CLEAN %d/%d %s" % [k, c, n, JSON.stringify(what)])
			_grid(clean_list, "v2_" + k + "_clean")


func _grid(list: Array, fname: String) -> void:
	if list.is_empty():
		return
	var cell := 150
	var cols := 10
	var rows := int(ceil(list.size() / float(cols)))
	var img := Image.create(cell * cols, cell * rows, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	var idx := FileAccess.open(out_dir.path_join(fname + "_index.txt"), FileAccess.WRITE)
	for i in list.size():
		var o: Dictionary = list[i]
		Hand.plot(img, Rect2i((i % cols) * cell, (i / cols) * cell, cell, cell), o["_stroke"])
		idx.store_line("%d\t%s\t%s\t%s\tread=%s\tc=%.3f\tq=%d\trunner=%s\tend=%s/%s\tperson=%d\tseed=%d" % [i, o["set"], str(o["syms"]), str(o["read"]), o["sym"], o["c"], o["q"], o["runner"], o["ending"], o["end"], o["person"], o["seed"]])
	idx.close()
	img.save_png(out_dir.path_join(fname + ".png"))
