extends RefCounted
## A dull basalt spine, streaks of pyrite and a bright gold cutting edge. Air
## tears off the entire spine, leaving only the thin crescent in flight.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const ROCK := [Color("494759"), Color("777180"), Color("b2a696"), Color("e7d299")]
const UP := Vector3.UP


static func flying(t: float, _speed: float, turn: float, half_m: float, attached := true) -> Array:
	var out := []
	var way := Vector3.FORWARD
	var e := Blade.edge(way, turn)
	var span := half_m * 1.6
	Blade._crescent(out, Vector3.ZERO, way, turn, span, t)
	_temper(out)
	if not attached:
		return out
	for i in range(-5, 6):
		var u := i / 7.0
		var p := span * (e * u + way * (0.65 * (1.0 - u * u) - 0.76))
		out.append(VoxelShape.cube(p, span * (0.32 - u * u * 0.27), ROCK[(i + 6) % 3], 0.0))
		if absi(i) <= 2:
			out.append(VoxelShape.cube(p - way * span * 0.20, span * 0.21, ROCK[1 if i != 0 else 3], 0.14))
	for i in 6:
		var u := fposmod(t * 3.8 + i / 6.0, 1.0)
		var p := e * half_m * sin(i * 5.3) - UP * u * u * 0.34 - way * (span * 0.5 + u * 0.74)
		out.append(VoxelShape.cube(p, half_m * 0.22 * (1.0 - u), ROCK[i % 3], 0.0))
	return out


static func _temper(out: Array) -> void:
	for row: Array in out:
		var old: Color = row[2]
		if old == Blade.GOLD:
			continue
		if old.g > 0.78:
			row[2] = ROCK[3]
			row[3] = 0.95
		else:
			row[2] = ROCK[1 if old.g > 0.42 else 0]
			row[3] = 0.04
			row[1] = float(row[1]) * 1.22
		row[5] = 0.46


## Twin tracks with staggered, falling stone blades. Gold fronts mark
## the active cutting faces, including during the slower lift.
static func _anvils(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var across := dir.cross(UP)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var height := float(c.cfg.wall_high_m)
		var cycle := fposmod(float(c.age) * 1.16 + i * 0.42, 1.0)
		var lift := smoothstep(0.0, 0.71, cycle) * (1.0 - smoothstep(0.73, 1.0, cycle))
		for j in 12:
			for signum in [-1, 1]:
				var brace := foot + across * (0.216 * float(signum)) + UP * height * (j + 0.5) / 12.0
				out.append(VoxelShape.cube(brace, 0.167, ROCK[1 if j % 3 else 0], 0.08))
				if j in [1, 9]:
					out.append(VoxelShape.cube(brace - dir * 0.09, 0.075, ROCK[3], 0.49))
		for j in range(-2, 3):
			var edge := foot + across * (j * 0.136) + UP * (0.11 + lift * (height - 0.85) + (j + 2) * 0.061)
			for k in 4:
				var p := edge + UP * k * 0.136
				out.append(VoxelShape.cube(p, 0.146, ROCK[(j + k + i + 3) % 3], 0.07))
				out.append(VoxelShape.cube(p - dir * 0.105, 0.145, Blade.GOLD if k == 0 else ROCK[1 if k == 3 else 2], 1.1 if k == 0 else 0.07))
			var grit := edge - dir * 0.23 + UP * sin(PI * cycle) * 0.13
			out.append(VoxelShape.cube(grit, 0.058, ROCK[3], 0.42))


static func paint(c: Node, out: Array) -> void:
	Blade.paint(c, out, false)
	_temper(out)
	_anvils(c, out)
	for back: Dictionary in c.waiting:
		if not is_instance_valid(back.part):
			continue
		var p: VoxelPart = back.part
		var way: Vector3 = (p.global_basis * back.way).normalized()
		var e := Blade.edge(way, float(back.turn))
		var side := e.cross(way)
		var at: Vector3 = back.last - way * 0.034
		var left := clampf((float(back.due) - float(c.age)) / float(c.cfg.thud_s), 0.0, 1.0)
		# A dark cut edged in gold stays on the turning victim. The real
		# interval for a counter is the visible gap between cut and stone.
		for i in range(-6, 7):
			var point := at + e * i * 0.028
			out.append(VoxelShape.cube(point, 0.037, ROCK[0], 0.0))
			out.append(VoxelShape.cube(point + side * 0.025, 0.021, Blade.GOLD, 0.95))
		for i in range(-2, 3):
			var point := at + e * i * 0.062 - way * (0.045 + 0.39 * sqrt(left))
			out.append(VoxelShape.cube(point, 0.118 - absi(i) * 0.023, ROCK[(3 + i) % 3], 0.08))
			if i == 0:
				out.append(VoxelShape.cube(point - way * 0.055, 0.038, ROCK[3], 0.4))


static func stone(body: RigidBody3D, size: float) -> void:
	var vox := VoxelShape.new()
	body.add_child(vox)
	var out := []
	for i in range(-1, 2):
		for j in 2:
			for k in 2:
				if (i == 1 and k == 0 and j == 1) or (i == -1 and k == 1 and j == 1):
					continue
				var pos := Vector3(i * 0.405, (j - 0.5) * 0.36, (k - 0.5) * 0.42) * size
				var tone := (i + 1 + k + j) % 3
				out.append(VoxelShape.cube(pos, size * 0.44, ROCK[tone], 0.0))
	for i in 4:
		var p := Vector3(i * 0.19 - 0.28, 0.392, (i - 1.5) * 0.12) * size
		out.append(VoxelShape.cube(p, size * 0.11, ROCK[3], 0.2))
	vox.set_cubes(out)
