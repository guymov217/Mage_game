extends RefCounted
## A barbed bone harpoon, broken seaweed and ribs lashed into a weir.
## A short line of toes breaks up the smooth surface of each wet step.
const Sea := preload("res://scripts/duel/pairs/drowned_art.gd")
const Palm := preload("res://scripts/duel/pairs/bone_hands.gd")
const RIBS := Sea.SALT
const WEED := [Color("295648"), Color("568858"), Color("a7b866")]
const UP := Vector3.UP


static func harpoon(t: float, _mps: float) -> Array:
	var out := []
	var side := Vector3(cos(t * 3.0), sin(t * 3.0), 0)
	for i in 19:
		var p := Vector3.BACK * (i * 0.077 - 0.52)
		out.append(VoxelShape.cube(p, 0.106, RIBS[i % 3 + 1], 0.06))
		if i < 9:
			for d: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(p + side * i * 0.043 * d, 0.114 - i * 0.005, RIBS[2], 0.08))
		else:
			var angle := i * 0.79 + t * 2.65
			var drip := p + Vector3(cos(angle), sin(angle), 0) * 0.147
			out.append(VoxelShape.cube(drip, 0.14, Sea.SEA[i % 4], 0.24, 0.92, 0.67))
	return out


static func _weed(out: Array, at: Vector3, side: Vector3, t: float) -> void:
	for i in 12:
		var p := at - UP * 0.043 * i + side * sin(i * 0.55 + t * 2.0) * 0.064
		out.append(VoxelShape.cube(p, 0.063, WEED[i % 2], 0.0))
		if i % 3 == 0:
			out.append(VoxelShape.cube(p + side * 0.06, 0.073, WEED[2], 0.0))


static func paint(c: Node, out: Array) -> void:
	var t: float = 0.0 if Sea.quiet(c) else c.age
	var side: Vector3 = c.facing.cross(UP)
	if is_instance_valid(c.body):
		var foot: Vector3 = c.body.global_position
		var k := smoothstep(0.0, float(c.cfg.rise_s), float(c.age - c.born))
		var chest: Vector3 = foot + UP * 1.33 * k + c.facing * 0.211
		_weed(out, chest + side * 0.16, side, t)
		if c.wet_body and c.frozen_to <= c.age:
			for j in 11:
				var rim := chest + side * (j - 5) * 0.053
				for i in 4:
					var u := fposmod(t * 1.34 + j * 0.47 + i * 0.25, 1.0)
					var p := rim - UP * u * 1.31 * k
					var col: Color = Sea.GLASS if c.paused_to > c.age else Sea.SEA[j % 4]
					out.append(VoxelShape.cube(p, 0.077, col, 0.16))
	for i in c.lines.size():
		var foot: Vector3 = c.lines[i]
		var h := (1.26 + 0.44 * float(i % 2)) * lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
		var spine := foot + UP * h
		Sea.rod(out, foot, spine, 0.184, RIBS[1], 0.02)
		for sign_: float in [-1.0, 1.0]:
			for j in 4:
				var base := foot + UP * (0.17 + j * h * 0.21)
				var tip: Vector3 = base + side * 0.354 * sign_ + UP * 0.16 + c.facing * 0.13
				Sea.rod(out, base, tip, 0.104, RIBS[2 + j % 2], 0.04)
				out.append(VoxelShape.cube(tip - UP * 0.24 * fposmod(j * 0.23 + t, 1.0), 0.074, Sea.SEA[2], 0.22))
		Palm.hand(out, spine, UP, c.facing, 0.86, 0.23)
		_weed(out, spine - UP * 0.21 + side * 0.19, side, t)
	for i in c.prints.size():
		var at: Vector3 = c.prints[i].at
		var dir: Vector3 = c.facing.rotated(UP, (i % 2 * 2 - 1) * 0.18)
		for j in 5:
			var toe := at + UP * 0.057 + dir * (0.218 - j * 0.02) + side * (j - 2) * 0.073
			out.append(VoxelShape.cube(toe, 0.109 - j * 0.011, Sea.SEA[j % 3], 0.15))
	if not c.hook.is_empty():
		var u := clampf(1.0 - float(c.hook.end - c.age) / float(c.cfg.warn_s), 0.0, 1.0)
		for sign_: float in [-1.0, 1.0]:
			var at: Vector3 = c.hook.at + side * (0.39 - 0.21 * u) * sign_
			Palm.hand(out, at + UP * (0.12 + 0.38 * u), UP, -side * sign_, 1.0, u, sign_)
	for w: Dictionary in c.waves:
		for i in 5:
			var d := Vector3.FORWARD.rotated(UP, i * TAU / 5.0)
			var u := sin(PI * float(c.age - w.born) / 0.49)
			var at: Vector3 = w.at + d * 0.59 * float(w.r) + UP * 0.47 * u
			Palm.hand(out, at, UP, -d, 0.81, u)
