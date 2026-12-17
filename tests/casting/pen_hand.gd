extends RefCounted
## A THIRD hand model for the recognizer (round 2), written apart from StrokeSynth (the builder's hand, round 1) and from
## the round-1 verifier's VHand (tests/casting/verify_recognizer_suite.gd, used as a dev set while tuning). Load with
## preload("res://tests/casting/pen_hand.gd").new(seed). It shares no shape code with either and draws differently:
##
##   - every symbol is its own sketch of via points (unit box, y down), with per-symbol style variants (an M with short or
##     splayed legs, a spiral of 1.5..3.2 turns drawn outward OR inward, an omega with short or long feet, an eye whose
##     pupil overshoots or stops short...);
##   - the via points are bent by a smooth random warp field (two low-frequency sinusoids per axis), not by independent
##     jitter at each point: a drawing drifts as a whole the way a hand does;
##   - the PEN is a damped second-order system chasing a target that runs along the via-point polyline, slowing into sharp
##     corners: corners round off and overshoot by the pen's own lag (stiffness and damping vary per drawing), not by a
##     rounding rule;
##   - motor noise proportional to the pen speed (signal-dependent noise), plus a 7..11 Hz physiological tremor;
##   - sampling: 60 / 90 / 120 / 144 / 240 Hz frames (frame time jitter) or motion-only events, whole pixels; screens of
##     several heights; a lead-in hold at the press.
## Deterministic: one seeded RandomNumberGenerator.
##
## draw(spec) -> Stroke. spec: symbol | symbols (Array, comma chain), ending (burst bolt beam wall rune raise), size (bbox
## diagonal / screen height), sloppy (noise scale, 1 = typical), screen (Vector2), charge_s, comma_s.
## glyph_unit(symbol, sloppy) -> PackedVector2Array: the pen path of one glyph alone, in a unit-ish box.
## last: what the last draw() drew ({glyph_pts: PackedVector2Array (px, last glyph), hz, motion}).

const LAUNCH := ["M", "wave", "square", "spiral", "triangle", "Z", "C", "omega", "horseshoe", "eye", "crescent", "star",
	"heart", "drop", "infinity", "hourglass", "barb"]
const SIM_HZ := 1000.0

var rng := RandomNumberGenerator.new()
var last: Dictionary = {}


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


func _n(sd: float) -> float:
	return rng.randfn(0.0, sd)


func _u(a: float, b: float) -> float:
	return rng.randf_range(a, b)


# =====================================================================================================================
# sketches: Array of [Vector2, sharp(bool)]

func _arc_pts(out: Array, c: Vector2, rx: float, ry: float, a0: float, a1: float, steps: int) -> void:
	for k in range(1, steps + 1):
		var a := deg_to_rad(lerpf(a0, a1, float(k) / float(steps)))
		out.append([c + Vector2(rx * cos(a), ry * sin(a)), false])


func _sketch(sym: String) -> Dictionary:
	var v: Array = []
	var closed := false
	match sym:
		"M":
			var legs := _u(0.0, 0.25)
			var valley := _u(0.45, 0.9)
			var lean := _n(0.04)
			v = [[Vector2(0, 1), true], [Vector2(legs, 0), true], [Vector2(0.5 + lean, valley), true],
				[Vector2(1.0 - legs + _n(0.03), _n(0.04)), true], [Vector2(1, 1 + _n(0.04)), true]]
		"wave":
			var w := _u(1.1, 2.3)
			var amp := _u(0.22, 0.48)
			var down := rng.randf() < 0.15
			v.append([Vector2(0, 0.5), true])
			for k in range(1, 25):
				var x := float(k) / 24.0
				var y := 0.5 - amp * sin(TAU * x) * (-1.0 if down else 1.0)
				v.append([Vector2(x * w, y), k == 24])
		"square":
			v = [[Vector2(0, 0), true], [Vector2(1, 0), true], [Vector2(1, 1), true], [Vector2(0, 1), true]]
			closed = true
		"triangle":
			v = [[Vector2(_u(0.35, 0.65), 0), true], [Vector2(1, _u(0.8, 1.0)), true], [Vector2(0, _u(0.8, 1.0)), true]]
			closed = true
		"spiral":
			var turns := _u(1.5, 3.2)
			var r0 := _u(0.0, 0.08)
			var a0 := _u(0.0, TAU)
			var pw := _u(0.8, 1.25)
			var n := int(turns * 16.0)
			for k in n + 1:
				var t := float(k) / float(n)
				var r := r0 + (0.5 - r0) * pow(t, pw)
				var a := a0 + TAU * turns * t
				v.append([Vector2(0.5 + r * cos(a), 0.5 + r * sin(a)), k == 0 or k == n])
			if rng.randf() < 0.3:
				v.reverse()   # drawn from the outside in
		"Z":
			var top := _u(0.8, 1.2)
			v = [[Vector2(0, 0), true], [Vector2(top, _n(0.03)), true], [Vector2(_n(0.05), 1), true], [Vector2(_u(0.85, 1.2), 1 + _n(0.03)), true]]
		"C":
			var gap := _u(45.0, 120.0)
			var ry := _u(0.42, 0.58)
			v.append([Vector2(0.5 + 0.5 * cos(deg_to_rad(-gap * 0.5)), 0.5 + ry * sin(deg_to_rad(-gap * 0.5))), true])
			_arc_pts(v, Vector2(0.5, 0.5), 0.5, ry, -gap * 0.5, -360.0 + gap * 0.5, 20)
			v[v.size() - 1][1] = true
		"omega":
			var foot := _u(0.12, 0.32)
			var open := _u(20.0, 45.0)
			var ry := _u(0.36, 0.46)
			var a_s := 90.0 + open
			var a_e := 450.0 - open
			var ps := Vector2(0.5 + 0.4 * cos(deg_to_rad(a_s)), 0.5 + ry * sin(deg_to_rad(a_s)))
			var pe := Vector2(0.5 + 0.4 * cos(deg_to_rad(a_e)), 0.5 + ry * sin(deg_to_rad(a_e)))
			v = [[Vector2(ps.x - foot, 1.0), true], [Vector2(ps.x, 1.0 + _n(0.02)), true]]
			_arc_pts(v, Vector2(0.5, 0.5), 0.4, ry, a_s, a_e, 18)
			v.append([Vector2(pe.x, 1.0 + _n(0.02)), true])
			v[2][1] = false
			v.append([Vector2(pe.x + foot + _n(0.04), 1.0), true])
		"horseshoe":
			var leg := _u(0.25, 0.6)
			var w := _u(0.7, 1.0)
			var top := 1.0 - leg
			v = [[Vector2(0, 1), true], [Vector2(0, top), false]]
			_arc_pts(v, Vector2(w * 0.5, top), w * 0.5, _u(0.35, 0.5), 180.0, 360.0, 14)
			v.append([Vector2(w + _n(0.04), 1), true])
		"eye":
			var lid := _u(0.22, 0.4)
			var pr := _u(0.1, 0.19)
			v = [[Vector2(0, 0.5), true]]
			for k in range(1, 9):
				var x := float(k) / 8.0
				v.append([Vector2(x, 0.5 - lid * sin(PI * x)), k == 8])
			for k in range(1, 9):
				var x2 := 1.0 - float(k) / 8.0
				v.append([Vector2(x2, 0.5 + lid * sin(PI * x2)), k == 8])
			var sweep := _u(330.0, 420.0)
			v.append([Vector2(0.5 - pr, 0.5 + _n(0.02)), true])
			_arc_pts(v, Vector2(0.5, 0.5), pr, pr * _u(0.85, 1.15), 180.0, 180.0 + sweep, 14)
		"crescent":
			var tip := _u(50.0, 75.0)
			v.append([Vector2(0.5 + 0.5 * cos(deg_to_rad(-tip)), 0.5 + 0.5 * sin(deg_to_rad(-tip))), true])
			_arc_pts(v, Vector2(0.5, 0.5), 0.5, 0.5, -tip, -360.0 + tip, 16)
			v[v.size() - 1][1] = true
			var lo: Vector2 = v[v.size() - 1][0]
			var hi: Vector2 = v[0][0]
			var bulge := _u(0.28, 0.45)
			for k in range(1, 9):
				var t := float(k) / 8.0
				var p := lo.lerp(hi, t)
				p.x = lerpf(p.x, bulge, sin(PI * t))
				v.append([p, k == 8])
		"star":
			var rot := _n(4.0)
			for k in [3, 0, 2, 4, 1]:
				var a := deg_to_rad(-90.0 + 72.0 * float(k) + rot)
				v.append([Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)), true])
			closed = true
		"heart":
			var notch := _u(0.22, 0.38)
			v = [[Vector2(0.5, notch), true]]
			for c in [Vector2(0.38, 0.06), Vector2(0.18, 0.02), Vector2(0.03, 0.18), Vector2(0.04, 0.42), Vector2(0.2, 0.68), Vector2(0.38, 0.86)]:
				v.append([c, false])
			v.append([Vector2(0.5, _u(0.95, 1.05)), true])
			for c in [Vector2(0.62, 0.86), Vector2(0.8, 0.68), Vector2(0.96, 0.42), Vector2(0.97, 0.18), Vector2(0.82, 0.02), Vector2(0.62, 0.06)]:
				v.append([c, false])
			v.append([Vector2(0.5 + _n(0.02), notch + _n(0.02)), true])
		"drop":
			var r := _u(0.28, 0.38)
			var cy := 1.0 - r
			v = [[Vector2(0.5, 0), true], [Vector2(0.42, 0.22), false]]
			_arc_pts(v, Vector2(0.5, cy), r, r, 200.0, -20.0, 14)
			v.append([Vector2(0.58, 0.22), false])
			v.append([Vector2(0.5 + _n(0.02), _n(0.02)), true])
		"infinity":
			var hgt := _u(0.2, 0.32)
			for k in 33:
				var t := TAU * float(k) / 32.0
				v.append([Vector2(0.5 + 0.5 * sin(t), 0.5 - hgt * sin(2.0 * t)), k == 0 or k == 32])
		"hourglass":
			var w := _u(0.6, 0.95)
			v = [[Vector2(0, 0), true], [Vector2(w, 0), true], [Vector2(_n(0.04), 1), true], [Vector2(w + _n(0.04), 1), true]]
			closed = true
		"barb":
			# a long curved cut rising from the bottom-right to a point at the top-left (sometimes nearly straight, sometimes
			# deep), and a short barb flicked back down-right into its hollow
			var deep := _u(0.1, 0.3)
			var tip := Vector2(_n(0.03), _n(0.03))
			v = [[Vector2(1.0 + _n(0.03), 1.0 + _n(0.03)), true]]
			for k in range(1, 10):
				var t := float(k) / 10.0
				var p := Vector2(1.0, 1.0).lerp(tip, t) + Vector2(1, -1).normalized() * deep * sin(PI * t)
				v.append([p, false])
			v.append([tip, true])
			var ang := deg_to_rad(41.0 + _n(8.0))
			var blen := _u(0.45, 0.69)
			v.append([tip + Vector2(cos(ang), sin(ang)) * blen, true])
		_:
			push_error("pen_hand: no sketch for " + sym)
	return {"v": v, "closed": closed}


## Closed shapes: start at any vertex, close with a small overshoot or a gap; any shape: either direction.
func _arrange(sk: Dictionary, sym: String) -> Array:
	var v: Array = sk["v"]
	if sk["closed"]:
		var s0 := rng.randi_range(0, v.size() - 1)
		var out: Array = []
		for k in v.size():
			out.append(v[(s0 + k) % v.size()])
		var p0: Vector2 = out[0][0]
		var p1: Vector2 = out[1][0]
		out.append([p0 + (p1 - p0).normalized() * _u(-0.04, 0.08), true])
		v = out
	var rev := rng.randf() < 0.5
	if sym == "eye" or sym == "omega" or sym == "horseshoe" or sym == "M" or sym == "Z":
		rev = rng.randf() < 0.35
	if rev:
		v = v.duplicate()
		v.reverse()
	return v


# =====================================================================================================================
# the pen

## The pen path of one glyph in a unit-ish box (y down), before scaling to pixels: warp, pen dynamics, motor noise.
## Returns {pts, spd (pen speed factor per point, for timing)}.
func _pen_path(sym: String, sloppy: float) -> Dictionary:
	var vias: Array = _arrange(_sketch(sym), sym)
	# smooth random warp of the whole drawing
	var wa := Vector2(_n(0.025), _n(0.025)) * sloppy
	var wb := Vector2(_n(0.02), _n(0.02)) * sloppy
	var fa := Vector2(_u(0.8, 2.2), _u(0.8, 2.2))
	var ph := Vector2(_u(0.0, TAU), _u(0.0, TAU))
	var pts := PackedVector2Array()
	var sharp := PackedByteArray()
	for e: Array in vias:
		var p: Vector2 = e[0]
		var d := Vector2(wa.x * sin(TAU * fa.x * p.y + ph.x) + wb.x * sin(TAU * fa.y * p.x + ph.y),
			wa.y * sin(TAU * fa.y * p.x + ph.y) + wb.y * sin(TAU * fa.x * p.y + ph.x))
		pts.append(p + d)
		sharp.append(1 if e[1] else 0)
	# target: runs along the polyline; slows near sharp corners and in tight curves
	var dense := PackedVector2Array()
	var slow := PackedFloat32Array()
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var steps := maxi(2, int(a.distance_to(b) / 0.004))
		for s in steps:
			dense.append(a.lerp(b, float(s) / float(steps)))
			slow.append(0.0)
	dense.append(pts[pts.size() - 1])
	slow.append(0.0)
	var cum := PackedFloat32Array([0.0])
	for k in range(1, dense.size()):
		cum.append(cum[k - 1] + dense[k].distance_to(dense[k - 1]))
	var total := maxf(cum[cum.size() - 1], 1e-6)
	# corner positions along the path, and their sharpness
	var corner_s: Array = []
	var acc := 0.0
	for k in range(1, pts.size() - 1):
		acc += pts[k].distance_to(pts[k - 1])
		if sharp[k] == 1:
			var turn := absf((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k]))
			corner_s.append([acc, turn])
	# gentle curvature slowdown along curves: turning of the via polyline per unit length
	var curv := PackedFloat32Array()
	curv.resize(pts.size())
	for k in range(1, pts.size() - 1):
		if sharp[k] == 0:
			var l := (pts[k].distance_to(pts[k - 1]) + pts[k + 1].distance_to(pts[k])) * 0.5
			curv[k] = absf((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k])) / maxf(l, 1e-4)
	var corner_slow := _u(0.2, 0.45)
	var corner_reach := _u(0.06, 0.14)
	var omega := _u(45.0, 80.0) / maxf(sloppy, 0.5)
	var zeta := _u(0.6, 0.95)
	var v0 := _u(2.2, 3.6)   # unit boxes per second (scaled to the real speed later)
	var noise_k := 0.9 * sloppy
	var dt := 1.0 / SIM_HZ
	var s := 0.0
	var x := dense[0]
	var xv := Vector2.ZERO
	var out := PackedVector2Array([x])
	var spd := PackedFloat32Array([0.0])
	var trem_f := _u(7.0, 11.0)
	var trem_a := _u(0.0008, 0.0025) * sloppy
	var trem_ph := Vector2(_u(0.0, TAU), _u(0.0, TAU))
	var t := 0.0
	var ji := 0
	var vi := 0
	var settle := 0
	while settle < 40 and t < 30.0:
		# target speed at s
		var f := 1.0
		for c: Array in corner_s:
			var dd := absf(s - float(c[0])) / corner_reach
			if dd < 1.0:
				var depth := clampf(float(c[1]) / PI, 0.2, 1.0)
				f = minf(f, lerpf(1.0, corner_slow, depth * (1.0 - dd * dd)))
		while vi < pts.size() - 2 and s > _len_to(pts, vi + 1):
			vi += 1
		f = minf(f, clampf(pow(1.0 + 0.08 * curv[vi], -1.0 / 3.0), 0.3, 1.0))
		var ramp := clampf(t / 0.08, 0.25, 1.0)
		s = minf(total, s + v0 * f * ramp * dt)
		while ji < dense.size() - 2 and cum[ji + 1] < s:
			ji += 1
		var u := clampf((s - cum[ji]) / maxf(cum[ji + 1] - cum[ji], 1e-9), 0.0, 1.0)
		var target := dense[ji].lerp(dense[ji + 1], u)
		var acc_v := (target - x) * omega * omega - xv * 2.0 * zeta * omega
		acc_v += Vector2(_n(1.0), _n(1.0)) * noise_k * xv.length() * 6.0
		xv += acc_v * dt
		x += xv * dt
		t += dt
		var tr := Vector2(sin(TAU * trem_f * t + trem_ph.x), sin(TAU * trem_f * 1.07 * t + trem_ph.y)) * trem_a
		out.append(x + tr)
		spd.append(xv.length())
		if s >= total and xv.length() < 0.02 and x.distance_to(dense[dense.size() - 1]) < 0.01:
			settle += 1
	# global hand transform: rotation, aspect, shear
	var ctr := Vector2.ZERO
	for p in out:
		ctr += p
	ctr /= float(out.size())
	var rot := deg_to_rad(clampf(_n(7.0), -16.0, 16.0) * sloppy)
	var asp := exp(clampf(_n(0.12), -0.28, 0.28) * sloppy)
	var shr := clampf(_n(0.06), -0.14, 0.14) * sloppy
	for k in out.size():
		var q := out[k] - ctr
		q = Vector2(q.x * asp + shr * q.y, q.y / asp)
		out[k] = q.rotated(rot)
	return {"pts": out, "spd": spd, "dt": dt}


static func _len_to(pts: PackedVector2Array, i: int) -> float:
	var l := 0.0
	for k in range(1, i + 1):
		l += pts[k].distance_to(pts[k - 1])
	return l


## One glyph's pen path alone (unit-ish box), for the matcher-level checks.
func glyph_unit(sym: String, sloppy: float = 1.0) -> PackedVector2Array:
	return _pen_path(sym, sloppy)["pts"]


static func _bbox(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	return Rect2(mn, mx - mn)


func random_size() -> float:
	var r := rng.randf()
	if r < 0.2:
		return _u(0.09, 0.15)
	if r < 0.8:
		return _u(0.16, 0.35)
	return _u(0.36, 0.6)


# =====================================================================================================================
# a whole stroke

## Timed pen samples of the whole stroke: [[pos px, t]] from paths and holds.
func draw(spec: Dictionary) -> Stroke:
	var syms: Array = spec.get("symbols", [spec.get("symbol", "M")])
	var ending: String = spec.get("ending", "burst")
	var screen: Vector2 = spec.get("screen", [Vector2(1600, 900), Vector2(1920, 1080), Vector2(1366, 768), Vector2(2560, 1440)][rng.randi_range(0, 3)])
	var h := screen.y
	var sloppy: float = spec.get("sloppy", 1.0)
	var hz: float = [60.0, 90.0, 120.0, 144.0, 240.0][rng.randi_range(0, 4)]
	var motion := rng.randf() < 0.3
	var pen := screen * 0.5 + Vector2(_u(-0.15, 0.15) * h, _u(-0.08, 0.12) * h)
	var timeline: Array = []   # [pos, t]
	var t := 0.0
	var lead := _u(0.0, 0.12)
	var gpts_last := PackedVector2Array()
	for gi in syms.size():
		var pp := _pen_path(String(syms[gi]), sloppy)
		var up: PackedVector2Array = pp["pts"]
		var bb := _bbox(up)
		var size_frac: float = spec.get("size", random_size())
		var k_px := size_frac * h / maxf(bb.size.length(), 1e-6)
		var off := (pen - bb.get_center() * k_px) if gi == 0 else (pen - up[0] * k_px)
		# real speed: glyph diagonals per second, slower for big glyphs (Fitts-like)
		var speed_h := _u(0.7, 1.6) * pow(size_frac / 0.25, 0.6)
		var unit_len := 0.0
		for k in range(1, up.size()):
			unit_len += up[k].distance_to(up[k - 1])
		var dur_sim := float(up.size()) * float(pp["dt"])
		var real_dur := (unit_len * k_px / h) / speed_h
		var tscale := real_dur / maxf(dur_sim, 1e-6)
		var gp := PackedVector2Array()
		if gi == 0:
			timeline.append([up[0] * k_px + off, 0.0])   # the press, and a short lead before the hand moves
			t += lead
		for k in up.size():
			var p := up[k] * k_px + off
			gp.append(p)
			timeline.append([p, t + float(k) * float(pp["dt"]) * tscale])
		t += float(up.size()) * float(pp["dt"]) * tscale
		pen = gp[gp.size() - 1]
		gpts_last = gp
		if gi < syms.size() - 1:
			t += float(spec.get("comma_s", _u(0.5, 0.8)))
			timeline.append([pen, t])
	var charge: float = spec.get("charge_s", 0.0)
	if charge > 0.0:
		t += charge
		timeline.append([pen, t])
	if ending != "burst":
		var gb := _bbox(gpts_last)
		var diag := gb.size.length()
		var dir := Vector2.ZERO
		var length := 0.0
		match ending:
			"bolt", "beam":
				var a := deg_to_rad(_u(25.0, 60.0))
				dir = Vector2(cos(a) * (-1.0 if rng.randf() < 0.5 else 1.0), sin(a) * (-1.0 if rng.randf() < 0.6 else 1.0))
				length = _u(0.5, 0.9) * diag
			"wall":
				dir = Vector2(-1.0 if pen.x > gb.get_center().x else 1.0, 0.0).rotated(deg_to_rad(clampf(_n(5.0), -12.0, 12.0)))
				length = _u(0.9, 1.3) * maxf(gb.size.x, 0.4 * diag)
			"rune":
				dir = Vector2.DOWN.rotated(deg_to_rad(clampf(_n(7.0), -15.0, 15.0)))
				length = _u(0.5, 0.8) * maxf(gb.size.y, 0.4 * diag)
			"raise":
				dir = Vector2.UP.rotated(deg_to_rad(clampf(_n(7.0), -15.0, 15.0)))
				length = _u(0.5, 0.8) * maxf(gb.size.y, 0.4 * diag)
		length = maxf(length, 0.05 * h)
		var vflick := _u(2.0, 3.5) * h
		var dur := length / vflick * 1.4
		var bow := _n(0.03) * length
		var steps := maxi(8, int(dur * 500.0))
		for k in range(1, steps + 1):
			var u := float(k) / float(steps)
			var e := u * u * (3.0 - 2.0 * u)   # accelerates in, decelerates out
			timeline.append([pen + dir * length * e + dir.orthogonal() * bow * sin(PI * e), t + u * dur])
		t += dur
		pen = pen + dir * length
		if ending == "beam":
			t += _u(0.5, 0.9)
			timeline.append([pen, t])
	t += _u(0.0, 0.03)
	timeline.append([pen, t])
	last = {"glyph_pts": gpts_last, "hz": hz, "motion": motion, "screen": screen}
	return _sample(timeline, hz, motion, screen, t)


func _sample(timeline: Array, hz: float, motion: bool, screen: Vector2, t_end: float) -> Stroke:
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.85)
	var t := 0.0
	var j := 0
	var lastp := Vector2(INF, INF)
	while t <= t_end:
		while j < timeline.size() - 2 and float(timeline[j + 1][1]) < t:
			j += 1
		var a: Array = timeline[j]
		var b: Array = timeline[mini(j + 1, timeline.size() - 1)]
		var ta := float(a[1])
		var tb := float(b[1])
		var u := clampf((t - ta) / maxf(tb - ta, 1e-9), 0.0, 1.0)
		var p := (a[0] as Vector2).lerp(b[0] as Vector2, u).round()
		if not motion or p != lastp or st.size() == 0:
			st.add(p, t)
			lastp = p
		t += (1.0 / hz) * (1.0 + clampf(_n(0.08), -0.2, 0.2))
	st.released_at = t_end
	return st
