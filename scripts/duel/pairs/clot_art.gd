extends RefCounted
## Wet carmine, a narrow orange vein then dry oxblood and ochre facets.
## Twin clefts recur in the dart, the two halves of the brace and the
## stepped heart on the wall. All artwork follows the actual contacts.
const UP := Vector3.UP
const LIQUID := [Color("670b27"), Color("b00930"), Color("e01f38"), Color("93082d")]
const VEIN := Color("ff6351")
const STONE := [Color("582328"), Color("9e3728"), Color("bc5234"), Color("763025")]
const WASH := [Color("8f2745"), Color("80c5db"), Color("4992bc")]
const HEIGHT := [1.94, 2.32, 2.47, 2.2, 1.35, 0.88, 1.45]


## A harpoon. Two blunt barbs curl out of the red bead, followed by
## dragged-out drops of different lengths. The eye is open from the side.
static func dart(t: float, speed: float) -> Array:
	var out := []
	var span := minf(1.32, t * speed + 0.21)
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD, t * 4.8 + 0.55)
	for i in 7:
		var p := Vector3.BACK * (i * 0.072 - 0.34)
		var w := 0.062 + i * 0.021
		out.append(VoxelShape.cube(p, w, LIQUID[i % 4], 0.28, 1.0, 1.0))
		out.append(VoxelShape.cube(p + UP * w * 0.47, w * 0.49, VEIN, 0.71, 1.0, 0.88))
	for k in 2:
		var wing := side * (1.0 if k else -1.0)
		for j in 12:
			var u := j / 11.0
			var p := Vector3.BACK * (u * 0.61 - 0.16) + wing * (0.03 + 0.26 * sin(u * 2.4))
			var wet := j < 6
			out.append(VoxelShape.cube(p, 0.1 - 0.038 * u, LIQUID[(j + k) % 4] if wet else STONE[j % 4], 0.23, 1.0, 0.92 if wet else 0.0))
		for j in 14:
			var u := j / 13.0
			var p := Vector3.BACK * span * (0.65 + 0.35 * k) * u
			p += wing * (0.023 + 0.096 * sin(3.4 * u)) - UP * u * u * 0.16
			out.append(VoxelShape.cube(p, 0.127 - 0.092 * u, VEIN if j == 9 else LIQUID[(j + k) % 4], 0.43, 1.0, 1.0))
	return out


static func _band(out: Array, at: Vector3, axis: Vector3, radius: float, width: float, t: float, dry: bool, stretch: bool) -> void:
	var side := axis.cross(UP).normalized() if absf(axis.y) < 0.96 else axis.cross(Vector3.RIGHT).normalized()
	var hard := smoothstep(0.06, 0.26, t)
	var close := smoothstep(0.0, 0.17, t)
	var ring := radius * (1.4 - 0.4 * close)
	var rows := 6 if stretch else 3
	for n in rows:
		for j in 12:
			var turns := j * TAU / 12.0
			var radial := side.rotated(axis, turns + 0.16 * n)
			var r := ring + (0.016 if n == 0 or n == rows - 1 else 0.0)
			var p := at + radial * r + axis * width * (0.74 - n) * 0.72
			var index := (j * 3 + n * 7) % 4
			var tint: Color = LIQUID[index].lerp(STONE[index], hard)
			if dry:
				tint = tint.lightened(0.28)
				p += radial * 0.032 * (j % 3)
			out.append(VoxelShape.cube(p, width * (0.34 + close * 0.66), tint, 0.15, 1.0, 1.0 - hard))
			if n == 1 and j % 2 == 0:
				out.append(VoxelShape.cube(p + radial * width * 0.65, width * 0.46, VEIN, 0.62))
			elif n == 0 and j % 3 == 0:
				out.append(VoxelShape.cube(p + radial * width * 0.76, width * 0.79, STONE[2], 0.18))


static func _cuff(out: Array, cuff: Node3D, stretch: bool) -> void:
	if cuff.done or not is_instance_valid(cuff.limb) or cuff.limb.severed:
		return
	var p: VoxelPart = cuff.limb
	var r := clampf(maxf(p.half_ext.x, p.half_ext.z) + 0.055, 0.126, 0.23)
	var axis := p.global_basis.y.normalized()
	if cuff.lodging != null and cuff.lodging.holds():
		axis = cuff.lodging.out()
		r = 0.23
	_band(out, cuff.point(), axis, r, r * 0.61, float(cuff.age), cuff.brittle, stretch)


## Dark buttresses and high lobes frame a vein on both sides. When a
## rib breaks its slice of the carving goes with the solid underneath.
static func _rib(out: Array, s: Dictionary, dir: Vector3, t: float, rise: float) -> void:
	var x := absi(int(s.x))
	var size := float(s.width)
	var grow := smoothstep(0.0, rise, t)
	var h := float(s.height) * grow
	var n := maxi(1, ceili(h / size))
	var dry := smoothstep(rise * 0.48, rise + 0.15, t)
	for j in n:
		var y := h * (j + 0.5) / n
		var p: Vector3 = s.at + UP * y
		var idx := (x * 3 + j * 7 + j / 2) % 4
		var c: Color = LIQUID[idx].lerp(STONE[idx], dry)
		out.append(VoxelShape.cube(p, size * 1.03, c, 0.11, 1.0, 1.0 - dry))
	for face: float in [-1.0, 1.0]:
		var front := dir * face * size * 0.61
		var a: Vector3 = s.at + front
		var heart := x <= 3
		var steps := ceili(h / (size * 0.47))
		for j in steps:
			var y := (j + 0.5) * h / steps
			var low := grow * (0.41 + 0.33 * x)
			var inside := heart and y > low and y < h - 0.07
			var lip := inside and (y < low + size * 0.46 or h - y < size * 0.67)
			var ink: Color = LIQUID[2 if j % 3 else 1] if inside else STONE[0 if j % 2 else 3]
			var p := a + UP * y
			for k in 2:
				var along := dir.cross(UP) * size * (0.24 if k else -0.24)
				out.append(VoxelShape.cube(p + along, size * 0.52, VEIN if lip else ink, 0.65 if lip else (0.29 if inside else 0.01)))
			if inside and j % 3 == 0:
				out.append(VoxelShape.cube(p + front * 0.46, size * 0.235, VEIN, 0.6))
		if x in [2, 6]:
			for j in 3:
				out.append(VoxelShape.cube(a + UP * (h + j * 0.113 * grow), size * (0.62 - 0.17 * j), LIQUID[2], 0.42, 1.0, 0.61))


static func _pool(c: Node3D, out: Array, t: float) -> void:
	var up: bool = c.spec.form == "raise"
	var mid: Vector3 = c.trap.at
	for key: Vector2i in c.pool.cells:
		var cell: Dictionary = c.pool.cells[key]
		var p: Vector3 = c.pool.place(key)
		var set_k := smoothstep(0.1, 0.45, float(cell.t))
		var n := int(cell.n)
		var dark: Color = LIQUID[n % 4].lerp(STONE[n % 4], set_k * 0.65)
		out.append(VoxelShape.cube(p - UP * 0.065, 0.207, dark, 0.17, 1.0, 0.8))
		if n % 7 == 0:
			out.append(VoxelShape.cube(p + UP * (0.04 + 0.018 * sin(3.7 * t + n)), 0.072, VEIN, 0.54))
	var h := (1.27 if up else 0.13) * smoothstep(0.0, float(c.cfg.arm_s), t)
	for i in 9:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / 9.0)
		for j in 9:
			var u := j / 8.0
			var p := mid + d * (0.2 + 0.28 * pow(absf(2.0 * u - 1.0), 1.4)) + UP * h * u
			if not up:
				p = mid + d.rotated(UP, u * 0.49) * u * 0.77 + UP * h * 0.44
			out.append(VoxelShape.cube(p, 0.169 if up else 0.094, STONE[(i + j) % 4] if up else LIQUID[(i + j) % 4], 0.23))
		if up:
			for j in 6:
				var v := fposmod(t * 1.24 + j / 6.0, 1.0)
				var p := mid + d * (0.49 + v * 0.47) + UP * h * (1.0 - v * v)
				out.append(VoxelShape.cube(p, 0.128 - v * 0.06, VEIN if j == 3 else LIQUID[2], 0.41, 1.0, 1.0))


static func _jet(out: Array, a: Vector3, b: Vector3, t: float) -> void:
	var d := a.direction_to(b)
	if d.is_zero_approx():
		return
	var side := d.cross(UP).normalized() if absf(d.y) < 0.94 else Vector3.RIGHT
	var count := clampi(ceili(a.distance_to(b) * 11.0), 2, 182)
	for i in count:
		var u := (i + fposmod(t * 16.0, 1.0)) / count
		var p := a.lerp(b, u)
		var w := 0.105 + 0.031 * sin(t * 5.4 - u * 19.0)
		out.append(VoxelShape.cube(p, w, LIQUID[i % 4], 0.32, 1.0, 1.0))
		var radial := side.rotated(d, 16.0 * u - t * 4.0)
		out.append(VoxelShape.cube(p + radial * w * 0.7, 0.048, VEIN, 0.58, 1.0, 1.0))


static func paint(c: Node3D, out: Array) -> void:
	var t := float(c.age)
	for cuff: Node3D in c.cuffs:
		_cuff(out, cuff, c.spec.form == "beam")
	for s: Dictionary in c.ribs:
		_rib(out, s, c.flat_aim(), t, float(c.cfg.rise_s))
	if not c.trap.is_empty():
		_pool(c, out, t)
	if not c.jet.is_empty():
		_jet(out, c.jet.from, c.jet.to, t)
	for s: Dictionary in c.spray:
		var d := (t - float(s.birth)) * float(c.cfg.wave_mps)
		for j in 5:
			var along := d - j * 0.089
			if along >= 0.35 and along <= float(s.span):
				var at: Vector3 = s.a + s.dir * along + UP * sin(along * 2.0) * 0.13
				out.append(VoxelShape.cube(at, 0.155 - 0.025 * j, VEIN if j == 0 else LIQUID[j % 4], 0.48, 1.0, 0.94))
	for s: Dictionary in c.plugs:
		var p: VoxelPart = s.p
		if is_instance_valid(p) and not p.severed:
			_band(out, p.global_position, p.global_basis.y.normalized(), p.half_ext.x + 0.032, 0.071, t - float(s.birth), false, false)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: String in ["R", "L"]:
			var fore: VoxelPart = c.source.arm[side].fore
			if is_instance_valid(fore) and not fore.severed:
				_band(out, fore.global_position, fore.global_basis.y.normalized(), fore.half_ext.x + 0.048, 0.075, t, false, true)
