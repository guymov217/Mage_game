extends RefCounted
## A FOURTH hand model for the recognizer, built for Guy's playtest report (23 Dec: "Ray and Bolt keep getting mixed up
## because a player does not draw them perfectly"). StrokeSynth (the builder's hand) and PenHand (round 2) draw the glyph
## well enough but both end a Bolt with a clean release and a Beam with a clean 0.5..0.9 s hold, so the boundary
## between the two (casting.beam_hold_s) is never visited. This hand draws what a real mouse hand does:
##
##   GLYPH   StrokeSynth.glyph_path (its shape variants), then a player's extra errors, each scaled by `level`
##           (0 = careful, 1 = a typical player, 2 = sloppy): tilt up to +-25 deg, squash, an under-closed (or
##           over-closed) closed shape, a partial last stroke, an overshoot at the end, a lead-in tail at the start.
##   TAILS   every ending of data/endings.json, with human spreads: the flick's angle, length, bow, a rounded corner
##           blending the glyph's last line into the flick, a little rebound curl at its end; a Wall's tilt; a Rune's /
##           Raise's cone; a Nova loop that under- or over-closes and is not round; an Imbue hook drawn short; Mark /
##           Tether / Orbit from StrokeSynth's form tails, tilted.
##   TIMING  minimum-jerk flicks (accelerate, decelerate), slower in the glyph's corners, a drifting pace; the RELEASE
##           after the last movement (dwell) drawn from a human distribution unless given: released while still moving,
##           a quick release, a slow one. A Beam's hold has a hand that is not still: a slow drift and, sometimes, a slip
##           of a few pixels.
##   MOUSE   the real input path: a polled mouse (125 / 500 / 1000 Hz) that reports only when the cursor moved
##           (CasterInput.pen_to), integer counts times the draw sensitivity (MouseSensitivity 50..200%: the same hand
##           motion makes a glyph half or twice the size, in steps of `gain` px), a 8..11 Hz tremor and sensor noise.
##
## draw(spec) -> Stroke. spec: symbol (String), ending (data/endings.json id, default burst), level (default 1.0),
##   and overrides: gain, size (glyph diagonal / screen height before the gain), rot_deg (extra glyph tilt),
##   dwell_s (seconds between the last movement and the release; for a Beam the hold), release_in_motion (bool),
##   slip_px (a Beam hold's slip), drift_px_s (a Beam hold's drift speed), flick_deg (a Bolt / Beam flick angle above
##   the horizontal, screen y down), blend / end_curl (bool: force the flick's rounded corner / its rebound curl),
##   slip_at_s (when the Beam hold's slip comes), nova_r (ring radius x the glyph's half-diagonal), nova_aspect,
##   nova_sweep_deg, imbue_out / imbue_back (the hook's legs x the glyph's diagonal), tremor_px (the hand's 8..11 Hz
##   tremor amplitude, px), poll_hz, screen (Vector2),
##   beam_cue (bool, default false: the Beam's hold is a hand's own guess, 0.4 .. 1.0 s): the hand watches the hold ring
##   (WandTrace.hold_ring) and lets go a reaction time after it closes: casting.beam_hold_s + a log-normal reaction with
##   median 0.22 s, kept within 0.12 .. 0.45 s, drawn from a generator of its own, so the stroke is otherwise the same,
##   gamepad (bool: a stick: no tremor, no drift and no slip at rest), mirror (bool: the stroke of a left-handed player,
##   x turned over, hand and dominant_hand LEFT).
## last: what was drawn ({gain, size, rot, dwell, in_motion, flick_deg, poll_hz, errors: Array of the errors applied}).
## Deterministic: one seeded RandomNumberGenerator (and the seeded StrokeSynth it borrows shapes from).

const SCREEN := Vector2(1600, 900)
const GAINS := [0.5, 0.75, 1.0, 1.0, 1.0, 1.0, 1.25, 1.5, 2.0]

var rng := RandomNumberGenerator.new()
var synth: StrokeSynth
var last: Dictionary = {}
var _force: Dictionary = {}   ## this draw's forced choices (blend, end_curl)


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	synth = StrokeSynth.new(seed_value * 7919 + 13)


func _n(sd: float) -> float:
	return rng.randfn(0.0, sd)


func _u(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func _chance(p: float) -> bool:
	return rng.randf() < p


static func _bbox(pts: PackedVector2Array) -> Rect2:
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	return Rect2(mn, mx - mn)


static func _len(pts: PackedVector2Array) -> float:
	var s := 0.0
	for k in range(1, pts.size()):
		s += pts[k].distance_to(pts[k - 1])
	return s


## The first `keep` share of a polyline by length.
static func _trim(pts: PackedVector2Array, keep: float) -> PackedVector2Array:
	var total := _len(pts)
	var want := total * clampf(keep, 0.05, 1.0)
	var out := PackedVector2Array([pts[0]])
	var acc := 0.0
	for k in range(1, pts.size()):
		var d := pts[k].distance_to(pts[k - 1])
		if acc + d >= want:
			out.append(pts[k - 1].lerp(pts[k], (want - acc) / maxf(d, 1e-6)))
			return out
		acc += d
		out.append(pts[k])
	return out


static func _end_dir(pts: PackedVector2Array) -> Vector2:
	var n := pts.size()
	var d := pts[n - 1] - pts[maxi(0, n - 5)]
	return d.normalized() if d.length() > 1e-6 else Vector2.RIGHT


static func _line(a: Vector2, b: Vector2, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, steps + 1):
		out.append(a.lerp(b, float(k) / float(steps)))
	return out


# =====================================================================================================================
# the glyph

func _glyph(sym: String, size_frac: float, level: float, h: float, spec: Dictionary, errors: Array) -> PackedVector2Array:
	var g := synth.glyph_path(sym, size_frac, minf(level, 1.5), "normal", h)
	var pts: PackedVector2Array = g["pts"]
	var closed: bool = (g["info"] as Dictionary).get("closed", false)
	var diag := _bbox(pts).size.length()
	var ctr := _bbox(pts).get_center()
	# tilt and squash (beyond StrokeSynth's own +-12 deg)
	var rot: float = float(spec.get("rot_deg", clampf(_n(9.0 * level), -25.0, 25.0)))
	var asp := 1.0 + clampf(_n(0.08 * level), -0.2, 0.2)
	for k in pts.size():
		var q := pts[k] - ctr
		pts[k] = Vector2(q.x * asp, q.y / asp).rotated(deg_to_rad(rot))
	last["rot"] = rot
	if absf(rot) > 12.0:
		errors.append("tilt")
	# a closed shape left open, or closed past its start
	if closed and level > 0.0:
		if _chance(0.5):
			var gap := _u(0.02, 0.1 * level)
			pts = _trim(pts, 1.0 - gap)
			if gap > 0.05:
				errors.append("open")
		elif _chance(0.4):
			var d := _end_dir(pts)
			pts.append(pts[pts.size() - 1] + d * _u(0.02, 0.06) * level * diag)
	# a partial last stroke (the hand moves on to the ending too soon)
	if level > 0.0 and _chance(0.08 * level):
		pts = _trim(pts, 1.0 - _u(0.04, 0.12))
		errors.append("partial")
	# overshoot past the glyph's end
	if level > 0.0 and _chance(0.3 * level):
		var d2 := _end_dir(pts)
		pts.append(pts[pts.size() - 1] + d2 * _u(0.02, 0.08) * diag)
		errors.append("overshoot")
	# a lead-in tail at the start (the pen lands, then finds the glyph)
	if level > 0.0 and _chance(0.25 * level):
		var a := _u(0.0, TAU)
		var lead := pts[0] + Vector2(cos(a), sin(a)) * _u(0.05, 0.12) * diag
		var head := _line(lead, pts[0], 4)
		head.remove_at(head.size() - 1)
		head.append_array(pts)
		pts = head
		errors.append("lead_in")
	return pts


# =====================================================================================================================
# the endings: Array of moves {pts, kind: "glyph" | "flick" | "loop", dur?} and {stop: s}

func _flick_dir(spec: Dictionary, level: float) -> float:
	if spec.has("flick_deg"):
		return float(spec["flick_deg"])
	var deg := 45.0 + _n(11.0 * maxf(level, 0.3))
	if _chance(0.3):
		deg = 180.0 - deg     # up-left
	if _chance(0.15):
		deg = -deg            # a downward diagonal
	return deg


## A flick from `pen` at `deg` above the horizontal, `length` px: a slight bow, a corner rounded from the glyph's last
## direction, sometimes a small rebound curl at its end.
func _flick(pen: Vector2, deg: float, length: float, end_dir: Vector2, level: float, errors: Array) -> PackedVector2Array:
	var d := Vector2(cos(deg_to_rad(deg)), -sin(deg_to_rad(deg)))
	var side := Vector2(-d.y, d.x)
	var bow := _n(0.035 * level) * length
	var out := PackedVector2Array([pen])
	var blend: bool = bool(_force.get("blend", level > 0.0 and _chance(0.35 * level)))
	if blend:
		errors.append("blend_corner")
	var steps := 16
	for k in range(1, steps + 1):
		var u := float(k) / float(steps)
		var p := pen + d * length * u + side * bow * sin(PI * u)
		if blend:
			# the hand rounds the corner: the flick's first third still carries the glyph's last direction
			p += end_dir * length * 0.1 * sin(PI * clampf(u / 0.3, 0.0, 1.0))
		out.append(p)
	if bool(_force.get("end_curl", level > 0.0 and _chance(0.2 * level))):
		var curl := d.rotated(deg_to_rad(_u(90.0, 130.0) * (1.0 if _chance(0.5) else -1.0)))
		var tip := out[out.size() - 1]
		out.append(tip + (d * 0.5 + curl * 0.5).normalized() * length * 0.03)
		out.append(tip + curl * length * _u(0.04, 0.08))
		errors.append("end_curl")
	return out


func _tail(ending: String, glyph: PackedVector2Array, level: float, h: float, spec: Dictionary, errors: Array, st: Stroke) -> Array:
	var gbox := _bbox(glyph)
	var gdiag := gbox.size.length()
	var pen := glyph[glyph.size() - 1]
	var ed := _end_dir(glyph)
	var moves: Array = []
	match ending:
		"bolt", "beam":
			var deg := _flick_dir(spec, level)
			last["flick_deg"] = deg
			moves.append({"pts": _flick(pen, deg, maxf(_u(0.4, 1.0) * gdiag, 0.05 * h), ed, level, errors), "kind": "flick"})
		"wall":
			var dx := -1.0 if ed.x > 0.3 else (1.0 if ed.x < -0.3 else (1.0 if _chance(0.5) else -1.0))
			var deg2 := (0.0 if dx > 0.0 else 180.0) + _n(7.0 * level)
			last["flick_deg"] = deg2
			var length := maxf(_u(0.7, 1.3) * gbox.size.x, 0.3 * gdiag)
			moves.append({"pts": _flick(pen, deg2, length, ed, level * 0.5, errors), "kind": "flick"})
		"rune", "raise":
			var deg3 := (-90.0 if ending == "rune" else 90.0) + _n(10.0 * level)
			last["flick_deg"] = deg3
			moves.append({"pts": _flick(pen, deg3, _u(0.35, 0.75) * gdiag, ed, level * 0.5, errors), "kind": "flick"})
		"nova":
			var c := gbox.get_center() + Vector2(_n(0.06), _n(0.06)) * gdiag * level
			var rx := gdiag * 0.5 * float(spec.get("nova_r", _u(1.0, 1.35)))
			var ry := rx * float(spec.get("nova_aspect", clampf(1.0 + _n(0.12 * level), 0.75, 1.25)))
			var a0 := (pen - c).angle()
			var r0 := (pen - c).length()
			var sgn := 1.0 if _chance(0.5) else -1.0
			var sweep := deg_to_rad(float(spec.get("nova_sweep_deg", _u(360.0 - 40.0 * level, 380.0 + 20.0 * level))))
			if rad_to_deg(sweep) < 350.0:
				errors.append("open")
			var ring := PackedVector2Array([pen])
			for k in range(1, 61):
				var u := float(k) / 60.0
				var a := a0 + sgn * sweep * u
				var w := minf(1.0, u * 5.0)
				var rr := Vector2(lerpf(r0, rx, w), lerpf(r0, ry, w))
				ring.append(c + Vector2(cos(a) * rr.x, sin(a) * rr.y))
			moves.append({"pts": ring, "kind": "loop"})
		"imbue":
			var to_caster := (st.caster_screen - st.crosshair).normalized()
			var a := (-to_caster).angle() + _n(0.25 * level)
			var d := Vector2(cos(a), sin(a))
			var p1 := pen + d * gdiag * float(spec.get("imbue_out", _u(0.2, 0.4)))
			var hook := _line(pen, p1, 6)
			var side := Vector2(-d.y, d.x)
			if side.dot(to_caster) < 0.0:
				side = -side
			var r := gdiag * _u(0.04, 0.08)
			for k in range(1, 7):
				var u := float(k) / 6.0
				hook.append(p1 + d * r * sin(PI * u) + side * r * (1.0 - cos(PI * u)))
			var back := _u(0.35, 0.7)
			if spec.has("imbue_back"):
				back = float(spec["imbue_back"])
			elif level > 0.0 and _chance(0.3 * level):
				back = _u(0.2, 0.35)
				errors.append("short_hook")
			var p2 := hook[hook.size() - 1]
			var tail_back := _line(p2, p2 + to_caster.rotated(_n(0.2 * level)) * gdiag * back, 8)
			tail_back.remove_at(0)
			hook.append_array(tail_back)
			moves.append({"pts": hook, "kind": "flick"})
		"mark", "tether", "orbit":
			var fspec := {}
			var spd := _u(0.9, 1.5)
			if ending == "mark" and Recognizer.ends_going_down(glyph):
				# the card's rule: stop, then tick; a hurried hand stops too briefly
				var tp := _u(0.15, 0.3)
				if level > 0.0 and _chance(0.15 * level):
					tp = _u(0.05, 0.12)
					errors.append("short_stop")
				moves.append({"stop": tp})
			var fm: Array = synth._form_tail(ending, glyph, pen, gbox, st, Stroke.Hand.RIGHT, minf(level, 1.5), spd, fspec)
			var tilt := deg_to_rad(_n(8.0 * level))
			for m: Dictionary in fm:
				if m.has("pts"):
					var mp: PackedVector2Array = m["pts"]
					for k in mp.size():
						mp[k] = pen + (mp[k] - pen).rotated(tilt)
					moves.append({"pts": mp, "kind": "flick" if bool(m.get("tail", false)) else "loop"})
				else:
					moves.append(m)
	return moves


# =====================================================================================================================
# the whole stroke

func draw(spec: Dictionary) -> Stroke:
	var screen: Vector2 = spec.get("screen", SCREEN)
	var h := screen.y
	var level: float = float(spec.get("level", 1.0))
	var sym: String = spec.get("symbol", "M")
	var ending: String = spec.get("ending", "burst")
	var errors: Array = []
	last = {"errors": errors}
	_force = {}
	for k: String in ["blend", "end_curl"]:
		if spec.has(k):
			_force[k] = spec[k]
	var gain: float = float(spec.get("gain", GAINS[rng.randi_range(0, GAINS.size() - 1)] if level > 0.0 else 1.0))
	var size_hand: float = float(spec.get("size", _u(0.14, 0.32)))
	var size_frac := clampf(size_hand * gain, 0.06, 0.6)
	last["gain"] = gain
	last["size"] = size_frac
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.845)
	st.hand = Stroke.Hand.RIGHT
	st.dominant_hand = Stroke.Hand.RIGHT
	var glyph := _glyph(sym, size_frac, level, h, spec, errors)
	var moves: Array = [{"pts": glyph, "kind": "glyph"}]
	if ending != "burst":
		moves.append_array(_tail(ending, glyph, level, h, spec, errors, st))
	# place: the release near the crosshair (the arc is not studied here)
	var all := PackedVector2Array()
	for m: Dictionary in moves:
		if m.has("pts"):
			all.append_array(m["pts"])
	var box := _bbox(all)
	var shift := st.crosshair - box.get_center() + Vector2(_n(0.05), _n(0.03)) * h
	var nb := Rect2(box.position + shift, box.size)
	shift.x += maxf(0.0, 4.0 - nb.position.x) - maxf(0.0, nb.end.x - (screen.x - 4.0))
	shift.y += maxf(0.0, 4.0 - nb.position.y) - maxf(0.0, nb.end.y - (screen.y - 4.0))
	for m: Dictionary in moves:
		if m.has("pts"):
			var p: PackedVector2Array = m["pts"]
			for k in p.size():
				p[k] += shift
			m["pts"] = p
	# --- the timeline of the hand: [pos, t] -------------------------------------------------------------------------
	var tl: Array = []
	var t := _u(0.0, 0.12)           # the press, then a short lead before the hand moves
	var glyph_speed := _u(0.6, 1.6) * h          # px / s
	var start: Vector2 = (moves[0]["pts"] as PackedVector2Array)[0]
	tl.append([start, 0.0])
	tl.append([start, t])
	var in_motion := false
	var dwell := 0.0
	for mi in moves.size():
		var m: Dictionary = moves[mi]
		if m.has("stop"):
			t += float(m["stop"])
			tl.append([(tl[tl.size() - 1] as Array)[0], t])
			continue
		var pts: PackedVector2Array = m["pts"]
		var kind: String = m["kind"]
		var n := pts.size()
		if n < 2:
			continue
		var cum := PackedFloat32Array([0.0])
		for k in range(1, n):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		var total := cum[n - 1]
		if total <= 1e-6:
			continue
		if kind == "flick":
			# minimum jerk: the hand accelerates into the flick and decelerates out of it
			var dur := clampf(total / (_u(1.8, 3.4) * h) * 1.875, 0.06, 0.4)
			var is_last := mi == moves.size() - 1
			var cut := 1.0
			if is_last and (ending == "bolt" or ending == "wall" or ending == "rune" or ending == "raise" or ending == "imbue"):
				in_motion = bool(spec.get("release_in_motion", _chance(0.3)))
				if spec.has("dwell_s") and not spec.has("release_in_motion"):
					in_motion = false
				if in_motion:
					cut = _u(0.8, 0.95)     # the button comes up before the hand has stopped
			var steps := maxi(12, int(dur * 1000.0))
			for k in range(1, steps + 1):
				var u := float(k) / float(steps) * cut
				var e := u * u * u * (10.0 - 15.0 * u + 6.0 * u * u)
				tl.append([_at(pts, cum, e * total), t + u * dur])
			t += dur * cut
		else:
			# glyphs and loops: slower in turns, a drifting pace
			var v := glyph_speed * (1.0 if kind == "glyph" else _u(0.7, 1.1))
			var prof := PackedFloat32Array()
			for k in n:
				var a := pts[maxi(0, k - 2)]
				var b := pts[k]
				var c := pts[mini(n - 1, k + 2)]
				var turn := absf((b - a).angle_to(c - b)) if (b - a).length() > 1e-6 and (c - b).length() > 1e-6 else 0.0
				prof.append(lerpf(1.15, 0.45, clampf(turn / (PI * 0.6), 0.0, 1.0)))
			var ph := _u(0.0, TAU)
			var s := 0.0
			var seg := 1
			var guard := 0
			while s < total and guard < 40000:
				guard += 1
				while seg < n - 1 and cum[seg] < s:
					seg += 1
				var f: float = prof[seg] * (1.0 + 0.15 * level * sin(TAU * 1.3 * t + ph))
				s = minf(total, s + v * f * 0.001)
				t += 0.001
				tl.append([_at(pts, cum, s), t])
	# --- the release ------------------------------------------------------------------------------------------------
	var end_p: Vector2 = (tl[tl.size() - 1] as Array)[0]
	if ending == "beam":
		var state := rng.state
		dwell = float(spec.get("dwell_s", _u(0.4, 1.0)))
		if bool(spec.get("beam_cue", false)):
			var react := RandomNumberGenerator.new()
			react.seed = hash([state, "beam_cue"])
			dwell = Tuning.f("casting.beam_hold_s") + clampf(0.22 * exp(react.randfn(0.0, 0.35)), 0.12, 0.45)
		var drift_v: float = float(spec.get("drift_px_s", absf(_n(6.0 * level))))
		var dd := Vector2.from_angle(_u(0.0, TAU))
		var slip: float = float(spec.get("slip_px", _u(3.0, 10.0) if (level > 0.0 and _chance(0.25 * level)) else 0.0))
		var slip_at: float = float(spec.get("slip_at_s", _u(0.15, 0.85) * dwell))
		var slip_d := Vector2.from_angle(_u(0.0, TAU))
		if bool(spec.get("gamepad", false)):
			drift_v = 0.0
			slip = 0.0
		if slip > 0.0:
			errors.append("hold_slip")
		var k := 0
		var t0 := t
		while t < t0 + dwell:
			t += 0.001
			k += 1
			var p := end_p + dd * drift_v * (t - t0)
			if t - t0 > slip_at:
				p += slip_d * slip * clampf((t - t0 - slip_at) / 0.04, 0.0, 1.0)
			tl.append([p, t])
	elif not in_motion:
		if spec.has("dwell_s"):
			dwell = float(spec["dwell_s"])
		else:
			# a quick release (most), a slow one (some), a long rest (a few): the hand has no idea a hold means anything
			var r := rng.randf()
			dwell = _u(0.02, 0.18) if r < 0.65 else (_u(0.18, 0.3) if r < 0.92 else _u(0.3, 0.5))
		t += dwell
		tl.append([end_p, t])
	last["dwell"] = dwell
	last["in_motion"] = in_motion
	st = _mouse(st, tl, t, gain, level, spec)
	return _mirrored(st) if bool(spec.get("mirror", false)) else st


## The same stroke drawn by a left-handed player: turned over left to right.
static func _mirrored(st: Stroke) -> Stroke:
	var w := st.screen_size.x
	for k in st.points.size():
		st.points[k] = Vector2(w - st.points[k].x, st.points[k].y)
	st.crosshair.x = w - st.crosshair.x
	st.caster_screen.x = w - st.caster_screen.x
	st.hand = Stroke.Hand.LEFT
	st.dominant_hand = Stroke.Hand.LEFT
	return st


static func _at(pts: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Vector2:
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if cum[mid] < s:
			lo = mid
		else:
			hi = mid
	var seg := cum[hi] - cum[lo]
	var u := clampf((s - cum[lo]) / seg, 0.0, 1.0) if seg > 1e-9 else 0.0
	return pts[lo].lerp(pts[hi], u)


## The mouse: polled at poll_hz, integer counts x gain, an event only when the cursor moved (CasterInput.pen_to), a
## physiological tremor and sensor noise on the hand. The release comes at t_end.
func _mouse(st: Stroke, tl: Array, t_end: float, gain: float, level: float, spec: Dictionary) -> Stroke:
	var poll: float = float(spec.get("poll_hz", [125.0, 500.0, 1000.0][rng.randi_range(0, 2)]))
	last["poll_hz"] = poll
	var trem_a: float = float(spec.get("tremor_px", _u(0.15, 0.6) * maxf(level, 0.2)))
	if bool(spec.get("gamepad", false)):
		trem_a = 0.0
	var trem_f := _u(8.0, 11.0)
	var trem_ph := _u(0.0, TAU)
	var o: Vector2 = (tl[0] as Array)[0]
	var counts_last := Vector2i(0, 0)
	st.add(o, 0.0)
	var j := 0
	var t := 1.0 / poll
	while t < t_end:
		while j < tl.size() - 2 and float((tl[j + 1] as Array)[1]) < t:
			j += 1
		var a: Array = tl[j]
		var b: Array = tl[mini(j + 1, tl.size() - 1)]
		var ta := float(a[1])
		var tb := float(b[1])
		var u := clampf((t - ta) / maxf(tb - ta, 1e-9), 0.0, 1.0)
		var hand: Vector2 = (a[0] as Vector2).lerp(b[0] as Vector2, u)
		hand += Vector2(sin(TAU * trem_f * t + trem_ph), cos(TAU * trem_f * 0.93 * t + trem_ph)) * trem_a
		var c := Vector2i(roundi((hand.x - o.x) / gain), roundi((hand.y - o.y) / gain))
		if c != counts_last:
			counts_last = c
			st.add(o + Vector2(c) * gain, t)
		t += 1.0 / poll
	st.released_at = maxf(t_end, st.times[st.times.size() - 1])
	return st
