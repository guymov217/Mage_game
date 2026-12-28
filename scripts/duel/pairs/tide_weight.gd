extends RefCounted
const Chart := preload("res://scripts/duel/pairs/gravity_marks.gd")
const UP := Vector3.UP


static func eddy(c: Node, q: Dictionary, out: Array) -> void:
	var t := float(c.age) - float(q.t)
	var r := float(q.radius)
	for j in 3:
		for i in 26:
			var u := fposmod(i / 26.0 - t * 0.63, 1.0)
			var d := Vector3.RIGHT.rotated(UP, j * 2.0944 + (1.0 - u) * 4.6 + t * 1.18)
			var p: Vector3 = q.at + d * r * (0.12 + 0.88 * u)
			var foam: Color = Chart.FROST if i % 5 else Chart.SEA[2]
			var h := 0.061 + u * u * (0.16 + 0.062 * sin(t * 6.72 + i * 0.43))
			out.append(VoxelShape.cube(p + UP * h, 0.067 + u * 0.046, foam, 1.03))
			out.append(VoxelShape.cube(p + UP * (h - 0.092), 0.134, Chart.SEA[1 if u < 0.5 else 2], 0.52))
			if i % 4 == 0:
				out.append(VoxelShape.cube(p + UP * (h + 0.13), 0.052, Chart.FROST, 1.37))
	for i in 13:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / 13.0 + t * 3.62)
		var p: Vector3 = q.at + d * minf(0.21, r * 0.28) + UP * 0.065
		out.append(VoxelShape.cube(p, 0.126, Chart.GEM if i % 3 == 0 else Chart.RIFT, 0.68))


static func crest(c: Node, q: Dictionary, out: Array) -> void:
	var t := float(c.age) - float(q.t)
	var r := float(q.rim)
	var n := clampi(ceili(42.0 * r), 26, 92)
	for i in n:
		var turn := TAU * i / n
		var d := Vector3.RIGHT.rotated(UP, turn)
		var h := 0.28 + 0.09 * sin(turn * 7.0 + t * 6.44) + 0.053 * sin(turn * 18.0)
		var p: Vector3 = q.at + d * r
		out.append(VoxelShape.cube(p + UP * h, 0.126, Chart.FROST, 1.26))
		out.append(VoxelShape.cube(p + UP * (h * 0.5) - d * 0.06, 0.197, Chart.SEA[2 if i % 3 else 1], 0.64))
		if i % 3 == 1:
			out.append(VoxelShape.cube(p + UP * (h + 0.14) + d * 0.09, 0.071, Chart.FROST, 1.17))
			out.append(VoxelShape.cube(p - d * 0.21 + UP * 0.11, 0.181, Chart.SEA[1], 0.47))
