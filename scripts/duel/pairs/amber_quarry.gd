extends RefCounted
## Ochre geodes in a suspended quarry. Each large stone marks one
## collider. The lower teeth count down and turn red before the drop.
const Clock := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const Rock := preload("res://scripts/duel/pairs/stone_force_art.gd")
const UP := Vector3.UP
const CITRINE := Color("ffe388")
const MAGMA := Color("fb662e")


static func ore(w: float, index: int, t: float, hot: bool) -> Array:
	var out := []
	var size := w / 3.0
	for i in range(-1, 2):
		for j in range(-1, 2):
			for k in range(-1, 2):
				var corner := absi(i) + absi(j) + absi(k) == 3
				if corner and (index + i * j * k + 2) % 3 != 1:
					continue
				var seam := j == 0 and (k == 0 or i == 0 or i != k)
				var v := Vector3(i, j, k) * size
				v = v.rotated(UP, 0.18 * sin(t * 1.47 + index * 5.2))
				var colour: Color = Rock.STRATA[clampi(j + 1 + ((index + i + 4 + k) % 2), 0, 3)]
				var face := MAGMA if hot else CITRINE
				out.append(VoxelShape.cube(v, size * (0.93 if seam else 1.02), face if seam else colour, 0.85 if seam else 0.025))
	return out


static func _block(out: Array, p: Vector3, w: float, index: int, t: float, hot: bool) -> void:
	for cube: Array in ore(w, index, t, hot):
		cube[0] += p
		out.append(cube)
	for j in 3:
		var side := Vector3.RIGHT.rotated(UP, j * TAU / 3.0 + 0.81 * t + index * 0.61)
		var a := p + side * (w * 0.74)
		var y := (0.5 - fposmod(t * 0.69 + j * 0.375, 1.0)) * w
		out.append(VoxelShape.cube(a + UP * y, 0.067, MAGMA if hot else CITRINE, 0.94))


static func flight(t: float, speed: float, quiet: bool) -> Array:
	if quiet:
		t = 0.0
	var out := []
	_block(out, Vector3.ZERO, 0.37, 1, t, false)
	Clock.shell(out, Vector3.ZERO, 0.36, t, 7)
	for i in 11:
		var d := Vector3.RIGHT.rotated(Vector3.FORWARD, i * TAU / 11.0 + t * 2.46)
		var u := fposmod(t * 1.62 + i * 0.472, 1.0)
		var p := d * (0.33 - 0.16 * u) + Vector3.BACK * minf(1.36, speed * 0.057) * u
		Clock.edge(out, p, p + Vector3.BACK * 0.21, 0.092 * (1.13 - u), Rock.CLAY if i % 2 else CITRINE, 0.59)
	return out


static func _warn(out: Array, a: Vector3, side: Vector3, post: bool, index: int, t: float) -> void:
	var height := 2.84 if post else 1.58 + 0.47 * (index % 2)
	var head := a + UP * height
	var foot := a + UP * 0.095
	Clock.edge(out, foot - side * 0.29, foot + side * 0.29, 0.105, Rock.BROWN, 0.15)
	for s: int in [-1, 1]:
		var p := head + side * (0.27 * s)
		Clock.edge(out, foot, foot + side * (0.21 * s) + UP * 0.36, 0.089, Clock.HONEY, 0.85)
		Clock.edge(out, p, p - UP * 0.36, 0.075, CITRINE, 0.82)
	for i in 4:
		var a1 := foot.lerp(head, (i + 0.45) / 4.0)
		out.append(VoxelShape.cube(a1, 0.083, Clock.BRASS, 0.77))
	_block(out, head, 0.43, index, t, false)


static func paint(c: Node, out: Array, quiet: bool) -> void:
	var t := 0.0 if quiet else float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	var left := float(c.deadline) - float(c.age)
	var hot := left < 0.33
	var j := 0
	for site: Dictionary in c.sites:
		if not site.open:
			_warn(out, site.at, side, c.spec.form == "raise", j, t)
		j += 1
	if not c.trap.is_empty():
		var pos: Vector3 = c.trap.at
		for i in 6:
			var d := side.rotated(UP, i * TAU / 6.0)
			var p: Vector3 = pos + d * float(c.trap.r) * 0.69 + UP * 0.09
			_block(out, p, 0.23, i, t, false)
			Clock.edge(out, p, p - d * 0.47, 0.071, CITRINE, 0.63)
		Clock.glass(out, pos + UP * 0.42, side, 0.33, t)
	if not c.ray.is_empty():
		Clock.edge(out, c.ray.from, c.ray.to, 0.078, CITRINE, 0.87)
	for q: Dictionary in c.pockets:
		if q.a != q.b:
			Clock.shell(out, q.b, float(q.r) * 0.69, t, 5)
		Clock.shell(out, q.a, float(q.r), t, 4 if c.pockets.size() > 4 else 9)
	for q: Dictionary in c.blocks:
		var p: Vector3 = q.at
		var w := float(q.w)
		_block(out, p, w, int(q.i), t, hot)
		var a := p - UP * (w * 0.5 + (0.33 if hot else 0.18))
		for s: int in [-1, 1]:
			Clock.edge(out, a, a + UP * 0.15 + side * (0.14 * s), 0.076, MAGMA if hot else Clock.HONEY, 0.92)
		if int(q.i) == 0:
			Clock.glass(out, p + UP * (w * 0.5 + 0.29), side, 0.23, t)
	for q: Dictionary in c.mantle:
		if q.visible:
			_block(out, q.at, float(c.cfg.guard_m), int(q.index), t, false)
	for q: Dictionary in c.prints:
		var u := clampf((float(c.age) - float(q.t)) / 0.31, 0.0, 1.0)
		for i in 17:
			var radial := side * sin(i * 2.41) + UP * cos(i * 2.41)
			var p: Vector3 = q.at + (radial * 0.66 - q.dir * 0.25) * (u if not quiet else 0.48)
			out.append(VoxelShape.cube(p, 0.169 * (1.0 - u), Clock.HONEY if i % 4 == 0 else Rock.CLAY, 0.54))
