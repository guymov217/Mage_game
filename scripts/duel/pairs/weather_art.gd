extends RefCounted
## Loose gilded threads, a slanting thicket of pale streaks and a fraying
## split down the timber. The amber grains vanish if Chaos takes the years.
const AMBER := [Color("744033"), Color("b67938"), Color("edb24d"), Color("ffda84")]
const THREAD := [Color("e0d3b7"), Color("fff7d7"), Color("cadcd7")]
const UP := Vector3.UP


static func tick(out: Array, a: Vector3, size: float, col: Color, e := 0.42) -> void:
	if size > 0.008:
		out.append(VoxelShape.cube(a, size, col, e, 0.9, 0.84))


static func feather(out: Array, a: Vector3, d: Vector3, t: float, hue: bool, scale_: float) -> void:
	var side := d.cross(UP)
	for i in 9:
		var k := float(i) / 8.0
		var pos := a - d * k * 0.67 * scale_ + UP * k * k * 0.27 * scale_
		tick(out, pos, (0.084 - k * 0.057) * scale_, THREAD[i % 3])
		if hue and i % 2 == 0:
			tick(out, pos + side * cos(i * 1.37 + t * 2.7) * 0.144 + UP * (0.083 + k * 0.093), 0.058 * scale_, AMBER[3 - (i >> 1) % 3], 0.29)


static func paint(out: Array, c: Node) -> void:
	var t := float(c.age)
	var hue := not bool(c._scrambled)
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)
	for q: Dictionary in c.fronts + ([] if c.steady.is_empty() else [c.steady]):
		var d: Vector3 = q.dir
		for i in 26:
			var u := fposmod(t * 1.66 + i * 0.572, 1.0)
			var k := lerpf(float(q.tail), float(q.head), u)
			var mid: Vector3 = q.from
			var way := d
			if q.ring:
				way = axis.rotated(UP, TAU * i / 26.0 + t * 0.83)
				mid += way * k + UP * sin(i * 2.14 + 6.0 * t) * 0.52
				if c.spec.form == "burst":
					way = way.rotated(UP, 0.76)
			else:
				var width := float(q.r) if float(q.half) <= 0.0 else tan(float(q.half)) * k
				mid += d * k + d.cross(UP) * width * sin(i * 1.72) + UP * width * 0.34 * cos(i * 2.14)
			feather(out, mid, way, t, hue, 1.0)
	for p: Vector3 in c.posts:
		for i in 4:
			var h := fposmod(i * 0.45 + t * 1.49, 1.8)
			feather(out, p + UP * h + axis * 0.33, axis, t + i, hue, 0.83)
			tick(out, p + UP * (i + 1) * 0.34, 0.094, AMBER[2] if hue else THREAD[0])
	if c.mouth.is_finite() or not c.trap.is_empty():
		var at: Vector3 = c.mouth if c.mouth.is_finite() else c.trap.at
		for i in 16:
			var e := axis.rotated(UP, TAU * i / 16.0)
			var h := fposmod(i * 0.116 + t * 1.4, 1.74) if c.mouth.is_finite() else 0.06
			feather(out, at + UP * h + e * (0.53 + 0.19 * h), e.rotated(UP, 1.06), t, hue, 0.83)
	if c.coat > 0.0 and is_instance_valid(c.source.torso):
		for k: float in [-1.0, 1.0]:
			var a: Vector3 = c.source.torso.global_position + side * k * 0.31
			feather(out, a + axis * 0.16, UP, t, hue, 0.82)
	for q: Dictionary in c.weather_marks:
		var fraction := clampf((t - float(q.born)) / float(c.cfg.fray_s), 0.0, 1.0)
		var left: Vector3 = q.dir.cross(UP)
		for i in 15:
			var h := (i - 7) * 0.042
			var a: Vector3 = q.at + UP * h + left * sin(i * 1.47) * 0.041 - q.dir * 0.033
			tick(out, a, 0.056 * (1.0 - fraction), AMBER[0] if q.wood else Color("766961"), 0.08)
			tick(out, a - q.dir * fraction * 0.24 - UP * fraction * fraction * 0.44, 0.051 * (1.0 - fraction), THREAD[i % 3], 0.21)


static func glow(c: Node) -> Array:
	if not c.weather_marks.is_empty():
		return [{"at": c.weather_marks.back().at, "c": AMBER[2], "r": 2.47, "e": 0.64}]
	if not c.fronts.is_empty():
		var q: Dictionary = c.fronts[0]
		return [{"at": q.from + q.dir * q.head * 0.81, "c": THREAD[0] if c._scrambled else AMBER[3], "r": 2.71, "e": 0.63}]
	return []
