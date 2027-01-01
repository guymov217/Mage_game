extends RefCounted
## The mouths themselves are the shared passage's. Here: the stone that comes through them, the cracked flag that waits for a
## step, the loose slabs that turn round whoever wears the spell, and the dark thread of the Beam.
const UP := Vector3.UP
const MINT := Color("a6fff0")
const JADE := Color("1fefcc")
const DEEP := Color("08505a")
const DARK := Color("171428")
const BLOOD := [Color("8c1216"), Color("b3181c"), Color("5a0a0d")]
const LIFT := Color("b98cff")
const SLATE := [Color("272139"), Color("483963"), Color("886aa0"), Color("423751")]


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": [DEEP, JADE, MINT, SLATE[2]], "fill": 0.14,
		"size": 0.059, "emit": 0.49, "climb_s": 0.21, "burn_s": 0.27, "linger_s": 1.15, "top": 0.74}


static func chunk(t: float, speed: float) -> Array:
	var out := []
	var spin := Basis(Vector3(0.6, 0.0, 0.8), t * 5.9)
	for i in 3:
		for j in 3:
			for k in 3:
				if (i + 2 * j + k) % 7 != 0:
					var at := spin * (Vector3(i, j, k) - Vector3.ONE) * 0.082
					out.append(VoxelShape.cube(at, 0.086, SLATE[(i + j + 3 * k) % 4], 0.0))
	for i in 8:
		out.append(VoxelShape.cube(Vector3(0, 0, 0.15 + speed * 0.005 * i), 0.078 - 0.007 * i, JADE, 0.74))
	return out


static func _ray(turn: float) -> Vector3:
	return Vector3(cos(turn), 0.0, sin(turn))


## A flagstone that is only waiting: nine cracks run in steps from its middle, and the last cube of each is lit.
static func _cracked(out: Array, at: Vector3, r: float, t: float) -> void:
	for i in 9:
		var a := TAU * (i + 0.35 * sin(i * 5.1)) / 9.0
		var far := r * (0.72 + 0.28 * absf(sin(i * 2.7)))
		var n := ceili(far / 0.075)
		for j in range(1, n + 1):
			var bend := 0.16 * sin(j * 1.9 + i * 2.3)
			var p := at + _ray(a + bend / maxf(0.4, j * 0.3)) * (j * far / n)
			var tip := j == n
			out.append(VoxelShape.cube(p, 0.05 if tip else 0.062 - 0.02 * j / n, JADE if tip else DARK, 0.5 + 0.3 * sin(t * 3.0 + i) if tip else 0.0))


## Nine broken slabs turning slowly round his waist, the dark side in.
static func _belt(out: Array, at: Vector3, r: float, t: float) -> void:
	for i in 9:
		var a := TAU * i / 9.0 + t * 0.9
		var d := _ray(a)
		var side := d.cross(UP)
		var y := UP * (0.05 * sin(t * 2.6 + i * 1.7))
		for j in 2:
			for k in 2:
				out.append(VoxelShape.cube(at + d * r + side * (j - 0.5) * 0.082 + y + UP * (k * 0.075), 0.08, SLATE[(i + j + k) % 4], 0.0))
		out.append(VoxelShape.cube(at + d * (r - 0.06) + y + UP * 0.035, 0.05, JADE, 0.6))


static func paint(c: Node, out: Array) -> void:
	var time: float = c.age
	if not c.trap.is_empty():
		_cracked(out, c.trap.at + UP * 0.012, minf(1.0, float(c.trap.r)), time)
	if c.coat > 0.0 and is_instance_valid(c.source):
		_belt(out, c.source.torso.global_position - UP * 0.12, 0.52, time)
	if not c.jet.is_empty():
		for i in 47:
			var u := fposmod(time * 1.75 + i / 47.0, 1.0)
			var p: Vector3 = c.jet.from.lerp(c.jet.to, u)
			out.append(VoxelShape.cube(p + UP * sin(u * 32.0 + time * 11.0) * 0.045, 0.068, JADE if i % 5 == 0 else SLATE[i % 4], 0.63 if i % 5 == 0 else 0.0))
