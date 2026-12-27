extends RefCounted
## The flame leans with the wearer's head. Three drifting sparks and
## alternating threads of smoke follow the real outer edge of the wick.
const GOLD := Color("ff9226")
const HONEY := Color("fff393")
const RED := Color("d44723")
const COAL := Color("563749")
const UP := Vector3.UP


static func flame(out: Array, foot: Vector3, t: float, k: float) -> void:
	for i in 12:
		var a := i * 2.399
		var d := Vector3(cos(a), 0.0, sin(a))
		var u := fposmod(t * 2.16 + i / 12.0, 1.0)
		var p := foot + (UP * u * 0.368 + d * (1.0 - u) * 0.108 + Vector3.RIGHT * sin(t * 8.7 - u * 4.1) * u * 0.06) * k
		out.append(VoxelShape.cube(p, k * (0.102 - 0.063 * u), GOLD if i % 4 else RED, 1.45 - u))
		var a2 := foot + UP * u * 0.255 * k + d * 0.031 * k
		out.append(VoxelShape.cube(a2, k * (0.087 - 0.053 * u), HONEY, 1.88))
		if i % 2 == 0:
			var q := p + (UP * (0.19 + 0.23 * u) - d * u * 0.07) * k
			out.append(VoxelShape.cube(q, k * (0.047 + 0.041 * u), COAL, 0.11, 0.76 - u * 0.61, 0.13))
		else:
			out.append(VoxelShape.cube(p + d * 0.16 * k + UP * 0.06, k * (0.029 - u * 0.013), HONEY, 1.97))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for w: Dictionary in c.wicks:
		flame(out, w.at, t, 1.0)
		if w.burning.is_empty() or not is_instance_valid(w.f):
			continue
		var n := mini(11, w.burning.size())
		for i in n:
			var j := int(w.burning[i * w.burning.size() / n])
			var p: Vector3 = w.f.head.to_global(w.cloth.lay.pos[j])
			out.append(VoxelShape.cube(p + UP * 0.031, 0.061, GOLD if i % 3 else RED, 1.16))
	for s: Dictionary in c.scalps:
		flame(out, s.at, t, 0.73)
	if c.tower.is_finite():
		var top: Vector3 = c.tower - UP * float(c.gaze.pipe_h) * (1.0 - smoothstep(0.0, float(c.gaze.pipe_s), t))
		for i in range(-2, 3):
			var p: Vector3 = top + c.flat_aim().cross(UP) * i * 0.193 + UP * (0.395 - i * i * 0.037)
			flame(out, p, t + i * 0.21, 0.88 if i == 0 else 0.57)
	if not c.pane.is_empty():
		for i in range(-5, 6):
			var u := i / 5.0
			var p: Vector3 = c.pane.at + c.pane.side * u * float(c.pane.r) + UP * (1.0 - u * u) * 0.48 * float(c.pane.r)
			flame(out, p, t + u * 0.7, 0.72)
	if not c.trap.is_empty():
		flame(out, c.trap.at + UP * 0.11, t, 0.62)
