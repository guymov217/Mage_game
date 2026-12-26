extends RefCounted
## An iron spine under a branching rime fern. The lance flies point-first;
## the bank grows antlers, then the individual fronds visibly curl inward.
const UP := Vector3.UP
const METAL := [Color("294854"), Color("536879"), Color("94adb9")]
const FERN := Color("56e6ec")
const WHITE := Color("d5fff8")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":[FERN, WHITE, METAL[1]],"size":0.055,"fill":0.092,"climb_s":0.09,"burn_s":0.23,"linger_s":0.49}


static func shard(body: RigidBody3D, size: Vector3, index: int) -> void:
	var mesh := BoxMesh.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = METAL[1 + index % 2]
	steel.metallic = 0.68
	steel.roughness = 0.29
	mesh.size = size
	mesh.material = steel
	var tip := MeshInstance3D.new()
	tip.mesh = mesh
	body.add_child(tip)


static func _fern(out: Array, base: Vector3, stem: Vector3, side: Vector3, t: float, width: float, n: int, magnetic := true) -> void:
	var glow := 0.83 + 0.38 * cos(7.5 * t)
	for i in n:
		var u := (i + 0.55) / n
		var at := base + stem * u
		out.append(VoxelShape.cube(at, width * (1.04 - 0.4 * u), METAL[0] if i < n - 1 else WHITE, 0.135, 1.0, 0.87))
		if i % 2 != 0:
			continue
		for j: int in [-1,1]:
			var v := side * j * (1.0 - u * 0.62) * (0.93 + 0.1 * sin(u * 4.1 + t * 7.0))
			var end := at + v + stem.normalized() * width * 1.42
			for k in 3:
				var p := at.lerp(end, (k + 1) / 3.0)
				var tint: Color = WHITE if k == 2 else FERN if magnetic else METAL[2]
				out.append(VoxelShape.cube(p, width * (0.83 - 0.164 * k), tint, glow if magnetic else 0.11, 0.9, 0.63))


static func flight(t: float, speed: float) -> Array:
	var out := []
	for i in 7:
		var at := Vector3.FORWARD * (0.095 * i - 0.23)
		var size := 0.149 - i * 0.015
		out.append(VoxelShape.cube(at, size, WHITE if i == 6 else METAL[i % 3], 0.33, 0.94, 0.95))
		for j: int in [-1,1]:
			var edge := UP.rotated(Vector3.FORWARD, t * 10.0) * j * (0.245 - i * 0.037)
			out.append(VoxelShape.cube(at + edge, size, FERN, 0.92, 1.0, 0.96))
			if i < 5:
				out.append(VoxelShape.cube(at + edge * 0.54, size * 0.82, METAL[2], 0.16, 1.0, 0.96))
	for i in 18:
		var u := fposmod(t * 3.02 + i / 18.0, 1.0)
		var ray := UP.rotated(Vector3.FORWARD, i * 2.4 - u * 0.79)
		var point := Vector3.BACK * minf(speed * t, 1.4) * u + ray * (0.17 + u * 0.2)
		out.append(VoxelShape.cube(point, 0.078 * (1.0 - u), FERN if i % 2 else WHITE, 0.77))
	return out


static func _panel(out: Array, pane: Dictionary, way: Vector3, t: float) -> void:
	var foot: Vector3 = pane.base
	var h := float(pane.size.y)
	var w := float(pane.size.x)
	var side := way.cross(UP)
	var layers := maxi(3, ceili(h / 0.148))
	var cols := maxi(2, ceili(w / 0.151))
	var thick := float(pane.size.z)
	for i in layers:
		var v := (i + 0.5) / layers
		var y := foot + UP * h * v
		for j in cols:
			var u := (j + 0.5) / cols - 0.5
			var at := y + side * u * w
			var color: Color = METAL[(i + j) % 3] if absf(u) < 0.19 else FERN
			out.append(VoxelShape.cube(at, maxf(w / cols, h / layers) * 1.14, color, 0.16, 0.96, 0.94))
		if i % 2 == 0:
			for sign_: int in [-1,1]:
				var brow := y + way * sign_ * thick * 0.38
				out.append(VoxelShape.cube(brow, 0.19, METAL[0], 0.077, 0.89, 0.9))
	var jitter := sin(foot.x * 1.43 + foot.z * 2.31)
	var angle := jitter * 0.35
	for sign_: int in [-1,1]:
		var root := foot + way * sign_ * (0.055 + thick * 0.5)
		_fern(out, root, UP * h * 0.97, side * w * 0.41, t, 0.116, layers)
		var horn := (UP + side * (angle + sign_ * 0.49)).normalized() * (0.413 + 0.17 * jitter)
		_fern(out, foot + UP * h * 0.935, horn, side * 0.136, t + jitter, 0.085, 6)
	if pane.post:
		_fern(out, foot + UP * h * 0.64, UP * h * 0.65, side * 0.48, t, 0.174, 9)


static func paint(c: Node, out: Array) -> void:
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	var t := float(c.age)
	for pane: Dictionary in c.bank.panels:
		_panel(out, pane, way, t)
	if not c.trap.is_empty():
		var p: Vector3 = c.trap.at
		for i in 5:
			var ray := way.rotated(UP, TAU * i / 5.0)
			var h := 0.143 + 0.065 * sin(4.6 * t + i)
			_fern(out, p + UP * 0.047, ray * 0.438 + UP * h, ray.cross(UP) * 0.132, t, 0.061, 7)
	if float(c.coat) > 0.0 and is_instance_valid(c.source):
		var chest: VoxelPart = c.source.torso
		if is_instance_valid(chest):
			for s: int in [-1,1]:
				var spine := chest.global_basis.x * s
				var foot := chest.global_position + spine * 0.207 - UP * 0.19
				_fern(out, foot, UP * 0.65 + spine * 0.179, spine * 0.181, t, 0.079, 9)
	for tip: Dictionary in c.tips:
		var u := (t - float(tip.born)) / float(c.cfg.fern_s)
		var p: Vector3 = tip.a.lerp(tip.b, minf(1.0, u * 1.43))
		var v := p.direction_to(tip.a)
		var edge := v.cross(UP).normalized()
		_fern(out, p, v * 0.445, edge * 0.14, t, 0.072 * (1.0 - u * u), 6)
	if not c.beam_path.is_empty():
		var a: Vector3 = c.beam_path.from
		var b: Vector3 = c.beam_path.to
		var n := maxi(1, ceili(a.distance_to(b) / 0.145))
		for i in n:
			var u := fposmod((i + t * 12.0) / n, 1.0)
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.114, METAL[1], 0.25, 0.92, 0.9))
			var branch := side.rotated(c.beam_path.dir, 11.0 * t + i * 0.51)
			for s: int in [-1,1]:
				out.append(VoxelShape.cube(p + branch * s * (0.125 + 0.052 * sin(i)), 0.067, FERN if i % 3 else WHITE, 1.07))
	for e: Dictionary in c.frosts:
		if not c._valid(e):
			continue
		var at: Vector3 = c._point(e)
		var axis := UP if e.kind == "floor" else ((e.part.global_basis as Basis) * (e.local as Vector3)).normalized()
		if axis.is_zero_approx():
			axis = UP
		var basis := SolidPieces.basis_fwd(axis)
		if e.kind == "prick":
			_fern(out, at, axis * 0.191, basis * UP * 0.058, t, 0.045, 5, not c._scrambled)
			continue
		var open := clampf((t - float(e.born)) * 5.8, 0.2, 1.0)
		for i in 5:
			var ray := basis * UP.rotated(Vector3.BACK, TAU * i / 5.0 + 0.16 * sin(t * 4.0))
			_fern(out, at + axis * 0.022, (ray * 0.204 + axis * 0.129) * open, axis.cross(ray) * 0.079, t, 0.045, 6, not c._scrambled)
	for q: Dictionary in c.slivers.flying:
		if not is_instance_valid(q.p):
			continue
		var from: Vector3 = q.p.global_position
		var dir: Vector3 = q.p.linear_velocity.normalized()
		for i in 6:
			out.append(VoxelShape.cube(from - dir * 0.065 * i, 0.063 - 0.007 * i, WHITE if q.target.is_finite() else METAL[2], 1.12))
