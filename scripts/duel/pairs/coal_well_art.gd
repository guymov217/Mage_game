extends RefCounted
## The furnace has tongues that dive towards the heart from above.
## The slag marker shows the falling weight and its exact low shadow.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const WHITE := Color("fff8db")
const GOLD := Color("ffcb4e")
const AMBER := Color("ff7b23")
const RED := Color("bd3020")
const SMOKE := Color("b7a0a8")
const CORE := Color("291b2d")
const COAL := [Color("2e2430"), Color("483642"), Color("533c40"), Color("72515a")]
const FIRE := [RED, AMBER, GOLD, WHITE]


static func pay() -> Dictionary:
	return {"kind":"smoulder", "colors":FIRE, "burn_s":0.26, "linger_s":0.46, "size":0.064, "fill":0.11, "emit":0.95}


static func flight(t: float, speed: float, quiet: bool) -> Array:
	if quiet:
		t = 0.0
	var out := []
	for i in range(-2, 3):
		for j in range(-2, 3):
			for z in range(-2, 3):
				var k := i * i + j * j + z * z
				if k < 2 or k > 6:
					continue
				var x := Vector3(i, j, z).rotated(Vector3.BACK, t * 2.8) * 0.104
				out.append(VoxelShape.cube(x, 0.112, GOLD if k <= 4 else AMBER, 0.78))
	for i in 17:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 17.0)
		var u := fposmod(t * 1.72 + i * 0.287, 1.0)
		var tip := d * 0.32 * (1.0 - 0.54 * u) + Vector3.BACK * (u * minf(1.29, speed * 0.051))
		Draw.line(out, tip, tip + Vector3.BACK * 0.21, 0.115 * (1.07 - u), FIRE[(i + 1) % 4], 0.86)
	out.append(VoxelShape.cube(Vector3.BACK * 0.24, 0.195, CORE, 0.015))
	return out


static func slag(size: Vector3, heat: float) -> Array:
	var out := []
	var count := 4
	var w := size.x / count
	var high := maxi(2, roundi(size.y / w))
	var deep := maxi(2, roundi(size.z / w))
	for i in count:
		for j in high:
			for k in deep:
				var corner := (i == 0 or i == count - 1) and (k == 0 or k == deep - 1)
				if corner and j == high - 1 and (i != k or i == 0):
					continue
				var a := size * Vector3((i + 0.5) / count - 0.5, (j + 0.5) / high - 0.5, (k + 0.5) / deep - 0.5)
				var s := (i + 2 * k + j * 3) % 4
				var fissure := s == 0 or j == high - 1
				var molten := RED.lerp(GOLD if fissure else AMBER, heat)
				if heat > 0.65 and fissure:
					molten = molten.lerp(WHITE, (heat - 0.65) / 0.35)
				var c := (COAL[s] as Color).lerp(molten, clampf(heat * (2.3 if fissure else 1.16), 0.0, 1.0))
				out.append(VoxelShape.cube(a, w * 1.024, c, heat * (1.13 if fissure else 0.52)))
	return out


static func _inward(out: Array, a: Vector3, scale_: float, t: float, hot: float) -> void:
	var w := scale_ * (0.24 + 0.18 * hot)
	for i in 7:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / 7.0 + t * 0.81)
		var u := fposmod(t * 0.97 + i * 0.315, 1.0)
		var previous := a + d * (scale_ * 0.28)
		for j in 6:
			var k := (j + 1.0) / 6.0
			var arc := d.rotated(UP, -k * 1.47)
			var y := (0.24 + sin(i * 1.72) * 0.74) * k + sin(PI * k) * 0.38
			var p := a + (arc * (0.27 + k * 0.66) + UP * y) * scale_
			Draw.line(out, previous, p, scale_ * (0.155 - k * 0.087), FIRE[clampi(3 - j / 2, 0, 3)], hot * (1.0 - k * 0.61))
			previous = p
		var chip := d.rotated(UP, u * 1.1) * ((1.0 - u) * 1.31 + 0.24) + UP * ((1.0 - u) * 0.75)
		out.append(VoxelShape.cube(a + chip * scale_, 0.083 + u * 0.061, COAL[i % 4], 0.11))
	out.append(VoxelShape.cube(a, w, CORE, 0.03))
	out.append(VoxelShape.cube(a + UP * 0.53 * w, 0.73 * w, RED, 0.49))


static func _weight(out: Array, a: Vector3, r: float, t: float, u: float, height: float) -> void:
	var w := minf(r, 1.4) / 5.0
	for i in range(-4, 5):
		for j in range(-4, 5):
			var k := absi(i) + absi(j)
			if k > 5 or (k > 1 and k < 5 and i != 0 and j != 0):
				continue
			var p := a + Vector3(i * w, 0.022 - w * 0.49, j * w)
			out.append(VoxelShape.cube(p, w, AMBER if k == 5 else CORE, 0.87 if k == 5 else 0.03))
	for i in 4:
		var d := Vector3.RIGHT.rotated(UP, i * PI * 0.5)
		var p := a + d * (0.69 + 0.25 * (1.0 - u))
		Draw.line(out, p + UP * 0.11, p + UP * 0.53 + d * 0.17, 0.085, GOLD, 0.94)
	var centre := a + UP * lerpf(height, 0.25, pow(u, 2.6))
	for cube: Array in slag(Vector3(0.56, 0.49, 0.56), 1.0):
		cube[0] = centre + (cube[0] as Vector3).rotated(UP, t * 0.71)
		out.append(cube)
	for i in 3:
		var side := Vector3.RIGHT.rotated(UP, i * TAU / 3.0)
		Draw.line(out, centre + side * 0.29, centre + side * 0.21 + UP * 0.42, 0.086, AMBER, 0.91)


static func paint(c: Node, out: Array) -> void:
	var quiet := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if quiet else float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in c.marks:
		var u := clampf((float(c.age) - float(q.born)) / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
		if c.low:
			_weight(out, q.at, float(q.r), t, u, float(c.cfg.drop_m))
		else:
			var height := 0.52 + u * 0.54
			for s: int in [-1, 1]:
				var p: Vector3 = q.at + side * s * 0.34 + UP * 0.09
				Draw.line(out, p, p + UP * height - side * s * 0.27, 0.123, AMBER, 0.94)
				Draw.line(out, p + UP * height * 0.25, p + UP * 0.37 + side * s * 0.23, 0.094, GOLD, 0.78)
			out.append(VoxelShape.cube(q.at + UP * height, 0.22, RED, 0.48))
	for q: Dictionary in c.wells:
		if c.low:
			var size: Vector3 = q.size
			var pose := Transform3D(Basis.IDENTITY, q.at + UP * size.y * 0.51)
			if is_instance_valid(q.get("rock")):
				pose = q.rock.global_transform
			for cube: Array in slag(size, float(q.hot)):
				cube[0] = pose * cube[0]
				out.append(cube)
			for i in 9:
				var u := fposmod(t * 0.84 + i * 0.37, 1.0)
				var radial := Vector3.RIGHT.rotated(UP, i * 2.401 + u * 0.29)
				var a: Vector3 = q.at + radial * (0.34 + (1.0 - u) * 1.16) + UP * (0.14 + u * 0.25)
				Draw.line(out, a, a + radial * 0.24, 0.079, SMOKE if i % 3 else AMBER, float(q.hot) * 0.71)
		else:
			_inward(out, q.mid, 0.63 if c.wells.size() > 2 else 0.91, t, float(q.hot))
	if not c.jet.is_empty():
		Draw.line(out, c.jet.from, c.jet.to, 0.074, GOLD if c.low else AMBER, 0.82)
	if not c.trap.is_empty():
		for i in 5:
			var v := d.rotated(UP, i * TAU / 5.0)
			var a: Vector3 = c.trap.at + v * 0.47 + UP * 0.047
			Draw.line(out, a, a - v * 0.21 + v.cross(UP) * 0.16, 0.056, RED, 0.53)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			if not is_instance_valid(arm.fore) or arm.fore.severed or arm.fore.missing:
				continue
			var a: Vector3 = arm.fore.global_position
			if c.low:
				for cube: Array in slag(Vector3.ONE * 0.29, 0.81):
					cube[0] += a
					out.append(cube)
			else:
				_inward(out, a, 0.29, t, 0.89)
