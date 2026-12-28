extends RefCounted
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Clock := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const UP := Vector3.UP
const DARK := [Color("4b258a"), Color("af67ff"), Color("f5cdff")]
const GOLD := [Color("a34923"), Color("ffb741"), Color("ffefb0")]


static func imprint() -> Dictionary:
	return {"kind": "plaster", "colors": DARK, "cold": GOLD, "fill": 0.115, "size": 0.055,
		"top": 0.64, "climb_s": 0.19, "burn_s": 0.35, "linger_s": 0.42, "emit": 0.75}


static func _shuttle(out: Array, at: Vector3, dir: Vector3, t: float, returning: bool, real: bool) -> void:
	var side := dir.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var ink := GOLD if returning else DARK
	if not real:
		Hand.far_cubes(out, Hand.facing(at - dir * 0.12, dir), 0.31, 0.87)
	for j in 3:
		var axis := side.rotated(dir, TAU * j / 3.0 + t * 4.7)
		for i in 5:
			var offset := dir * (i - 2) * 0.078 + axis * (0.177 - absf(i - 2.0) * 0.034)
			out.append(VoxelShape.cube(at + offset, 0.076, ink[2 if i == 3 else 1], 0.98))
		out.append(VoxelShape.cube(at + axis * 0.23, 0.051, DARK[1], 1.03))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	_shuttle(out, Vector3.ZERO, Vector3.FORWARD, t, false, false)
	return out


static func _track(out: Array, c: Node, q: Dictionary, t: float) -> void:
	var d: Vector3 = q.dir
	var dist: float = q.at.distance_to(q.origin)
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var back: bool = q.stage == "back"
	var count := clampi(ceili(dist / 0.24), 1, 55)
	var warming := clampf(1.0 - (float(q.get("open", c.age + 1.0)) - float(c.age)), 0.0, 1.0)
	for i in count:
		var a: Vector3 = q.origin + d * dist * (float(i) + 0.5) / count
		var hot := back or float(i) / count < warming
		out.append(VoxelShape.cube(a, 0.061 if hot else 0.044, GOLD[2] if hot else GOLD[0], 1.09 if hot else 0.53))
		if i % 5 == 2:
			for s: int in [-1, 1]:
				Clock.edge(out, a, a + d * 0.142 + side * 0.11 * s, 0.049, GOLD[1], 0.86)
	if q.piece == null:
		_shuttle(out, q.at, -d if back else d, t, back, not q.item.is_empty())
	if q.stage == "wait":
		Clock.glass(out, q.at + UP * 0.39, side, 0.151, t)
		Hand.far_cubes(out, Hand.facing(q.at - d * 0.31, d), 0.31, 0.34 + warming * 0.62)


static func paint(c: Node, out: Array) -> void:
	var t := 0.0 if is_instance_valid(c.court.hud) and c.court.hud.reduce_motion else float(c.age)
	for q: Dictionary in c.flights:
		_track(out, c, q, t)
	if not c.loaded_item.is_empty():
		_shuttle(out, c.loaded_item.where, c.flat_aim(), t, true, true)
	if c.post_at.is_finite():
		Clock.edge(out, c.post_at - UP * 0.77, c.post_at, 0.093, DARK[0])
		Clock.glass(out, c.post_at, Vector3.RIGHT.rotated(UP, t), 0.31, t)
		Hand.far_cubes(out, Hand.facing(c.post_at + UP * 0.14, c.flat_aim()), 0.48, 0.44)
	for a: Vector3 in c.slots:
		var side: Vector3 = c.flat_aim().cross(UP)
		Clock.glass(out, a + UP * 0.35, side, 0.173, t)
		Hand.far_cubes(out, Hand.facing(a, c.flat_aim()), 0.41, 0.29 + sin(t * 4.7) * 0.12)
		for s: int in [-1, 1]:
			Clock.edge(out, a - UP * 0.92 + side * 0.19 * s, a - UP * 0.16, 0.063, DARK[1], 0.62)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.085
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP, i * TAU / 3.0)
			var side := d.cross(UP)
			for k: int in [-1, 1]:
				Clock.edge(out, a + d * 0.22, a + d * 0.68 + side * 0.16 * k, 0.078, GOLD[1])
		Clock.glass(out, a + UP * 0.22, c.flat_aim().cross(UP), 0.18, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var a: Vector3 = c.source.torso.global_position + UP * 0.18 + c.flat_aim().cross(UP) * 0.46
		Hand.far_cubes(out, Hand.facing(a, c.flat_aim()), 0.36, 0.52)
		Clock.glass(out, a + UP * 0.26, c.flat_aim().cross(UP), 0.107, t)
	for h: Dictionary in c.echo_hits:
		var k := (float(c.age) - float(h.t)) / float(c.cfg.bang_s)
		Hand.far_cubes(out, Hand.facing(h.at - h.d * 0.18, h.d), 0.46 * (1.0 - 0.68 * k), 0.04)
