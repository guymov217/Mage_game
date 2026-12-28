extends RefCounted
## Stepped teal shutters with a directional running light. The broken
## edge reads from the floor and from the far side of the room.
const UP := Vector3.UP
const SALT := Color("e1fffb")
const JADE := Color("26d8c0")
const ABYSS := Color("112e4e")
const SEA := [Color("19467d"), Color("167cc1"), Color("20bddd"), Color("99efff"), SALT]
const ORE := [Color("492e2c"), Color("80503a"), Color("c58452"), Color("f9c581"), Color("fff3b3")]
const MIST := [ABYSS, JADE, SALT]


static func release(liquid: bool) -> Dictionary:
	return {"chunks": SEA if liquid else ORE, "sparks": MIST, "shape":"block", "light":JADE, "n":10}


static func mark(liquid: bool) -> Dictionary:
	return {"kind":"plaster", "colors":SEA if liquid else ORE, "cold":MIST, "emit":0.53, "fill":0.14, "size":0.057, "top":0.87,
		"climb_s":0.09, "burn_s":0.23, "linger_s":0.76}


static func lip(out: Array, at: Vector3, n: Vector3, r: float, t: float, u: float, dark := false) -> void:
	var b := Vector3.RIGHT if absf(n.y) > 0.91 else n.cross(UP).normalized()
	var m := 34 if r >= 0.38 else 21
	var width := r * TAU / float(m)
	for i in m:
		var angle := TAU * i / m
		var a := b.rotated(n, angle)
		var tint := JADE if i % 5 else SALT
		var p := at + a * r * (1.0 + 0.038 * sin(t * 4.1 + angle * 6.0))
		out.append(VoxelShape.cube(p, width * 0.98, tint if i < int(m * u) else ABYSS, 0.37 if dark else 1.22))
		if i % 2 == 0:
			out.append(VoxelShape.cube(p - a * width * 0.93, width * 0.79, ABYSS, 0.21))
	for j in 6:
		var d := b.rotated(n, TAU * j / 6.0 + t * 1.21)
		var p := at + d * r * 1.1
		out.append(VoxelShape.cube(p, width * 0.87, SALT, 1.36))
		out.append(VoxelShape.cube(p + d * width * 0.61 + n * width * 0.47, width * 0.48, JADE, 1.42))


static func carrier(t: float, _speed: float, wet: bool) -> Array:
	var out := []
	if wet:
		for i in 36:
			var u := float(i % 12) / 12.0
			var d := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * (i / 12) / 3.0 - t * 7.9 + u * 4.3)
			var at := Vector3.BACK * u * 0.72 + d * (0.049 + sin(PI * u) * 0.083)
			out.append(VoxelShape.cube(at, 0.094 - 0.048 * u, SEA[2 + i % 3], 0.94))
	else:
		for i in 24:
			var a := Vector3.RIGHT.rotated(UP, i * 2.39).rotated(Vector3.FORWARD, t * 5.6 + i)
			out.append(VoxelShape.cube(a * 0.122, 0.146, ORE[i % 4], 0.22))
	lip(out, Vector3.BACK * 0.2, Vector3.FORWARD, 0.224, t, 1.0)
	return out


static func equipment(c: Node, out: Array, wet: bool) -> void:
	var t := float(c.age)
	var palette := SEA if wet else ORE
	var d: Vector3 = c.flat_aim()
	if not c.trap.is_empty():
		for j in 3:
			var a := d.rotated(UP, TAU * j / 3.0)
			for i in 7:
				var p: Vector3 = c.trap.at + UP * 0.056 + a * (i * 0.063) + a.cross(UP) * (0.03 * i)
				out.append(VoxelShape.cube(p, 0.078, JADE if i % 2 else palette[3], 0.71))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: int in [-1, 1]:
			var a := d.rotated(UP, side * 1.48 + sin(t * 3.4) * 0.24)
			var p: Vector3 = c.source.torso.global_position + a * 0.36
			lip(out, p, a, 0.16, t, 1.0)
			out.append(VoxelShape.cube(p, 0.169, palette[2], 0.73))
	if c.spec.subject == "space" and not c.marks.is_empty():
		lip(out, c.ev.tip + d * 0.26, d, 0.23, t, 1.0)
	if not c.jet.is_empty():
		var at: Vector3 = c.jet.from
		for j in 47:
			var f := fposmod(j / 47.0 + t * 1.83, 1.0)
			var p: Vector3 = at.lerp(c.jet.to, f) + d.cross(UP) * sin(f * 24.5 - t * 9.0) * 0.046
			out.append(VoxelShape.cube(p, 0.065, JADE if j % 3 == 0 else palette[2 + j % 3], 1.09))


static func guide(out: Array, q: Dictionary, t: float) -> void:
	var u := clampf((t - float(q.born)) / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
	var a: Vector3 = q.at
	var b: Vector3 = q.exit
	lip(out, b, q.dir, 0.29 + u * 0.28, t, u)
	var side: Vector3 = q.dir.cross(UP) if absf(q.dir.y) < 0.5 else q.axis
	for j in 9:
		var d := (j - 4) * 0.11
		var at := a + UP * 0.057 + side * d
		out.append(VoxelShape.cube(at, 0.117, JADE if j % 2 else SALT, 0.71))
		var p := b.lerp(at, fposmod(t * 2.4 + j * 0.17, 1.0))
		out.append(VoxelShape.cube(p, 0.07, JADE, 1.31))
