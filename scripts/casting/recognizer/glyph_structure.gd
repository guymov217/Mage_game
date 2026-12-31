class_name GlyphStructure
extends RefCounted
## Structural features of one glyph, beyond $Q's point cloud (docs/DESIGN.md "איך מזהים סמל: החלטה טכנית": $Q compares
## clouds of points and ignores how the line runs, so a few pairs of symbols make nearly the same cloud: a spiral and an
## eye, an hourglass and a Z, an omega and a horseshoe; and a plain circle sits close to several symbols at once).
## Computed once per candidate from its normalized $Q cloud (QPointRecognizer.Cloud.pts: N points in drawing order),
## so it costs one pass over 32 points and never depends on the template it is compared with.
##
## features(pts) -> PackedFloat32Array indexed by the F_* constants:
##   F_CLOSE   distance from the last point to the first, over the bbox diagonal (0 = closed)
##   F_CROSS   how often the line crosses itself (segments that are not neighbours)
##   F_TURN    total signed turning, degrees (+ = clockwise on screen)
##   F_ABS     total absolute turning, degrees
##   F_FEET    the weaker of the two end corners: the sharpest turn (chords to the points 2 back and 2 ahead) in the
##             first and in the last END_FRAC of the line, the smaller of the two (an omega turns hard at both
##             out-turned feet, a horseshoe runs straight down both legs)
##   F_FOOT    the stronger of the two end corners (a horseshoe has none; an omega cut short by a flick still has one)
##   F_LOOPGAP the best-closed full turn: over every stretch of line that turns a full 360 degrees one way, the gap
##             between its ends over the stretch's own bbox diagonal, the smallest (a circle closes its turn, a C never
##             completes one; 1 when no stretch turns 360, or when the line turns so much that C is ruled out anyway)
##   F_OUTER   the sharpest turn (chords to +-2 points) where the line is at least OUTER_FRAC of its largest distance from
##             the centroid (a square's corners, an eye's lens tips; a circle turns ~23 deg there); on a closed line
##             (F_CLOSE < CLOSED_FRAC) also round the join, so a corner where it starts and ends counts too (F_PEAK
##             and F_SECOND keep to the line as drawn)
##   F_PEAK    F_OUTER over the line's mean turning per two steps: how far the sharpest outer turn stands out from the
##             rest of the line (an eye's lens tips stand out, a spiral's outer turn is as smooth as the rest of it, even
##             when it has three turns and so turns sharply everywhere at 32 points)
##   F_PEAK_MID F_PEAK over the middle of the line only (MID_SKIP points left out at each end): the corner where a flick
##             leaves a spiral's outer end is not the spiral's; an eye's lens tips lie inside its line
##   F_SECOND  the second-sharpest outer turn at least SECOND_SEP points from the sharpest, both ways round a closed
##             line (a triangle has three corners, a drop one point and a round bottom)
##   F_SPLAY   the weaker of the two end turns measured coarsely: at each end, the angle between the last SPLAY_END
##             points' chord and the SPLAY_LEG points' chord before it (an omega's feet turn out even when a hand rounds
##             them into a curl that F_FEET's +-2 point chords see as soft; a horseshoe's legs run straight to the end)
##   F_SPLAY_MAX the stronger of the two
##   F_DIP     the deepest dip between two heights (screen up), in units of the larger side: over every point, the
##             smaller of how far the line rose above it before and rises above it after (an M's valley between its
##             two peaks, even a shallow one; a horseshoe's dome has none)
##   F_RUNS_Y  how many strokes up and down the line is made of (a turn back counts once it has gone LEG_FRAC of the
##             height): an M four, claws five, stairs one
##   F_RUNS_X  the same, left and right: a Z three, an M one
##   F_ASPECT  log2 of the width over the height
##   F_FORK    how near the line comes back to its deepest valley (F_DIP's) once it has been up to the top after it, over the
##             bbox diagonal: a Y passes its fork again on the way down its stem, an M that lost a leg goes down outside
##             (FAR when there is no valley)
##   F_SIDES   how evenly the line lies on both sides of the chord from its start to its end: the smaller of the furthest
##             reach on each side over the larger (a wave 1, a seven 0: all of it is on one side)
##   F_TIPS    how far below the top of the drawing the lower of its two ends is, over its height (horns 0, a stem 1)
##
## contradictions(f, labels) -> {label: 0..1}: how strongly the line's structure contradicts that symbol. The rules (all
## thresholds data/tuning.json "structure.*", impl; a ramp [a, b] is 0 at a and 1 at b):
##   spiral     its sharpest outer turn stands out (F_PEAK_MID, structure.spiral_peak), or it turns less than ~1.5 turns
##              (|F_TURN|, structure.spiral_turn_deg)
##   eye        no outer turn stands out: no pointed lens (F_PEAK_MID, structure.eye_peak); or it is as high as wide and one end of the line
##              lies at the very bottom (F_ASPECT, F_TIPS, structure.eye_round, structure.eye_tips): a 4 inside a Nova's ring, not a lens and its pupil
##   hourglass  the line never crosses itself (its two diagonals must)
##   Z          the line crosses itself and ends near its start (F_CLOSE, structure.z_closed)
##   omega      no turn at both ends: no feet, neither sharp (F_FEET, structure.omega_feet_deg) nor rounded (F_SPLAY,
##              structure.omega_splay_deg); it takes both to contradict it
##   horseshoe  a hard turn at either end: a foot (F_FOOT, structure.horseshoe_foot_deg; an omega whose last foot a
##              flick carried away still has the first), or an end that turns out, measured coarsely (F_SPLAY_MAX,
##              structure.horseshoe_splay_deg)
##              or a dip between two heights (F_DIP, structure.horseshoe_dip): its top is one dome, an M with a shallow
##              valley has two peaks (not for omega: its feet may curl up at their tips)
##   C          it ends near its start (structure.c_closed), closes a full turn (F_LOOPGAP, structure.c_loopgap) or turns
##              more than a C can (|F_TURN|, structure.c_turn_deg)
##   wave       it has a sharp corner and lies on one side of the chord from its start to its end (F_SIDES, structure.wave_sides): a seven
##   claws      an end of it hangs low (F_TIPS, structure.horn_tips): a leaf on its stem, no horns
##   Y          it never comes back to its fork (F_FORK, structure.y_fork): an M without one of its legs
##   triangle   its corners do not stand out (F_PEAK, structure.triangle_peak; a drop's point is one soft corner), or
##              it has no second corner (F_SECOND, structure.triangle_second_deg)
##   drop       it has a second corner (F_SECOND, structure.drop_second_deg)
##   barb       the line turns far more than one arc and one point (F_ABS, structure.barb_turn_deg): a cut and barb turns
##              ~210-390 deg in all, a scribble 600 and more (an open curve with one point attracts scribbles otherwise)
##   structure.cornered symbols: no sharp outer corner (F_OUTER and F_PEAK both low: structure.corner_outer_deg,
##              structure.corner_peak)
##   structure.closed symbols: the line ends far from its start (F_CLOSE, structure.closed_open)
##   every symbol: the line hardly turns at all (F_ABS, structure.line_turn_deg): no symbol is a straight line, so a cut
##              that leaves only a Z's top bar (the rest taken for a hook) reads as no symbol, not as a flat wave
##   every symbol: what its line is made of (PROFILE features) lies outside what hands draw for it (data/glyph_profiles.json,
##              measured over four hand models and the templates by tests/casting/glyph_profiles.gd): a star crosses itself
##              five times and claws never do, however near their clouds. 0 inside the symbol's own range, 1 at a feature's
##              PROFILE step beyond it
## Recognizer subtracts casting.structure_weight x the contradiction from that label's score (QPointRecognizer
## opts.penalty), so it re-ranks only symbols whose clouds are already close, and lowers the confidence of a reading
## whose line is not that symbol's line (a plain circle read as a square has no corners).

enum { F_CLOSE, F_CROSS, F_TURN, F_ABS, F_FEET, F_LOOPGAP, F_OUTER, F_PEAK, F_FOOT, F_PEAK_MID, F_SECOND, F_SPLAY, F_SPLAY_MAX, F_DIP, F_RUNS_Y, F_RUNS_X, F_ASPECT, F_FORK, F_SIDES, F_TIPS, F_COUNT }

## Shape-reading constants (how the features are measured, not gameplay numbers):
const END_FRAC := 0.3      ## F_FEET: the end corners are looked for in this share of the line at each end
const OUTER_FRAC := 0.6    ## F_OUTER: "outer" = at least this share of the largest distance from the centroid
const SECOND_SEP := 5      ## F_SECOND: a corner at least this many points from the sharpest one
const CLOSED_FRAC := 0.2   ## a line whose F_CLOSE is below this is closed: its turns are measured round the join
const MID_SKIP := 4        ## F_PEAK_MID leaves out this many points at each end (where a flick joins a glyph)
const SPLAY_END := 3       ## F_SPLAY: the end chord spans this many points (~10% of the line)
const SPLAY_LEG := 5       ## F_SPLAY: the leg chord before it spans this many points

const FAR := 9.0           ## F_FORK of a line without a valley
const LEG_FRAC := 0.35     ## F_RUNS_*: a run back shorter than this share of the line's height (width) is no stroke
const PROFILES := "res://data/glyph_profiles.json"
## The features a symbol's profile holds, and how far outside its range one is a full contradiction.
const PROFILE := {F_CROSS: 1.5, F_RUNS_Y: 1.5, F_RUNS_X: 1.5, F_CLOSE: 0.18, F_TURN: 160.0, F_ABS: 200.0, F_ASPECT: 0.7}

static var _t: Dictionary = {}
static var _profiles: Dictionary = {}   # symbol -> [profile, ...], a profile [[feature, low, high, step], ...]


## A ramp from data/tuning.json "structure.<key>" = [a, b]: 0 at a, 1 at b (either way round).
static func _ramp(key: String, x: float) -> float:
	if not _t.has(key):
		_t[key] = Tuning.arr("structure." + key)
	var r: Array = _t[key]
	var a := float(r[0])
	var b := float(r[1])
	return clampf((x - a) / (b - a), 0.0, 1.0) if b != a else (1.0 if x >= a else 0.0)


## A list from data/tuning.json "structure.<key>" as a set (Dictionary of true).
static func _label_set(key: String) -> Dictionary:
	if not _t.has(key):
		var d := {}
		for v: String in Tuning.arr("structure." + key):
			d[v] = true
		_t[key] = d
	return _t[key]


static func features(p: PackedVector2Array) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(F_COUNT)
	var n := p.size()
	if n < 6:
		f[F_LOOPGAP] = 1.0
		return f
	var mn := p[0]
	var mx := p[0]
	var ctr := Vector2.ZERO
	for q in p:
		mn = Vector2(minf(mn.x, q.x), minf(mn.y, q.y))
		mx = Vector2(maxf(mx.x, q.x), maxf(mx.y, q.y))
		ctr += q
	ctr /= float(n)
	var diag := maxf((mx - mn).length(), 1e-9)
	f[F_CLOSE] = p[n - 1].distance_to(p[0]) / diag
	# turning between consecutive segments
	var turn := PackedFloat32Array()
	turn.resize(n)
	var tsum := 0.0
	var tabs := 0.0
	for k in range(1, n - 1):
		var a := p[k] - p[k - 1]
		var b := p[k + 1] - p[k]
		var t := 0.0
		if a.length_squared() > 1e-12 and b.length_squared() > 1e-12:
			t = rad_to_deg(a.angle_to(b))
		turn[k] = t
		tsum += t
		tabs += absf(t)
	f[F_TURN] = tsum
	f[F_ABS] = tabs
	# turning over chords to +-2 points: the sharpest outer one; the end corners
	var rmax := 1e-9
	var r := PackedFloat32Array()
	r.resize(n)
	for k in n:
		r[k] = p[k].distance_to(ctr)
		rmax = maxf(rmax, r[k])
	var m := maxi(3, int(float(n) * END_FRAC))
	var outer := 0.0
	var outer_mid := 0.0
	var e0 := 0.0
	var e1 := 0.0
	var t2s := PackedFloat32Array()   # the outer turns (0 elsewhere), for the second corner
	t2s.resize(n)
	var kbest := -1
	var r_out := OUTER_FRAC * rmax
	for k in range(2, n - 2):
		var a2 := p[k] - p[k - 2]
		var b2 := p[k + 2] - p[k]
		if a2.length_squared() <= 1e-12 or b2.length_squared() <= 1e-12:
			continue
		var t2 := absf(rad_to_deg(a2.angle_to(b2)))
		if r[k] >= r_out:
			outer = maxf(outer, t2)
			if k >= MID_SKIP and k < n - MID_SKIP:
				outer_mid = maxf(outer_mid, t2)
			t2s[k] = t2
			if kbest < 0 or t2 > t2s[kbest]:
				kbest = k
		if k < m:
			e0 = maxf(e0, t2)
		if k >= n - m:
			e1 = maxf(e1, t2)
	# on a closed line the two ends are one place: F_OUTER also measures the turn round the join (a drop started at its
	# point has its corner there), F_PEAK and the rest keep to the line as drawn
	var cyclic := f[F_CLOSE] < CLOSED_FRAC
	var nc := n - 1   # distinct points of a closed line (the last is the first again)
	var outer_join := 0.0
	if cyclic:
		for k: int in [0, 1, n - 2]:
			var a4 := p[k] - p[(k - 2 + nc) % nc]
			var b4 := p[(k + 2) % nc] - p[k]
			if r[k] >= r_out and a4.length_squared() > 1e-12 and b4.length_squared() > 1e-12:
				outer_join = maxf(outer_join, absf(rad_to_deg(a4.angle_to(b4))))
	f[F_OUTER] = maxf(outer, outer_join)
	# the second-sharpest outer corner, away from the sharpest one
	var second := 0.0
	if kbest >= 0:
		for k in range(2, n - 2):
			var sep := absi(k - kbest)
			if cyclic:
				sep = mini(sep, nc - sep)
			if sep >= SECOND_SEP:
				second = maxf(second, t2s[k])
	f[F_SECOND] = second
	f[F_FEET] = minf(e0, e1)
	f[F_FOOT] = maxf(e0, e1)
	var s0 := _end_turn(p[SPLAY_END + SPLAY_LEG], p[SPLAY_END], p[0])
	var s1 := _end_turn(p[n - 1 - SPLAY_END - SPLAY_LEG], p[n - 1 - SPLAY_END], p[n - 1])
	f[F_SPLAY] = minf(s0, s1)
	f[F_SPLAY_MAX] = maxf(s0, s1)
	# the deepest dip: prefix and suffix maxima of the height (-y)
	var suf := PackedFloat32Array()
	suf.resize(n)
	suf[n - 1] = -p[n - 1].y
	for k in range(n - 2, -1, -1):
		suf[k] = maxf(suf[k + 1], -p[k].y)
	var pre := -p[0].y
	var dip := 0.0
	var valley := -1
	for k in range(1, n - 1):
		pre = maxf(pre, -p[k - 1].y)
		var deep := minf(pre, suf[k + 1]) + p[k].y
		if deep > dip:
			dip = deep
			valley = k
	f[F_FORK] = FAR
	if valley >= 0:
		var top := valley
		for k in range(valley + 1, n):
			if p[k].y < p[top].y:
				top = k
		for k in range(top, n - 1):
			f[F_FORK] = minf(f[F_FORK], Geometry2D.get_closest_point_to_segment(p[valley], p[k], p[k + 1]).distance_to(p[valley]) / diag)
	f[F_TIPS] = (maxf(p[0].y, p[n - 1].y) - mn.y) / maxf(mx.y - mn.y, 1e-9)
	var chord := p[n - 1] - p[0]
	var one := 0.0
	var two := 0.0
	for q in p:
		var side := chord.cross(q - p[0])
		one = maxf(one, side)
		two = maxf(two, -side)
	f[F_SIDES] = minf(one, two) / maxf(maxf(one, two), 1e-9)
	f[F_DIP] = dip / maxf(maxf(mx.x - mn.x, mx.y - mn.y), 1e-9)
	f[F_PEAK] = outer / maxf(2.0 * tabs / float(n - 2), 1.0)
	f[F_PEAK_MID] = outer_mid / maxf(2.0 * tabs / float(n - 2), 1.0)
	# does it cross itself (non-neighbouring segments)? segments sorted by their left end and swept left to right: only
	# segments whose x ranges overlap are tested (box first), the first crossing answers it
	var slx := PackedFloat32Array()
	var shx := PackedFloat32Array()
	var sly := PackedFloat32Array()
	var shy := PackedFloat32Array()
	slx.resize(n - 1)
	shx.resize(n - 1)
	sly.resize(n - 1)
	shy.resize(n - 1)
	var keys := PackedInt64Array()
	keys.resize(n - 1)
	for i in n - 1:
		var u0 := p[i]
		var u1 := p[i + 1]
		if u0.x < u1.x:
			slx[i] = u0.x
			shx[i] = u1.x
		else:
			slx[i] = u1.x
			shx[i] = u0.x
		if u0.y < u1.y:
			sly[i] = u0.y
			shy[i] = u1.y
		else:
			sly[i] = u1.y
			shy[i] = u0.y
		# sort key: the left end (fixed point, the cloud spans about [-1, 1]) and the segment index in the low 6 bits
		keys[i] = (int(floor((slx[i] + 4.0) * 1048576.0)) << 6) | i
	keys.sort()
	var cross := 0
	for a in n - 1:
		var i: int = keys[a] & 63
		var hix := shx[i]
		var loy := sly[i]
		var hiy := shy[i]
		for b in range(a + 1, n - 1):
			var j: int = keys[b] & 63
			if slx[j] > hix:
				break
			if j == i + 1 or j == i - 1 or shy[j] < loy or sly[j] > hiy:
				continue
			var a0 := p[i]
			var da := p[i + 1] - a0
			var b0 := p[j]
			var b1 := p[j + 1]
			if (da.cross(b0 - a0) > 0.0) == (da.cross(b1 - a0) > 0.0):
				continue
			var db := b1 - b0
			if (db.cross(a0 - b0) > 0.0) != (db.cross(p[i + 1] - b0) > 0.0):
				cross += 1
	f[F_CROSS] = cross
	# the best-closed full turn (only C reads it, and only when its turning does not already rule C out: a line turning
	# more than structure.c_turn_deg's far end, a spiral, an eye, is left at 1)
	var best := 1.0
	if tabs >= 360.0 and _ramp("c_turn_deg", absf(tsum)) < 1.0:
		for i in range(1, n - 2):
			var acc := 0.0
			var j2 := i
			var lx := p[i].x
			var hx := lx
			var ly := p[i].y
			var hy := ly
			while j2 < n - 1:
				var prev := acc
				acc += turn[j2]
				var q := p[j2]
				if q.x < lx:
					lx = q.x
				elif q.x > hx:
					hx = q.x
				if q.y < ly:
					ly = q.y
				elif q.y > hy:
					hy = q.y
				if acc >= 360.0 or acc <= -360.0:
					# the turn completes between p[j2] and p[j2 + 1]
					var u := (360.0 - absf(prev)) / maxf(absf(turn[j2]), 1e-6)
					var e := q.lerp(p[j2 + 1], clampf(u, 0.0, 1.0))
					best = minf(best, e.distance_to(p[i]) / maxf(Vector2(hx - lx, hy - ly).length(), 1e-9))
					break
				j2 += 1
	f[F_LOOPGAP] = best
	f[F_RUNS_Y] = _runs(p, 1, LEG_FRAC * (mx.y - mn.y))
	f[F_RUNS_X] = _runs(p, 0, LEG_FRAC * (mx.x - mn.x))
	f[F_ASPECT] = log(maxf(mx.x - mn.x, 1e-6) / maxf(mx.y - mn.y, 1e-6)) / log(2.0)
	return f


## How many strokes along one axis the line is made of; a way back shorter than `least` is not one.
static func _runs(p: PackedVector2Array, axis: int, least: float) -> float:
	var lo := p[0][axis]
	var hi := lo
	var way := 0
	var turns := 0
	for q in p:
		var x: float = q[axis]
		if way >= 0:
			hi = maxf(hi, x)
			if hi - x > least:
				turns += absi(way)
				way = -1
				lo = x
				continue
		if way <= 0:
			lo = minf(lo, x)
			if x - lo > least:
				turns += absi(way)
				way = 1
				hi = x
	return float(turns + 1)


static func _profile(label: String) -> Array:
	if _profiles.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES))
		_profiles = {"": []}
		if d is Dictionary:
			for sym: String in d.symbols:
				var ways := []
				for r: Dictionary in d.symbols[sym]:
					var rows := []
					for k: int in PROFILE:
						var span: Array = r[feature_name(k)]
						rows.append([k, float(span[0]), float(span[1]), float(PROFILE[k])])
					ways.append(rows)
				_profiles[sym] = ways
	return _profiles.get(label, [])


static func feature_name(k: int) -> String:
	return {F_CROSS: "crossings", F_RUNS_Y: "runs_y", F_RUNS_X: "runs_x", F_CLOSE: "gap", F_TURN: "turn", F_ABS: "bend", F_ASPECT: "aspect"}[k]


## 0 while the line is made as hands make this symbol (one of the ways it may be drawn), up to 1 where it is not.
static func out_of_profile(f: PackedFloat32Array, label: String) -> float:
	var least := 1.0
	var ways := _profile(label)
	for rows: Array in ways:
		var worst := 0.0
		for row: Array in rows:
			var x := absf(f[row[0]]) if row[0] == F_TURN else f[row[0]]
			worst = maxf(worst, maxf(float(row[1]) - x, x - float(row[2])) / float(row[3]))
		least = minf(least, worst)
	return least if not ways.is_empty() else 0.0


## The turn (degrees) from the chord a->b to the chord b->c.
static func _end_turn(a: Vector2, b: Vector2, c: Vector2) -> float:
	var u := b - a
	var w := c - b
	if u.length_squared() <= 1e-12 or w.length_squared() <= 1e-12:
		return 0.0
	return absf(rad_to_deg(u.angle_to(w)))


## How strongly the line's structure contradicts each symbol (see the header): {label: 0..1}, only labels with one.
static func contradictions(f: PackedFloat32Array, labels: Array) -> Dictionary:
	var out := {}
	if f.size() < F_COUNT:
		return out
	var cornered := _label_set("cornered")
	var closed := _label_set("closed")
	# the two shared rules depend on the line only
	var p_corner := minf(_ramp("corner_outer_deg", f[F_OUTER]), _ramp("corner_peak", f[F_PEAK]))
	var p_closed := _ramp("closed_open", f[F_CLOSE])
	var p_line := _ramp("line_turn_deg", f[F_ABS])
	for label: String in labels:
		var p := 0.0
		match label:
			"spiral":
				p = maxf(_ramp("spiral_peak", f[F_PEAK_MID]), _ramp("spiral_turn_deg", absf(f[F_TURN])))
			"eye":
				p = maxf(_ramp("eye_peak", f[F_PEAK_MID]), minf(_ramp("eye_tips", f[F_TIPS]), _ramp("eye_round", f[F_ASPECT])))
			"hourglass":
				p = 1.0 if f[F_CROSS] < 1.0 else 0.0
			"Z":
				p = _ramp("z_closed", f[F_CLOSE]) if f[F_CROSS] >= 1.0 else 0.0
			"omega":
				p = minf(_ramp("omega_feet_deg", f[F_FEET]), _ramp("omega_splay_deg", f[F_SPLAY]))
			"horseshoe":
				p = maxf(maxf(_ramp("horseshoe_foot_deg", f[F_FOOT]), _ramp("horseshoe_splay_deg", f[F_SPLAY_MAX])), _ramp("horseshoe_dip", f[F_DIP]))
			"C":
				p = maxf(_ramp("c_closed", f[F_CLOSE]), maxf(_ramp("c_loopgap", f[F_LOOPGAP]), _ramp("c_turn_deg", absf(f[F_TURN]))))
			"wave":
				p = minf(_ramp("wave_sides", f[F_SIDES]), 1.0 - p_corner)
			"claws":
				p = _ramp("horn_tips", f[F_TIPS])
			"Y":
				p = _ramp("y_fork", f[F_FORK])
			"triangle":
				p = maxf(_ramp("triangle_peak", f[F_PEAK]), _ramp("triangle_second_deg", f[F_SECOND]))
			"drop":
				p = _ramp("drop_second_deg", f[F_SECOND])
			"barb":
				p = _ramp("barb_turn_deg", f[F_ABS])
		if cornered.has(label):
			p = maxf(p, p_corner)
		if closed.has(label):
			p = maxf(p, p_closed)
		p = maxf(maxf(p, p_line), out_of_profile(f, label))
		if p > 0.0:
			out[label] = p
	return out


static func describe(f: PackedFloat32Array) -> String:
	if f.size() < F_COUNT:
		return ""
	return "close=%.2f cross=%d turn=%.0f abs=%.0f feet=%.0f loopgap=%.2f outer=%.0f peak=%.2f foot=%.0f peakmid=%.2f second=%.0f splay=%.0f/%.0f dip=%.2f runs=%d/%d aspect=%.2f fork=%.2f sides=%.2f tips=%.2f" % [f[F_CLOSE], int(f[F_CROSS]),
		f[F_TURN], f[F_ABS], f[F_FEET], f[F_LOOPGAP], f[F_OUTER], f[F_PEAK], f[F_FOOT], f[F_PEAK_MID], f[F_SECOND], f[F_SPLAY], f[F_SPLAY_MAX], f[F_DIP], int(f[F_RUNS_Y]), int(f[F_RUNS_X]), f[F_ASPECT], f[F_FORK], f[F_SIDES], f[F_TIPS]]
