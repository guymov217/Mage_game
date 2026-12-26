extends RefCounted
## Two counter-rotating violet meridians and a suspended cutaway core.
## Both lights extinguish on the frame the real stone regains its weight.
const GOLD := Color("ae8468")
const INK := Color("e6d8ff")
const WHITE := Color("fff9ff")
const DEEP := Color("9956e4")
const UP := Vector3.UP
const STONE := [Color("37333d"), Color("5a5665"), Color("857981"), Color("b5a9a5")]


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":STONE, "cold":[INK, WHITE], "size":0.064, "fill":0.14, "emit":0.17,
		"climb_s":0.22, "burn_s":0.19, "linger_s":0.59, "top":0.82, "run_m":0.13}


static func _shell(out: Array, a: Vector3, r: float, t: float, spin: Basis, heavy: bool) -> void:
	var w := r * 0.34
	for x in range(-3, 4):
		for y in range(-3, 4):
			for z in range(-3, 4):
				var d := Vector3(x, y, z)
				var rr := d.length_squared()
				if rr < 3.0 or rr > 9.0:
					continue
				var k := posmod(x * 7 + y * 3 - z * 11, 4)
				var crack := not heavy and k == 3 and (absf(d.x) + absf(d.z)) > 1.2
				var pos := a + spin * d * w * (0.8 if crack else 0.93)
				out.append(VoxelShape.cube(pos, w * 1.14, DEEP if crack else STONE[k], 0.93 if crack else 0.074))
	if heavy:
		return
	for layer in 2:
		var frame := Basis(UP, t * (0.71 if layer == 0 else -0.91)) * Basis(Vector3.RIGHT, 1.21 if layer == 0 else -0.81)
		for j in 37:
			var u := TAU * j / 37.0 + t * (1.02 if layer == 0 else -1.12)
			var side := Vector3(cos(u), 0, sin(u))
			var offset := frame * side * (1.23 + 0.045 * sin(4.0 * u + t * 3.0))
			var size := r * (0.174 + 0.054 * sin(u * 5.0 + t))
			out.append(VoxelShape.cube(a + offset * r, size, WHITE if j % 6 == 1 else INK, 1.14))
			if j % 6 == 2:
				var loose := offset * (r * 1.19)
				out.append(VoxelShape.cube(a + loose, w * 0.79, STONE[j % 4], 0.18))


static func _socket(out: Array, base: Vector3, t: float) -> void:
	for i in 3:
		var d := Vector3.FORWARD.rotated(UP, TAU * i / 3.0)
		for j in 8:
			var k := j / 7.0
			var at := base + d * (0.18 + 0.42 * k) + UP * (0.035 + 0.27 * k * k)
			out.append(VoxelShape.cube(at, 0.134, STONE[(i + j) % 4], 0.11))
			out.append(VoxelShape.cube(at + UP * 0.089, 0.063, INK, 0.74 + 0.39 * sin(t * 6.6 - 2.1 * k)))


static func paint(c: Node, out: Array) -> void:
	for q: Dictionary in c.slabs:
		if is_instance_valid(q.body):
			_shell(out, q.at, q.r, c.age, q.body.global_basis, q.heavy)
	for base: Vector3 in c.poles:
		_socket(out, base, c.age)
	if not c.trap.is_empty():
		_socket(out, c.trap.at, c.age)
	if not c._caught.is_empty():
		_shell(out, c._caught.at, 0.24, c.age, Basis(UP, c.age), false)
	elif c.coat > 0.0 and is_instance_valid(c.ev.caster):
		var at: Vector3 = c.ev.caster.tip()
		for i in 8:
			var d := UP.rotated(c.flat_aim(), c.age * 1.9 + TAU * i / 8.0)
			out.append(VoxelShape.cube(at + d * 0.19, 0.061, STONE[i % 4], 0.23))
			out.append(VoxelShape.cube(at + d * 0.13, 0.028, INK, 1.07))
