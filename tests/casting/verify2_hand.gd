extends RefCounted
## VERIFIER 2 hand model (independent of StrokeSynth, GlyphShapes, verify_recognizer_suite.gd and pen_hand.gd; written
## without reading them). Motor-control style:
##   - an EQUILIBRIUM POINT travels along the symbol's via-points (speed: the person's tempo, slowed on tight curves by
##     the 2/3 power law and before corners by the person's "care"); a dot / comma / charge / beam is the point stopping;
##   - the PEN is a damped spring (omega, zeta per person) pulled toward the equilibrium point plus OU motor noise whose
##     strength grows with speed (signal-dependent noise), so corners round off / overshoot by the person's dynamics;
##   - physiological tremor on the output, integer pixels, MOTION-ONLY mouse events polled at 60 or 144 Hz (jittered);
##   - per person: screen, poll rate, size, slant, rotation, aspect, tempo, spring, care, fillet, warp, closure error,
##     where on the screen they draw; per drawing: a smooth random warp of the shape and corner misplacement.
## Shapes are sketched from the symbol names and the data/glyphs.json pictures only (canonical drawing order).
## Everything is seeded: draw() depends only on (person, symbol, spec, seed).

const LAUNCH_SYMS: Array[String] = ["M", "wave", "square", "spiral", "triangle", "Z", "C", "omega", "horseshoe", "eye",
	"crescent", "star", "heart", "drop", "infinity", "hourglass", "barb"]
const MVP: Array[String] = ["M", "wave", "square", "spiral", "triangle", "C", "barb"]
const DT := 0.002          ## integration step (s)
const OU_TAU := 0.07       ## motor-noise correlation time (s)
const KAPPA_REF := 2.0     ## curvature (rad per glyph size) that is drawn at the tempo speed (2/3 power law)


static func make_people(n: int, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var screens: Array[Vector2] = [Vector2(1600, 900), Vector2(1920, 1080), Vector2(2560, 1440), Vector2(1280, 720), Vector2(3440, 1440)]
	var out: Array = []
	for i in n:
		var p := {}
		p["id"] = i
		p["screen"] = screens[rng.randi_range(0, screens.size() - 1)]
		p["rate"] = 60.0 if rng.randf() < 0.5 else 144.0
		p["size"] = rng.randf_range(0.14, 0.42)            # larger glyph dimension / screen height
		p["slant"] = clampf(rng.randfn(0.0, 0.12), -0.3, 0.3)
		p["rot"] = deg_to_rad(clampf(rng.randfn(0.0, 6.0), -12.0, 12.0))
		p["aspect"] = clampf(exp(rng.randfn(0.0, 0.1)), 0.8, 1.25)
		p["tempo"] = rng.randf_range(1.8, 5.5)             # glyph sizes per second
		p["omega"] = rng.randf_range(22.0, 45.0)
		p["zeta"] = rng.randf_range(0.55, 1.0)
		p["care"] = rng.randf_range(0.2, 0.85)
		p["fillet"] = rng.randf_range(0.0, 0.07)
		p["warp"] = rng.randf_range(0.015, 0.05)
		p["corner_miss"] = rng.randf_range(0.01, 0.04)
		p["noise"] = rng.randf_range(0.004, 0.02)
		p["tremor"] = rng.randf_range(0.2, 1.2)
		p["tremor_hz"] = rng.randf_range(7.0, 11.0)
		p["close_err"] = rng.randf_range(0.01, 0.06)
		p["close_over"] = rng.randf_range(-0.03, 0.08)
		p["offset"] = Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.1, 0.25))
		p["flick"] = rng.randf_range(1.8, 3.2)
		p["release_lag"] = rng.randf_range(0.0, 0.1)
		p["hold_slip"] = rng.randf_range(0.0, 0.5)         # chance of a 1-2 px slip during a long hold
		p["spiral_turns"] = rng.randf_range(1.9, 2.4)
		p["wave_amp"] = rng.randf_range(0.3, 0.45)
		p["c_gap"] = rng.randf_range(60.0, 100.0)
		p["pupil_cw"] = rng.randf() < 0.7
		out.append(p)
	return out


# ---------------------------------------------------------------------------------------------------------------------
# shapes: Array of [Vector2 (unit box, y down), bool corner]

static func _arc(out: Array, c: Vector2, r: Vector2, a0: float, a1: float, n: int, skip_first: bool = false) -> void:
	for k in n + 1:
		if skip_first and k == 0:
			continue
		var a := deg_to_rad(lerpf(a0, a1, float(k) / float(n)))
		out.append([c + Vector2(cos(a) * r.x, sin(a) * r.y), false])


static func _poly(pts: Array) -> Array:
	var out: Array = []
	for i in pts.size():
		out.append([pts[i], i > 0 and i < pts.size() - 1])
	return out


static func shape(sym: String, p: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var v: Array = []
	var closed := false
	match sym:
		"M":
			v = _poly([Vector2(0, 1), Vector2(0.18, 0), Vector2(0.5, 0.62 + rng.randfn(0, 0.04)), Vector2(0.82, 0), Vector2(1, 1)])
		"wave":
			var amp: float = p["wave_amp"]
			for k in 41:
				var x := float(k) / 40.0
				v.append([Vector2(x, 0.5 - amp * sin(TAU * x)), false])
		"square":
			v = _poly([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)])
			closed = true
		"spiral":
			var turns: float = p["spiral_turns"] + rng.randfn(0, 0.08)
			var n := 90
			for k in n + 1:
				var u := float(k) / float(n)
				var th := -PI / 2.0 + TAU * turns * u
				var r := 0.03 + 0.47 * u
				v.append([Vector2(0.5, 0.5) + Vector2(cos(th), sin(th)) * r, false])
		"triangle":
			v = _poly([Vector2(0.5, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0.5, 0)])
			closed = true
		"Z":
			v = _poly([Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.85), Vector2(1, 0.85)])
		"C":
			var gap: float = p["c_gap"] + rng.randfn(0, 8.0)
			_arc(v, Vector2(0.5, 0.5), Vector2(0.5, 0.5), -gap * 0.5, -360.0 + gap * 0.5, 50)
		"omega":
			v.append([Vector2(0, 1), false])
			v.append([Vector2(0.27, 1), true])
			_arc(v, Vector2(0.5, 0.45), Vector2(0.4, 0.42), 120, 420, 50)
			v[2][1] = true
			v[v.size() - 1][1] = true
			v.append([Vector2(1, 1), false])
		"horseshoe":
			v.append([Vector2(0, 1), false])
			_arc(v, Vector2(0.5, 0.5), Vector2(0.5, 0.5), 180, 360, 30)
			v.append([Vector2(1, 1), false])
		"eye":
			var h := 0.3 + rng.randfn(0, 0.03)
			for k in 21:
				var t := float(k) / 20.0
				v.append([Vector2(t, 0.5 - h * sin(PI * t)), k == 20])
			for k in range(1, 21):
				var t := float(k) / 20.0
				v.append([Vector2(1.0 - t, 0.5 + h * sin(PI * t)), k == 20])
			v.append([Vector2(0.38, 0.5), true])
			if p["pupil_cw"]:
				_arc(v, Vector2(0.5, 0.5), Vector2(0.12, 0.12), 180, 540, 24, true)
			else:
				_arc(v, Vector2(0.5, 0.5), Vector2(0.12, 0.12), 180, -180, 24, true)
		"crescent":
			_arc(v, Vector2(0.5, 0.5), Vector2(0.47, 0.47), -62, -298, 40)
			v[v.size() - 1][1] = true
			_arc(v, Vector2(0.857, 0.5), Vector2(0.437, 0.437), 108, 252, 24, true)
			closed = true
		"star":
			v = _poly([Vector2(0.19, 1), Vector2(0.5, 0), Vector2(0.81, 1), Vector2(0, 0.36), Vector2(1, 0.36), Vector2(0.19, 1)])
			closed = true
		"heart":
			_arc(v, Vector2(0.27, 0.27), Vector2(0.24, 0.24), 0, -225, 26)
			v.append([Vector2(0.5, 1), true])
			_arc(v, Vector2(0.73, 0.27), Vector2(0.24, 0.24), 45, -180, 26)
			closed = true
		"drop":
			v.append([Vector2(0.5, 0), false])
			_arc(v, Vector2(0.5, 0.68), Vector2(0.32, 0.32), -151.9, -388.1, 40)
			v.append([Vector2(0.5, 0), false])
			closed = true
		"infinity":
			var hh := 0.4 + rng.randfn(0, 0.03)
			for k in 81:
				var t := TAU * float(k) / 80.0
				v.append([Vector2(0.5 + 0.5 * sin(t), 0.5 - hh * sin(t) * cos(t)), false])
			closed = true
		"hourglass":
			v = _poly([Vector2(0, 0), Vector2(0.7, 0), Vector2(0, 1), Vector2(0.7, 1), Vector2(0, 0)])
			closed = true
		"barb":
			# a long cut rising from the bottom-right, bowed toward the top-right, up to a point at the top-left, then a
			# short barb back down-right
			var sag := 0.17 + rng.randfn(0, 0.03)
			for k in 21:
				var t := float(k) / 20.0
				v.append([Vector2(1.0 - t, 1.0 - t) + Vector2(0.7071, -0.7071) * sag * sin(PI * t), k == 20])
			v.append([Vector2(0.45, 0.39) + Vector2(rng.randfn(0, 0.03), rng.randfn(0, 0.03)), false])
		"circle":
			var a0 := rng.randf_range(-180, 180)
			var sweep := rng.randf_range(355, 385) * (1.0 if rng.randf() < 0.5 else -1.0)
			_arc(v, Vector2(0.5, 0.5), Vector2(0.5, 0.5), a0, a0 + sweep, 60)
		"ellipse":
			var a1 := rng.randf_range(-180, 180)
			var sw := rng.randf_range(355, 385) * (1.0 if rng.randf() < 0.5 else -1.0)
			var ry := rng.randf_range(0.45, 0.7) * 0.5
			_arc(v, Vector2(0.5, 0.5), Vector2(0.5, ry), a1, a1 + sw, 60)
		"scribble":
			var n := rng.randi_range(6, 12)
			var smooth := rng.randf() < 0.5
			var prev := Vector2(rng.randf(), rng.randf())
			v.append([prev, false])
			for k in n:
				var nxt := Vector2(rng.randf(), rng.randf())
				if smooth:
					var mid := (prev + nxt) * 0.5 + Vector2(rng.randfn(0, 0.2), rng.randfn(0, 0.2))
					for j in range(1, 7):
						var u := float(j) / 6.0
						v.append([prev.lerp(mid, u).lerp(mid.lerp(nxt, u), u), false])
				else:
					v.append([nxt, true])
				prev = nxt
		_:
			push_error("verify2_hand: unknown shape " + sym)
	return {"v": v, "closed": closed}


# ---------------------------------------------------------------------------------------------------------------------
# style: unit shape -> screen px via-points

static func _warp_field(rng: RandomNumberGenerator, amp: float) -> Array:
	var f: Array = []
	for k in 3:
		f.append([Vector2(rng.randfn(0, 4.0), rng.randfn(0, 4.0)), rng.randf() * TAU, Vector2(rng.randfn(0, amp), rng.randfn(0, amp))])
	return f


static func _warp_at(f: Array, q: Vector2) -> Vector2:
	var d := Vector2.ZERO
	for w: Array in f:
		d += (w[2] as Vector2) * sin((w[0] as Vector2).dot(q) + float(w[1]))
	return d


## Returns {pts: PackedVector2Array (px), corner: PackedByteArray, size_px, closed}
static func style(sym: String, p: Dictionary, rng: RandomNumberGenerator, center: Vector2) -> Dictionary:
	var sh := shape(sym, p, rng)
	var v: Array = sh["v"]
	# normalize: max dimension 1, centred on 0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for e: Array in v:
		lo = lo.min(e[0])
		hi = hi.max(e[0])
	var span := maxf(hi.x - lo.x, hi.y - lo.y)
	var mid := (lo + hi) * 0.5
	var field := _warp_field(rng, float(p["warp"]))
	var pts: Array[Vector2] = []
	var cor: Array[bool] = []
	for e: Array in v:
		var u: Vector2 = ((e[0] as Vector2) - mid) / span
		u += _warp_at(field, u)
		if e[1]:
			u += Vector2(rng.randfn(0, p["corner_miss"]), rng.randfn(0, p["corner_miss"]))
		pts.append(u)
		cor.append(e[1])
	if sh["closed"]:
		# closing error: overshoot along the first segment, plus a miss
		var d0 := (pts[1] - pts[0]).normalized() if pts.size() > 1 else Vector2.RIGHT
		var last := pts[pts.size() - 1] + d0 * (float(p["close_over"]) + rng.randfn(0, 0.02)) + Vector2(rng.randfn(0, p["close_err"]), rng.randfn(0, p["close_err"]))
		pts[pts.size() - 1] = last
	# fillets at corners (person's roundness)
	var fil: float = p["fillet"]
	var pts2: Array[Vector2] = []
	var cor2: Array[bool] = []
	for i in pts.size():
		if cor[i] and fil > 0.005 and i > 0 and i < pts.size() - 1:
			var a := pts[i - 1]
			var b := pts[i]
			var c := pts[i + 1]
			var r := minf(fil, minf(a.distance_to(b), b.distance_to(c)) * 0.4)
			var p0 := b + (a - b).normalized() * r
			var p2 := b + (c - b).normalized() * r
			for j in 5:
				var t := float(j) / 4.0
				pts2.append(p0.lerp(b, t).lerp(b.lerp(p2, t), t))
				cor2.append(j == 2)
		else:
			pts2.append(pts[i])
			cor2.append(cor[i])
	# person transform: aspect, slant, rotation, size
	var screen: Vector2 = p["screen"]
	var size_px: float = float(p["size"]) * screen.y * exp(rng.randfn(0, 0.08))
	var asp: float = p["aspect"]
	var out := PackedVector2Array()
	var flags := PackedByteArray()
	for i in pts2.size():
		var u := pts2[i]
		u = Vector2(u.x * asp, u.y / asp)
		u.x += float(p["slant"]) * -u.y
		u = u.rotated(float(p["rot"]))
		out.append(center + u * size_px)
		flags.append(1 if cor2[i] else 0)
	return {"pts": out, "corner": flags, "size_px": size_px, "closed": sh["closed"]}


# ---------------------------------------------------------------------------------------------------------------------
# the pen

class Sim:
	var p: Dictionary
	var rng: RandomNumberGenerator
	var stroke: Stroke
	var x: Vector2
	var v: Vector2 = Vector2.ZERO
	var e: Vector2
	var eta: Vector2 = Vector2.ZERO
	var t: float = 0.0
	var w: float
	var z: float
	var period: float
	var next_tick: float
	var last_emit: Vector2
	var prev_out: Vector2
	var trem_ph: Vector2
	var trem_amp: float
	var size_px: float
	var stops: Array = []      # realized still intervals [t0, t1] where the equilibrium stood still (for reporting)

	func _init(person: Dictionary, r: RandomNumberGenerator, start: Vector2, sz: float) -> void:
		p = person
		rng = r
		size_px = sz
		stroke = Stroke.new()
		var screen: Vector2 = p["screen"]
		stroke.screen_size = screen
		stroke.crosshair = screen * 0.5
		stroke.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.845)
		x = start
		e = start
		w = p["omega"]
		z = p["zeta"]
		period = 1.0 / float(p["rate"])
		next_tick = period * rng.randf()
		trem_ph = Vector2(rng.randf() * TAU, rng.randf() * TAU)
		trem_amp = p["tremor"]
		last_emit = start.round()
		prev_out = start
		stroke.add(last_emit, 0.0)

	func _out(scale_t: float) -> Vector2:
		var f: float = TAU * float(p["tremor_hz"]) * t
		return x + Vector2(sin(f + trem_ph.x), sin(f * 1.07 + trem_ph.y)) * trem_amp * scale_t

	func step(noise_sd: float, trem_scale: float, holding: bool) -> void:
		var a := exp(-DT / OU_TAU)
		if holding:
			eta *= exp(-DT / 0.03)
		else:
			eta = eta * a + Vector2(rng.randfn(), rng.randfn()) * noise_sd * sqrt(1.0 - a * a)
		var acc := (e + eta - x) * w * w - v * 2.0 * z * w
		v += acc * DT
		x += v * DT
		t += DT
		var o := _out(trem_scale)
		while next_tick <= t:
			var f := (next_tick - (t - DT)) / DT
			var q := prev_out.lerp(o, f).round()
			if q != last_emit:
				stroke.add(q, next_tick)
				last_emit = q
			next_tick += period * (1.0 + rng.randf_range(-0.08, 0.08))
		prev_out = o

	func hold(dur: float) -> void:
		var t_end := t + dur
		var slip_at := -1.0
		if dur > 0.3 and rng.randf() < float(p["hold_slip"]):
			slip_at = t + rng.randf_range(0.15, dur - 0.05)
		stops.append([t, t_end])
		while t < t_end:
			if slip_at > 0.0 and t >= slip_at:
				e += Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
				slip_at = -1.0
			step(0.0, 0.45, true)

	## Move the equilibrium along pts (px) at base speed vbase (px/s). dot_at: Array of [arc fraction, hold s].
	func move(pts: PackedVector2Array, corner: PackedByteArray, vbase: float, slow_end: bool, dot_at: Array = []) -> void:
		var n := pts.size()
		if n < 2:
			return
		var cum := PackedFloat32Array()
		cum.append(0.0)
		for i in range(1, n):
			cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		var total := cum[n - 1]
		if total <= 0.0:
			return
		# local speed factor per via-point: 2/3 power law on curves, care-slowdown at corners
		var turn := PackedFloat32Array()
		turn.resize(n)
		for i in range(1, n - 1):
			var d1 := pts[i] - pts[i - 1]
			var d2 := pts[i + 1] - pts[i]
			if d1.length() > 0.0 and d2.length() > 0.0:
				turn[i] = absf(d1.angle_to(d2))
		var fac := PackedFloat32Array()
		fac.resize(n)
		for i in n:
			var f := 1.0
			if i > 0 and i < n - 1 and corner[i] == 0:
				var seg := (cum[i + 1] - cum[i - 1]) * 0.5 / size_px
				var kappa := turn[i] / maxf(seg, 1e-4)
				f = clampf(pow(KAPPA_REF / maxf(kappa, 0.05), 1.0 / 3.0), 0.45, 1.4)
			fac[i] = f
		var corners: Array = []
		for i in range(1, n - 1):
			if corner[i] == 1:
				corners.append([cum[i], turn[i]])
		var care: float = p["care"]
		var wwin := 0.08 * size_px
		var s := 0.0
		var idx := 0
		var t0 := t
		var dots := dot_at.duplicate()
		var ref_noise: float = float(p["noise"]) * size_px
		while s < total:
			while idx < n - 2 and cum[idx + 1] <= s:
				idx += 1
			var spd := vbase * lerpf(fac[idx], fac[idx + 1], clampf((s - cum[idx]) / maxf(cum[idx + 1] - cum[idx], 1e-6), 0.0, 1.0))
			for c: Array in corners:
				var d := (s - float(c[0])) / wwin
				spd *= 1.0 - care * (float(c[1]) / PI) * exp(-d * d)
			spd *= clampf((t - t0) / 0.07, 0.15, 1.0)
			if slow_end:
				spd *= clampf((total - s) / (0.08 * size_px), 0.25, 1.0)
			spd = maxf(spd, 0.1 * vbase)
			s = minf(total, s + spd * DT)
			while idx < n - 2 and cum[idx + 1] <= s:
				idx += 1
			var u := clampf((s - cum[idx]) / maxf(cum[idx + 1] - cum[idx], 1e-6), 0.0, 1.0)
			e = pts[idx].lerp(pts[idx + 1], u)
			step(ref_noise * (0.25 + spd / vbase), 1.0, false)
			if not dots.is_empty() and s >= float((dots[0] as Array)[0]) * total:
				var dd: Array = dots.pop_front()
				hold(float(dd[1]))
				t0 = t

	func settle(dur: float) -> void:
		var t_end := t + dur
		while t < t_end:
			step(0.0, 1.0, true)

	func release() -> Stroke:
		stroke.released_at = maxf(t, stroke.times[stroke.times.size() - 1])
		return stroke


# ---------------------------------------------------------------------------------------------------------------------
# a whole drawing

## spec: {syms: [sym, ...] (chain; commas between), ending: "burst"|"bolt"|"beam"|"wall"|"rune"|"raise"|"nova"|"imbue",
##        charge: s (hold before the tail; 0 none), dots: int (in the first glyph), beam: s, comma: s, tempo_scale: float,
##        dot_len: s}
## Returns {stroke, glyph_px: [PackedVector2Array], intent: {...}}
static func draw(p: Dictionary, spec: Dictionary, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var screen: Vector2 = p["screen"]
	var syms: Array = spec.get("syms", ["M"])
	var off: Vector2 = p["offset"] + Vector2(rng.randfn(0, 0.04), rng.randfn(0, 0.04))
	var center := screen * 0.5 + off * screen.y
	var g0 := style(syms[0], p, rng, center)
	# keep the glyph on screen
	var bb := _bbox(g0["pts"])
	var shift := Vector2.ZERO
	var margin := 0.04 * screen.y
	shift.x = maxf(0.0, margin - bb.position.x) - maxf(0.0, bb.end.x - (screen.x - margin))
	shift.y = maxf(0.0, margin - bb.position.y) - maxf(0.0, bb.end.y - (screen.y - margin))
	if shift != Vector2.ZERO:
		var moved := PackedVector2Array()
		for q in (g0["pts"] as PackedVector2Array):
			moved.append(q + shift)
		g0["pts"] = moved
	var tempo: float = float(p["tempo"]) * float(spec.get("tempo_scale", 1.0)) * exp(rng.randfn(0, 0.1))
	var sim := Sim.new(p, rng, (g0["pts"] as PackedVector2Array)[0], g0["size_px"])
	var glyphs: Array = []
	var dots: Array = []
	var nd: int = spec.get("dots", 0)
	if nd > 0:
		for k in nd:
			var fr := lerpf(0.2, 0.8, (float(k) + 0.5) / float(nd)) + rng.randf_range(-0.05, 0.05)
			dots.append([fr, float(spec.get("dot_len", rng.randf_range(0.2, 0.3)))])
	sim.move(g0["pts"], g0["corner"], tempo * float(g0["size_px"]), true, dots)
	glyphs.append(g0)
	for gi in range(1, syms.size()):
		sim.hold(float(spec.get("comma", rng.randf_range(0.55, 0.8))))
		var gk := style(syms[gi], p, rng, Vector2.ZERO)
		var start := sim.x
		var pts := PackedVector2Array()
		var first: Vector2 = (gk["pts"] as PackedVector2Array)[0]
		for q in (gk["pts"] as PackedVector2Array):
			pts.append(q - first + start)
		gk["pts"] = pts
		sim.move(pts, gk["corner"], tempo * float(gk["size_px"]), true)
		glyphs.append(gk)
	var last_g: Dictionary = glyphs[glyphs.size() - 1]
	var gbox := _bbox(last_g["pts"])
	var S: float = last_g["size_px"]
	var V := tempo * S
	var ending: String = spec.get("ending", "burst")
	var charge: float = spec.get("charge", 0.0)
	if ending == "burst":
		sim.settle(float(p["release_lag"]) + rng.randf_range(0.0, 0.05))
		if charge > 0.0:
			sim.hold(charge)
		return {"stroke": sim.release(), "glyphs": glyphs}
	if charge > 0.0:
		sim.hold(charge)
	elif rng.randf() < 0.4:
		sim.hold(rng.randf_range(0.03, 0.09))
	var here := sim.x
	var tail := PackedVector2Array()
	var tc := PackedByteArray()
	var vt := V * float(p["flick"])
	var slow := false
	match ending:
		"bolt", "beam":
			var a := deg_to_rad(rng.randf_range(30, 60))
			var sx := signf(sim.stroke.crosshair.x - here.x)
			if absf(sim.stroke.crosshair.x - here.x) < 0.05 * screen.y:
				sx = 1.0 if rng.randf() < 0.6 else -1.0
			var d := Vector2(cos(a) * sx, -sin(a))
			var ln := maxf(rng.randf_range(0.7, 1.3) * S, 0.12 * screen.y)
			tail = _bowed(here, here + d * ln, rng.randf_range(-0.04, 0.04))
		"wall":
			var a2 := deg_to_rad(rng.randf_range(-10, 10))
			var sx2 := 1.0 if rng.randf() < 0.75 else -1.0
			var ln2 := maxf(rng.randf_range(0.85, 1.4) * gbox.size.x, 0.6 * S)
			tail = _bowed(here, here + Vector2(cos(a2) * sx2, sin(a2)) * ln2, rng.randf_range(-0.03, 0.03))
			vt = V * 1.5
		"rune", "raise":
			var a3 := deg_to_rad(rng.randf_range(-15, 15))
			var dy := 1.0 if ending == "rune" else -1.0
			var ln3 := maxf(rng.randf_range(0.45, 0.9) * S, 0.08 * screen.y)
			tail = _bowed(here, here + Vector2(sin(a3), dy * cos(a3)) * ln3, rng.randf_range(-0.03, 0.03))
		"nova":
			var c := gbox.get_center()
			var R := rng.randf_range(0.6, 0.8) * gbox.size.length()
			var a0 := (here - c).angle() if here.distance_to(c) > 1.0 else 0.0
			var sw := rng.randf_range(370, 400) * (1.0 if rng.randf() < 0.5 else -1.0)
			tail.append(here)
			tc.append(0)
			for k in 61:
				var aa := a0 + deg_to_rad(sw * float(k) / 60.0)
				tail.append(c + Vector2(cos(aa), sin(aa)) * R)
				tc.append(1 if k == 0 else 0)
			vt = V * 1.2
			slow = true
		"imbue":
			var a4 := deg_to_rad(rng.randf_range(65, 115))
			var p1 := here + Vector2(cos(a4), -sin(a4)) * 0.4 * S
			var back := (sim.stroke.caster_screen - p1).normalized()
			var p2 := p1 + back * 0.55 * S
			tail = PackedVector2Array([here, p1, p2])
			tc = PackedByteArray([0, 1, 0])
			vt = V * 1.6
	if tc.size() != tail.size():
		tc = PackedByteArray()
		tc.resize(tail.size())
	sim.move(tail, tc, vt, slow)
	# the flick is released once the pen has got there (not while it still lags the motor command)
	var tail_len := tail[0].distance_to(tail[tail.size() - 1])
	var waited := 0.0
	while sim.x.distance_to(sim.e) > 0.06 * maxf(tail_len, 1.0) and waited < 0.2:
		sim.step(0.0, 1.0, true)
		waited += DT
	if ending == "beam":
		sim.hold(float(spec.get("beam", rng.randf_range(0.5, 1.0))))
	else:
		sim.settle(rng.randf_range(0.0, 0.03))
	return {"stroke": sim.release(), "glyphs": glyphs, "tail": tail}


static func _bowed(a: Vector2, b: Vector2, bow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var nrm := (b - a).orthogonal().normalized()
	for k in 9:
		var u := float(k) / 8.0
		out.append(a.lerp(b, u) + nrm * bow * a.distance_to(b) * sin(PI * u))
	return out


static func _bbox(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	return r


# ---------------------------------------------------------------------------------------------------------------------
# pictures

static func plot(img: Image, cell: Rect2i, s: Stroke, col_a: Color = Color(0, 0, 1), col_b: Color = Color(1, 0, 0)) -> void:
	if s.size() == 0:
		return
	var r := Rect2(s.points[0], Vector2.ZERO)
	for q in s.points:
		r = r.expand(q)
	var span := maxf(maxf(r.size.x, r.size.y), 1.0)
	var k := float(cell.size.x - 16) / span
	var o := Vector2(cell.position) + Vector2(8, 8) + (Vector2(cell.size - Vector2i(16, 16)) - r.size * k) * 0.5
	var n := s.size()
	for i in range(1, n):
		var a := o + (s.points[i - 1] - r.position) * k
		var b := o + (s.points[i] - r.position) * k
		var c := col_a.lerp(col_b, float(i) / float(n))
		var steps := int(ceil(a.distance_to(b))) + 1
		for j in steps + 1:
			var q := a.lerp(b, float(j) / float(steps))
			for dx in 2:
				for dy in 2:
					var px := Vector2i(int(q.x) + dx, int(q.y) + dy)
					if cell.has_point(px):
						img.set_pixelv(px, c)
	var s0 := o + (s.points[0] - r.position) * k
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var px2 := Vector2i(int(s0.x) + dx, int(s0.y) + dy)
			if cell.has_point(px2):
				img.set_pixelv(px2, Color(0, 0.7, 0))
	# frame
	for xx in range(cell.position.x, cell.end.x):
		img.set_pixel(xx, cell.position.y, Color(0.8, 0.8, 0.8))
	for yy in range(cell.position.y, cell.end.y):
		img.set_pixel(cell.position.x, yy, Color(0.8, 0.8, 0.8))
