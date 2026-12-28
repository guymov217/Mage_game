extends RefCounted
const UP := Vector3.UP
const Steel := preload("res://scripts/duel/pairs/searing_art.gd")
const Clock := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const GILT := [Color("79472b"), Color("ffbc43"), Color("ffdc83")]
const PALE := [Color("bda270"), Color("fff096"), Color("fffeed")]


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": PALE, "cold": GILT, "fill": 0.082, "size": 0.045,
		"climb_s": 0.16, "burn_s": 0.21, "linger_s": 0.48, "top": 0.82, "emit": 0.9}


static func tooth(out: Array, at: Vector3, d: Vector3, turn: float, half: float, t: float, count := 7) -> void:
	var axis := Steel.edge(d, turn)
	var w := half / count
	for i in range(-count, count + 1):
		var u := float(i) / count
		var arc := 1.0 - u * u
		var p := at + half * (axis * u + d * (0.62 * arc - 0.35))
		var light := clampf((sin(t * 8.6 + u * 4.0) + 0.54) * 0.77, 0.0, 1.0)
		out.append(VoxelShape.cube(p, w * 1.36, PALE[1].lerp(PALE[2], light), 1.43))
		if absf(u) < 0.95:
			out.append(VoxelShape.cube(p - d * 1.06 * w, w * 1.47, GILT[1], 0.71))
		if absf(u) < 0.66:
			out.append(VoxelShape.cube(p - d * 2.1 * w, w * 1.16, GILT[0], 0.19))


static func flying(t: float, _speed: float, turn: float, half: float) -> Array:
	var out := []
	tooth(out, Vector3.ZERO, Vector3.FORWARD, turn, half * 1.81, t, 9)
	for i in 3:
		tooth(out, Vector3.BACK * (0.19 + i * 0.24), Vector3.FORWARD, turn, half * (1.59 - i * 0.27), t - 0.11 * i, 4)
	return out


static func _track(out: Array, a: Vector3, b: Vector3, t: float, heat: float, flash_: bool) -> void:
	var n := clampi(ceili(a.distance_to(b) * 6.3), 3, 92)
	var dir := a.direction_to(b)
	var wing := Steel.edge(dir, 0.0)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var s := 0.088 if flash_ else (0.04 + heat * 0.029)
		out.append(VoxelShape.cube(p, s, PALE[2] if flash_ else GILT[1], 0.39 + heat))
		if i % 6 == 2:
			for side: int in [-1, 1]:
				out.append(VoxelShape.cube(p + wing * 0.097 * side, s * 0.87, GILT[2], 0.72))
	if flash_:
		tooth(out, a.lerp(b, heat), dir, 0.0, 0.35, t)


static func path_marks(c: Node, out: Array) -> void:
	var t := float(c.age)
	var rising := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
	for p: Vector3 in c.posts:
		var a := p + UP * 0.11
		var h := lerpf(0.26, 1.62, rising)
		Clock.edge(out, a, p + UP * (h + 0.10), 0.061, GILT[0])
		for i in 3:
			var k := fposmod(t * 0.84 + i * 0.333, 1.0)
			tooth(out, p + UP * (k * h + 0.12), UP, t * 1.2, 0.23, t, 4)
	for i in c.lines.size():
		var q: Dictionary = c.lines[i]
		var heat := clampf(1.0 - (float(q.at) - t) / Tuning.f("combo.time.replay_s"), 0.0, 1.0)
		_track(out, q.a, q.b, t, heat, false)
		if i % 4 == 0:
			Clock.glass(out, q.b + UP * 0.24, q.lane.across, 0.159, heat * 0.69)
	for q: Dictionary in c.shining:
		var k := clampf((t - float(q.born)) / float(c.cfg.shine_s), 0.0, 1.0)
		_track(out, q.a, q.b, t, k, true)
