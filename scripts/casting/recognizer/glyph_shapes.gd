class_name GlyphShapes
extends RefCounted
## Parametric one-stroke definitions of every symbol (docs/DESIGN.md "האסכולות", "אסכולות האקדמיה").
## Screen space: x right, y DOWN, roughly a unit box. The canonical drawing order follows the style guide
## (docs/style/style_guide.html) where it shows the symbol: M left to right, the wave starting upward, the square clockwise
## from the top-left, the spiral from the centre outward clockwise, the triangle from the apex clockwise, the C from the top.
##
## build(symbol, v, style) -> dense polyline (~0.01 spacing, not resampled).
##   v: four shape variations in [-1, 1] (each symbol reads them its own way; zeros = canonical shape)
##   style: {"round": 0..1 corner rounding, "overshoot": 0..0.1 corner overshoot (unit-box lengths)}
## Used by tools/gen_glyphs.gd (templates in data/glyphs.json) and by StrokeSynth (human-like drawings).

const LAUNCH := ["M", "wave", "square", "spiral", "triangle", "Z", "C", "omega", "horseshoe", "eye", "crescent", "star",
	"heart", "drop", "infinity", "hourglass", "barb"]
const ACADEMY := ["X", "two_bars", "S", "less_than", "question", "three_arcs", "Y", "plus", "T", "claws", "three_loops"]
## Symbols added after the first set of templates was generated (the blades' "cut and barb", Guy's decision). Their
## templates are generated after all the others (generation_order), so adding one leaves every earlier symbol's templates
## exactly as they were (tools/gen_glyphs.gd draws them all from one seeded RNG, in this order).
const ADDED := ["barb"]
## These ids preserve spells, saves and network names. Only their pen paths changed.
## Four signs were drawn anew on 25 December and keep their ids, which saves, pair tables and tests carry: X is an anchor
## (gravity), two_bars two stairs (space), less_than two growing bows (size), claws a beast's horns (docs/tech/glyph_reading.md A16).
## The signs that may be drawn a second way (build's `other`): the older pen path of the first four, which returning players still
## know, and the head of the beast rounded on the way the hand already moves, a loop. Only the first way is ever shown.
const TWO_WAYS := ["plus", "T", "Y", "eye", "claws"]
## Of these, the ones whose finished sign is the same either way: one cloud, so no templates of its own for the second.
const SAME_OUTLINE := ["claws"]
## Set only by the hands that measure and test the second way (tests/casting/other_way.gd).
static var other_way := false


static func all_symbols() -> Array:
	return LAUNCH + ACADEMY


## The order tools/gen_glyphs.gd generates templates in: the first set, then ADDED.
static func generation_order() -> Array:
	var out: Array = []
	for sym: String in all_symbols():
		if not ADDED.has(sym):
			out.append(sym)
	return out + ADDED


static func has(symbol: String) -> bool:
	return LAUNCH.has(symbol) or ACADEMY.has(symbol)


static func build(symbol: String, v: Array = [0.0, 0.0, 0.0, 0.0], style: Dictionary = {}, other := false) -> PackedVector2Array:
	other = other or other_way
	var a: float = float(v[0]) if v.size() > 0 else 0.0
	var b: float = float(v[1]) if v.size() > 1 else 0.0
	var c: float = float(v[2]) if v.size() > 2 else 0.0
	var d: float = float(v[3]) if v.size() > 3 else 0.0
	var rnd: float = float(style.get("round", 0.0))
	var over: float = float(style.get("overshoot", 0.0))
	var out := PackedVector2Array()
	match symbol:
		"M":
			# two flames: up, down to a deep valley, up, down (style guide: valley at ~0.7 of the height)
			var spread := 0.16 + 0.05 * a
			var valley := 0.7 + 0.12 * b
			_poly([Vector2(0.0, 1.0), Vector2(spread, 0.0), Vector2(0.5 + 0.04 * c, valley), Vector2(1.0 - spread, 0.0 + 0.04 * d),
				Vector2(1.0, 1.0)], out, rnd, over)
		"wave":
			# one period of ~, starting upward, left to right
			var amp := 0.3 + 0.06 * a
			var skew := 0.06 * b
			var tilt := 0.05 * c
			for k in 81:
				var x := float(k) / 80.0
				var xs := x + skew * sin(PI * x)
				out.append(Vector2(xs * 1.6, 0.5 - amp * sin(TAU * x) + tilt * (x - 0.5)))
		"square":
			var w := 1.0 + 0.1 * a
			var close := 0.04 + 0.04 * b
			_poly([Vector2(0, 0), Vector2(w, 0.0 + 0.03 * c), Vector2(w, 1.0), Vector2(0.0, 1.0 + 0.03 * d), Vector2(0, -close)],
				out, rnd, over)
		"spiral":
			# from the centre outward, clockwise on screen, ~2.2 turns
			var turns := 2.2 + 0.3 * a
			var r0 := 0.04 + 0.03 * b
			var a0 := -PI * 0.75 + 0.5 * c
			var steps := 140
			for k in steps + 1:
				var t := float(k) / float(steps)
				var ang := a0 + TAU * turns * t
				var r := r0 + (0.5 - r0) * pow(t, 0.9 + 0.15 * d)
				out.append(Vector2(0.5 + r * cos(ang), 0.5 + r * sin(ang)))
		"triangle":
			# apex, bottom-right, bottom-left, back to the apex (clockwise)
			var h := 0.95 + 0.1 * a
			var apex := 0.5 + 0.06 * b
			_poly([Vector2(apex, 0.0), Vector2(1.0, h), Vector2(0.0, h + 0.03 * c), Vector2(apex - 0.03 + 0.03 * d, -0.04)],
				out, rnd, over)
		"Z":
			var h := 0.85 + 0.1 * a
			_poly([Vector2(0.0, 0.0), Vector2(1.0, 0.0 + 0.04 * b), Vector2(0.0 + 0.05 * c, h), Vector2(1.0 + 0.05 * d, h)],
				out, rnd, over)
		"C":
			# an open hand: arc from the top-right, over the top, down the left, to the bottom-right
			var gap := 70.0 + 18.0 * a
			var ry := 0.5 + 0.05 * b
			_arc(Vector2(0.5, 0.5), 0.5, ry, -gap * 0.5 + 6.0 * c, -360.0 + gap * 0.5 + 6.0 * d, out, 60)
		"omega":
			# feet left and right, a tall nearly closed arc between them (clockwise from the left foot)
			var foot := 0.2 + 0.06 * a
			var open := 28.0 + 8.0 * b
			var ry := 0.42 + 0.04 * c
			var cy := 0.5
			var start := 90.0 + open
			var end := 360.0 + 90.0 - open
			var p_start := Vector2(0.5 + 0.4 * cos(deg_to_rad(start)), cy + ry * sin(deg_to_rad(start)))
			var p_end := Vector2(0.5 + 0.4 * cos(deg_to_rad(end)), cy + ry * sin(deg_to_rad(end)))
			_line(Vector2(p_start.x - foot, 1.0), Vector2(p_start.x, 1.0), out, 8)
			_line(Vector2(p_start.x, 1.0), p_start, out, 4)
			_arc(Vector2(0.5, cy), 0.4, ry, start, end, out, 60)
			_line(p_end, Vector2(p_end.x, 1.0), out, 4)
			_line(Vector2(p_end.x, 1.0), Vector2(p_end.x + foot + 0.03 * d, 1.0), out, 8)
		"horseshoe":
			# an arch: up the left leg, over the top, down the right leg
			var leg := 0.45 + 0.12 * a
			var w := 0.8 + 0.1 * b
			var ry := 0.42 + 0.06 * c
			var top := 1.0 - leg
			_line(Vector2(0.0, 1.0), Vector2(0.0, top), out, 12)
			_arc(Vector2(w * 0.5, top), w * 0.5, ry, 180.0, 360.0, out, 40)
			_line(Vector2(w, top), Vector2(w + 0.03 * d, 1.0), out, 12)
		"eye":
			# a lens (pointed left and right) and a pupil circle drawn from the left corner
			var lid := 0.55 + 0.12 * a
			var pr := 0.14 + 0.03 * b
			_bez2(Vector2(0.0, 0.5), Vector2(0.5, 0.5 - lid), Vector2(1.0, 0.5), out, 30)
			_bez2(Vector2(1.0, 0.5), Vector2(0.5, 0.5 + lid), Vector2(0.0, 0.5), out, 30)
			_line(Vector2(0.0, 0.5), Vector2(0.5 - pr, 0.5 + 0.02 * c), out, 8)
			_arc(Vector2(0.5, 0.5), pr, pr, 180.0, 180.0 + (380.0 + 20.0 * d if other else 360.0), out, 30)
		"crescent":
			# a moon opening right: outer arc from the top tip round the left, inner arc back up
			var tip := 60.0 + 10.0 * a
			var inner_x := 0.36 + 0.08 * b
			var t0 := -tip
			var t1 := -360.0 + tip
			_arc(Vector2(0.5, 0.5), 0.5, 0.5, t0, t1, out, 50)
			var p_low := Vector2(0.5 + 0.5 * cos(deg_to_rad(t1)), 0.5 + 0.5 * sin(deg_to_rad(t1)))
			var p_up := Vector2(p_low.x, 1.0 - p_low.y)
			_bez2(p_low, Vector2(2.0 * inner_x - p_low.x * 0.5 - 0.25 + 0.04 * c, 0.5), p_up, out, 30)
		"star":
			# pentagram from the bottom-left point: up to the top, bottom-right, far left, far right, back
			var pts: Array = []
			var order := [3, 0, 2, 4, 1, 3]
			for k in order:
				var ang := deg_to_rad(-90.0 + 72.0 * float(k) + 4.0 * a)
				pts.append(Vector2(0.5 + 0.5 * cos(ang) * (1.0 + 0.05 * b), 0.5 + 0.5 * sin(ang)))
			pts[pts.size() - 1] = pts[pts.size() - 1] + Vector2(0.03 * c, -0.03 * d)
			_poly(pts, out, rnd * 0.5, over)
		"heart":
			# from the top notch, round the left lobe to the point, up round the right lobe, back to the notch
			var notch := 0.3 + 0.06 * a
			var lobe := 0.0 + 0.05 * b
			var tipy := 1.0 + 0.04 * c
			_bez3(Vector2(0.5, notch), Vector2(0.38, -0.02 + lobe), Vector2(0.0, 0.0 + lobe), Vector2(0.0, 0.33), out, 24)
			_bez3(Vector2(0.0, 0.33), Vector2(0.0, 0.62), Vector2(0.32, 0.78), Vector2(0.5, tipy), out, 24)
			_bez3(Vector2(0.5, tipy), Vector2(0.68, 0.78), Vector2(1.0, 0.62), Vector2(1.0, 0.33), out, 24)
			_bez3(Vector2(1.0, 0.33), Vector2(1.0, 0.0 + lobe), Vector2(0.62, -0.02 + lobe), Vector2(0.5 + 0.02 * d, notch), out, 24)
		"drop":
			# a tear: from the top point down the left, round the bottom, up the right back to the point
			var r := 0.32 + 0.04 * a
			var cy := 1.0 - r
			var sharp := 0.08 * b
			_bez3(Vector2(0.5, 0.0), Vector2(0.44 - sharp, 0.25), Vector2(0.5 - r, cy - 0.28), Vector2(0.5 - r, cy), out, 24)
			_arc(Vector2(0.5, cy), r, r, 180.0, 0.0, out, 36)
			_bez3(Vector2(0.5 + r, cy), Vector2(0.5 + r, cy - 0.28), Vector2(0.56 + sharp, 0.25), Vector2(0.5 + 0.03 * c, -0.02 * d), out, 24)
		"infinity":
			# a sideways eight from the centre: up-right into the right loop, through the centre, round the left loop
			var hgt := 0.25 + 0.05 * a
			var lean := 0.06 * b
			for k in 121:
				var t := TAU * float(k) / 120.0
				var x := 0.5 + 0.5 * sin(t) * (1.0 + lean * sin(t))
				out.append(Vector2(x * 1.0, 0.5 - hgt * sin(2.0 * t) * (1.0 + 0.1 * c * cos(t))))
		"hourglass":
			# top bar, diagonal down-left, bottom bar, diagonal back up to the start
			var w := 0.72 + 0.08 * a
			var pinch := 0.03 * b
			_poly([Vector2(0, 0), Vector2(w, 0.0), Vector2(0.0 + pinch, 1.0), Vector2(w, 1.0 + 0.03 * c), Vector2(0.0 + 0.03 * d, -0.03)],
				out, rnd, over)
		"barb":
			# cut and barb (the blades, docs/DESIGN.md "אסכולת הלהבים: הסמל: חתך ועוקץ"): a long rising cut from the
			# bottom-right to a point at the top-left, its belly toward the top-right (quadratic Bezier, control (0.75, 0.25)
			# +-0.05), then a short straight barb flicked back down-right into the arc's hollow (41 deg below the horizontal
			# +-6, ~0.6 long +-0.06: about 30% of the stroke, so the point stays in the middle of the line where the corner
			# check looks); the turn at the point is ~157 deg. Rounding softens the point, overshoot runs past it along the
			# arc before turning back.
			var p0 := Vector2(1.0, 1.0)
			var ctl := Vector2(0.75 + 0.05 * a, 0.25 - 0.05 * b)
			var cusp := Vector2(0.0, 0.0)
			var barb_dir := Vector2.from_angle(deg_to_rad(41.0 - 6.0 * d))
			var barb_end := cusp + barb_dir * (0.6 + 0.06 * c)
			_bez2(p0, ctl, cusp, out, 40)
			var arc_dir := (cusp - ctl).normalized()
			if over > 0.0:
				_line(cusp, cusp + arc_dir * over, out, 3)
			var cut := clampf(rnd, 0.0, 1.0) * 0.5 * 0.12
			if cut > 1e-4:
				# round the point: cut both legs back and join them with a small curve
				var last := out[out.size() - 1]
				while out.size() > 2 and out[out.size() - 1].distance_to(last) < cut:
					out.remove_at(out.size() - 1)
				var p2 := cusp + barb_dir * cut
				_bez2(out[out.size() - 1], last, p2, out, 8)
				_line(p2, barb_end, out, 12)
			else:
				_line(out[out.size() - 1], barb_end, out, 14)
		"X":
			# an anchor: down the shaft, up round the left arm, and across the shaft a little higher to the end of the right one, so
			# that no part of the line is drawn twice. (Until 25 December this was an X in one line, down, up, down: what is left of
			# an M when a leg is lost, glyph_reading.md A16.)
			var r := 0.45 + 0.04 * a
			var tip := 0.2 + 0.05 * b
			var foot := Vector2(0.5, 1.0)
			var cross := 0.85 + 0.03 * d
			_line(Vector2(0.5 + 0.03 * c, 0.0), foot, out, 40)
			_arc(foot - Vector2(0, r), r, r, 90.0, 180.0 - rad_to_deg(tip), out, 18)
			var left := out[out.size() - 1]
			var right := Vector2(1.0 - left.x, left.y)
			_bez2(left, Vector2(0.5, 2.0 * cross - left.y), right, out, 40)
		"two_bars":
			# two steps down, left to right, every corner square: from one place to another. (Until 25 December this was two
			# bars and the line between them, an N: an M whose first or last leg was lost, docs/tech/glyph_reading.md A16.)
			var tread := 0.36 + 0.05 * a
			var rise := 0.46 + 0.05 * b
			var last := 0.36 + 0.06 * c
			_poly([Vector2(0.0, 0.0), Vector2(tread, 0.0), Vector2(tread + 0.02 * d, rise), Vector2(tread * 2.0, rise),
				Vector2(tread * 2.0 + 0.02 * d, rise * 2.0), Vector2(tread * 2.0 + last, rise * 2.0)], out, rnd, over)
		"S":
			var w := 0.7 + 0.08 * a
			_bez3(Vector2(w, 0.12), Vector2(w * 0.8, -0.05), Vector2(0.0, -0.02 + 0.04 * b), Vector2(0.05, 0.25), out, 24)
			_bez3(Vector2(0.05, 0.25), Vector2(0.1, 0.48), Vector2(w, 0.46), Vector2(w, 0.72), out, 24)
			_bez3(Vector2(w, 0.72), Vector2(w, 1.02 + 0.04 * c), Vector2(0.2, 1.05), Vector2(0.0 + 0.03 * d, 0.86), out, 24)
		"less_than":
			# a small bow, and under it one twice as big (mirrored, the bows open the other way). (Until 25 December this was a <,
			# which is the first two lines of a Z, of a triangle and of an hourglass, glyph_reading.md A16.)
			var small := 0.17 + 0.02 * a
			var big := 0.35 + 0.02 * b
			_arc(Vector2(0.3, small), small, small, 195.0 + 8.0 * c, 440.0, out, 22)
			_arc(Vector2(0.32, small * 2.0 + big - 0.02), big, big, -95.0, 150.0 + 10.0 * d, out, 34)
		"question":
			var r := 0.36 + 0.04 * a
			_arc(Vector2(0.4, r), r, r, 190.0, 400.0 + 10.0 * b, out, 36)
			var last := out[out.size() - 1]
			_bez2(last, Vector2(0.42, 0.62), Vector2(0.42 + 0.03 * c, 0.72), out, 12)
			_line(Vector2(0.42 + 0.03 * c, 0.72), Vector2(0.42 + 0.03 * d, 1.0), out, 10)
		"three_arcs":
			var gap := 0.32 + 0.04 * a
			for k in 3:
				var cx := 0.45 + gap * float(k)
				var r := 0.32 + 0.12 * float(k)
				var span := 52.0 + 4.0 * b
				if k % 2 == 0:
					_arc(Vector2(cx, 0.5), r, r * (1.0 + 0.05 * c), 180.0 + span, 180.0 - span, out, 20)
				else:
					_arc(Vector2(cx, 0.5), r, r * (1.0 + 0.05 * c), 180.0 - span, 180.0 + span, out, 20)
		"Y":
			var fork := 0.45 + 0.06 * a
			if not other:
				# Sprout. Sweep through the fork, trace one leaf and leave by the stem.
				var stem := Vector2(0.47 + 0.03 * c, fork)
				var tip := Vector2(1.0 + 0.04 * b, 0.0)
				_bez2(Vector2.ZERO, Vector2(0.16, fork), stem, out, 20)
				_bez2(stem, Vector2(0.55, 0.01), tip, out, 22)
				_bez2(tip, Vector2(0.94, fork), stem, out, 22)
				_line(stem, Vector2(0.47 + 0.03 * d, 1.0), out, 16)
				return out
			_poly([Vector2(0.0, 0.0), Vector2(0.5, fork), Vector2(1.0 + 0.04 * b, 0.0), Vector2(0.5 + 0.02 * c, fork), Vector2(0.5 + 0.03 * d, 1.0)],
				out, rnd * 0.5, over)
		"plus":
			if not other:
				# A crossed 4. The diagonal joins the arms, no segment is redrawn.
				var bar := 0.54 + 0.05 * a
				var axis := 0.61 + 0.05 * b
				_poly([Vector2(1.0,bar), Vector2(0.0,bar+0.03*c), Vector2(axis,0.0),
					Vector2(axis+0.03*d,1.0)], out, rnd, over)
				return out
			_poly([Vector2(0.0, 0.5), Vector2(1.0, 0.5 + 0.03 * a), Vector2(0.5 + 0.03 * b, 0.5), Vector2(0.5, 0.0), Vector2(0.5 + 0.03 * c, 1.0)],
				out, rnd * 0.5, over)
		"T":
			if not other:
				# A seven. One top bar, then straight down the slope.
				_poly([Vector2.ZERO,Vector2(1.0,0.03*a),Vector2(0.66+0.07*b,1.0)],out,rnd,over)
				return out
			_poly([Vector2(0.0, 0.0), Vector2(1.0, 0.0 + 0.03 * a), Vector2(0.5 + 0.03 * b, 0.0), Vector2(0.5 + 0.03 * c, 1.0)],
				out, rnd * 0.5, over)
		"claws":
			# a beast's head: one horn, once round the head, the other horn. (Until 25 December this was three claws in one line,
			# up, down, up, down, up: an M with a stroke up after it, which is what Fire raised looks like, glyph_reading.md A16.)
			var head := 0.3 + 0.03 * a
			var horn := 0.42 + 0.03 * b
			var tip := 6.0 + 6.0 * c
			var brow := Vector2(0.5, horn)
			_arc(Vector2(0.5, 0.0), horn, horn, 180.0 - tip, 90.0, out, 14)
			_arc(brow + Vector2(0, head), head, head * (1.0 + 0.06 * d), -90.0, 270.0 if other else -450.0, out, 36)
			_arc(Vector2(0.5, 0.0), horn, horn, 90.0, tip, out, 14)
		"three_loops":
			var k2 := 1.8 + 0.3 * a
			for i in 151:
				var t := 6.0 * PI * float(i) / 150.0 - PI * 0.5
				out.append(Vector2((t - k2 * sin(t)) * 0.06, 0.5 - (0.35 + 0.05 * b) * cos(t)))
		_:
			push_error("GlyphShapes: unknown symbol '%s'" % symbol)
	return out

# --- helpers (append to out) ---

static func _line(p0: Vector2, p1: Vector2, out: PackedVector2Array, steps: int = 12) -> void:
	for k in steps + 1:
		if k == 0 and out.size() > 0 and out[out.size() - 1].distance_to(p0) < 1e-5:
			continue
		out.append(p0.lerp(p1, float(k) / float(steps)))


static func _arc(ctr: Vector2, rx: float, ry: float, a0_deg: float, a1_deg: float, out: PackedVector2Array, steps: int = 24) -> void:
	for k in steps + 1:
		var a := deg_to_rad(lerpf(a0_deg, a1_deg, float(k) / float(steps)))
		var p := Vector2(ctr.x + rx * cos(a), ctr.y + ry * sin(a))
		if k == 0 and out.size() > 0 and out[out.size() - 1].distance_to(p) < 1e-5:
			continue
		out.append(p)


static func _bez2(p0: Vector2, p1: Vector2, p2: Vector2, out: PackedVector2Array, steps: int = 16) -> void:
	for k in steps + 1:
		if k == 0 and out.size() > 0 and out[out.size() - 1].distance_to(p0) < 1e-5:
			continue
		var t := float(k) / float(steps)
		out.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))


static func _bez3(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, out: PackedVector2Array, steps: int = 16) -> void:
	for k in steps + 1:
		if k == 0 and out.size() > 0 and out[out.size() - 1].distance_to(p0) < 1e-5:
			continue
		var t := float(k) / float(steps)
		var u := 1.0 - t
		out.append(p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t))


## Straight segments through verts; corners rounded by `rnd` (0..1 of the shorter leg / 2) and overshot by `over`.
static func _poly(verts: Array, out: PackedVector2Array, rnd: float = 0.0, over: float = 0.0) -> void:
	var n := verts.size()
	if n < 2:
		return
	var cur: Vector2 = verts[0]
	out.append(cur)
	for k in range(1, n):
		var v: Vector2 = verts[k]
		if k == n - 1:
			_line(cur, v, out, maxi(4, int(cur.distance_to(v) / 0.02)))
			break
		var nxt: Vector2 = verts[k + 1]
		var din := (v - cur)
		var dout := (nxt - v)
		var cut := clampf(rnd, 0.0, 1.0) * 0.5 * minf(din.length(), dout.length())
		var turn := absf(din.angle_to(dout))
		if over > 0.0 and turn > deg_to_rad(60.0):
			# overshoot past the corner, then come back
			var tip := v + din.normalized() * over
			_line(cur, tip, out, maxi(4, int(cur.distance_to(tip) / 0.02)))
			cur = tip
			if cut > 1e-4:
				var p2 := v + dout.normalized() * cut
				_bez2(cur, v, p2, out, 8)
				cur = p2
			else:
				_line(cur, v, out, 3)
				cur = v
		elif cut > 1e-4:
			var p1 := v - din.normalized() * cut
			var p2b := v + dout.normalized() * cut
			_line(cur, p1, out, maxi(3, int(cur.distance_to(p1) / 0.02)))
			_bez2(p1, v, p2b, out, 8)
			cur = p2b
		else:
			_line(cur, v, out, maxi(4, int(cur.distance_to(v) / 0.02)))
			cur = v


## Arc length of a polyline.
static func length(pts: PackedVector2Array) -> float:
	var s := 0.0
	for k in range(1, pts.size()):
		s += pts[k].distance_to(pts[k - 1])
	return s


## Total signed turning in degrees (+ = clockwise on screen, y down).
static func turning_deg(pts: PackedVector2Array, min_seg: float = 0.0) -> float:
	var total := 0.0
	var prev := Vector2.ZERO
	var have := false
	var anchor := pts[0] if pts.size() > 0 else Vector2.ZERO
	for k in range(1, pts.size()):
		var d := pts[k] - anchor
		if d.length() <= min_seg:
			continue
		anchor = pts[k]
		if have:
			total += prev.angle_to(d)
		prev = d
		have = true
	return rad_to_deg(total)


## Shoelace area of the polyline closed by its chord (+ = clockwise on screen, y down).
static func signed_area(pts: PackedVector2Array) -> float:
	var s := 0.0
	var n := pts.size()
	for k in n:
		var p := pts[k]
		var q := pts[(k + 1) % n]
		s += p.x * q.y - q.x * p.y
	return 0.5 * s
