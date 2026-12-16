class_name StrokeSynth
extends RefCounted
## Draws human-like wand strokes (Stroke objects) the way a player would: "הבוט מצייר כמו שחקן" (docs/DESIGN.md, build
## step 8). Bots and tests cast through it and the Recognizer, never by building a SpellSpec.
## Deterministic: every random choice comes from this object's seeded RandomNumberGenerator.
##
## draw(spec) -> Stroke. spec keys (all optional but the symbol):
##   symbols: Array (1..3, a "comma" chain) or symbol: String
##   ending: burst | bolt | beam | wall | rune | raise | nova | imbue | echo     (default burst)
##   size: glyph bbox diagonal / screen height (default 0.17..0.32)        speed: mean pen speed, screen heights/s (1.0..1.7)
##   dots: stops inside glyph 1 (copies - 1)   dots2: inside glyph 2      comma_s: the stop between glyphs (0.5..0.75)
##   charge_s: hold before the ending (burst: at the end)                beam_hold_s: hold after a beam flick (0.5..0.9)
##   loops: small closed loops between the last glyph and the ending
##   polarity: normal | reversed (drawn the other way round) | mirrored (the mirror image) | random_direction
##   hand: Stroke.Hand (default RIGHT)   dominant: Stroke.Hand (default = hand)
##   noise: 0 = a perfect machine, 1 = a typical player (default), 2 = sloppy
##   arc: true -> released above the crosshair (else on or below it)
##   events: true -> no samples while the pen is still (an input layer that only reports motion); default per-frame
##   hold_as_gap: true -> the final hold is the gap between the last sample and the release (Stroke.end_hold)
##   hz: sampling rate (default 120)       screen: Vector2 (default 1600x900)      center: Vector2 px
## last_info records what was actually drawn (direction reversed, glyph boxes, ending direction...).

const SCREEN := Vector2(1600, 900)

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var last_info: Dictionary = {}


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


func _gauss() -> float:
	return rng.randfn(0.0, 1.0)


# --- one glyph -------------------------------------------------------------------------------------------------------

## A glyph path in screen pixels (start where it starts), shaped like a player would draw it.
func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
	var v := [rng.randf_range(-1, 1) * minf(1.0, noise), rng.randf_range(-1, 1) * minf(1.0, noise),
		rng.randf_range(-1, 1) * minf(1.0, noise), rng.randf_range(-1, 1) * minf(1.0, noise)]
	var style := {"round": rng.randf_range(0.0, 0.5) * minf(1.0, noise),
		"overshoot": (rng.randf_range(0.0, 0.06) * noise) if rng.randf() < 0.4 else 0.0}
	var pts := GlyphShapes.build(symbol, v, style)
	var info := {"symbol": symbol, "reversed": false, "mirrored": false}
	var closed := pts[0].distance_to(pts[pts.size() - 1]) < 0.12 * _diag(pts)
	if polarity == "mirrored":
		for k in pts.size():
			pts[k].x = -pts[k].x
		info["mirrored"] = true
	# closed shapes: start somewhere else on the outline sometimes (keeps the winding)
	if closed and noise > 0.0 and rng.randf() < 0.35:
		pts = _shift_start(pts, rng.randf_range(0.1, 0.9))
	var rev := polarity == "reversed" or (polarity == "random_direction" and rng.randf() < 0.5)
	if rev:
		pts.reverse()
		info["reversed"] = true
	# proportions, rotation (sd 5 deg, at most 12), shear
	var aspect := 1.0 + clampf(0.06 * _gauss(), -0.12, 0.12) * noise
	var rot := deg_to_rad(clampf(5.0 * _gauss(), -12.0, 12.0) * minf(1.0, noise))
	var shear := clampf(0.05 * _gauss(), -0.1, 0.1) * noise
	var ctr := _centroid(pts)
	for k in pts.size():
		var q := pts[k] - ctr
		q = Vector2(q.x * aspect + shear * q.y, q.y / aspect)
		pts[k] = q.rotated(rot)
	# low-frequency wobble along the path (the hand is not a plotter)
	pts = _wobble(pts, 0.022 * noise)
	# a little hook where the pen lands, a little run-on where it stops
	if noise > 0.0 and rng.randf() < 0.5:
		pts = _start_hook(pts, 0.035 * noise)
	if noise > 0.0 and rng.randf() < 0.5:
		var d := (pts[pts.size() - 1] - pts[pts.size() - 4]).normalized()
		pts.append(pts[pts.size() - 1] + d * rng.randf_range(0.005, 0.03) * noise * _diag(pts))
	# to pixels
	var dg := _diag(pts)
	var sc := size_frac * h / maxf(dg, 1e-6)
	for k in pts.size():
		pts[k] = pts[k] * sc
	info["closed"] = closed
	return {"pts": pts, "info": info}


static func _diag(pts: PackedVector2Array) -> float:
	var r := _bbox(pts)
	return r.size.length()


static func _bbox(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	return Rect2(mn, mx - mn)


static func _centroid(pts: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	return c / float(maxi(1, pts.size()))


func _shift_start(pts: PackedVector2Array, frac: float) -> PackedVector2Array:
	# drop the closing overlap, rotate the start, close again
	var n := pts.size()
	var total := GlyphShapes.length(pts)
	var cut := n - 1
	var acc := 0.0
	for k in range(1, n):
		acc += pts[k].distance_to(pts[k - 1])
		if acc > total * 0.85 and pts[k].distance_to(pts[0]) < pts[cut].distance_to(pts[0]):
			cut = k
	var ring := pts.slice(0, cut + 1)
	var j := clampi(int(frac * ring.size()), 1, ring.size() - 2)
	# people start a shape with corners at a corner: snap to the nearest sharp turn, if there is one
	var best_c := -1
	var best_d := 1 << 30
	for k in range(2, ring.size() - 2):
		var a := ring[k] - ring[k - 2]
		var b := ring[k + 2] - ring[k]
		if a.length() > 1e-6 and b.length() > 1e-6 and absf(a.angle_to(b)) > deg_to_rad(50.0) and absi(k - j) < best_d:
			best_d = absi(k - j)
			best_c = k
	if best_c > 0:
		j = best_c
	var out := ring.slice(j)
	out.append_array(ring.slice(1, j + 1))
	# a small overlap past the start, like a real closing motion
	var m := mini(3, out.size() - 1)
	for k in range(1, m + 1):
		out.append(out[k])
	return out


func _wobble(pts: PackedVector2Array, amp: float) -> PackedVector2Array:
	if amp <= 0.0:
		return pts
	var total := maxf(GlyphShapes.length(pts), 1e-6)
	var dg := _diag(pts)
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var am := [_gauss(), _gauss() * 0.6, _gauss(), _gauss() * 0.6]
	var out := PackedVector2Array()
	var s := 0.0
	for k in pts.size():
		if k > 0:
			s += pts[k].distance_to(pts[k - 1])
		var u := s / total
		var off := Vector2(am[0] * sin(TAU * 1.3 * u + ph[0]) + am[1] * sin(TAU * 3.1 * u + ph[1]),
			am[2] * sin(TAU * 1.7 * u + ph[2]) + am[3] * sin(TAU * 2.9 * u + ph[3]))
		out.append(pts[k] + off * amp * dg)
	return out


func _start_hook(pts: PackedVector2Array, amp: float) -> PackedVector2Array:
	var dg := _diag(pts)
	var dir := (pts[mini(3, pts.size() - 1)] - pts[0]).normalized()
	var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p0 := pts[0] + (side - dir * 0.5) * amp * dg
	var out := PackedVector2Array([p0, p0.lerp(pts[0], 0.5) + side * amp * dg * 0.2])
	out.append_array(pts)
	return out


# --- the whole stroke ------------------------------------------------------------------------------------------------

func draw(spec: Dictionary) -> Stroke:
	var screen: Vector2 = spec.get("screen", SCREEN)
	var h := screen.y
	var noise: float = float(spec.get("noise", 1.0))
	var hz: float = float(spec.get("hz", 120.0))
	var symbols: Array = spec.get("symbols", [])
	if symbols.is_empty() and spec.has("symbol"):
		symbols = [spec["symbol"]]
	var ending: String = spec.get("ending", "burst")
	var hand: int = int(spec.get("hand", Stroke.Hand.RIGHT))
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.845)
	st.hand = hand
	st.dominant_hand = int(spec.get("dominant", hand))
	last_info = {"glyphs": [], "ending": ending}
	if ending == "echo" or symbols.is_empty():
		return _echo(st, spec, hz)
	var speed: float = float(spec.get("speed", rng.randf_range(1.0, 1.7)))
	var polarity: String = spec.get("polarity", "normal")
	# --- the plan: a list of moves {pts, speed} and stops {stop: seconds}
	var plan: Array = []
	var pen := Vector2.ZERO
	var glyph_boxes: Array = []
	var last_glyph: PackedVector2Array = PackedVector2Array()
	for gi in symbols.size():
		var size_frac: float = float(spec.get("size", rng.randf_range(0.17, 0.32)))
		if gi > 0 and spec.has("size2"):
			size_frac = float(spec["size2"])
		var g := glyph_path(String(symbols[gi]), size_frac, noise, polarity if gi == 0 or spec.get("polarity_all", false) else "normal", h)
		var pts: PackedVector2Array = g["pts"]
		var off := pen - pts[0]
		for k in pts.size():
			pts[k] += off
		(last_info["glyphs"] as Array).append(g["info"])
		glyph_boxes.append(_bbox(pts))
		var ndots: int = int(spec.get("dots", 0)) if gi == 0 else (int(spec.get("dots2", 0)) if gi == 1 else 0)
		_plan_glyph(plan, pts, ndots, speed)
		pen = pts[pts.size() - 1]
		last_glyph = pts
		if gi < symbols.size() - 1:
			plan.append({"stop": float(spec.get("comma_s", rng.randf_range(0.5, 0.75)))})
	var gbox: Rect2 = glyph_boxes[glyph_boxes.size() - 1]
	var gdiag := gbox.size.length()
	# loops between the glyph and the ending
	var nloops: int = int(spec.get("loops", 0))
	if nloops > 0:
		var lp := _loops(last_glyph, nloops, gdiag)
		plan.append({"pts": lp, "speed": speed * 0.9})
		pen = lp[lp.size() - 1]
	var charge: float = float(spec.get("charge_s", 0.0))
	var final_hold := 0.0
	if ending == "burst":
		final_hold = charge
	else:
		if charge > 0.0:
			plan.append({"stop": charge})
		var tail := _tail(ending, last_glyph, pen, gbox, st, hand, noise)
		plan.append({"pts": tail, "speed": speed * rng.randf_range(1.8, 2.8), "tail": true})
		pen = tail[tail.size() - 1]
		if ending == "beam":
			final_hold = float(spec.get("beam_hold_s", rng.randf_range(0.5, 0.9)))
	# --- place on screen: the release relative to the crosshair decides the arc
	var all_pts := PackedVector2Array()
	for m: Dictionary in plan:
		if m.has("pts"):
			all_pts.append_array(m["pts"])
	var box := _bbox(all_pts)
	var arc: bool = spec.get("arc", false)
	var release_y: float = st.crosshair.y - rng.randf_range(0.06, 0.16) * h if arc else st.crosshair.y + rng.randf_range(0.0, 0.1) * h
	var shift := Vector2(st.crosshair.x + rng.randf_range(-0.15, 0.15) * h - box.get_center().x, release_y - pen.y)
	if spec.has("center"):
		shift = (spec["center"] as Vector2) - box.get_center()
	# keep it on screen
	var nb := Rect2(box.position + shift, box.size)
	shift.x += maxf(0.0, 4.0 - nb.position.x) - maxf(0.0, nb.end.x - (screen.x - 4.0))
	shift.y += maxf(0.0, 4.0 - nb.position.y) - maxf(0.0, nb.end.y - (screen.y - 4.0))
	for m: Dictionary in plan:
		if m.has("pts"):
			var p: PackedVector2Array = m["pts"]
			for k in p.size():
				p[k] += shift
			m["pts"] = p
	# --- time it
	var events: bool = spec.get("events", false)
	var hold_gap: bool = spec.get("hold_as_gap", rng.randf() < 0.5)
	_sample(st, plan, speed * h, hz, noise, events, h)
	var last_t: float = st.times[st.times.size() - 1]
	if final_hold > 0.0 and not hold_gap and not events:
		var p_end := st.points[st.points.size() - 1]
		var n_hold := int(final_hold * hz)
		for k in n_hold:
			st.add(p_end + Vector2(rng.randfn(0.0, 0.15), rng.randfn(0.0, 0.15)) * noise, last_t + float(k + 1) / hz)
		last_t = st.times[st.times.size() - 1]
		st.released_at = last_t + 0.5 / hz
	else:
		st.released_at = last_t + final_hold + 0.5 / hz
	last_info["glyph_boxes"] = glyph_boxes
	last_info["shift"] = shift
	return st


func _plan_glyph(plan: Array, pts: PackedVector2Array, ndots: int, speed: float) -> void:
	if ndots <= 0:
		plan.append({"pts": pts, "speed": speed})
		return
	# split at dot positions spread over the middle of the glyph
	var total := GlyphShapes.length(pts)
	var fracs: Array = []
	for k in ndots:
		var base := (float(k) + 1.0) / (float(ndots) + 1.0)
		fracs.append(clampf(base + rng.randf_range(-0.06, 0.06), 0.15, 0.85))
	fracs.sort()
	var start := 0
	var acc := 0.0
	var fi := 0
	for k in range(1, pts.size()):
		acc += pts[k].distance_to(pts[k - 1])
		if fi < fracs.size() and acc >= float(fracs[fi]) * total:
			plan.append({"pts": pts.slice(start, k + 1), "speed": speed})
			plan.append({"stop": rng.randf_range(0.16, 0.27)})
			start = k
			fi += 1
	plan.append({"pts": pts.slice(start), "speed": speed})


func _loops(glyph: PackedVector2Array, n: int, gdiag: float) -> PackedVector2Array:
	var p := glyph[glyph.size() - 1]
	var dir := (p - glyph[maxi(0, glyph.size() - 4)]).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var r := gdiag * rng.randf_range(0.08, 0.12)
	var sgn := 1.0 if rng.randf() < 0.5 else -1.0
	var out := PackedVector2Array([p])
	var ang0 := dir.angle() - sgn * PI * 0.5
	var ctr := p - Vector2(cos(ang0), sin(ang0)) * r
	var steps := 28
	for li in n:
		for k in range(1, steps + 1):
			var a := ang0 + sgn * TAU * float(k) / float(steps)
			var drift := dir * r * 0.9 * (float(li) + float(k) / float(steps))
			out.append(ctr + drift + Vector2(cos(a), sin(a)) * r)
	# leave along the old direction
	out.append(out[out.size() - 1] + dir * r * 0.6)
	return out


func _tail(ending: String, glyph: PackedVector2Array, pen: Vector2, gbox: Rect2, st: Stroke, hand: int, noise: float) -> PackedVector2Array:
	var gdiag := gbox.size.length()
	var end_dir := (glyph[glyph.size() - 1] - glyph[maxi(0, glyph.size() - 5)]).normalized()
	var out := PackedVector2Array([pen])
	var jit := deg_to_rad(6.0) * noise
	match ending:
		"bolt", "beam":
			# a straight flick on a diagonal (not the wall band, not the rune / raise cones)
			var up_right := hand == Stroke.Hand.RIGHT
			if rng.randf() < 0.3:
				up_right = not up_right
			var deg := rng.randf_range(30.0, 55.0)
			if not up_right:
				deg = 180.0 - deg
			if rng.randf() < 0.2:
				deg = -deg   # a downward diagonal
			var a := deg_to_rad(deg) + rng.randf_range(-1.0, 1.0) * jit * 0.5
			var d := Vector2(cos(a), -sin(a))
			_line_to(out, pen + d * gdiag * rng.randf_range(0.5, 0.9), 10)
			last_info["ending_dir_deg"] = deg
		"wall":
			var dx := -1.0 if end_dir.x > 0.3 else (1.0 if end_dir.x < -0.3 else (1.0 if rng.randf() < 0.5 else -1.0))
			var a := deg_to_rad(rng.randf_range(-8.0, 8.0))
			var d := Vector2(dx * cos(a), sin(a))
			_line_to(out, pen + d * gbox.size.x * rng.randf_range(0.85, 1.3), 14)
		"rune", "raise":
			var a := deg_to_rad(rng.randf_range(-12.0, 12.0))
			var d := Vector2(sin(a), cos(a)) * (1.0 if ending == "rune" else -1.0)
			_line_to(out, pen + d * gdiag * rng.randf_range(0.4, 0.7), 10)
		"nova":
			var c := gbox.get_center()
			var rad := gdiag * 0.5 * rng.randf_range(1.1, 1.3)
			var a0 := (pen - c).angle()
			var r0 := (pen - c).length()
			var sgn := 1.0 if rng.randf() < 0.5 else -1.0
			var span := TAU * rng.randf_range(1.03, 1.12)
			var steps := 60
			for k in range(1, steps + 1):
				var u := float(k) / float(steps)
				var rr := lerpf(r0, rad, minf(1.0, u * 5.0))
				var a := a0 + sgn * span * u
				out.append(c + Vector2(cos(a), sin(a)) * rr * (1.0 + 0.03 * noise * sin(7.0 * u)))
		"imbue":
			# out a little, a tight U-turn, then back toward the caster (the stroke ends up near the crosshair, so the
			# caster is in the crosshair -> caster direction; the pen is still in stroke-local coordinates here)
			var to_caster := (st.caster_screen - st.crosshair).normalized()
			var a := (-to_caster).angle() + rng.randf_range(-0.4, 0.4)
			var d := Vector2(cos(a), sin(a))
			var p1 := pen + d * gdiag * rng.randf_range(0.25, 0.4)
			_line_to(out, p1, 6)
			var back := to_caster
			var side := Vector2(-d.y, d.x)
			if side.dot(back) < 0.0:
				side = -side
			var r := gdiag * 0.06
			for k in range(1, 7):
				var u := float(k) / 6.0
				out.append(p1 + d * r * sin(PI * u) + side * r * (1.0 - cos(PI * u)))
			var p2 := out[out.size() - 1]
			_line_to(out, p2 + back.rotated(rng.randf_range(-0.2, 0.2)) * gdiag * rng.randf_range(0.45, 0.7), 8)
	return out


static func _line_to(out: PackedVector2Array, p: Vector2, steps: int) -> void:
	var a := out[out.size() - 1]
	for k in range(1, steps + 1):
		out.append(a.lerp(p, float(k) / float(steps)))


## Walk the plan at the given speeds and sample the pen at hz (with stops as stationary samples or time gaps).
func _sample(st: Stroke, plan: Array, base_px_s: float, hz: float, noise: float, events: bool, h: float) -> void:
	var dt := 1.0 / hz
	var t := 0.0
	var jitter_px := 0.55 * noise
	var first := true
	var wob_phase := rng.randf() * TAU
	for m: Dictionary in plan:
		if m.has("stop"):
			var dur: float = m["stop"]
			var p := st.points[st.points.size() - 1] if st.size() > 0 else Vector2.ZERO
			if events:
				t += dur
			else:
				var n := int(round(dur / dt))
				for k in n:
					t += dt
					st.add(p + Vector2(rng.randfn(0.0, 0.12), rng.randfn(0.0, 0.12)) * noise, t)
			continue
		var pts: PackedVector2Array = m["pts"]
		var v_px: float = float(m["speed"]) * h
		var is_tail: bool = m.get("tail", false)
		# arc length and a speed profile: slower in tight turns, faster on straights (+ a slow random drift)
		var n := pts.size()
		var cum := PackedFloat32Array()
		cum.resize(n)
		cum[0] = 0.0
		for k in range(1, n):
			cum[k] = cum[k - 1] + pts[k].distance_to(pts[k - 1])
		var total := cum[n - 1]
		if total <= 1e-6:
			continue
		var prof := PackedFloat32Array()
		prof.resize(n)
		for k in n:
			var a := pts[maxi(0, k - 2)]
			var b := pts[k]
			var c := pts[mini(n - 1, k + 2)]
			var turn := absf((b - a).angle_to(c - b)) if (b - a).length() > 1e-6 and (c - b).length() > 1e-6 else 0.0
			var f := lerpf(1.15, 0.45, clampf(turn / (PI * 0.6), 0.0, 1.0))
			if is_tail:
				f = lerpf(0.7, 1.1, clampf(cum[k] / total * 3.0, 0.0, 1.0))
			prof[k] = f
		# normalise the profile so the mean speed over the path is v_px
		var mean_inv := 0.0
		for k in range(1, n):
			mean_inv += (cum[k] - cum[k - 1]) / maxf(prof[k], 0.1)
		var scale_v := mean_inv / total
		var s := 0.0
		var seg := 1
		if first:
			st.add(pts[0], 0.0)
			first = false
		var guard := 0
		while s < total and guard < 20000:
			guard += 1
			while seg < n - 1 and cum[seg] < s:
				seg += 1
			var f2: float = prof[seg] * (1.0 + 0.12 * noise * sin(TAU * 1.7 * t + wob_phase))
			s += v_px * scale_v * f2 * dt
			t += dt
			var ss := minf(s, total)
			while seg < n - 1 and cum[seg] < ss:
				seg += 1
			var k0 := maxi(0, seg - 1)
			var seg_len := cum[seg] - cum[k0]
			var u := (ss - cum[k0]) / seg_len if seg_len > 1e-9 else 1.0
			var p := pts[k0].lerp(pts[seg], u)
			st.add(p + Vector2(rng.randfn(0.0, jitter_px), rng.randfn(0.0, jitter_px)), t)


func _echo(st: Stroke, spec: Dictionary, hz: float) -> Stroke:
	var p: Vector2 = spec.get("center", st.crosshair + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)))
	var dur: float = float(spec.get("duration", rng.randf_range(0.08, 0.6)))
	var n := maxi(2, int(dur * hz))
	var drift := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * st.screen_height() * 0.012
	for k in n:
		var u := float(k) / float(n - 1)
		st.add(p + drift * u + Vector2(rng.randfn(0.0, 0.4), rng.randfn(0.0, 0.4)), float(k) / hz)
	st.released_at = st.times[st.times.size() - 1] + 0.5 / hz
	last_info = {"glyphs": [], "ending": "echo"}
	return st
