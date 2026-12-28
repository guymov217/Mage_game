extends "res://scripts/duel/pairs/gilt_edge_art.gd"

static func dome(out: Array, centre: Vector3, r: float, t: float) -> void:
	for j in 4:
		var spoke := Vector3.RIGHT.rotated(UP, j * PI * 0.5 + t * 0.31)
		for i in range(-5, 6):
			var theta := float(i) * 0.296
			var at := centre + (UP * sin(theta) + spoke * cos(theta)) * r
			out.append(VoxelShape.cube(at, clampf(0.064 * r, 0.047, 0.093), GILT[1], 0.72))
	for i in 12:
		var spoke := Vector3.RIGHT.rotated(UP, i * PI / 6.0)
		Clock.edge(out, centre + spoke * 0.86 * r, centre + spoke * r, 0.068, GILT[2])
	Clock.glass(out, centre + UP * r, Vector3.RIGHT.rotated(UP, t), 0.196, t)


static func dial(c: Node, out: Array) -> void:
	var t := float(c.age)
	if not c.ray.is_empty():
		Clock.edge(out, c.ray.from, c.ray.to, 0.064, GILT[1])
	if not c.trap.is_empty():
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 5.0)
			tooth(out, c.trap.at + UP * 0.084 + d * 0.59, d.cross(UP), -PI / 6.0, 0.181, t, 4)
		Clock.glass(out, c.trap.at + UP * 0.26, c.flat_aim().cross(UP), 0.2, t)
	for q: Dictionary in c.sites:
		Clock.glass(out, q.at + UP * 0.37, c.flat_aim().cross(UP), 0.23, t)
		tooth(out, q.at + UP * 0.11, c.flat_aim(), -PI / 6.0, 0.31, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 3.0 + 5.41 * t)
			tooth(out, c.source.torso.global_position - UP * 0.17 + d * 0.49, d.cross(UP), -PI / 6.0, 0.21, t)
	for q: Dictionary in c.pockets:
		var count := clampi(ceili(q.a.distance_to(q.b) * 0.44), 1, 4)
		for i in count:
			var k := (i + 0.5) / count
			var r := float(q.r) * (k if q.has("cone") else 1.0)
			dome(out, q.a.lerp(q.b, k), r, t)
		for b: Dictionary in q.knives:
			if b.done or not b.pos.is_finite():
				continue
			tooth(out, b.pos, b.dir, -PI / 6.0, float(c.cfg.edge_m) * 1.42, t)
			for j in 4:
				out.append(VoxelShape.cube(b.pos - b.dir * 0.078 * (j + 1), 0.076 - j * 0.011, PALE[1], 0.81))
	for q: Dictionary in c.burst_at:
		tooth(out, q.at, q.dir, -PI / 6.0, 0.21 * (1.0 - (t - float(q.born)) / float(c.cfg.breathe_s)), t, 4)
