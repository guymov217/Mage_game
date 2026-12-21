extends RefCounted
## Same-school Bolt accents from the double glyph entries in school_design_he.
## The contact point, lifetime and camera-facing frame belong to SchoolImpact.
## Each figure and its twelve fragments share that impact's one mesh surface.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const C := Vector3(0, 0.5, 0.03)
const SIDES := [-1.0, 1.0]
enum { BURST, LIFT, DRAW_IN, TWIN, STOP, ROOT }
const FLIGHTS := {
	"lightning": BURST, "levitation": LIFT, "metal": DRAW_IN,
	"psychic": TWIN, "shadow": DRAW_IN, "necromancy": DRAW_IN,
	"life": LIFT, "blood": BURST, "arcane": BURST, "time": STOP,
	"gravity": DRAW_IN, "space": TWIN, "alchemy": DRAW_IN,
	"size": LIFT, "illusion": TWIN, "sound": BURST, "nature": ROOT,
	"light": LIFT, "animation": BURST, "beasts": DRAW_IN, "chaos": TWIN,
}


static func draw(fx, id: String, t: float, ink: Color, hot: Color) -> void:
	_fragments(fx, FLIGHTS[id], t, ink, hot)
	match id:
		"lightning": _fork(fx, t, ink, hot)
		"levitation": _canopy(fx, t, ink, hot)
		"metal": _magnet(fx, t, ink, hot)
		"psychic": _mirror(fx, t, ink, hot)
		"shadow": _eclipse(fx, t, ink, hot)
		"necromancy": _ribs(fx, t, ink, hot)
		"life": _stitch(fx, t, ink, hot)
		"blood": _heartbeat(fx, t, ink, hot)
		"arcane": _pierce(fx, t, ink, hot)
		"time": _hourglass(fx, t, ink, hot)
		"gravity": _mass(fx, t, ink, hot)
		"space": _gates(fx, t, ink, hot)
		"alchemy": _cuirass(fx, t, ink, hot)
		"size": _measure(fx, t, ink, hot)
		"illusion": _quartet(fx, t, ink, hot)
		"sound": _bell(fx, t, ink, hot)
		"nature": _briars(fx, t, ink, hot)
		"light": _footlights(fx, t, ink, hot)
		"animation": _chairs(fx, t, ink, hot)
		"beasts": _moths(fx, t, ink, hot)
		"chaos": _dice(fx, t, ink, hot)


static func _sweep(t: float) -> float:
	# Stop the falling sand, resume from exactly the held pose.
	return 0.46 * smoothstep(0.0, 0.28, t) + 0.54 * smoothstep(0.67, 0.97, t)


static func _orbit(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


static func _fragments(fx, flight: int, t: float, ink: Color, hot: Color) -> void:
	for i in 12:
		var phase := i * 2.4
		var u := clampf(t * 1.2 - 0.1 * sin(phase), 0.0, 1.0)
		var dir := _orbit(phase)
		var p := dir * (0.2 + 0.96 * u) + Y * (0.14 + (0.42 + 0.32 * sin(4 * i)) * sin(u * PI))
		var tail := -dir + Y * (2.0 * u - 1.0)
		match flight:
			DRAW_IN:
				var d := _orbit(phase + u * 2.8)
				p = d * (1.18 - 1.02 * u) + Y * (0.18 + 0.55 * u + 0.17 * sin(i))
				tail = d + d.cross(Y) * -1.4
			LIFT:
				p = dir * (0.47 + 0.32 * sin(i)) + Y * (0.11 + sin(u * PI) * (0.94 + 0.3 * sin(phase)))
				tail = -Y if u < 0.5 else Y
			TWIN:
				var side := 1.0 if i % 2 else -1.0
				p = X * side * (0.2 + u) + Y * (0.51 + 0.45 * sin(phase + 3 * u)) + Z * dir.z * 0.42
				tail = -X * side
			STOP:
				var a := phase + 2.8 * _sweep(t)
				p = C + X.rotated(Z, a) * (0.72 + dir.z * 0.11)
				tail = (p - C).cross(Z)
			ROOT:
				p = dir * (0.28 + u * 0.85) + Y * (0.09 + 0.17 * sin(u * PI))
				tail = -dir - Y * 0.45
		fx._line(p, p + tail.normalized() * 0.13, 0.017, Color(ink, 0.72))
		fx._facet(p, Vector3(0.025, 0.039, 0.025), hot if i % 3 else ink)


static func _fork(fx, t: float, ink: Color, hot: Color) -> void:
	# Two discharges, with a second fringe catching up to the first.
	var strike := Vector3(0.08, 1.23, 0)
	fx._blade(strike, C - strike, X * 0.15, ink)
	fx._line(strike, C, 0.038, hot)
	for s: float in SIDES:
		var p := C
		var leap := smoothstep(0.02 + 0.09 * s, 0.39 + 0.09 * s, t)
		for i in 6:
			var u := (i + 1) / 6.0
			var wave := 0.22 if i % 2 else -0.11
			var q := C + X * s * (0.34 + 0.81 * leap) * u + Y * (wave - u * 0.23 + sin(17 * t + i) * 0.044)
			fx._line(p, q, 0.115 - 0.062 * u, Color(ink, 0.81))
			fx._line(p, q, 0.033, hot)
			if i == 2 or i == 4:
				fx._blade(q, Vector3(s * 0.23, -0.23, 0.08), X * 0.052, ink)
			p = q
		fx._facet(p, Vector3(0.048, 0.08, 0.05), hot)


static func _canopy(fx, t: float, ink: Color, hot: Color) -> void:
	var height := 0.67 * smoothstep(0.0, 0.47, t) - 0.67 * smoothstep(0.58, 0.84, t)
	var crown := Y * (0.7 + height)
	for i in 7:
		var d := _orbit(i * TAU / 7.0 + t * 0.79)
		var edge := d.cross(Y)
		var shoulder := crown + 0.45 * d - 0.16 * Y
		var hem := crown + 0.66 * d - 0.48 * Y
		fx._tri(crown, shoulder - 0.19 * edge, shoulder + 0.19 * edge, Color(ink, 0.44))
		fx._line(crown, shoulder, 0.033, hot)
		fx._line(shoulder, hem, 0.04, ink)
		fx._blade(hem, -0.2 * Y, edge * 0.095, ink)
		var parcel := 0.44 * d + Y * (0.086 + height * (0.8 + sin(i) * 0.2))
		fx._line(hem, parcel, 0.015, Color(hot, 0.55))
		fx._facet(parcel, Vector3(0.1, 0.074, 0.096), hot)


static func _magnet(fx, t: float, ink: Color, hot: Color) -> void:
	var pull := smoothstep(0.05, 0.57, t)
	var p := C + Y * (0.19 - 0.09 * pull)
	fx._arc(p, X * 0.35, Y * 0.35, PI, PI, 0.17, ink, 10)
	fx._arc(p, X * 0.41, Y * 0.41, PI, PI, 0.026, hot, 10)
	for s: float in SIDES:
		var pole := p + X * 0.35 * s
		fx._line(pole, pole + Y * 0.37, 0.17, ink)
		fx._line(pole + Y * 0.28, pole + Y * 0.43, 0.18, hot)
		for j in 3:
			var angle := s * (1.24 - j * 0.68 + pull * 3.5)
			var d := X.rotated(Z, angle) * 0.086
			var a := pole + Y * (0.15 + 0.19 * j) + X * s * (0.13 + 0.69 * (1.0 - pull))
			# Little rectangular buckles caught on the pole.
			for k in 4:
				var e := d.rotated(Z, k * PI * 0.5)
				fx._line(a + e, a + e.rotated(Z, PI * 0.5), 0.027, hot)
			fx._line(a, a + d * 1.1, 0.022, ink)


static func _mirror(fx, t: float, ink: Color, hot: Color) -> void:
	# Paired profiles approach, then answer each other in mirror writing.
	var gap := 0.77 - 0.51 * sin(PI * t)
	for s: float in SIDES:
		var p := C + X * gap * s
		var a := X * s
		var brow := p + Y * 0.2
		var temple := brow + a * 0.35
		var chin := p - Y * 0.28 + a * 0.05
		fx._tri(temple, brow, chin, Color(ink, 0.58))
		fx._blade(brow, Y * 0.27 + a * 0.42, a * 0.17, ink)
		fx._line(temple, brow, 0.036, ink)
		fx._line(brow, p - a * 0.09, 0.04, hot)
		fx._line(p - a * 0.09, chin, 0.028, ink)
		fx._line(p + Y * 0.06, p + a * 0.17 + Y * 0.13, 0.046, hot)
		var prev := C
		for j in 16:
			var u := (j + 1) / 16.0
			var angle := 8.8 * u - t * 4.0
			var q := C + (a * cos(angle) + Y * sin(angle) * s) * u * gap * 0.87
			fx._line(prev, q, 0.023 + u * 0.02, hot.lerp(ink, u))
			prev = q


static func _eclipse(fx, t: float, ink: Color, hot: Color) -> void:
	var close := smoothstep(0.0, 0.66, t)
	var apex := Y * (0.55 + 0.56 * close)
	for i in 9:
		var d := _orbit(i * TAU / 9.0 + 1.1 * t)
		var side := d.cross(Y)
		var claw := d * (1.08 - 0.53 * close) + Y * 0.055
		var joint := claw * 0.92 + Y * 0.62 + side * 0.11
		var point := apex + d * (0.58 - 0.55 * close)
		var wing := side * (0.15 + 0.092 * close)
		fx._tri(claw, joint - wing, joint + wing, Color(ink, 0.76))
		fx._tri(point, joint - wing, joint + wing, Color(ink, 0.69))
		fx._line(claw, joint - wing, 0.036, hot)
		fx._line(joint - wing, point, 0.027, hot)
		fx._blade(joint + wing, claw - joint, side * 0.095, ink)


static func _ribs(fx, t: float, ink: Color, hot: Color) -> void:
	var lock := smoothstep(0.08, 0.54, t)
	var spine := -Z * 0.39
	fx._line(spine, spine + Y, 0.09, ink)
	for i in 4:
		var base := spine + Y * (0.18 + 0.22 * i)
		fx._facet(base, Vector3(0.1, 0.084, 0.11), hot)
		for s: float in SIDES:
			var p := base
			for j in 6:
				var a := (j + 1) * (0.2 + 0.29 * lock)
				var q := base + Vector3(s * sin(a) * (0.54 + 0.13 * sin(i)), 0.12 * sin(a * 1.4), (1.0 - cos(a)) * 0.46)
				fx._line(p, q, 0.085 - j * 0.006, ink)
				fx._line(p + Y * 0.016, q + Y * 0.016, 0.032, hot)
				p = q
			fx._blade(p, Vector3(-s * 0.084, -0.11, 0.01), X * 0.041, hot)


static func _stitch(fx, t: float, ink: Color, hot: Color) -> void:
	# The seam closes from the bottom up. Paired leaf tips cross the cut.
	for s: float in SIDES:
		var prev := X * 0.32 * s + Y * 0.035
		for i in 6:
			var u := smoothstep(i * 0.072, i * 0.072 + 0.32, t)
			var root := X * (0.34 - u * 0.24) * s + Y * (0.09 + 0.16 * i)
			var tip := Vector3(-s * (0.18 + 0.31 * u), 0.38 - u * 0.23, 0.096)
			fx._line(prev, root, 0.045, ink)
			fx._blade(root, tip, tip.cross(Z).normalized() * 0.091, ink.lerp(hot, 0.55 * u))
			fx._line(root, root + tip * 0.8, 0.026, hot)
			if i % 2 == 0:
				fx._blade(root, Vector3(0.48 * s, 0.21, 0), Y * 0.074, ink)
			prev = root
		fx._blade(prev, Vector3(0.24 * s, 0.39, 0), X * 0.108, hot)


static func _heartbeat(fx, t: float, ink: Color, hot: Color) -> void:
	var beat := pow(maxf(0.0, sin(t * TAU * 2.18 - 0.8)), 1.7)
	var r := 0.37 + beat * 0.17
	for s: float in SIDES:
		var a := X * s
		var p := C + Y * 0.41 * r
		for pt: Vector2 in [Vector2(0.45, 0.79), Vector2(0.88, 0.63), Vector2(1.0, 0.16), Vector2(0.0, -0.93)]:
			var q := C + (a * pt.x + Y * pt.y) * r
			fx._tri(C, p, q, ink if s > 0.0 else ink.darkened(0.24))
			fx._line(p, q, 0.026, hot)
			p = q
		var head := C + Z * 0.13
		for i in 6:
			var dy := 0.18 if i == 2 else (-0.16 if i == 3 else 0.0)
			var q := C + a * (0.17 * (i + 1)) + Z * 0.13 + Y * dy * (1.0 + beat)
			fx._line(head, q, 0.034, hot.lightened(0.65))
			head = q
		fx._facet(head, Vector3(0.065, 0.088, 0.06), hot)


static func _pierce(fx, t: float, ink: Color, hot: Color) -> void:
	var travel := smoothstep(0.0, 0.57, t)
	var d := Vector3(0.9, 0.26, 0.33)
	var tip := C + d * (-0.19 + travel * 1.32)
	for i in 3:
		var p := C + d * (i - 1) * 0.35
		var deflect := sin(PI * smoothstep(i * 0.08, i * 0.08 + 0.46, t))
		for s: float in SIDES:
			var base := p + Y * (0.06 + 0.14 * deflect) * s
			var top := base + Vector3(0.06, s * 0.42, 0.14)
			var edge := X * 0.15 + Z * 0.07
			fx._tri(base, top - edge, top + edge, Color(ink, 0.7))
			fx._line(top - edge, top + edge, 0.049, hot)
			fx._blade(base, top - base, edge * 0.53, ink)
	fx._line(C - d, tip, 0.107, ink)
	fx._line(C - d, tip, 0.048, hot)
	fx._blade(tip - d * 0.43, d * 0.53, Y * 0.128, Color.WHITE)


static func _hourglass(fx, t: float, ink: Color, hot: Color) -> void:
	var u := _sweep(t)
	var clock := C + Y * 0.114
	for s: float in SIDES:
		var edge := clock + Y * 0.48 * s
		var left := edge - X * 0.32
		var right := edge + X * 0.32
		var r := (1.0 - u if s > 0.0 else u)
		fx._tri(clock, left, right, Color(hot, 0.18))
		fx._tri(edge - X * 0.26, edge + X * 0.26, edge - Y * 0.43 * r * s, ink)
		fx._line(left, clock, 0.034, hot)
		fx._line(right, clock, 0.034, hot)
		fx._line(left - X * 0.12, right + X * 0.12, 0.073, ink)
		var post := clock + X * s * 0.385
		fx._line(post - Y * 0.48, post + Y * 0.48, 0.041, hot)
		fx._facet(post + Y * 0.5, Vector3(0.062, 0.091, 0.054), hot)
		fx._blade(post, Vector3(s * 0.27, 0.3, 0), X * 0.1, ink)
	for i in 6:
		var h := fposmod(u * 1.64 + i / 6.0, 1.0)
		fx._facet(clock + Y * (0.32 - h * 0.68) + Z * 0.05, Vector3(0.03, 0.04, 0.032), hot)


static func _mass(fx, t: float, ink: Color, hot: Color) -> void:
	var drop := smoothstep(0.02, 0.31, t)
	var ball := Y * (1.25 - 0.82 * drop)
	var swell := 0.32 + 0.108 * drop
	for i in 10:
		var a := i * TAU * 0.1 + t * 2.4
		var p := ball + _orbit(a) * swell
		var q := ball + _orbit(a + TAU * 0.1) * swell
		fx._tri(ball + Y * swell, p, q, ink.darkened(0.67 if i % 2 else 0.48))
		fx._tri(ball - Y * swell, p, q, Color("170f2b"))
		fx._line(ball + Y * swell, p, 0.023, ink)
		var ray := _orbit(a - t * 7.0)
		var rock := ray * (1.07 - 0.72 * smoothstep(0.21, 0.78, t)) + Y * (0.1 + 0.26 * drop)
		fx._line(rock + ray * 0.28, rock, 0.024, hot)
		fx._facet(rock, Vector3(0.096, 0.082, 0.081), ink.lerp(hot, 0.38))


static func _gates(fx, t: float, ink: Color, hot: Color) -> void:
	# Two receding pointed doors. One traveller slips through the fold.
	for s: float in SIDES:
		var sill := X * 0.59 * s + Y * 0.058
		var mid := sill + Y * 0.46
		var a := X + Z * s * 0.87
		var prev := sill
		for v: Vector2 in [Vector2(-0.26, 0), Vector2(-0.26, 0.81), Vector2(0, 1.13), Vector2(0.26, 0.81), Vector2(0.26, 0), Vector2.ZERO]:
			var p := sill + a * v.x + Y * v.y
			fx._tri(mid, prev, p, Color(ink.darkened(0.51), 0.63))
			fx._line(prev, p, 0.063, ink)
			fx._line(prev.lerp(mid, 0.12), p.lerp(mid, 0.12), 0.023, hot)
			prev = p
		fx._facet(sill + Y * 1.09, Vector3(0.063, 0.105, 0.061), hot)
	var u := smoothstep(0.08, 0.76, t)
	var p := C + X * (1.18 * u - 0.59) + Y * (0.19 * sin(u * PI)) + Z * 0.22
	fx._blade(p - X * 0.36, X * 0.63, Y * 0.13, hot)
	for i in 3:
		var q := p + Y * (i - 1) * 0.091
		fx._line(q, q - X * (0.25 + sin(u * PI) * 0.35), 0.021, hot)


static func _cuirass(fx, t: float, ink: Color, hot: Color) -> void:
	var weight := smoothstep(0.26, 0.66, t)
	var gold := Color("ffc051")
	var lead := Color("657588")
	var p := C + Y * (0.35 - 0.35 * weight)
	for s: float in SIDES:
		var d := X * s
		for i in 4:
			var ready := smoothstep(0.06 * i, 0.42 + 0.07 * i, t)
			var patina := gold.lerp(lead, ready)
			var start := p + Y * (0.32 - i * 0.18) + d * (0.61 - 0.61 * ready)
			var rim := start + d * (0.48 - 0.052 * i) + Z * 0.12
			var end := start - Y * 0.22 + Z * 0.19
			fx._tri(start, end, rim, patina)
			fx._tri(end, rim, rim - Y * 0.17, patina.darkened(0.19))
			fx._line(start, rim, 0.025, hot if i % 2 else gold)
		var shoulder := p + Y * 0.32 + d * 0.37
		fx._blade(shoulder, d * 0.33 - Y * 0.085, Y * 0.159, gold.lerp(lead, weight))
		fx._facet(shoulder, Vector3(0.072, 0.072, 0.073), ink)
	fx._facet(p + Z * 0.23, Vector3(0.123, 0.213, 0.087), hot)


static func _measure(fx, t: float, ink: Color, hot: Color) -> void:
	# Contract to a pinprick, then shoot past the old height marker.
	var expand := smoothstep(0.18, 0.46, t)
	var height := 0.68 - 0.54 * smoothstep(0.0, 0.18, t) + 1.21 * expand
	var h := Y * height
	for s: float in SIDES:
		var foot := X * 0.46 * s
		fx._line(foot, foot + h, 0.037, ink)
		fx._blade(foot + h * 0.73, h * 0.33, X * 0.12, hot)
		for i in 7:
			var tic := foot + h * ((i + 1) * 0.12)
			fx._line(tic, tic - X * s * (0.14 if i % 2 else 0.075), 0.022, hot)
		var hem := X * s * (0.12 + expand * 0.21)
		fx._tri(hem, h * 0.61, Vector3.ZERO, Color(ink, 0.66))
		fx._line(h * 0.43, h * 0.65 + X * s * 0.31, 0.056, ink)
	fx._facet(h * 0.68, Vector3(0.147, 0.14, 0.115) * height, hot)
	fx._line(h * 0.76 - X * 0.26, h * 0.76 + X * 0.26, 0.042, hot)
	fx._blade(h * 0.71, h * 0.3 + X * 0.1, X * 0.18, ink)


static func _quartet(fx, t: float, ink: Color, hot: Color) -> void:
	# A synchronized quartet in a fan of violet looking-glasses.
	var spread := smoothstep(0.0, 0.44, t)
	for i in 4:
		var n := i - 1.5
		var a := n * spread * -0.25
		var d := X.rotated(Z, a)
		var u := Y.rotated(Z, a)
		var p := C + X * n * (0.09 + 0.44 * spread) + Y * (0.12 - absf(n) * 0.101) + Z * 0.083 * i
		var top := p + u * 0.54
		var foot := p - u * 0.39
		for s: float in SIDES:
			var rim := p + d * 0.268 * s
			fx._tri(top, rim, foot, Color(ink, 0.27))
			fx._line(top, rim, 0.021, hot)
			fx._line(rim, foot, 0.029, ink)
			fx._tri(foot + d * 0.16 * s, p, foot, ink)
		fx._facet(p + u * 0.061, Vector3(0.073, 0.093, 0.062), hot)
		fx._line(p + u * 0.128 - d * 0.15, p + u * 0.128 + d * 0.15, 0.046, hot)
		fx._blade(p + u * 0.07, u * 0.285 + d * 0.064, d * 0.118, ink)
		var wand := p + d * 0.21 + u * (0.12 + 0.138 * sin(13.0 * t))
		fx._line(p - u * 0.14, wand, 0.031, hot)
		fx._facet(wand, Vector3.ONE * 0.049, Color.WHITE)


static func _bell(fx, t: float, ink: Color, hot: Color) -> void:
	var swing := sin(14.0 * t) * 0.41 * (1.0 - t)
	var p := Y * 1.07
	var d := X.rotated(Z, swing)
	var down := -Y.rotated(Z, swing)
	fx._facet(p, Vector3(0.083, 0.11, 0.082), hot)
	for s: float in SIDES:
		var top := p + d * 0.23 * s + down * 0.13
		var rim := p + d * 0.46 * s + down * 0.69
		fx._tri(p, top, p + down * 0.69, ink)
		fx._tri(top, rim, p + down * 0.69, ink.darkened(0.16))
		fx._line(p, top, 0.036, hot)
		fx._line(top, rim, 0.031, hot)
		fx._line(p + down * 0.69, rim + d * s * 0.045, 0.081, hot)
		for i in 5:
			var u := smoothstep(0.12 + 0.072 * i, 0.58 + 0.082 * i, t)
			var shard := X * s * (0.52 + 0.69 * u) + Y * (0.24 + 0.14 * i + 0.11 * sin(u * PI))
			var split := Y.rotated(Z, s * (u * 3.3 + i * 0.39))
			fx._blade(shard, split * 0.283, split.cross(Z) * 0.063, hot if i % 2 else ink)
	var clapper := p + down * 0.781 + d * swing * 0.68
	fx._line(p + down * 0.54, clapper, 0.053, hot)
	fx._facet(clapper, Vector3.ONE * 0.113, hot)


static func _briars(fx, t: float, ink: Color, hot: Color) -> void:
	for i in 8:
		var d := _orbit(i * TAU / 8 + 0.36)
		var side := d.cross(Y)
		var root := Y * 0.041
		for j in 4:
			var u := 0.19 + 0.81 * smoothstep(0.09 * j, 0.39 + 0.09 * j, t)
			var bend := 1.0 if j % 2 else -1.0
			var tip := d * u * (j + 1) * 0.286 + side * u * bend * 0.104 + Y * (0.045 + 0.073 * u)
			var thorn := u * (Y * (0.22 + 0.13 * sin(i + j)) + side * bend * 0.174 - d * 0.09)
			fx._line(root, tip, 0.065, ink)
			fx._blade(tip, thorn, side * 0.073, ink.lerp(hot, 0.49))
			root = tip


static func _footlights(fx, t: float, ink: Color, hot: Color) -> void:
	var focus := C + Y * (0.11 + 0.19 * sin(t * PI))
	for i in 3:
		var lens := Y * 1.48 + X * (i - 1) * 0.82
		var target := Y * 0.02 + X * (i - 1) * (0.81 - 0.74 * sin(t * PI))
		var width := 0.22 + 0.15 * sin(t * PI)
		fx._facet(lens, Vector3(0.11, 0.11, 0.097), ink)
		fx._tri(lens, target - X * width, target + X * width, Color(hot, 0.15))
		for s: float in SIDES:
			fx._line(lens, target + X * width * s, 0.017, Color(ink, 0.66))
			fx._blade(target, X * width * s + Y * 0.054, Y * 0.056, ink)
	for i in 8:
		var d := X.rotated(Z, i * TAU / 8 + t * 0.47)
		fx._blade(focus, d * (0.33 if i % 2 else 0.57), d.cross(Z) * 0.076, hot)
	fx._facet(focus, Vector3.ONE * 0.104, Color.WHITE)


static func _chairs(fx, t: float, ink: Color, hot: Color) -> void:
	# Two chairs take a running leap, kick and ricochet.
	var hit := smoothstep(0.0, 0.51, t)
	var bounce := smoothstep(0.51, 0.89, t)
	for s: float in SIDES:
		var a := s * (0.51 * hit - 1.62 * bounce)
		var d := X.rotated(Z, a) * s
		var up := Y.rotated(Z, a)
		var p := X * s * (0.86 - 0.54 * hit + bounce * 0.53) + Y * (0.34 + 0.49 * sin(t * PI))
		var near := p - d * 0.21
		var far := p + d * 0.19
		var back := far + up * 0.443
		var depth := Z * 0.18 + d * 0.074 + up * 0.055
		fx._tri(near, far, near + depth, ink)
		fx._tri(near + depth, far, far + depth, ink)
		for j in 2:
			var edge := depth * j
			fx._line(near + edge, far + edge, 0.074, hot)
			fx._line(far + edge - up * 0.334, back + edge, 0.062, ink)
			fx._line(near + edge, near + edge - up * 0.33 - d * 0.094, 0.059, ink)
			fx._line(back + edge, back + edge - up * 0.15, 0.034, hot)
		fx._line(back, back + depth, 0.093, hot)
		fx._line(back - up * 0.162, back + depth - up * 0.162, 0.055, ink)
		fx._facet(back, Vector3(0.044, 0.058, 0.05), hot)


static func _moths(fx, t: float, ink: Color, hot: Color) -> void:
	# A paper swarm takes bites out of a luminous M from both ends.
	for s: float in SIDES:
		var top := Y * 0.97 + X * s * 0.36
		var corner := Y * 0.19 + X * s * 0.56
		var bend := Y * 0.45
		var bite := smoothstep(0.22, 0.84, t)
		fx._line(top, corner.lerp(top, bite), 0.049, hot)
		fx._line(top.lerp(bend, bite), bend, 0.049, hot)
		for i in 3:
			var u := smoothstep(0.04 * i, 0.48 + i * 0.11, t)
			var p := X * s * (0.94 - 0.68 * u + 0.1 * cos(i * 4.0 + t * 9)) + Y * (0.29 + 0.315 * i)
			var flap := t * 22.0 + i * 1.8
			p += Z * 0.066 * i + Y * 0.106 * sin(flap)
			fx._line(p - Y * 0.086, p + Y * 0.1, 0.045, hot)
			for wing: float in SIDES:
				var across := X * wing * (0.184 + 0.063 * cos(flap)) + Z * sin(flap) * 0.167
				var tip := p + across + Y * 0.16
				var hem := p + across * 0.78 - Y * 0.105
				fx._tri(p, tip, p + across * 0.89, ink)
				fx._tri(p, p + across, hem, ink.lightened(0.39))
				fx._line(p, tip, 0.022, hot)
				fx._line(p + Y * 0.062, p + Y * 0.155 + X * wing * 0.062, 0.018, hot)


static func _dice(fx, t: float, ink: Color, hot: Color) -> void:
	for s: float in SIDES:
		var u := smoothstep(0.0, 0.6 + 0.1 * s, t)
		var a := s * (0.2 + 4.56 * (1.0 - u))
		var p := X * s * (0.27 + 0.27 * u) + Y * (0.35 + 0.62 * sin(u * PI))
		var d := X.rotated(Z, a) * 0.272
		var h := Y.rotated(Z, a) * 0.272
		var depth := (d - h) * 0.31 - Z * 0.22
		var tint := ink if s > 0 else Color("1ab4be")
		var edge := hot if s > 0 else Color("edffff")
		# Side bevel, front face, contrasting three and five pips.
		for j in 4:
			var v := (d + h).rotated(Z, j * PI / 2)
			var q := v.rotated(Z, PI * 0.5)
			fx._tri(p + v, p + q, p + v + depth, tint.darkened(0.32))
			fx._tri(p + q, p + q + depth, p + v + depth, tint.darkened(0.21))
		for j in 4:
			var v := (d + h).rotated(Z, j * PI / 2)
			var q := v.rotated(Z, PI * 0.5)
			fx._tri(p, p + v, p + q, tint)
			fx._line(p + v, p + q, 0.026, edge)
			if s > 0 or j % 2 == 0:
				fx._facet(p + v * 0.55 + Z * 0.028, Vector3.ONE * 0.058, edge)
		fx._facet(p + Z * 0.028, Vector3.ONE * 0.059, edge)
