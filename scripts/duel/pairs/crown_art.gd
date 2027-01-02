extends RefCounted
## Water that has stopped: a splash caught as it opened, like cut glass. Walls that lean out, points of their own height, and a
## round drop standing over each point. Every shape is a list of ClearMatter cells and grows with `u` (0 shut .. 1 open).
const Clear := preload("res://scripts/duel/pairs/clear_matter.gd")
const UP := Vector3.UP
const DEEP := Color("2f9fc0")
const WATER := Color("7fdcec")
const RIM := Color("dafcff")
const ICE := Color("eaf6ff")


static func _rnd(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


## `foot`: the middle of its base. `r`: half its width at the lip. `tall`: up to the lip's points. `fall`: 0 stands .. 1 is down.
static func crown(foot: Vector3, r: float, tall: float, u: float, fall := 0.0) -> Array:
	var out := []
	var s := clampf(r * 0.052, 0.042, 0.095)
	var points := clampi(roundi(r * 9.0), 7, 17)
	var open := 0.35 + 0.65 * u
	var h := tall * 0.52 * u * (1.0 - fall)
	var wide := 1.0 + fall * 0.45
	var around := ceili(TAU * r * open / s)
	var rows := maxi(1, ceili(h / (s * 0.94)))
	for i in around:
		var a := TAU * i / around
		var d := Vector3(cos(a), 0.0, sin(a))
		var beat := fposmod(a / TAU * points, 1.0)
		var near := absf(beat - 0.5) * 2.0                 # 0 at a point, 1 between two
		var lip := 1.0 - 0.34 * pow(near, 1.3)
		for j in rows:
			var k := (j + 0.5) / rows
			if k > lip:
				break
			var flare := 0.62 + 0.12 * k + 0.26 * k * k + 0.012 * sin(a * points * 0.5 + k * 9.0)
			var p := foot + d * r * open * wide * flare + UP * (k * h + s * 0.4)
			var top := k + 1.0 / rows > lip
			out.append([p, s * (1.34 if top else 1.08), RIM if top else WATER.lerp(DEEP, 0.75 - k * 0.6), 0.30 - 0.2 * k, 1.25 if top else 0.55 + 0.35 * near])
	# its floor: a thin sheet that ran out before it stopped, thick at its edge
	var sheet := ceili(TAU * r * 0.98 * open * wide / (s * 2.0))
	for i in sheet:
		var a := TAU * i / sheet
		var d := Vector3(cos(a), 0.0, sin(a))
		var reach := r * open * wide * (0.93 + 0.12 * _rnd(i / 3, 5))
		out.append([foot + d * reach + UP * s * 0.35, Vector3(s * 1.9, s * 0.8, s * 1.9), WATER, 0.18, 0.75])
		out.append([foot + d * r * 0.78 * open * wide + UP * s * 0.2, Vector3(s * 2.0, s * 0.45, s * 2.0), WATER, 0.12, 0.4])
	# the points, each a finger that thins, and what flew off it and stands in the air
	for i in points:
		var a := TAU * (i + 0.5) / points
		var d := Vector3(cos(a), 0.0, sin(a))
		var high := tall * (0.30 + 0.24 * _rnd(i, 1)) * u * (1.0 - fall)
		var root := foot + d * r * open * wide * 0.98 + UP * h
		var lean := d * r * 0.17 * u
		var n := maxi(2, ceili(high / (s * 0.8)))
		for j in n:
			var k := (j + 0.5) / n
			var w := s * (1.9 - 1.15 * k)
			out.append([root + lean * k * k + UP * high * 0.72 * k, w, RIM if k > 0.55 else WATER, 0.12, 0.75 + 0.5 * k])
		var tip := root + lean * 1.25 + UP * high * (0.86 + 0.25 * u)
		Clear.drop(out, tip - UP * fall * tall * 0.5, s * (0.95 + 0.7 * _rnd(i, 2)), RIM, 0.08, 1.0)
		if i % 2 == 0:
			var far := foot + d * r * open * wide * (1.12 + 0.2 * _rnd(i, 3)) + UP * (h + high * (0.45 + 0.9 * _rnd(i, 4)))
			Clear.drop(out, far - UP * fall * tall * 0.7, s * (0.55 + 0.4 * _rnd(i, 6)), WATER, 0.1, 1.0)
	return out


## A jet that stopped along its way: one tall wavy sheet with a comb of drops over it.
static func sheet(a: Vector3, b: Vector3, tall: float, u: float, fall := 0.0) -> Array:
	var out := []
	var way := (b - a).slide(UP)
	var long := way.length()
	if long < 0.2:
		return out
	way /= long
	var side := way.cross(UP)
	var s := 0.098
	var n := ceili(long * u / s)
	for i in n:
		var x := (i + 0.5) * s
		var lift := 0.62 + 0.24 * sin(x * 2.3 + 0.8) + 0.14 * sin(x * 5.9)
		var high := tall * lift * (1.0 - fall)
		var mid := a.lerp(b, x / long)
		var base := mid - UP * tall * 0.5
		var rows := maxi(1, ceili(high / (s * 0.95)))
		for j in rows:
			var k := (j + 0.5) / rows
			var p := base + UP * high * k + side * (0.10 * sin(x * 3.1 + k * 2.6) + fall * 0.5 * k * (1.0 if i % 2 else -1.0))
			var top := j == rows - 1
			out.append([p, s * (1.36 if top else 1.1), RIM if top else WATER.lerp(DEEP, 0.65 - k * 0.5), 0.28 - 0.18 * k, 1.2 if top else 0.6])
		if i % 5 == 2:
			var over := base + UP * (high + 0.12 + 0.2 * _rnd(i, 1)) + side * (0.16 * (_rnd(i, 2) - 0.5))
			Clear.drop(out, over - UP * fall * tall * 0.5, 0.045 + 0.045 * _rnd(i, 3), RIM, 0.08, 1.0)
	return out


## A breaker that stopped as it curled. `mid` its middle on the floor, `way` where it was going.
static func wave(mid: Vector3, way: Vector3, half: float, tall: float, u: float, fall := 0.0) -> Array:
	var out := []
	var side := way.cross(UP).normalized()
	var s := 0.1
	var n := ceili(half * 2.0 / s)
	for i in n:
		var x := -half + (i + 0.5) * s
		var edge := 1.0 - pow(absf(x) / half, 5.0) * 0.55
		var high := tall * edge * (0.86 + 0.09 * sin(x * 2.7) + 0.06 * sin(x * 6.1 + 1.0)) * u
		var base := mid + side * x + way * fall * 1.5
		var rows := maxi(2, ceili(high / (s * 0.92)))
		for j in rows:
			var k := (j + 0.5) / rows
			var lean := (-0.22 + 0.5 * k * k) * high * (0.5 + fall)
			var y := k * high * (1.0 - fall * 0.85)
			out.append([base + way * lean + UP * y, s * (1.42 - 0.3 * k), WATER.lerp(DEEP, 0.95 - k * 0.8), 0.34 - 0.24 * k, 0.55 + 0.5 * k])
			if k < 0.4:
				out.append([base + way * (lean - s * (1.4 - 2.0 * k)) + UP * y, s * 1.3, DEEP, 0.36, 0.4])
		# the curl: over and a little down
		for j in 5:
			var c := j / 4.0
			var p := base + way * (0.28 * high * (0.5 + fall) + 0.42 * high * 0.5 * sin(c * 1.9)) + UP * (high * (1.0 - fall * 0.85) - 0.16 * high * c * c)
			out.append([p, s * (1.25 - 0.35 * c), RIM if c > 0.5 else WATER, 0.1, 0.9 + 0.4 * c])
		if i % 4 == 1:
			var p := base + way * high * (0.36 + 0.16 * _rnd(i, 1)) + UP * high * (0.82 + 0.34 * _rnd(i, 2)) * (1.0 - fall)
			Clear.drop(out, p, 0.05 + 0.04 * _rnd(i, 3), RIM, 0.08, 1.0)
	return out


## A column that rises and opens like a mushroom at its top.
static func fountain(foot: Vector3, r: float, tall: float, u: float, fall := 0.0) -> Array:
	var out := []
	var s := 0.085
	var high := tall * 0.86 * u * (1.0 - fall)
	var rows := maxi(1, ceili(high / (s * 0.95)))
	for j in rows:
		var k := (j + 0.5) / rows
		var w := 0.23 - 0.10 * k + 0.05 * sin(k * 14.0)
		var n := ceili(TAU * w / s)
		for i in n:
			var a := TAU * i / n + k * 2.2
			out.append([foot + Vector3(cos(a), 0.0, sin(a)) * w + UP * k * high, s * 1.2, WATER.lerp(DEEP, 0.7 - 0.5 * k), 0.3 - 0.18 * k, 0.55 + 0.3 * k])
	var arms := 11
	for i in arms:
		var a := TAU * i / arms
		var d := Vector3(cos(a), 0.0, sin(a))
		var reach := r * (0.72 + 0.35 * _rnd(i, 1)) * u
		for j in 13:
			var c := (j + 0.5) / 13.0
			var p := foot + d * reach * c + UP * (high + 0.42 * u * sin(c * 2.35) * (1.0 - fall) - fall * c * 0.6)
			out.append([p, s * (1.5 - 0.8 * c), WATER if c < 0.6 else RIM, 0.12, 0.7 + 0.5 * c])
			if j == 12:
				Clear.drop(out, p + d * 0.12 - UP * (0.18 + 0.4 * _rnd(i, 2)), 0.05 + 0.04 * _rnd(i, 3), RIM, 0.08, 1.0)
	out.append_array(crown(foot, r * 0.75, 0.55, u, fall))
	return out


## A palm of water stopped in front of what it holds.
static func pane(at: Vector3, way: Vector3, r: float, u: float) -> Array:
	var out := []
	var b := SolidPieces.basis_fwd(way)
	for ring_ in 4:
		var w := r * (ring_ + 0.35) / 3.4 * u
		var n := maxi(1, ceili(TAU * w / 0.07))
		for i in n:
			var a := TAU * i / n
			var p := at + (b.x * cos(a) + b.y * sin(a)) * w + way * (0.02 + 0.05 * ring_ * ring_ * 0.4) * -1.0
			out.append([p, 0.082 if ring_ < 3 else 0.1, WATER if ring_ < 3 else RIM, 0.16, 0.6 + 0.2 * ring_])
	for i in 9:
		var a := TAU * i / 9.0
		Clear.drop(out, at + (b.x * cos(a) + b.y * sin(a)) * r * u * (1.2 + 0.2 * _rnd(i, 1)) - way * 0.12, 0.028 + 0.022 * _rnd(i, 2), RIM, 0.08, 1.0)
	return out


## The shot: a ball of water as big as a head with its own tail of drops.
static func ball(p: Vector3, way: Vector3, r: float, t: float) -> Array:
	var out := []
	Clear.drop(out, p, r, WATER, 0.22, 0.9)
	var b := SolidPieces.basis_fwd(way)
	for i in 14:
		var u := fposmod(i / 14.0 + t * 2.2, 1.0)
		var a := i * 2.399 + t * 5.0
		var q := p - way * (r + u * r * 4.2) + (b.x * cos(a) + b.y * sin(a)) * r * (0.75 - 0.4 * u)
		Clear.drop(out, q, r * 0.34 * (1.0 - u * 0.75), WATER if i % 2 else RIM, 0.12, 1.0)
	return out


## White ice in the same shape: what frost makes of it.
static func whiten(cells: Array) -> Array:
	return cells.map(func(c): return [c[0], c[1], ICE.lerp(Color("a9d8f2"), float(c[3])), 0.72, 0.6])
