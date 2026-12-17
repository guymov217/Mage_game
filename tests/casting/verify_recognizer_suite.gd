extends OrdanTest
## INDEPENDENT VERIFICATION of the recognizer (docs/DESIGN.md "פרמטרי התנועה ומה כל אחד קובע", "כיול לשחקן הממוצע",
## "הסיומים: צורת הקסם", "איך מזהים סמל: החלטה טכנית", "מה עובר ברשת", "בדיקת חורים / קלט וזיהוי", build step 3:
## "6 סמלים מזוהים ב-95% מ-100 ציורים").
## Run: godot --headless --path . --script res://tests/casting/verify_recognizer_run.gd [-- method_filter]
##
## Every stroke here comes from THIS file's own hand model (VHand below), not from StrokeSynth or GlyphShapes:
##   - each symbol is a list of hand-placed control points (as a person would sketch it, sometimes in two styles),
##     joined by uniform Catmull-Rom splines between sharp corners;
##   - every control point jitters (sd 0.035 of the box), the whole glyph rotates (sd 8 deg), stretches (log-normal
##     aspect sd 0.13), shears (sd 0.07); corners are rounded (r up to 0.12) or overshot (a small spike);
##   - a low-frequency sideways wobble and an AR(1) hand tremor in pixels; positions quantized to whole pixels;
##   - the pen speed follows the 2/3 power law (slow in curves and corners), ramps up at the start, wanders +-15%;
##   - closed shapes start at a random corner; any glyph may be drawn in either direction;
##   - three input layers: every frame at 60 Hz, every frame at 144 Hz, motion-only at 60 Hz (frame time jitter 10%);
##   - sizes small / medium / large by the doc's classes (bbox diagonal / screen height).
## Deterministic: one seeded RandomNumberGenerator per test.

const SCREEN := Vector2(1600, 900)
const MVP := ["M", "wave", "square", "spiral", "triangle", "C", "barb"]
const LAUNCH := ["M", "wave", "square", "spiral", "triangle", "Z", "C", "omega", "horseshoe", "eye", "crescent", "star",
	"heart", "drop", "infinity", "hourglass", "barb"]
const MVP_ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]
const MODES := ["frame60", "frame144", "motion60"]

var rng := RandomNumberGenerator.new()
var rec: Recognizer
var meta: Dictionary = {}   ## what the last _draw() really drew (glyph px boxes, holds, true speed)


func _rec() -> Recognizer:
	if rec == null:
		rec = Recognizer.new()
	return rec


func _g(sd: float) -> float:
	return rng.randfn(0.0, sd)


# =====================================================================================================================
# symbol skeletons: control points [x, y, sharp] in a unit box, y down

func _skeleton(sym: String) -> Dictionary:
	var c: Array = []
	var closed := false
	match sym:
		"M":
			var v := rng.randf_range(0.45, 0.8)
			if rng.randf() < 0.6:
				c = [[0, 1, 1], [0.2, 0, 1], [0.5, v, 1], [0.8, 0, 1], [1, 1, 1]]
			else:
				c = [[0, 1, 1], [0.03, 0, 1], [0.5, v, 1], [0.97, 0, 1], [1, 1, 1]]
		"wave":
			var w := rng.randf_range(1.3, 2.0)
			c = [[0, 0.5, 1], [0.25 * w, 0.12, 0], [0.5 * w, 0.5, 0], [0.75 * w, 0.88, 0], [w, 0.5, 1]]
		"square":
			c = [[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]]
			closed = true
		"triangle":
			var ax := rng.randf_range(0.4, 0.6)
			c = [[ax, 0, 1], [1, 0.9, 1], [0, 0.9, 1]]
			closed = true
		"hourglass":
			c = [[0, 0, 1], [0.75, 0, 1], [0, 1, 1], [0.75, 1, 1]]
			closed = true
		"star":
			for k in [3, 0, 2, 4, 1]:
				var ang := deg_to_rad(-90.0 + 72.0 * float(k))
				c.append([0.5 + 0.5 * cos(ang), 0.5 + 0.5 * sin(ang), 1])
			closed = true
		"spiral":
			var turns := rng.randf_range(1.8, 3.0)
			var a0 := rng.randf_range(0.0, TAU)
			var steps := int(turns * 8.0)
			for k in steps + 1:
				var t := float(k) / float(steps)
				var r := 0.04 + 0.46 * t
				var ang2 := a0 + TAU * turns * t
				c.append([0.5 + r * cos(ang2), 0.5 + r * sin(ang2), 1 if k == 0 or k == steps else 0])
		"C":
			var gap := rng.randf_range(55.0, 110.0)
			var a_start := -gap * 0.5
			var a_end := -360.0 + gap * 0.5
			var n := 9
			for k in n + 1:
				var ang3 := deg_to_rad(lerpf(a_start, a_end, float(k) / float(n)))
				c.append([0.5 + 0.5 * cos(ang3), 0.5 + 0.5 * sin(ang3), 1 if k == 0 or k == n else 0])
		"Z":
			c = [[0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]]
		"omega":
			c = [[0, 1, 1], [0.3, 1, 1], [0.12, 0.7, 0], [0.1, 0.35, 0], [0.28, 0.06, 0], [0.5, 0, 0], [0.72, 0.06, 0],
				[0.9, 0.35, 0], [0.88, 0.7, 0], [0.7, 1, 1], [1, 1, 1]]
		"horseshoe":
			c = [[0, 1, 1], [0, 0.5, 0], [0.12, 0.12, 0], [0.4, 0, 0], [0.68, 0.12, 0], [0.8, 0.5, 0], [0.8, 1, 1]]
		"eye":
			c = [[0, 0.5, 1], [0.25, 0.24, 0], [0.5, 0.16, 0], [0.75, 0.24, 0], [1, 0.5, 1], [0.75, 0.76, 0], [0.5, 0.84, 0],
				[0.25, 0.76, 0], [0.02, 0.5, 1], [0.36, 0.5, 1], [0.5, 0.36, 0], [0.64, 0.5, 0], [0.5, 0.64, 0], [0.36, 0.5, 0],
				[0.5, 0.37, 1]]
		"crescent":
			for k in 8:
				var ang4 := deg_to_rad(-60.0 - 240.0 * float(k) / 7.0)
				c.append([0.5 + 0.5 * cos(ang4), 0.5 + 0.5 * sin(ang4), 1 if k == 0 or k == 7 else 0])
			c.append([0.42, 0.72, 0])
			c.append([0.38, 0.5, 0])
			c.append([0.42, 0.28, 0])
			c.append([0.75, 0.07, 1])
		"heart":
			c = [[0.5, 0.3, 1], [0.32, 0.05, 0], [0.08, 0.08, 0], [0.01, 0.35, 0], [0.2, 0.65, 0], [0.5, 1, 1], [0.8, 0.65, 0],
				[0.99, 0.35, 0], [0.92, 0.08, 0], [0.68, 0.05, 0], [0.5, 0.3, 1]]
		"drop":
			c = [[0.5, 0, 1], [0.38, 0.3, 0], [0.2, 0.62, 0], [0.28, 0.9, 0], [0.5, 1, 0], [0.72, 0.9, 0], [0.8, 0.62, 0],
				[0.62, 0.3, 0], [0.5, 0, 1]]
		"infinity":
			for k in 17:
				var t2 := TAU * float(k) / 16.0
				c.append([0.5 + 0.5 * sin(t2), 0.5 - 0.27 * sin(2.0 * t2), 1 if k == 0 or k == 16 else 0])
		"barb":
			# cut and barb: a long rising cut from the bottom-right curving up to a point at the top-left (the belly
			# toward the top-right, deeper or flatter), then a short sharp barb back down-right into its hollow
			var bow := rng.randf_range(0.08, 0.2)
			for k in 7:
				var t5 := float(k) / 6.0
				c.append([1.0 - t5 + bow * sin(PI * t5), 1.0 - t5 - bow * sin(PI * t5), 1 if k == 0 or k == 6 else 0])
			var blen := rng.randf_range(0.47, 0.67)
			var bang := deg_to_rad(41.0 + rng.randf_range(-12.0, 12.0))
			c.append([blen * cos(bang), blen * sin(bang), 1])
		_:
			push_error("verify: no skeleton for " + sym)
	var pts := PackedVector2Array()
	var sharp := PackedByteArray()
	for e: Array in c:
		pts.append(Vector2(float(e[0]), float(e[1])))
		sharp.append(int(e[2]))
	return {"pts": pts, "sharp": sharp, "closed": closed}


# =====================================================================================================================
# the hand: skeleton -> dense unit path -> pixels

## Closed polygons start at a random corner; reverse drawing order; close the loop with a small overlap or gap.
func _arrange(sk: Dictionary, reverse: bool) -> Dictionary:
	var pts: PackedVector2Array = sk["pts"]
	var sharp: PackedByteArray = sk["sharp"]
	if sk["closed"]:
		var s0 := rng.randi_range(0, pts.size() - 1)
		var p2 := PackedVector2Array()
		var s2 := PackedByteArray()
		for k in pts.size() + 1:
			p2.append(pts[(s0 + k) % pts.size()])
			s2.append(1)
		# closing: overshoot into the first side a little, or stop a little short
		var first_dir := (p2[1] - p2[0]).normalized()
		p2[p2.size() - 1] = p2[0] + first_dir * rng.randf_range(-0.03, 0.08)
		pts = p2
		sharp = s2
	if reverse:
		pts.reverse()
		var s3 := PackedByteArray()
		for k in range(sharp.size() - 1, -1, -1):
			s3.append(sharp[k])
		sharp = s3
	return {"pts": pts, "sharp": sharp}


static func _cr(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Dense path through the control points; Catmull-Rom between sharp corners. Returns {pts, corners (dense indices)}.
func _render(c: PackedVector2Array, sharp: PackedByteArray) -> Dictionary:
	var out := PackedVector2Array()
	var corners := PackedInt32Array()
	var n := c.size()
	var a := 0
	out.append(c[0])
	while a < n - 1:
		var b := a + 1
		while b < n - 1 and sharp[b] == 0:
			b += 1
		for i in range(a, b):
			var p0: Vector2 = c[i - 1] if i - 1 >= a else 2.0 * c[a] - c[a + 1]
			var p1: Vector2 = c[i]
			var p2: Vector2 = c[i + 1]
			var p3: Vector2 = c[i + 2] if i + 2 <= b else 2.0 * c[b] - c[b - 1]
			var steps := maxi(4, int(p1.distance_to(p2) / 0.015))
			for s in range(1, steps + 1):
				out.append(_cr(p0, p1, p2, p3, float(s) / float(steps)))
		if b < n - 1:
			corners.append(out.size() - 1)
		a = b
	return {"pts": out, "corners": corners}


## A whole glyph in pixels: {pts (px), f (speed factor per point), diag_px}
func _glyph_px(sym: String, size_frac: float, reverse: bool, sloppy: float = 1.0, opts: Dictionary = {}) -> Dictionary:
	var sk := _skeleton(sym)
	var ar := _arrange(sk, reverse)
	var c: PackedVector2Array = ar["pts"]
	var sharp: PackedByteArray = ar["sharp"]
	for k in c.size():
		c[k] += Vector2(_g(0.035), _g(0.035)) * sloppy
	var rd := _render(c, sharp)
	var pts: PackedVector2Array = rd["pts"]
	var corners: PackedInt32Array = rd["corners"]
	# corners: rounded (quadratic) or overshot (a spike past the corner and back)
	var round_all: float = float(opts.get("round", -1.0))
	for ci in range(corners.size() - 1, -1, -1):
		var idx: int = corners[ci]
		var roll := rng.randf()
		if round_all >= 0.0 or roll < 0.5:
			var r := round_all if round_all >= 0.0 else rng.randf_range(0.02, 0.12) * sloppy
			var ia := idx
			var acc := 0.0
			while ia > 0 and acc < r:
				acc += pts[ia].distance_to(pts[ia - 1])
				ia -= 1
			var ib := idx
			acc = 0.0
			while ib < pts.size() - 1 and acc < r:
				acc += pts[ib].distance_to(pts[ib + 1])
				ib += 1
			var pa := pts[ia]
			var pc := pts[idx]
			var pb := pts[ib]
			for j in range(ia, ib + 1):
				var u := float(j - ia) / float(maxi(1, ib - ia))
				pts[j] = pa.lerp(pc, u).lerp(pc.lerp(pb, u), u)
		elif roll < 0.7 and idx > 0:
			var din := (pts[idx] - pts[idx - 1]).normalized()
			var o := rng.randf_range(0.02, 0.06) * sloppy
			pts.insert(idx + 1, pts[idx] + din * o)
			pts.insert(idx + 2, pts[idx] + din * o * 0.3)
	# low-frequency sideways wobble
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
	var total := maxf(cum[cum.size() - 1], 1e-6)
	var amp := rng.randf_range(0.004, 0.018) * sloppy
	var freq := rng.randf_range(1.0, 3.0)
	var ph := rng.randf_range(0.0, TAU)
	var wob := pts.duplicate()
	for k in pts.size():
		var a2 := pts[maxi(0, k - 1)]
		var b2 := pts[mini(pts.size() - 1, k + 1)]
		var nrm := (b2 - a2).normalized().orthogonal()
		wob[k] = pts[k] + nrm * amp * sin(TAU * freq * cum[k] / total + ph)
	pts = wob
	# global hand transform: rotation, aspect, shear (about the centroid)
	var ctr := Vector2.ZERO
	for p in pts:
		ctr += p
	ctr /= float(pts.size())
	var rot := deg_to_rad(clampf(_g(8.0), -18.0, 18.0) * sloppy)
	var asp := exp(clampf(_g(0.13), -0.3, 0.3) * sloppy)
	var shr := clampf(_g(0.07), -0.15, 0.15) * sloppy
	for k in pts.size():
		var q := pts[k] - ctr
		q = Vector2(q.x * asp + shr * q.y, q.y / asp)
		pts[k] = q.rotated(rot)
	# to pixels
	var bb := _bbox(pts)
	var diag := maxf(bb.size.length(), 1e-6)
	var px := size_frac * SCREEN.y / diag
	for k in pts.size():
		pts[k] *= px
	# speed factor: 2/3 power law on the local curvature, ramp-up at the start
	var f := PackedFloat32Array()
	f.resize(pts.size())
	var cum2 := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum2.append(cum2[k - 1] + pts[k].distance_to(pts[k - 1]))
	var tot2 := maxf(cum2[cum2.size() - 1], 1e-6)
	var unit := size_frac * SCREEN.y
	for k in pts.size():
		var a3 := pts[maxi(0, k - 2)]
		var m3 := pts[k]
		var b3 := pts[mini(pts.size() - 1, k + 2)]
		var ang := 0.0
		if a3.distance_to(m3) > 1e-3 and m3.distance_to(b3) > 1e-3:
			ang = absf((m3 - a3).angle_to(b3 - m3))
		var seg := maxf((a3.distance_to(m3) + m3.distance_to(b3)) / unit, 1e-3)
		var kap := ang / seg
		var fk := clampf(pow(1.0 + kap, -1.0 / 3.0), 0.28, 1.0)
		var s := cum2[k] / tot2
		if s < 0.06:
			fk *= lerpf(0.35, 1.0, s / 0.06)
		f[k] = fk
	var mean := 0.0
	for fk2 in f:
		mean += fk2
	mean /= float(f.size())
	for k in f.size():
		f[k] /= mean
	return {"pts": pts, "f": f, "diag_px": _bbox(pts).size.length(), "len_px": tot2}


static func _bbox(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	return Rect2(mn, mx - mn)


## An ending flick from the pen position (px). {pts, f, mult}
func _tail_px(ending: String, gpts: PackedVector2Array, pen: Vector2) -> Dictionary:
	var gb := _bbox(gpts)
	var diag := gb.size.length()
	var dir := Vector2.ZERO
	var length := 0.0
	var mult := rng.randf_range(2.0, 3.2)
	match ending:
		"bolt", "beam":
			var ang := deg_to_rad(rng.randf_range(28.0, 58.0))
			var sx := -1.0 if rng.randf() < 0.5 else 1.0
			var sy := -1.0 if rng.randf() < 0.6 else 1.0
			dir = Vector2(cos(ang) * sx, sin(ang) * sy)
			length = rng.randf_range(0.45, 0.85) * diag
		"wall":
			var ang2 := deg_to_rad(clampf(_g(5.0), -12.0, 12.0))
			var sx2 := -1.0 if pen.x > gb.get_center().x else 1.0
			dir = Vector2(cos(ang2) * sx2, sin(ang2))
			length = rng.randf_range(0.85, 1.3) * maxf(gb.size.x, 0.4 * diag)
			mult = rng.randf_range(1.3, 2.2)
		"rune":
			var ang3 := deg_to_rad(90.0 + clampf(_g(7.0), -15.0, 15.0))
			dir = Vector2(cos(ang3), sin(ang3))
			length = rng.randf_range(0.45, 0.75) * maxf(gb.size.y, 0.4 * diag)
		"raise":
			var ang4 := deg_to_rad(-90.0 + clampf(_g(7.0), -15.0, 15.0))
			dir = Vector2(cos(ang4), sin(ang4))
			length = rng.randf_range(0.45, 0.75) * maxf(gb.size.y, 0.4 * diag)
		_:
			return {}
	length = maxf(length, 0.05 * SCREEN.y)
	var bow := _g(0.03) * length
	var nrm := dir.orthogonal()
	var pts := PackedVector2Array()
	var f := PackedFloat32Array()
	var steps := 24
	for k in range(1, steps + 1):
		var u := float(k) / float(steps)
		pts.append(pen + dir * length * u + nrm * bow * sin(PI * u))
		f.append(lerpf(0.5, 1.2, minf(1.0, u * 2.5)))   # accelerates into the flick
	return {"pts": pts, "f": f, "mult": mult}


## Split a glyph path at arc fractions (for dots). Returns Array of {pts, f}.
static func _split(g: Dictionary, fracs: Array) -> Array:
	var pts: PackedVector2Array = g["pts"]
	var f: PackedFloat32Array = g["f"]
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
	var total := cum[cum.size() - 1]
	var cuts: Array = []
	for fr: float in fracs:
		var k2 := 0
		while k2 < pts.size() - 1 and cum[k2] < fr * total:
			k2 += 1
		cuts.append(k2)
	var out: Array = []
	var a := 0
	for cut: int in cuts + [pts.size() - 1]:
		var sp := pts.slice(a, cut + 1)
		var sf := f.slice(a, cut + 1)
		# decelerate into a stop and out of it
		for j in sf.size():
			var ramp := minf(1.0, float(mini(j, sf.size() - 1 - j)) / 4.0)
			sf[j] *= lerpf(0.4, 1.0, ramp)
		out.append({"pts": sp, "f": sf})
		a = cut
	return out


# =====================================================================================================================
# drawing a stroke

## spec: symbols (Array) | symbol, ending, size (bbox diag / h), reverse (bool, default random), dots (int, glyph 1),
## comma_s (Array or float), charge_s, beam_s, mode, speed (h/s, glyph mean), sloppy, round, center (px), screen
func _draw(spec: Dictionary) -> Stroke:
	var syms: Array = spec.get("symbols", [spec.get("symbol", "M")])
	var ending: String = spec.get("ending", "burst")
	var mode: String = spec.get("mode", MODES[rng.randi_range(0, 2)])
	var screen: Vector2 = spec.get("screen", SCREEN)
	var hscale := screen.y / SCREEN.y
	var segs: Array = []
	var pen: Vector2 = spec.get("center", SCREEN * 0.5 + Vector2(rng.randf_range(-160, 160), rng.randf_range(-80, 120)))
	var first_start := Vector2.ZERO
	meta = {"glyph_boxes": [], "mode": mode, "glyph_diag": 0.0, "holds": []}
	var all_glyph_pts := PackedVector2Array()
	var last_gpts := PackedVector2Array()
	for gi in syms.size():
		var size_frac: float = spec.get("size", _random_size())
		var rev: bool = spec.get("reverse", rng.randf() < 0.5)
		var g := _glyph_px(String(syms[gi]), size_frac, rev, float(spec.get("sloppy", 1.0)), spec)
		var gp: PackedVector2Array = g["pts"]
		# place: glyph 1 centred near `pen`, later glyphs start where the pen is
		var off: Vector2
		if gi == 0:
			off = pen - _bbox(gp).get_center()
		else:
			off = pen - gp[0]
		for k in gp.size():
			gp[k] = (gp[k] + off) * hscale
		g["pts"] = gp
		if gi == 0:
			first_start = gp[0]
		meta["glyph_boxes"].append(_bbox(gp))
		meta["glyph_diag"] = maxf(float(meta["glyph_diag"]), _bbox(gp).size.length() / screen.y)
		all_glyph_pts.append_array(gp)
		last_gpts = gp
		var v_hs: float = spec.get("speed", 1.2 * pow(size_frac / 0.25, 0.6) * rng.randf_range(0.7, 1.4))
		var vpx := v_hs * screen.y
		var nd: int = spec.get("dots", 0) if gi == 0 else 0
		if nd > 0:
			var fr: Array = []
			for d in nd:
				fr.append((float(d) + 1.0) / (float(nd) + 1.0) + rng.randf_range(-0.08, 0.08))
			var parts := _split(g, fr)
			for pi in parts.size():
				segs.append({"type": "path", "pts": parts[pi]["pts"], "f": parts[pi]["f"], "v": vpx})
				if pi < parts.size() - 1:
					var dd: float = spec.get("dot_s", rng.randf_range(0.15, 0.27))
					segs.append({"type": "hold", "dur": dd})
					meta["holds"].append(dd)
		else:
			segs.append({"type": "path", "pts": gp, "f": g["f"], "v": vpx})
		pen = gp[gp.size() - 1] / hscale
		if gi < syms.size() - 1:
			var cs: float = spec.get("comma_s", rng.randf_range(0.45, 0.8))
			segs.append({"type": "hold", "dur": cs})
	meta["first_start"] = first_start
	var vlast: float = float(segs[segs.size() - 1].get("v", 1000.0))
	var charge: float = spec.get("charge_s", 0.0)
	if ending != "burst":
		if charge > 0.0:
			segs.append({"type": "hold", "dur": charge})
		elif rng.randf() < 0.4:
			segs.append({"type": "hold", "dur": rng.randf_range(0.02, 0.07)})   # a hesitation, far below a dot
		var tl := _tail_px("bolt" if ending == "beam" else ending, last_gpts, pen * hscale)
		segs.append({"type": "path", "pts": tl["pts"], "f": tl["f"], "v": vlast * float(tl["mult"])})
		meta["tail_end"] = (tl["pts"] as PackedVector2Array)[(tl["pts"] as PackedVector2Array).size() - 1]
		if ending == "beam":
			segs.append({"type": "hold", "dur": float(spec.get("beam_s", rng.randf_range(0.5, 0.9)))})
	elif charge > 0.0:
		segs.append({"type": "hold", "dur": charge})
	meta["all_glyph_pts"] = all_glyph_pts
	return _sample(segs, mode, first_start, screen, float(spec.get("hold_jitter", 0.1)))


func _random_size() -> float:
	var r := rng.randf()
	if r < 0.25:
		return rng.randf_range(0.08, 0.14)
	if r < 0.75:
		return rng.randf_range(0.16, 0.34)
	return rng.randf_range(0.37, 0.6)


func _sample(segs: Array, mode: String, start: Vector2, screen: Vector2, hold_jitter: float = 0.1) -> Stroke:
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.85)
	var hz := 144.0 if mode == "frame144" else 60.0
	var motion := mode == "motion60"
	var t := 0.0
	var trem := Vector2.ZERO
	var trem_px := rng.randf_range(0.2, 0.6) * screen.y / SCREEN.y
	var last := Vector2(INF, INF)
	var pen := start
	var moving_time := 0.0
	var moving_len := 0.0
	# the press, and a short lead before the hand moves
	st.add(start.round(), 0.0)
	last = start.round()
	var lead := rng.randf_range(0.0, 0.1)
	while t + 1.0 / hz < lead:
		t += 1.0 / hz
		if not motion:
			st.add(start.round(), t)
	for seg: Dictionary in segs:
		if seg["type"] == "hold":
			var end: float = t + float(seg["dur"])
			while true:
				var dt := (1.0 / hz) * (1.0 + clampf(_g(0.1), -0.25, 0.25))
				if t + dt >= end:
					break
				t += dt
				var jig := Vector2(rng.randi_range(-1, 1), 0) if rng.randf() < hold_jitter else Vector2.ZERO
				if not motion:
					st.add((pen + jig).round(), t)
				elif jig != Vector2.ZERO:
					st.add((pen + jig).round(), t)
			t = end
			continue
		var pts: PackedVector2Array = seg["pts"]
		var f: PackedFloat32Array = seg["f"]
		var v: float = seg["v"]
		var cum := PackedFloat32Array([0.0])
		for k in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		var total := cum[cum.size() - 1]
		var s := 0.0
		var j := 0
		var wander_ph := rng.randf_range(0.0, TAU)
		while s < total:
			var dt2 := (1.0 / hz) * (1.0 + clampf(_g(0.1), -0.25, 0.25))
			while j < pts.size() - 2 and cum[j + 1] < s:
				j += 1
			var fk: float = f[j] * (1.0 + 0.15 * sin(wander_ph + 6.0 * t))
			var ds := v * maxf(fk, 0.15) * dt2
			s = minf(s + ds, total)
			t += dt2
			moving_time += dt2
			moving_len += ds
			while j < pts.size() - 2 and cum[j + 1] < s:
				j += 1
			var u := clampf((s - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-6), 0.0, 1.0)
			pen = pts[j].lerp(pts[j + 1], u)
			trem = trem * 0.6 + Vector2(_g(trem_px), _g(trem_px))
			var q := (pen + trem).round()
			if motion and q == last:
				continue
			st.add(q, t)
			last = q
	st.released_at = t + rng.randf_range(0.0, 0.03)
	meta["true_speed_hs"] = (moving_len / maxf(moving_time, 1e-6)) / screen.y
	return st


static func _sym(res: RecognitionResult) -> String:
	return res.glyphs[0].symbol if not res.glyphs.is_empty() else "(none)"


static func _top(d: Dictionary, k: int = 3) -> String:
	var items: Array = []
	for key: String in d.keys():
		items.append([int(d[key]), key])
	items.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
	var parts: PackedStringArray = []
	for i in mini(k, items.size()):
		parts.append("%s x%d" % [items[i][1], items[i][0]])
	return ("<- " + ", ".join(parts)) if not parts.is_empty() else ""


static func _bad(x: float) -> bool:
	return is_nan(x) or is_inf(x)


## Every float the result carries is finite.
static func _finite(res: RecognitionResult) -> bool:
	for x in [res.ending_confidence, res.size_ratio, res.speed, res.charge_s, res.beam_hold_s, res.duration_s, res.accuracy,
			res.tremor, res.ending_direction.x, res.ending_direction.y]:
		if _bad(float(x)):
			return false
	for g in res.glyphs:
		if _bad(g.confidence) or _bad(g.runner_up_confidence) or _bad(g.bbox.position.x) or _bad(g.bbox.size.x):
			return false
	return true


# =====================================================================================================================
# (1) symbols, top-1

func test_a_mvp_symbols_top1() -> void:
	rng.seed = 7001
	var r := _rec()
	var target := Tuning.f("quality.recognition_target")
	report("(1) MVP symbols, top-1, independent hand, 100 drawings each (random MVP ending, size class, direction, input layer):")
	var clean := 0
	var n_ok := 0
	var wrong_clean := 0
	var wrong_perfect := 0
	var n_wrong := 0
	for sym: String in MVP:
		var ok := 0
		var ok_matcher := 0
		var conf: Dictionary = {}
		var by_end: Dictionary = {}
		for i in 100:
			var e: String = MVP_ENDINGS[i % 5]
			var st := _draw({"symbol": sym, "ending": e})
			# the bare matcher on the glyph exactly as drawn (no ending, no cut search): isolates the $Q templates
			var mres: Dictionary = r.q.recognize(meta["all_glyph_pts"], {"labels": LAUNCH})
			if String(mres["label"]) == sym:
				ok_matcher += 1
			var res := r.recognize(st)
			var got := _sym(res)
			if got == sym:
				ok += 1
				n_ok += 1
				if res.quality == RecognitionResult.Quality.CLEAN:
					clean += 1
			else:
				n_wrong += 1
				if res.quality == RecognitionResult.Quality.CLEAN:
					wrong_clean += 1
				if res.perfect:
					wrong_perfect += 1
				conf[got] = int(conf.get(got, 0)) + 1
				by_end[e] = int(by_end.get(e, 0)) + 1
		at_least(float(ok) / 100.0, target, "%s top-1 (doc build step 3: 95%%)" % sym)
		report("    %-9s %5.1f%%  (bare $Q on the true glyph %5.1f%%)  %s   misses by ending: %s" % [sym, float(ok), float(ok_matcher), _top(conf), str(by_end)])
	report("    of the correctly read drawings, CLEAN: %.1f%%" % (100.0 * clean / maxi(1, n_ok)))
	report("    of the MISREAD drawings (%d): read CLEAN (a confident wrong spell) %.1f%%, Perfect cast %.1f%%" % [n_wrong, 100.0 * wrong_clean / maxi(1, n_wrong), 100.0 * wrong_perfect / maxi(1, n_wrong)])


func test_a2_noise_sensitivity() -> void:
	# how the MVP rate depends on this hand's noise level (sloppy 1.0 = the level used everywhere else)
	var r := _rec()
	for sl: float in [0.5, 0.75, 1.0]:
		rng.seed = 7101
		var parts: PackedStringArray = []
		var tot := 0
		for sym: String in MVP:
			var ok := 0
			for i in 60:
				if _sym(r.recognize(_draw({"symbol": sym, "ending": "burst", "sloppy": sl}))) == sym:
					ok += 1
			tot += ok
			parts.append("%s %.0f%%" % [sym, 100.0 * ok / 60.0])
		report("(1b) noise x%.2f, glyph only, 60 each: %s; mean %.1f%%" % [sl, ", ".join(parts), 100.0 * tot / 360.0])


func test_b_launch_symbols_top1_glyph_only() -> void:
	rng.seed = 7002
	var r := _rec()
	report("(2) all %d launch symbols, top-1, glyph only (burst), 60 drawings each:" % LAUNCH.size())
	var tot := 0
	for sym: String in LAUNCH:
		var ok := 0
		var conf: Dictionary = {}
		for i in 60:
			var res := r.recognize(_draw({"symbol": sym, "ending": "burst"}))
			var got := _sym(res)
			if got == sym:
				ok += 1
			else:
				conf[got] = int(conf.get(got, 0)) + 1
		tot += ok
		report("    %-9s %5.1f%%  %s" % [sym, 100.0 * ok / 60.0, _top(conf)])
	report("    all %d: %.1f%%" % [LAUNCH.size(), 100.0 * tot / (60.0 * LAUNCH.size())])


func test_c_pair_gaps_independent() -> void:
	# doc "בדיקת חורים / קלט וזיהוי": every pair of symbols needs a $Q score gap >= 0.15 over 100 drawings.
	rng.seed = 7003
	var r := _rec()
	var gap_min := Tuning.f("quality.symbol_pair_gap")
	var nd := 40
	var sum: Dictionary = {}
	for a: String in LAUNCH:
		for i in nd:
			var g := _glyph_px(a, rng.randf_range(0.15, 0.35), rng.randf() < 0.5)
			var cloud := QPointRecognizer.make_cloud(g["pts"])
			var sc: Dictionary = r.q.recognize_cloud(cloud, {"labels": LAUNCH, "exhaustive": true})["scores"]
			for b: String in LAUNCH:
				if b != a:
					sum[a + ">" + b] = float(sum.get(a + ">" + b, 0.0)) + float(sc.get(a, 0.0)) - float(sc.get(b, 0.0))
	var pairs: Array = []
	for ia in LAUNCH.size():
		for ib in range(ia + 1, LAUNCH.size()):
			var a2: String = LAUNCH[ia]
			var b2: String = LAUNCH[ib]
			pairs.append([minf(float(sum[a2 + ">" + b2]), float(sum[b2 + ">" + a2])) / nd, a2, b2])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var below: Array = []
	for p: Array in pairs:
		if float(p[0]) < gap_min:
			below.append("%s/%s %.3f" % [p[1], p[2], p[0]])
			if MVP.has(p[1]) and MVP.has(p[2]):
				check(false, "MVP pair %s/%s gap %.3f < %.2f" % [p[1], p[2], p[0], gap_min])
	report("(3) pair score gaps on the independent hand (%d glyphs each, worse direction): %d of %d below %.2f: %s" % [nd, below.size(), pairs.size(), gap_min, ", ".join(below)])
	var line: PackedStringArray = []
	for k in 10:
		line.append("%s/%s %.3f" % [pairs[k][1], pairs[k][2], pairs[k][0]])
	report("    closest 10: " + ", ".join(line))


# =====================================================================================================================
# (4) endings

func test_d_endings() -> void:
	rng.seed = 7004
	var r := _rec()
	report("(4) endings on the independent hand, %d MVP symbols x 20 each:" % MVP.size())
	for e: String in MVP_ENDINGS + ["raise"]:
		var ok := 0
		var sym_ok := 0
		var conf: Dictionary = {}
		var by_sym: Dictionary = {}
		for sym: String in MVP:
			for i in 20:
				var res := r.recognize(_draw({"symbol": sym, "ending": e}))
				if res.ending == e:
					ok += 1
				else:
					conf[res.ending] = int(conf.get(res.ending, 0)) + 1
					by_sym[sym] = int(by_sym.get(sym, 0)) + 1
				if _sym(res) == sym:
					sym_ok += 1
		var rate := ok / 120.0
		if e != "raise":
			at_least(rate, 0.9, "ending %s (builder's own 90%% bar)" % e)
		report("    %-6s %5.1f%% (symbol %5.1f%%)  %s  misses by symbol: %s" % [e, 100.0 * rate, 100.0 * sym_ok / 120.0, _top(conf), str(by_sym)])


# =====================================================================================================================
# (5) dots, commas, charge, beam hold

func test_e_dots_commas_charge() -> void:
	rng.seed = 7005
	var r := _rec()
	for nd in [1, 2]:
		var ok := 0
		var sym_ok := 0
		var got_hist: Dictionary = {}
		for i in 60:
			var sym: String = MVP[i % MVP.size()]
			var e: String = ["burst", "bolt", "wall"][i % 3]
			var res := r.recognize(_draw({"symbol": sym, "ending": e, "dots": nd}))
			var dg := res.glyphs[0].dots if not res.glyphs.is_empty() else -1
			got_hist[dg] = int(got_hist.get(dg, 0)) + 1
			if dg == nd:
				ok += 1
			if _sym(res) == sym and res.glyphs.size() == 1:
				sym_ok += 1
		report("(5) %d dot(s) (stops 0.15-0.27 s): dots read right %.0f%%, symbol (one glyph) %.0f%%; dots read: %s" % [nd, 100.0 * ok / 60.0, 100.0 * sym_ok / 60.0, str(got_hist)])
		at_least(ok / 60.0, 0.9, "%d dots" % nd)
	# commas: two glyphs in order + ending
	var cok := 0
	var cfail: Array = []
	for i in 60:
		var a: String = MVP[i % MVP.size()]
		var b: String = MVP[(i * 5 + 1) % MVP.size()]
		if a == b:
			b = MVP[(i + 2) % MVP.size()]
		var e2: String = ["burst", "bolt", "wall", "rune"][i % 4]
		var res2 := r.recognize(_draw({"symbols": [a, b], "ending": e2, "size": rng.randf_range(0.17, 0.3)}))
		var got: Array = []
		for g in res2.glyphs:
			got.append(g.symbol)
		if got == [a, b] and res2.ending == e2:
			cok += 1
		elif cfail.size() < 6:
			cfail.append("%s,%s+%s -> %s+%s" % [a, b, e2, ",".join(PackedStringArray(got)), res2.ending])
	report("(5) comma (stop 0.45-0.8 s), 2 glyphs in order + ending: %.0f%%; e.g. %s" % [100.0 * cok / 60.0, "; ".join(PackedStringArray(cfail))])
	at_least(cok / 60.0, 0.85, "comma chains")
	# charge before bolt / wall
	for e3: String in ["bolt", "wall", "burst"]:
		var hok := 0
		var errs: Array = []
		for i in 40:
			var hold := rng.randf_range(0.5, 1.0)
			var res3 := r.recognize(_draw({"symbol": MVP[i % MVP.size()], "ending": e3, "charge_s": hold}))
			var expect := minf(hold, Tuning.f("casting.full_charge_s"))
			if res3.ending == e3 and absf(res3.charge_s - expect) <= 0.15:
				hok += 1
			elif errs.size() < 6:
				errs.append("%s: read %s, charge %.2f for %.2f" % [meta["mode"], res3.ending, res3.charge_s, expect])
		report("(5) charge 0.5-1.0 s + %s: ending and charge within 0.15 s %.0f%%  misses e.g. %s" % [e3, 100.0 * hok / 40.0, "; ".join(PackedStringArray(errs))])
	# beam hold
	var bok := 0
	var bmiss: Dictionary = {}
	for i in 40:
		var bh := rng.randf_range(0.5, 1.0)
		var res4 := r.recognize(_draw({"symbol": MVP[i % MVP.size()], "ending": "beam", "beam_s": bh}))
		if res4.ending == "beam" and absf(res4.beam_hold_s - bh) <= 0.15:
			bok += 1
		else:
			var key := "%s read %s" % [meta["mode"], res4.ending]
			bmiss[key] = int(bmiss.get(key, 0)) + 1
	report("(5) beam hold 0.5-1.0 s: beam and hold within 0.15 s %.0f%%; misses by input layer: %s" % [100.0 * bok / 40.0, str(bmiss)])


# =====================================================================================================================
# (6) size, speed

func test_f_size_and_speed() -> void:
	rng.seed = 7006
	var r := _rec()
	var ok_glyph := 0
	var ok_whole := 0
	var n := 0
	var sp_err: Array = []
	for i in 90:
		var sz: float = [rng.randf_range(0.07, 0.13), rng.randf_range(0.18, 0.31), rng.randf_range(0.4, 0.6)][i % 3]
		var e: String = ["burst", "bolt", "wall"][i % 3]
		var st := _draw({"symbol": MVP[i % MVP.size()], "ending": e, "size": sz})
		var res := r.recognize(st)
		var gd: float = meta["glyph_diag"]
		var want := 0 if gd < 0.15 else (1 if gd <= 0.35 else 2)
		var whole := _bbox(st.points).size.length() / st.screen_size.y
		var want_whole := 0 if whole < 0.15 else (1 if whole <= 0.35 else 2)
		n += 1
		if res.size_class == want:
			ok_glyph += 1
		if res.size_class == want_whole:
			ok_whole += 1
		sp_err.append(res.speed / float(meta["true_speed_hs"]))
	sp_err.sort()
	report("(6) size class vs the drawn glyph's bbox diagonal: %.0f%%; vs the whole stroke's bbox (contract wording): %.0f%%" % [100.0 * ok_glyph / n, 100.0 * ok_whole / n])
	report("(6) speed: reported / true moving speed: median %.2f, 10%% %.2f, 90%% %.2f" % [sp_err[sp_err.size() / 2], sp_err[sp_err.size() / 10], sp_err[sp_err.size() * 9 / 10]])
	at_least(float(ok_glyph) / n, 0.9, "size class vs glyph bbox")


# =====================================================================================================================
# (7) adversarial shapes

func test_g_adversarial_shapes() -> void:
	rng.seed = 7007
	var r := _rec()
	var cases := [
		["M with heavily rounded corners (r=0.25)", "M", {"round": 0.25}],
		["square with rounded corners (r=0.2)", "square", {"round": 0.2}],
		["square with rounded corners (r=0.3)", "square", {"round": 0.3}],
		["triangle with rounded corners (r=0.2)", "triangle", {"round": 0.2}],
		["sloppy x2 M", "M", {"sloppy": 2.0}],
		["sloppy x2 wave", "wave", {"sloppy": 2.0}],
		["sloppy x2 square", "square", {"sloppy": 2.0}],
		["sloppy x2 spiral", "spiral", {"sloppy": 2.0}],
		["sloppy x2 triangle", "triangle", {"sloppy": 2.0}],
		["sloppy x2 C", "C", {"sloppy": 2.0}],
	]
	for cs: Array in cases:
		var spec: Dictionary = (cs[2] as Dictionary).duplicate()
		spec["symbol"] = cs[1]
		spec["ending"] = "burst"
		var ok := 0
		var conf: Dictionary = {}
		var qual: Dictionary = {}
		for i in 30:
			var res := r.recognize(_draw(spec))
			if _sym(res) == cs[1]:
				ok += 1
			else:
				conf[_sym(res)] = int(conf.get(_sym(res), 0)) + 1
			qual[res.quality] = int(qual.get(res.quality, 0)) + 1
		report("(7) %-40s read as %-8s %3.0f%%  %s  quality hist %s" % [cs[0], cs[1], 100.0 * ok / 30.0, _top(conf), str(qual)])
	# a short spiral (1.2 turns) - between a spiral and a C / eye
	var sk_res: Dictionary = {}
	for i in 30:
		var g := _glyph_px("spiral", 0.25, false)
		var pts: PackedVector2Array = g["pts"]
		var part := pts.slice(int(pts.size() * 0.45))
		var st := _stroke_from_pts(part, 1.2)
		var res2 := r.recognize(st)
		sk_res[_sym(res2)] = int(sk_res.get(_sym(res2), 0)) + 1
	report("(7) the outer 55%% of a spiral (about 1.3 turns): %s" % str(sk_res))
	# a closed circle: no symbol is a circle; what does it read, and how sure?
	var circ: Dictionary = {}
	var cmax := 0.0
	var c_clean := 0
	var c_perf := 0
	for i in 30:
		var pts2 := PackedVector2Array()
		var rr := 120.0
		var a0 := rng.randf_range(0, TAU)
		for k in 61:
			var a := a0 + TAU * 1.05 * float(k) / 60.0
			pts2.append(Vector2(800, 450) + Vector2(cos(a), sin(a)) * rr * (1.0 + _g(0.02)))
		var res3 := r.recognize(_stroke_from_pts(pts2, 0.8))
		circ[_sym(res3)] = int(circ.get(_sym(res3), 0)) + 1
		cmax = maxf(cmax, res3.glyphs[0].confidence)
		if res3.quality == RecognitionResult.Quality.CLEAN:
			c_clean += 1
		if res3.perfect:
			c_perf += 1
	report("(7) a plain circle (no symbol is a circle): read as %s, best confidence %.2f; CLEAN %d/30, Perfect cast %d/30" % [str(circ), cmax, c_clean, c_perf])


func _stroke_from_pts(pts: PackedVector2Array, dur: float, screen: Vector2 = SCREEN) -> Stroke:
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.85)
	var n := pts.size()
	for k in n:
		st.add(pts[k], dur * float(k) / float(maxi(1, n - 1)))
	st.released_at = dur + 0.01
	return st


func test_h_extreme_sizes() -> void:
	rng.seed = 7008
	var r := _rec()
	for sz: float in [0.04, 0.06, 0.8, 0.95]:
		var ok := 0
		var conf: Dictionary = {}
		var echo := 0
		var bad := 0
		for i in 36:
			var sym: String = MVP[i % MVP.size()]
			var res := r.recognize(_draw({"symbol": sym, "ending": "burst", "size": sz, "center": SCREEN * 0.5}))
			if res.echo:
				echo += 1
			if not _finite(res):
				bad += 1
			if _sym(res) == sym:
				ok += 1
			else:
				conf[sym + "->" + _sym(res)] = int(conf.get(sym + "->" + _sym(res), 0)) + 1
		report("(8) glyph diagonal %.2f x screen height: symbol %3.0f%%, echo %d, non-finite %d  %s" % [sz, 100.0 * ok / 36.0, echo, bad, _top(conf, 4)])
		check(bad == 0, "finite output at size %.2f" % sz)


# =====================================================================================================================
# (9) degenerate input

func test_i_degenerate_inputs() -> void:
	rng.seed = 7009
	var r := _rec()
	var cases: Dictionary = {}
	cases["0 points"] = Stroke.new()
	var s1 := Stroke.new()
	s1.add(Vector2(800, 450), 0.0)
	s1.released_at = 0.2
	cases["1 point"] = s1
	var s2 := Stroke.new()
	s2.add(Vector2(800, 450), 0.0)
	s2.add(Vector2(800, 450), 0.0)
	cases["2 identical points, same time"] = s2
	var s3 := Stroke.new()
	s3.add(Vector2(700, 400), 0.0)
	s3.add(Vector2(800, 500), 0.1)
	s3.add(Vector2(900, 400), 0.2)
	s3.released_at = 0.2
	cases["3 points (a V)"] = s3
	var s3b := Stroke.new()
	s3b.add(Vector2(700, 400), 0.0)
	s3b.add(Vector2(800, 500), 0.0)
	s3b.add(Vector2(900, 400), 0.0)
	cases["3 points, all at t=0, no release"] = s3b
	var s4 := _draw({"symbol": "M", "ending": "bolt", "mode": "frame60"})
	var s4z := Stroke.new()
	for k in s4.size():
		s4z.add(s4.points[k], 0.0)
	s4z.released_at = 0.0
	cases["a full M, every timestamp 0"] = s4z
	var s5 := Stroke.new()
	for k in 200:
		s5.add(Vector2(800, 450), float(k) / 60.0)
	s5.released_at = 200.0 / 60.0
	cases["zero length, 3.3 s"] = s5
	var s6 := Stroke.new()
	s6.add(Vector2(800, 450), 0.0)
	s6.add(Vector2(1200, 450), 0.0)
	s6.add(Vector2(800, 450), 0.0)
	s6.released_at = -1.0
	cases["a jump there and back at t=0, released_at -1"] = s6
	var s7 := Stroke.new()
	s7.screen_size = Vector2(0, 0)
	s7.add(Vector2(10, 10), 0.0)
	s7.add(Vector2(60, 60), 0.1)
	s7.add(Vector2(110, 10), 0.2)
	s7.released_at = 0.3
	cases["screen_size 0x0"] = s7
	for key: String in cases.keys():
		var st: Stroke = cases[key]
		var res := r.recognize(st)
		var fin := _finite(res)
		var syms: Array = []
		for g in res.glyphs:
			syms.append("%s %.2f" % [g.symbol, g.confidence])
		var res_net := r.recognize(st, {"full_resolution": true})
		report("(9) %-45s -> echo %s, glyphs %s, ending %s, size %.3f, speed %.3f, quality %d, finite %s (full-res finite %s)" % [
			key, str(res.echo), str(syms), res.ending, res.size_ratio, res.speed, res.quality, str(fin), str(_finite(res_net))])
		check(fin and _finite(res_net), "non-finite output for '%s'" % key)
	# identical timestamps in pairs (two input events in one frame) must not change the reading
	var same := 0
	var same_drop := 0
	for i in 40:
		var st2 := _draw({"symbol": MVP[i % MVP.size()], "ending": MVP_ENDINGS[i % 5], "mode": "frame144"})
		var dup := Stroke.new()
		dup.screen_size = st2.screen_size
		dup.crosshair = st2.crosshair
		dup.caster_screen = st2.caster_screen
		for k in st2.size():
			dup.add(st2.points[k], st2.times[k - (k % 2)])   # every odd sample shares the previous timestamp
		dup.released_at = st2.released_at
		var a := r.recognize(st2)
		var b := r.recognize(dup)
		if _sym(a) == _sym(b) and a.ending == b.ending and _finite(b):
			same += 1
		var drop := Stroke.new()
		drop.screen_size = st2.screen_size
		drop.crosshair = st2.crosshair
		drop.caster_screen = st2.caster_screen
		for k in st2.size():
			if k % 2 == 0 or k == st2.size() - 1:
				drop.add(st2.points[k], st2.times[k])
		drop.released_at = st2.released_at
		var c := r.recognize(drop)
		if _sym(a) == _sym(c) and a.ending == c.ending:
			same_drop += 1
	report("(9) pairs of samples with identical timestamps: same symbol + ending in %d of 40; control: every other sample dropped instead: %d of 40" % [same, same_drop])
	at_least(same / 40.0, 0.9, "identical timestamps")


func test_j_long_strokes() -> void:
	rng.seed = 7010
	var r := _rec()
	# a slow, careful drawer: one glyph over 3, 6, 10 seconds (accessibility mode exists for them)
	for secs: float in [3.0, 6.0, 10.0]:
		var ok := 0
		var ok_full := 0
		var ok_end := 0
		var ng: Dictionary = {}
		for i in 24:
			var sym: String = MVP[i % MVP.size()]
			var g := _glyph_px(sym, 0.3, rng.randf() < 0.5)
			var gp: PackedVector2Array = g["pts"]
			var len_px: float = g["len_px"]
			var e: String = ["burst", "bolt"][i % 2]
			var st := _draw({"symbol": sym, "ending": e, "size": 0.3, "speed": (len_px / 900.0) / secs * 1.0, "mode": "frame60"})
			var res := r.recognize(st, {"accessibility": true})
			var res_f := r.recognize(st, {"accessibility": true, "full_resolution": true})
			if _sym(res) == sym:
				ok += 1
			if _sym(res_f) == sym:
				ok_full += 1
			if res.ending == e:
				ok_end += 1
			ng[res.glyphs.size()] = int(ng.get(res.glyphs.size(), 0)) + 1
		report("(10) one glyph drawn slowly over ~%.0f s: symbol %3.0f%% (net form, default), %3.0f%% (every sample); ending %3.0f%%; glyphs found (net form) %s" % [secs, 100.0 * ok / 24.0, 100.0 * ok_full / 24.0, 100.0 * ok_end / 24.0, str(ng)])
	# dots in a slow stroke: the 64-point network form spaces samples further apart than a dot lasts
	for secs2: float in [1.5, 3.0, 5.0]:
		var dok := 0
		var dok_f := 0
		for i in 24:
			var sym2: String = MVP[i % MVP.size()]
			var g2 := _glyph_px(sym2, 0.3, false)
			var spd: float = (float(g2["len_px"]) / 900.0) / secs2
			var st2 := _draw({"symbol": sym2, "ending": "burst", "size": 0.3, "dots": 1, "dot_s": 0.22, "speed": spd, "mode": "frame60"})
			if r.recognize(st2).glyphs[0].dots == 1:
				dok += 1
			if r.recognize(st2, {"full_resolution": true}).glyphs[0].dots == 1:
				dok_f += 1
		report("(10) one dot of 0.22 s in a glyph drawn over ~%.1f s: dots=1 in %3.0f%% (net form), %3.0f%% (every sample)" % [secs2, 100.0 * dok / 24.0, 100.0 * dok_f / 24.0])
	# commas in a slow chain
	var cok := 0
	var cok_f := 0
	for i in 24:
		var a: String = MVP[i % MVP.size()]
		var b: String = MVP[(i + 1) % MVP.size()]
		var st3 := _draw({"symbols": [a, b], "ending": "bolt", "size": 0.25, "speed": 0.35, "comma_s": 0.5, "mode": "frame60"})
		var g3: Array = []
		for gg in r.recognize(st3).glyphs:
			g3.append(gg.symbol)
		if g3 == [a, b]:
			cok += 1
		var g4: Array = []
		for gg in r.recognize(st3, {"full_resolution": true}).glyphs:
			g4.append(gg.symbol)
		if g4 == [a, b]:
			cok_f += 1
	report("(10) slow two-glyph chain (0.35 h/s, comma 0.5 s): both glyphs in order %3.0f%% (net form), %3.0f%% (every sample)" % [100.0 * cok / 24.0, 100.0 * cok_f / 24.0])


# =====================================================================================================================
# (11) network round trip, odd screens

func test_k_net_round_trip_odd_screens() -> void:
	rng.seed = 7011
	var r := _rec()
	var screens := [Vector2(1366, 768), Vector2(800, 600), Vector2(3440, 1440), Vector2(720, 1280), Vector2(320, 240), Vector2(2560, 1080)]
	for sc: Vector2 in screens:
		var same := 0
		var worst := 0.0
		var ok_sym := 0
		var diffs: Array = []
		for i in 30:
			var sym: String = MVP[i % MVP.size()]
			var e: String = MVP_ENDINGS[i % 5]
			var st := _draw({"symbol": sym, "ending": e, "screen": sc, "size": rng.randf_range(0.17, 0.32)})
			var a := r.recognize(st)
			# the server rebuilds the stroke at ITS OWN height (900 by default) and reads it again
			var b := r.recognize(Stroke.from_net(st.to_net(), 900.0))
			var syma: Array = []
			var symb: Array = []
			for g in a.glyphs:
				syma.append(g.symbol)
			for g in b.glyphs:
				symb.append(g.symbol)
			var dc := absf(a.glyphs[0].confidence - b.glyphs[0].confidence) if not a.glyphs.is_empty() and not b.glyphs.is_empty() else 1.0
			worst = maxf(worst, dc)
			if syma == symb and a.ending == b.ending and a.size_class == b.size_class and a.arc == b.arc and absf(a.charge_s - b.charge_s) < 0.05 and dc < 0.03:
				same += 1
			elif diffs.size() < 3:
				diffs.append("%s/%s size %d/%d arc %s/%s conf %.2f/%.2f" % [str(syma), str(symb), a.size_class, b.size_class, str(a.arc), str(b.arc),
					a.glyphs[0].confidence if not a.glyphs.is_empty() else -1.0, b.glyphs[0].confidence if not b.glyphs.is_empty() else -1.0])
			if _sym(a) == sym:
				ok_sym += 1
		report("(11) screen %dx%d: client vs server(from_net at 900) agree %d/30, worst conf change %.3f, symbol right %d/30 %s" % [int(sc.x), int(sc.y), same, worst, ok_sym, "; ".join(PackedStringArray(diffs))])
		check(same >= 29, "net round trip agreement on %dx%d" % [int(sc.x), int(sc.y)])
	# payload size: doc "כ-64 נקודות דחוסות, כ-200 בייט להטלה"
	var st2 := _draw({"symbol": "spiral", "ending": "beam", "mode": "frame144"})
	var bytes := var_to_bytes(st2.to_net()).size()
	report("(11) to_net of a 144 Hz spiral+beam stroke: var_to_bytes %d bytes (doc: about 200)" % bytes)


# =====================================================================================================================
# (12) echo

func test_l_echo() -> void:
	rng.seed = 7012
	var r := _rec()
	var rows: Array = []
	for move: float in [0.0, 0.02, 0.028, 0.035, 0.06]:
		for dur: float in [0.1, 2.0, 6.0]:
			var st := Stroke.new()
			var n := int(dur * 60.0)
			var offs := PackedVector2Array()
			for k in n + 1:
				var t := float(k) / 60.0
				offs.append(Vector2(sin(t * 7.0 + 0.3), cos(t * 5.0)))
			var far := 0.0
			for o in offs:
				far = maxf(far, o.distance_to(offs[0]))
			for k in n + 1:
				# the farthest sample is exactly `move` x the height from the press point
				st.add(Vector2(800, 450) + (offs[k] - offs[0]) / maxf(far, 1e-6) * move * 900.0, float(k) / 60.0)
			st.released_at = dur
			var res := r.recognize(st)
			rows.append("%.3f/%.1fs->%s" % [move, dur, "echo" if res.echo else _sym(res)])
			if move < 0.03:
				check(res.echo, "move %.3f over %.1f s should be an echo" % [move, dur])
			else:
				check(not res.echo, "move %.3f over %.1f s should not be an echo" % [move, dur])
	report("(12) echo (doc: moved < 3%% of the height, no time limit): " + ", ".join(PackedStringArray(rows)))


# =====================================================================================================================
# (13) time per reading (doc "איך מזהים סמל": runs in GDScript in under a millisecond)

func test_m_timing() -> void:
	rng.seed = 7013
	var r := _rec()
	var strokes: Array = []
	for i in 160:
		strokes.append(_draw({"symbol": LAUNCH[i % LAUNCH.size()], "ending": MVP_ENDINGS[i % 5]}))
	for k in 10:
		r.recognize(strokes[k])
	var ms: Array = []
	for st: Stroke in strokes:
		var t0 := Time.get_ticks_usec()
		r.recognize(st)
		ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	ms.sort()
	var mean := 0.0
	for x: float in ms:
		mean += x
	mean /= ms.size()
	var lt := Time.get_ticks_usec()
	for st2: Stroke in strokes:
		r.live(st2)
	var live_ms := float(Time.get_ticks_usec() - lt) / 1000.0 / strokes.size()
	report("(13) recognize() on 160 independent strokes: mean %.2f ms, median %.2f, p95 %.2f, max %.2f; live() %.2f ms (doc: < 1 ms)" % [
		mean, ms[ms.size() / 2], ms[int(ms.size() * 0.95)], ms[ms.size() - 1], live_ms])
	at_most(mean, 1.0, "mean ms per recognize vs the doc's 1 ms")


# =====================================================================================================================
# (15) a still hand is never perfectly still: one 1-px twitch during the final hold

func test_n_one_pixel_twitch_in_the_final_hold() -> void:
	rng.seed = 7015
	var r := _rec()
	for e: String in ["beam", "burst"]:
		for before: float in [0.06, 0.12, 0.25]:
			var same := 0
			var n := 0
			var changed: Dictionary = {}
			var by_mode: Dictionary = {}
			for i in 36:
				var sym: String = MVP[i % MVP.size()]
				var mode: String = ["frame60", "motion60", "frame144"][i % 3]
				var spec := {"symbol": sym, "ending": e, "mode": mode, "hold_jitter": 0.0, "size": 0.25}
				if e == "beam":
					spec["beam_s"] = 0.8
				else:
					spec["charge_s"] = 0.8
				var st := _draw(spec)
				var a := r.recognize(st)
				if a.ending != e:
					continue   # only strokes read right without the twitch
				n += 1
				var last := st.points[st.size() - 1]
				var t_tw := st.released_at - before
				var tw := Stroke.new()
				tw.screen_size = st.screen_size
				tw.crosshair = st.crosshair
				tw.caster_screen = st.caster_screen
				if mode == "motion60":
					# motion-only input: the twitch is two events (1 px there, and back) inside the silent hold
					for k in st.size():
						tw.add(st.points[k], st.times[k])
					tw.add(last + Vector2(1, 0), t_tw)
					tw.add(last, t_tw + 1.0 / 60.0)
				else:
					# every-frame input: the samples of one frame-pair (~1/60 s) read 1 px off
					for k in st.size():
						var p := st.points[k]
						if st.times[k] >= t_tw and st.times[k] < t_tw + 1.0 / 60.0 and p == last:
							p = last + Vector2(1, 0)
						tw.add(p, st.times[k])
				tw.released_at = st.released_at
				var b := r.recognize(tw)
				if b.ending == a.ending and absf(b.charge_s - a.charge_s) < 0.1 and absf(b.beam_hold_s - a.beam_hold_s) < 0.1:
					same += 1
				else:
					by_mode[mode] = int(by_mode.get(mode, 0)) + 1
					if changed.size() < 3:
						changed["%s %s: %s ch %.2f bh %.2f -> %s ch %.2f bh %.2f" % [mode, sym, a.ending, a.charge_s, a.beam_hold_s, b.ending, b.charge_s, b.beam_hold_s]] = 1
			report("(15) %-5s, 0.8 s final hold, one 1-px twitch %.2f s before the release: unchanged %d of %d; changed by input layer %s; e.g. %s" % [e, before, same, n, str(by_mode), "; ".join(PackedStringArray(changed.keys()))])
			at_least(float(same) / maxf(1.0, n), 0.95, "%s survives a 1-px twitch %.2f s before release" % [e, before])


# =====================================================================================================================
# (14) calibration templates are shared by every Recognizer (run last: it changes the shared bank for this process)

func test_z_calibration_templates_are_global() -> void:
	rng.seed = 7014
	var r1 := Recognizer.new()
	var probe: Array = []
	for i in 20:
		probe.append(_draw({"symbol": "spiral", "ending": "burst", "size": 0.25}))
	var before := 0
	for st: Stroke in probe:
		if _sym(r1.recognize(st)) == "spiral":
			before += 1
	# player A calibrates "C" with three drawings that are really spirals (a careless calibration)
	for i in 5:
		var g := _glyph_px("spiral", 0.25, rng.randf() < 0.5)
		GlyphBank.add_player_template("C", g["pts"])
	var r2 := Recognizer.new()   # player B's recognizer, created afterwards
	var after := 0
	for st: Stroke in probe:
		if _sym(r2.recognize(st)) == "spiral":
			after += 1
	report("(14) player A adds 5 calibration templates for C; player B's NEW Recognizer reads B's spirals as spiral: before %d/20, after %d/20" % [before, after])
	check(after == before, "a calibration template of one player changed another player's recognizer")
