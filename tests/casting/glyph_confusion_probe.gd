extends SceneTree
## Measurement probe for Guy's playtest report (23 Dec: "Ray and Bolt keep getting mixed up"; "the attack that was cast
## is not always written"). Draws every glyph with every ending through tests/casting/human_hand.gd (a mouse hand with a
## player's errors) and reads each stroke with the game's Recognizer exactly as the Caster does (the network form, the
## caster's symbol set). Not a pass/fail test: it writes the numbers.
##
##   godot --headless --path . --script res://tests/casting/glyph_confusion_probe.gd -- <out_dir> [mode] [n] [seed]
##     mode  matrix  (default) glyph and ending confusion at levels 0.5 / 1.0 / 1.5, n strokes per glyph x ending
##           sweep   the Bolt / Beam boundary: release dwell, Beam hold slips and drift, sensitivity
##           all     both
##   env PROBE_SYMBOLS=launch|mvp|all (default launch: the 17 a player draws by default), PROBE_LEVELS=0.5,1,1.5
##
## A Beam is drawn twice by the same hand (the same stroke but for the length of the hold): `beam` holds as long as it
## feels like (0.4 .. 1.0 s, blind to the hold ring) and `beam_cue` lets go a reaction time after the ring closes. The
## game shows the ring; the blind row is what a player who ignores it gets, and is what every total counts.
##
## Files: <out_dir>/strokes_L<level>.csv (one row per stroke), <out_dir>/summary.md (matrices, pairs over 3%),
##        <out_dir>/outcomes.csv (level, drawn ending, and the share of each outcome: what before / after tables read),
##        <out_dir>/sweep.md (the Bolt / Beam boundary).

const HumanHand := preload("res://tests/casting/human_hand.gd")
const ENDINGS := ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
const DUEL_FORMS := ["burst", "bolt", "beam", "wall", "rune", "nova"]
const PAIR_FLOOR := 0.03

var rec: Recognizer
var syms: Array = []
var md: PackedStringArray = []
var outcomes: PackedStringArray = ["level,drawn,n,ending_right,both_right,clean,weak,unclear,wrong_clean,wrong_weak"]
var ropts := {}   ## extra Recognizer opts (env PROBE_FULLRES=1: read every raw sample, not the network form; PROBE_FORMS=duel:
                  ## only the duel's forms have power)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out_dir: String = a[0] if a.size() > 0 else "user://glyph_probe"
	var mode: String = a[1] if a.size() > 1 else "matrix"
	var n := int(a[2]) if a.size() > 2 else 12
	var sd := int(a[3]) if a.size() > 3 else 20261223
	DirAccess.make_dir_recursive_absolute(out_dir)
	var which := OS.get_environment("PROBE_SYMBOLS")
	if which == "mvp":
		syms = GlyphBank.mvp_symbols()
	elif which == "all":
		syms = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	else:
		syms = GlyphBank.launch_symbols()
	rec = Recognizer.new(syms)
	ropts = {"symbols": syms}
	if OS.get_environment("PROBE_FORMS") == "duel":
		ropts["forms"] = DUEL_FORMS
	if OS.get_environment("PROBE_FULLRES") == "1":
		ropts["full_resolution"] = true
	var t0 := Time.get_ticks_msec()
	if mode == "matrix" or mode == "all":
		var levels: Array = [0.5, 1.0, 1.5]
		var lv := OS.get_environment("PROBE_LEVELS")
		if lv != "":
			levels = []
			for x in lv.split(","):
				levels.append(float(x))
		md.append("# Glyph and ending confusion (HumanHand, %d symbols, %d strokes per glyph x ending per level, seed %d)\n" % [syms.size(), n, sd])
		md.append("Read as the Caster reads: Recognizer.recognize(stroke, {symbols}) on the network form%s. Rows = drawn, columns = read.\n" % (" (HERE: full_resolution, every raw sample)" if ropts.has("full_resolution") else ""))
		for level: float in levels:
			_matrix(out_dir, level, n, sd)
		_write(out_dir + "/summary.md", md)
		_write(out_dir + "/outcomes.csv", outcomes)
		md = []
	if mode == "sweep" or mode == "all":
		_sweep(out_dir, maxi(n, 20), sd + 7)
		_write(out_dir + "/sweep.md", md)
	print("probe done in %.1f s -> %s" % [(Time.get_ticks_msec() - t0) / 1000.0, out_dir])
	quit(0)


func _write(path: String, lines: PackedStringArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()


static func _pct(a: int, b: int) -> String:
	return "%.1f%%" % (100.0 * float(a) / float(maxi(b, 1)))


## The Recognizer's own view of the stroke's holds (the network form, as recognize() reads it).
static func _final_hold(st: Stroke) -> float:
	var s2 := Stroke.from_net(st.to_net(), Recognizer.READ_H)
	return StrokeFeatures.new(s2).final_hold


## Counts one reading: the ending right, both right, and one outcome of clean / weak (the drawn spell), unclear (the
## recognizer said it was not sure of the form), wrong_clean / wrong_weak (another spell). Returns the outcome.
static func _count(o: Dictionary, sym: String, e: String, r: RecognitionResult) -> String:
	var form_ok := not r.echo and r.ending == e
	var ok: bool = form_ok and r.subject() != null and r.subject().symbol == sym
	var clean := r.quality == RecognitionResult.Quality.CLEAN
	var out := ("clean" if clean else "weak") if ok else ("wrong_clean" if clean else "wrong_weak")
	if int(r.get("unclear") if r.get("unclear") != null else 0) != 0:
		out = "unclear"
	for k: String in ["n", out] + (["ending"] if form_ok else []) + (["both"] if ok else []):
		o[k] = int(o.get(k, 0)) + 1
	return out


func _matrix(out_dir: String, level: float, n: int, sd: int) -> void:
	var hand = HumanHand.new(sd + int(level * 1000.0))
	var csv: PackedStringArray = ["sym,ending,i,got_sym,conf,runner,runner_conf,quality,got_ending,ending_conf,outcome,dir_deg,final_hold,dwell,in_motion,gain,size,rot,flick_deg,poll,errors"]
	var gm := {}       # drawn sym -> {read sym: count}
	var em := {}       # drawn ending -> {read ending: count}
	var em_err := {}   # drawn ending -> read ending -> {error: count}
	var em_sym := {}   # drawn ending -> read ending -> {sym: count}
	var qual := [0, 0, 0, 0]
	var total := 0
	var both_ok := 0
	var us := 0
	var oc := {}       # drawn ending (and beam_cue) -> {outcome: count}
	for e: String in ENDINGS + ["beam_cue"]:
		oc[e] = {}
	for e: String in ENDINGS:
		em[e] = {}
		em_err[e] = {}
		em_sym[e] = {}
	for sym: String in syms:
		gm[sym] = {}
		for e: String in ENDINGS:
			for i in n:
				var spec := {"symbol": sym, "ending": e, "level": level}
				if e == "beam":
					# the same stroke with the ring watched, counted beside the blind one
					var s1: int = hand.rng.state
					var s2: int = hand.synth.rng.state
					var cued: Dictionary = spec.duplicate()
					cued["beam_cue"] = true
					_count(oc["beam_cue"], sym, e, rec.recognize(hand.draw(cued), ropts))
					hand.rng.state = s1
					hand.synth.rng.state = s2
				var st: Stroke = hand.draw(spec)
				var info: Dictionary = hand.last
				var r := rec.recognize(st, ropts)
				us += rec.last_us
				var outcome := _count(oc[e], sym, e, r)
				var g := r.subject()
				var got_sym: String = "(echo)" if r.echo else (g.symbol if g != null else "")
				var got_e: String = "echo" if r.echo else r.ending
				gm[sym][got_sym] = int(gm[sym].get(got_sym, 0)) + 1
				em[e][got_e] = int(em[e].get(got_e, 0)) + 1
				if got_e != e:
					var bucket: Dictionary = em_err[e].get(got_e, {})
					for er: String in (info["errors"] as Array):
						bucket[er] = int(bucket.get(er, 0)) + 1
					bucket["_n"] = int(bucket.get("_n", 0)) + 1
					em_err[e][got_e] = bucket
					var sb: Dictionary = em_sym[e].get(got_e, {})
					sb[sym] = int(sb.get(sym, 0)) + 1
					em_sym[e][got_e] = sb
				qual[r.quality] += 1
				total += 1
				if got_sym == sym and got_e == e:
					both_ok += 1
				var dir_deg := rad_to_deg(atan2(-r.ending_direction.y, r.ending_direction.x)) if r.ending_direction != Vector2.ZERO else 0.0
				csv.append("%s,%s,%d,%s,%.3f,%s,%.3f,%d,%s,%.2f,%s,%.0f,%.3f,%.3f,%s,%.2f,%.3f,%.1f,%.0f,%d,%s" % [sym, e, i, got_sym,
					g.confidence if g != null else 0.0, g.runner_up if g != null else "", g.runner_up_confidence if g != null else 0.0,
					r.quality, got_e, r.ending_confidence, outcome, dir_deg, _final_hold(st), float(info.get("dwell", 0.0)),
					str(info.get("in_motion", false)), float(info["gain"]), float(info["size"]), float(info.get("rot", 0.0)),
					float(info.get("flick_deg", 0.0)), int(info.get("poll_hz", 0)), "|".join(PackedStringArray(info["errors"]))])
	_write(out_dir + "/strokes_L%.1f.csv" % level, csv)
	var per_cell := syms.size() * n
	md.append("\n## Level %.1f (%s)\n" % [level, {0.5: "careful player", 1.0: "typical player", 1.5: "sloppy / hurried player"}.get(level, "level")])
	md.append("%d strokes, %.1f ms per read. Both glyph and ending right: %s. Quality clean/mixture/crumble/backfire: %s.\n" % [total,
		float(us) / 1000.0 / float(maxi(total, 1)), _pct(both_ok, total), str(qual)])
	# --- outcomes
	md.append("### What came out (share of the strokes drawn; wrong and clean = silently another spell)\n")
	md.append("| drawn | ending right | both right | right and clean | right, weaker | unclear | **wrong and clean** | wrong, weaker |")
	md.append("|---|---:|---:|---:|---:|---:|---:|---:|")
	var all := {}
	for e: String in ENDINGS:
		for k: String in oc[e]:
			all[k] = int(all.get(k, 0)) + int(oc[e][k])
	oc["all"] = all
	for e: String in ENDINGS + ["beam_cue", "all"]:
		var o: Dictionary = oc[e]
		var on := int(o.get("n", 0))
		var line := "| %s |" % e
		var row := "%.1f,%s,%d" % [level, e, on]
		for k: String in ["ending", "both", "clean", "weak", "unclear", "wrong_clean", "wrong_weak"]:
			line += " %s |" % _pct(int(o.get(k, 0)), on)
			row += ",%.1f" % (100.0 * float(o.get(k, 0)) / float(maxi(on, 1)))
		md.append(line)
		outcomes.append(row)
	md.append("")
	# --- endings
	md.append("### Endings (rows drawn, %d strokes each; duel forms: %s)\n" % [per_cell, ", ".join(DUEL_FORMS)])
	var cols: Array = ENDINGS + ["echo"]
	var head := "| drawn \\ read |"
	var sep := "|---|"
	for c: String in cols:
		head += " %s |" % c
		sep += "---:|"
	md.append(head + " right |")
	md.append(sep + "---:|")
	var pairs: Array = []
	for e: String in ENDINGS:
		var row: Dictionary = em[e]
		var line := "| **%s** |" % e
		for c: String in cols:
			var v := int(row.get(c, 0))
			line += (" %d |" % v) if v > 0 else " . |"
			if c != e and v > 0:
				pairs.append([float(v) / per_cell, "ending", e, c, v, per_cell])
		md.append(line + " %s |" % _pct(int(row.get(e, 0)), per_cell))
	# --- glyphs
	md.append("\n### Glyphs: off-diagonal reads (rows drawn, %d strokes each over all endings)\n" % (n * ENDINGS.size()))
	var gl: PackedStringArray = []
	for sym: String in syms:
		var row: Dictionary = gm[sym]
		var ok := int(row.get(sym, 0))
		var others: Array = []
		for k: String in row:
			if k != sym:
				others.append([int(row[k]), k])
				pairs.append([float(row[k]) / (n * ENDINGS.size()), "glyph", sym, k, int(row[k]), n * ENDINGS.size()])
		others.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		var parts: PackedStringArray = []
		for o: Array in others:
			parts.append("%s %d" % [o[1], o[0]])
		gl.append("- %s: right %s; %s" % [sym, _pct(ok, n * ENDINGS.size()), ", ".join(parts) if not parts.is_empty() else "-"])
	md.append_array(gl)
	# --- pairs over the floor
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	md.append("\n### Pairs confused above %.0f%% at level %.1f\n" % [PAIR_FLOOR * 100.0, level])
	for p: Array in pairs:
		if float(p[0]) < PAIR_FLOOR:
			break
		var extra := ""
		if p[1] == "ending":
			var bucket: Dictionary = em_err[p[2]].get(p[3], {})
			var sb: Dictionary = em_sym[p[2]].get(p[3], {})
			var top: Array = []
			for k: String in sb:
				top.append([int(sb[k]), k])
			top.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
			var ts: PackedStringArray = []
			for tt: Array in top.slice(0, 5):
				ts.append("%s %d" % [tt[1], tt[0]])
			var es: PackedStringArray = []
			for k: String in bucket:
				if k != "_n":
					es.append("%s %d" % [k, int(bucket[k])])
			extra = " (worst glyphs: %s; errors drawn in them: %s)" % [", ".join(ts), ", ".join(es) if not es.is_empty() else "none"]
		md.append("- %s %s -> %s: %d / %d = %.1f%%%s" % [p[1], p[2], p[3], p[4], p[5], float(p[0]) * 100.0, extra])
	print("level %.1f: %d strokes, both right %s" % [level, total, _pct(both_ok, total)])


# =====================================================================================================================
# the Bolt / Beam boundary

func _sweep(out_dir: String, n: int, sd: int) -> void:
	var hand = HumanHand.new(sd)
	var hold_s := Tuning.f("casting.beam_hold_s")
	md.append("# The Bolt / Beam (Lance / Ray) boundary (HumanHand, %d strokes a cell, launch symbols in turn)\n" % n)
	md.append("casting.beam_hold_s = %.2f s, casting.twitch_max_frac = %.3f (x the screen height: %.1f px at 900), casting.pause_speed_px_frac = %.2f.\n" % [
		hold_s, Tuning.f("casting.twitch_max_frac"), Tuning.f("casting.twitch_max_frac") * 900.0, Tuning.f("casting.pause_speed_px_frac")])
	# (1) a Bolt flick released after a dwell
	md.append("## 1. A Bolt flick, released `dwell` s after the hand stopped (level 1, gain 1)\n")
	md.append("| dwell s | read bolt | read beam | other | mean final_hold read |")
	md.append("|---:|---:|---:|---:|---:|")
	for dw: float in [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.28, 0.3, 0.32, 0.35, 0.4, 0.5]:
		var c := {"bolt": 0, "beam": 0, "other": 0}
		var fh := 0.0
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "bolt", "level": 1.0, "gain": 1.0, "dwell_s": dw})
			var r := rec.recognize(st, {"symbols": syms})
			var k: String = r.ending if r.ending in ["bolt", "beam"] else "other"
			c[k] += 1
			fh += _final_hold(st)
		md.append("| %.2f | %d | %d | %d | %.3f |" % [dw, c.bolt, c.beam, c.other, fh / n])
	# (2) a Beam held, with a slip of the hand during the hold, by sensitivity
	md.append("\n## 2. A Beam held 0.6 s with one slip of the hand in the hold (level 1), by draw sensitivity\n")
	md.append("| slip px | gain 0.5 beam | gain 1.0 beam | gain 2.0 beam | (rest read bolt / other) |")
	md.append("|---:|---:|---:|---:|---|")
	for slip: float in [0.0, 2.0, 4.0, 6.0, 8.0, 12.0, 20.0]:
		var line := "| %.0f |" % slip
		var rest: PackedStringArray = []
		for gain: float in [0.5, 1.0, 2.0]:
			var c2 := {}
			for i in n:
				var sym: String = syms[i % syms.size()]
				var st: Stroke = hand.draw({"symbol": sym, "ending": "beam", "level": 1.0, "gain": gain, "dwell_s": 0.6, "slip_px": slip, "drift_px_s": 0.0})
				var r := rec.recognize(st, {"symbols": syms})
				c2[r.ending] = int(c2.get(r.ending, 0)) + 1
			line += " %s |" % _pct(int(c2.get("beam", 0)), n)
			rest.append("g%.1f %s" % [gain, str(c2)])
		md.append(line + " %s |" % "; ".join(rest))
	# (3) a Beam held while the hand drifts slowly
	md.append("\n## 3. A Beam held 0.6 s while the hand drifts (px/s, no slip, gain 1)\n")
	md.append("| drift px/s | read beam | read bolt | other |")
	md.append("|---:|---:|---:|---:|")
	for dv: float in [0.0, 5.0, 10.0, 20.0, 30.0, 40.0, 60.0]:
		var c3 := {"bolt": 0, "beam": 0, "other": 0}
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "beam", "level": 1.0, "gain": 1.0, "dwell_s": 0.6, "slip_px": 0.0, "drift_px_s": dv})
			var r := rec.recognize(st, {"symbols": syms})
			var k: String = r.ending if r.ending in ["bolt", "beam"] else "other"
			c3[k] += 1
		md.append("| %.0f | %d | %d | %d |" % [dv, c3.beam, c3.bolt, c3.other])
	# (4) a Beam hold length
	md.append("\n## 4. A Beam held `hold` s, still hand (level 1, gain 1)\n")
	md.append("| hold s | read beam | read bolt | other |")
	md.append("|---:|---:|---:|---:|")
	for hs: float in [0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.6, 0.8]:
		var c4 := {"bolt": 0, "beam": 0, "other": 0}
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "beam", "level": 1.0, "gain": 1.0, "dwell_s": hs, "slip_px": 0.0, "drift_px_s": 0.0})
			var r := rec.recognize(st, {"symbols": syms})
			var k: String = r.ending if r.ending in ["bolt", "beam"] else "other"
			c4[k] += 1
		md.append("| %.2f | %d | %d | %d |" % [hs, c4.beam, c4.bolt, c4.other])
	# (5) the flick's angle: where a Bolt stops being a Bolt
	md.append("\n## 5. A Bolt flick's angle (deg above the horizontal, screen up = +; level 1, gain 1, quick release)\n")
	md.append("| angle | bolt | wall | rune | raise | burst | other |")
	md.append("|---:|---:|---:|---:|---:|---:|---:|")
	for ang: float in [0.0, 10.0, 15.0, 20.0, 25.0, 30.0, 45.0, 55.0, 60.0, 65.0, 70.0, 80.0, 90.0, -45.0, -60.0, -70.0]:
		var c5 := {}
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "bolt", "level": 1.0, "gain": 1.0, "dwell_s": 0.08, "flick_deg": ang})
			var r := rec.recognize(st, {"symbols": syms})
			c5[r.ending] = int(c5.get(r.ending, 0)) + 1
		var oth := 0
		for k: String in c5:
			if not (k in ["bolt", "wall", "rune", "raise", "burst"]):
				oth += int(c5[k])
		md.append("| %.0f | %d | %d | %d | %d | %d | %d |" % [ang, int(c5.get("bolt", 0)), int(c5.get("wall", 0)), int(c5.get("rune", 0)),
			int(c5.get("raise", 0)), int(c5.get("burst", 0)), oth])
	# (6) the flick's own shape: a corner rounded into it, a rebound curl at its end
	md.append("\n## 6. A Bolt flick at 45 deg, quick release (0.08 s), level 1, gain 1: rounded corner x end curl\n")
	md.append("| blend corner | end curl | bolt | burst | other |")
	md.append("|---|---|---:|---:|---:|")
	for bl: bool in [false, true]:
		for cu: bool in [false, true]:
			var c6 := {}
			for i in n:
				var sym: String = syms[i % syms.size()]
				var st: Stroke = hand.draw({"symbol": sym, "ending": "bolt", "level": 1.0, "gain": 1.0, "dwell_s": 0.08,
					"flick_deg": 45.0 if i % 2 == 0 else 135.0, "blend": bl, "end_curl": cu})
				var r := rec.recognize(st, {"symbols": syms})
				c6[r.ending] = int(c6.get(r.ending, 0)) + 1
			var oth := n - int(c6.get("bolt", 0)) - int(c6.get("burst", 0))
			md.append("| %s | %s | %d | %d | %d %s |" % [str(bl), str(cu), int(c6.get("bolt", 0)), int(c6.get("burst", 0)), oth, str(c6) if oth > 0 else ""])
	# (7) a Beam's slip: before or after casting.comma_pause_s of stillness
	md.append("\n## 7. A Beam held 0.9 s with one 8 px slip at `slip_at` s into the hold (level 1, gain 1)\n")
	md.append("| slip at s | beam | bolt | burst | other | glyph still right |")
	md.append("|---:|---:|---:|---:|---:|---:|")
	for sa: float in [0.1, 0.2, 0.3, 0.38, 0.45, 0.6, 0.8]:
		var c7 := {}
		var gok := 0
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "beam", "level": 1.0, "gain": 1.0, "dwell_s": 0.9, "slip_px": 8.0,
				"slip_at_s": sa, "drift_px_s": 0.0, "blend": false, "end_curl": false})
			var r := rec.recognize(st, {"symbols": syms})
			c7[r.ending] = int(c7.get(r.ending, 0)) + 1
			if r.subject() != null and r.subject().symbol == sym:
				gok += 1
		var oth7 := n - int(c7.get("beam", 0)) - int(c7.get("bolt", 0)) - int(c7.get("burst", 0))
		md.append("| %.2f | %d | %d | %d | %d | %s |" % [sa, int(c7.get("beam", 0)), int(c7.get("bolt", 0)), int(c7.get("burst", 0)), oth7, _pct(gok, n)])
	# (8) the Nova ring
	md.append("\n## 8. A Nova ring (level 0.5, gain 1): radius (x the glyph's half-diagonal) x sweep; cells = read nova / n\n")
	var sweeps := [330.0, 350.0, 360.0, 375.0, 400.0, 430.0]
	var hd := "| radius \\ sweep |"
	var sp := "|---:|"
	for sw: float in sweeps:
		hd += " %.0f |" % sw
		sp += "---:|"
	md.append(hd)
	md.append(sp)
	for rr: float in [0.9, 1.0, 1.1, 1.2, 1.35, 1.5]:
		var line8 := "| %.2f |" % rr
		for sw: float in sweeps:
			var ok8 := 0
			for i in n:
				var sym: String = syms[i % syms.size()]
				var st: Stroke = hand.draw({"symbol": sym, "ending": "nova", "level": 0.5, "gain": 1.0, "nova_r": rr, "nova_sweep_deg": sw, "nova_aspect": 1.0})
				if rec.recognize(st, {"symbols": syms}).ending == "nova":
					ok8 += 1
			line8 += " %d |" % ok8
		md.append(line8)
	md.append("\nNova ring aspect (radius 1.2, sweep 375): ")
	var asp_line: PackedStringArray = []
	for asp: float in [0.7, 0.8, 0.9, 1.0, 1.15, 1.3]:
		var ok9 := 0
		for i in n:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "nova", "level": 0.5, "gain": 1.0, "nova_r": 1.2, "nova_sweep_deg": 375.0, "nova_aspect": asp})
			if rec.recognize(st, {"symbols": syms}).ending == "nova":
				ok9 += 1
		asp_line.append("h/w %.2f: %d/%d" % [asp, ok9, n])
	md.append(", ".join(asp_line))
	# (9) the Imbue hook
	md.append("\n## 9. An Imbue hook (level 0.5, gain 1): out leg x back leg (x the glyph's diagonal); cells = imbue / rune / burst\n")
	md.append("| out \\ back | 0.2 | 0.3 | 0.45 | 0.6 |")
	md.append("|---:|---:|---:|---:|---:|")
	for ol: float in [0.12, 0.2, 0.3, 0.4]:
		var line9 := "| %.2f |" % ol
		for bk: float in [0.2, 0.3, 0.45, 0.6]:
			var c9 := {}
			for i in n:
				var sym: String = syms[i % syms.size()]
				var st: Stroke = hand.draw({"symbol": sym, "ending": "imbue", "level": 0.5, "gain": 1.0, "imbue_out": ol, "imbue_back": bk})
				var e9 := rec.recognize(st, {"symbols": syms}).ending
				c9[e9] = int(c9.get(e9, 0)) + 1
			line9 += " %d / %d / %d |" % [int(c9.get("imbue", 0)), int(c9.get("rune", 0)), int(c9.get("burst", 0))]
		md.append(line9)
	# (10) glyph tilt
	md.append("\n## 10. Glyph tilt (extra rotation on top of StrokeSynth's own +-12 deg; level 0.5, Burst, gain 1): glyph read right\n")
	var tl: PackedStringArray = []
	for rd: float in [0.0, 10.0, 15.0, 20.0, 25.0, -25.0]:
		var ok10 := 0
		for i in n * 2:
			var sym: String = syms[i % syms.size()]
			var st: Stroke = hand.draw({"symbol": sym, "ending": "burst", "level": 0.5, "gain": 1.0, "rot_deg": rd})
			var r := rec.recognize(st, {"symbols": syms})
			if r.subject() != null and r.subject().symbol == sym:
				ok10 += 1
		tl.append("%+.0f deg: %s" % [rd, _pct(ok10, n * 2)])
	md.append(", ".join(tl))
	# (11) the network form: Stroke.to_net keeps 64 samples spread by INDEX; a mouse that reports micro-movements while
	# the hand rests puts samples in the hold, so the last kept moving sample can be mid-flick
	md.append("\n## 11. The network form vs every raw sample: Bolt (quick release 0.08 s, and 0.2 s) and Beam (0.6 s), level 1, gain 1, 1000 Hz mouse\n")
	md.append("| drawn | hand tremor px | read on the network form (Caster) | read on every raw sample (full_resolution) |")
	md.append("|---|---:|---|---|")
	for case: Array in [["bolt", 0.08], ["bolt", 0.2], ["beam", 0.6]]:
		for tr: float in [0.0, 0.3, 0.6]:
			var cn := {}
			var cf := {}
			for i in n:
				var sym: String = syms[i % syms.size()]
				var st: Stroke = hand.draw({"symbol": sym, "ending": case[0], "level": 1.0, "gain": 1.0, "dwell_s": case[1], "tremor_px": tr,
					"poll_hz": 1000.0, "slip_px": 0.0, "drift_px_s": 0.0, "blend": false, "end_curl": false, "flick_deg": 45.0 if i % 2 == 0 else 135.0})
				var e1 := rec.recognize(st, {"symbols": syms}).ending
				var e2 := rec.recognize(st, {"symbols": syms, "full_resolution": true}).ending
				cn[e1] = int(cn.get(e1, 0)) + 1
				cf[e2] = int(cf.get(e2, 0)) + 1
			md.append("| %s, %.2f s | %.1f | %s | %s |" % [case[0], case[1], tr, str(cn), str(cf)])
	print("sweep done")
