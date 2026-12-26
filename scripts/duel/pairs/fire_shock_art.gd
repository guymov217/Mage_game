extends RefCounted
## A rotating cage of embers. Each tongue forks at the hot yellow bead.
const UP := Vector3.UP
const RED := Color("ad260e")
const ORANGE := Color("ff6821")
const YELLOW := Color("ffce24")
const SUN := Color("fff6b0")
const COAL := Color("491a17")


static func ball(t: float, speed: float) -> Array:
	var out := []
	var span := minf(1.6, 0.2 + t * speed)
	for p: Vector3 in VoxelShape.shell_cells(Vector3(0.146, 0.146, 0.22), 0.071):
		out.append(VoxelShape.cube(p, 0.074, SUN if p.z < 0.0 else YELLOW, 1.31))
	for i in 7:
		for k in 16:
			var u := k / 15.0
			var a := t * 6.8 + TAU * i / 7.0 + u * 2.6
			var d := Vector3(cos(a), sin(a), 0)
			var travel := -0.21 + span * u
			var r := 0.082 + 0.17 * sin(PI * pow(u, 0.64))
			var p := d * r + Vector3.BACK * travel + UP * u * u * 0.17
			var pulse := sin(40.0 * t - 17 * u + i * 3.0)
			out.append(VoxelShape.cube(p, 0.116 - 0.072 * u, ORANGE.lerp(RED, u), 1.03 - 0.42 * u))
			if pulse > -0.32:
				out.append(VoxelShape.cube(p + d * (0.056 + 0.032 * pulse), 0.056, YELLOW, 1.23))
	return out


## Jagged, tapered current. Keep the endpoints fixed where the game hit.
static func arc(out: Array, a: Vector3, b: Vector3, t: float, wide: float, hot := false) -> void:
	var span := a.distance_to(b)
	if span < 0.015:
		return
	var frame := SolidPieces.basis_fwd(a.direction_to(b))
	var count := clampi(ceili(span / 0.26), 4, 64)
	var prior := a
	var seed := floori(t * 21.0) % 91
	for i in range(1, count + 1):
		var u := float(i) / count
		var theta := seed * 0.76 + i * 4.77 + sin(seed * 7.0 + i)
		var side := frame.x * cos(theta) + frame.y * sin(theta)
		var off := side * minf(0.165, 0.086 * span) * sin(PI * u)
		var here := a.lerp(b, u) + off
		var n := clampi(ceili(here.distance_to(prior) / maxf(0.034, wide * 0.8)), 1, 13)
		for j in n:
			var p := prior.lerp(here, float(j) / n)
			out.append(VoxelShape.cube(p, wide, SUN if j % 3 else (ORANGE if hot else YELLOW), 1.31))
		if i % 3 == 1:
			for j in 4:
				var twig := here + off * (0.51 * j) + frame.z * 0.042 * j
				out.append(VoxelShape.cube(twig, wide * (0.83 - j * 0.13), ORANGE if hot else YELLOW, 1.08))
		prior = here


static func flame(out: Array, p: Vector3, t: float, size: float, n := 4) -> void:
	for i in n:
		var a := i * 2.4 + 2.8 * t
		var d := Vector3(cos(a), 0, sin(a))
		var h := size * (0.78 + 0.21 * sin(15 * t + i))
		for j in 8:
			var u := j / 8.0
			var off := d * (0.06 + 0.055 * sin(6 * u + t * 12.0 + i))
			var at := p + off * size + UP * h * u
			var col := YELLOW if j < 2 else (ORANGE if j < 5 else RED)
			out.append(VoxelShape.cube(at, size * (0.16 - u * 0.088), col, 1.13 - 0.42 * u))
		var v := fposmod(t * 2.0 + i * 0.4, 1.0)
		out.append(VoxelShape.cube(p + d * 0.18 * h + UP * h * (0.4 + 0.8 * v), 0.05 * size, YELLOW, 1.2))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for s: Dictionary in c.sparks:
		var heat := 1.0 - (t - float(s.born)) / float(c.cfg.flash_s)
		arc(out, s.a, s.b, t, 0.047 + heat * 0.049, true)
		flame(out, s.b, t, 0.51 * heat)
		if s.grounded:
			for i in 7:
				var off := Vector3.RIGHT.rotated(UP, i * 0.89)
				out.append(VoxelShape.cube(s.b + off * 0.2 + UP * 0.06, 0.13, COAL, 0.34))
	if not c.ray.is_empty():
		var r: Dictionary = c.ray
		arc(out, r.from, r.to, t, 0.087, true)
		var basis := SolidPieces.basis_fwd(r.dir)
		var count := clampi(ceili((r.from as Vector3).distance_to(r.to) * 13.0), 1, 210)
		for i in count:
			var a := 23.0 * t + i * 0.47
			var pos := (r.from as Vector3).lerp(r.to, float(i) / count) + (basis.x * cos(a) + basis.y * sin(a)) * 0.096
			out.append(VoxelShape.cube(pos, 0.095, ORANGE, 0.96))
		flame(out, r.to, t, 0.87)
	if not c.wave.is_empty():
		var extent := float(c.wave[3])
		var steps := 41 if extent > 3 else 17
		var fraction := clampf(0.08 + t * 3.4, 0.0, 1.0)
		for i in steps:
			var dir := (c.wave[1] as Vector3).rotated(UP, lerpf(-extent, extent, i / float(steps - 1)))
			var at: Vector3 = c.wave[0] + dir * float(c.wave[2]) * fraction
			flame(out, at - UP * 0.35, t + i, 0.88 * clampf((0.52 - t) * 6.0, 0.0, 1.0), 2)
			if extent < 3 and i % 4 == 0:
				arc(out, c.wave[0], at, t, 0.059, true)
	for i in c.lamps.size():
		var p: Vector3 = c.lamps[i]
		var is_post: bool = c.spec.form == "raise"
		var h := float(c.cfg.stake_m) * minf(1.0, t * 5.0)
		flame(out, p + UP * 0.15, t + 0.24 * i, h, 6 if is_post else 3)
		if is_post:
			for j in 21:
				out.append(VoxelShape.cube(p + UP * j * h / 21, 0.17, COAL if j % 4 else ORANGE, 0.28))
			for j in 5:
				var d := Vector3.RIGHT.rotated(UP, j * 1.257 + t)
				arc(out, p + UP * h * 0.69, p + d * 0.52 + UP * (h + 0.46), t, 0.08, true)
		elif i > 0 and p.distance_to(c.lamps[i-1]) < 0.83:
			arc(out, p + UP * h * 0.74, c.lamps[i-1] + UP * h * 0.74, t, 0.062, true)
	if not c.trap.is_empty():
		var p: Vector3 = c.trap.at + UP * 0.044
		for i in 47:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 47.0)
			var r := float(c.trap.r) * (0.75 + 0.13 * cos(6.0 * TAU * i / 47))
			out.append(VoxelShape.cube(p + d * r, 0.12, RED if t < c.trap.arm else ORANGE, 0.74))
			if i % 8 == 0:
				arc(out, p + d * r, p, t * 0.2, 0.039, true)
		flame(out, p, t, 0.43)
	if c.coat > 0.0:
		var chest: Vector3 = c.source.torso.global_position
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 12 + t)
			var at := chest + d * 0.46 - UP * 0.38
			flame(out, at, t + i, 0.82, 2)
			if i % 3 == 0:
				arc(out, at, chest + d * 0.29 + UP * 0.53, t, 0.041, true)
