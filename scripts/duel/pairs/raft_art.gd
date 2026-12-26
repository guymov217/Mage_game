extends RefCounted
## A broken crust with faceted strata. Light leaks from the cracks before
## the mass rises. Six inverted lilac teeth show what's holding it aloft.
const UP := Vector3.UP
const GOLD := Color("c4885c")
const INK := Color("cf98ff")
const WHITE := Color("f4e5ff")
const STONE := [Color("493239"), Color("7a4b37"), Color("995e41"), Color("ce9361")]
const PLANK := [Color("3c2131"), Color("794341"), Color("a46846"), Color("dc9d61")]
const ICE := [Color("275c82"), Color("5eb6ea"), Color("a6e6ff"), Color("e4fcff")]


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":STONE, "cold":[INK, WHITE], "size":0.057, "fill":0.15,
		"emit":0.37, "climb_s":0.13, "burn_s":0.19, "linger_s":0.56, "top":0.85, "run_m":0.19}


static func flight(t: float, _speed: float) -> Array:
	var out := []
	for i in 23:
		var p := Vector3(sin(2.37 * i), cos(i * 5.2), sin(i * 0.74)).normalized().rotated(Vector3.RIGHT, t * 12.0)
		out.append(VoxelShape.cube(p * 0.139, 0.157, STONE[i % 4], 0.13))
		if i % 4 == 0:
			out.append(VoxelShape.cube(p * 0.221, 0.053, INK, 1.17))
	return out


static func _fault(out: Array, at: Vector3, radius: float, phase: float) -> void:
	for i in 7:
		var d := Vector3.FORWARD.rotated(UP, i * TAU / 7.0)
		var side := d.cross(UP)
		for j in 12:
			var u := j / 11.0
			var offset := d * (0.07 + u * radius) + side * sin(j * 0.83 + i) * 0.086
			out.append(VoxelShape.cube(at + UP * 0.026 + offset, 0.093, STONE[0], 0.02))
			if u < phase:
				out.append(VoxelShape.cube(at + UP * 0.074 + offset, 0.057, WHITE if j % 5 == 1 else INK, 1.03))


static func _lift(out: Array, q: Dictionary, t: float) -> void:
	var mat := PLANK if q.kind == "wood" else (ICE if q.kind == "ice" else STONE)
	var cell := 0.175
	var nx := maxi(4, ceili(float(q.w) / cell))
	var nz := maxi(4, ceili(float(q.d) / cell))
	var frame: Basis = q.frame
	for i in nx:
		var x: float = ((i + 0.5) / nx - 0.5) * q.w
		for j in nz:
			var z: float = ((j + 0.5) / nz - 0.5) * q.d
			var rim := i == 0 or i == nx - 1 or j == 0 or j == nz - 1
			var corner := (i == 0 or i == nx - 1) and (j == 0 or j == nz - 1)
			var k := (i * 11 + j * 7 + (i * j) % 7) % 4
			var col: Color = mat[k] if q.kind != "wood" else mat[1 + i % 3]
			var p: Vector3 = q.at + frame * Vector3(x, -0.087, z)
			if not corner:
				out.append(VoxelShape.cube(p, cell + 0.012, col, 0.06))
				if rim or k < 2:
					out.append(VoxelShape.cube(p - UP * (0.16 + 0.011 * k), cell + 0.021, mat[k % 2], 0.03))
			if rim:
				var u := t * 6.0 + (i + j) * 0.59
				out.append(VoxelShape.cube(p - UP * (0.29 + 0.025 * sin(u)), 0.101, INK, 0.92 + 0.31 * sin(u)))
	for i in 6:
		var d := Vector3.FORWARD.rotated(UP, i * TAU / 6.0)
		for j in 6:
			var k := j / 5.0
			var delta := frame * Vector3(d.x * q.w * (1.0 - k) * 0.42, -0.35 - k * (0.29 + 0.084 * sin(t * 5.0)), d.z * q.d * (1.0 - k) * 0.42)
			out.append(VoxelShape.cube(q.at + delta, 0.096 - 0.037 * k, INK if j < 4 else WHITE, 1.05))


static func paint(c: Node, out: Array) -> void:
	for q: Dictionary in c.slabs:
		if q.body == null:
			_fault(out, q.base, minf(q.w, q.d) * 0.47, clampf((c.age - q.born) / (q.ready - q.born), 0.0, 1.0))
		else:
			_lift(out, q, c.age)
	for foot: Vector3 in c.poles:
		_fault(out, foot, 0.43, c.age / c.cfg.arm_s)
	if not c.trap.is_empty():
		_fault(out, c.trap.at, 0.86, 0.49 + 0.29 * sin(c.age * 4.0))
		for i in 4:
			var d := Vector3.FORWARD.rotated(UP, PI * i * 0.5)
			out.append(VoxelShape.cube(c.trap.at + d * 0.29 + UP * (0.125 + 0.04 * sin(c.age * 3.0)), 0.159, STONE[2], 0.33))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 7:
			var d := Vector3.FORWARD.rotated(UP, c.age + i * TAU / 7.0)
			var p: Vector3 = c.source.torso.global_position + d * 0.44 + UP * 0.119 * sin(i + c.age * 3.0)
			out.append(VoxelShape.cube(p, 0.168, STONE[i % 4], 0.16))
			out.append(VoxelShape.cube(p - UP * 0.13, 0.081, INK, 0.93))
