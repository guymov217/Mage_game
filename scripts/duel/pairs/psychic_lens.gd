extends RefCounted
## The lids use the same glyph family as Blind Spot. The pupil carries
## the other school's colour. Each payload adds its own silhouette.
const Eye := preload("res://scripts/duel/pairs/blind_spot_art.gd")
const INK := Color("290f3c")
const ROSE := Color("ff70ca")
const PEARL := Color("ffe6fa")
const UP := Vector3.UP


static func lens(out: Array, a: Vector3, side: Vector3, up: Vector3, width: float, t: float, tint: Color) -> void:
	Eye._eye(out, a, side, up, width, t, width > 0.42)
	var n := side.cross(up).normalized()
	var pupil := a + side * width * sin(t * 3.2) * 0.21
	var height := smoothstep(0.0, 0.14, absf(fposmod(t, 1.53) - 0.73))
	for k: float in [-1.0, 1.0]:
		for i in range(-2, 3):
			var p := pupil + (n * k * 0.13 + up * i * 0.089 * height) * width
			out.append(VoxelShape.cube(p, width * (0.16 - 0.026 * absi(i)), PEARL if i == 1 else tint, 1.86))


static func flight(t: float, speed: float, tint: Color) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD, sin(t * 7.32) * 0.26)
	lens(out, Vector3.ZERO, side, side.cross(Vector3.FORWARD), 0.391, t, tint)
	for i in 54:
		var u := fposmod(i / 54.0 + t * 3.21, 1.0)
		var d := side.rotated(Vector3.FORWARD, i * 2.399 + t * 4.33)
		var p := Vector3.BACK * minf(t * speed, u * 0.83) + d * (0.143 + sin(u * PI) * 0.187)
		out.append(VoxelShape.cube(p, 0.061 - u * 0.046, tint if i % 3 else ROSE, 1.41 - u))
	return out


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	var tint: Color = c.core()
	if not c.jet.is_empty():
		Eye._ray(out, c.jet, t)
		for i in 6:
			var center: Vector3 = c.jet.from.lerp(c.jet.to, fposmod(t * 1.25 + i / 6.0, 1.0))
			lens(out, center, side, UP, 0.19, t + i, tint)
	for g: Dictionary in c.gleams:
		var u := clampf((t - float(g.born)) / float(c.gaze.ease_s), 0.0, 1.0)
		for i in 12:
			var way: Vector3 = g.axis.rotated(UP, float(g.half) * ((i + 0.5) / 6.0 - 1.0))
			lens(out, g.at + way * u * float(g.r), way.cross(UP), UP, 0.413 * (1.0 - u * 0.43), t, tint)
	if not c.pane.is_empty():
		var span := float(c.pane.r)
		lens(out, c.pane.at, side, UP, span, t, tint)
		for k: float in [-1.0, 1.0]:
			for i in 17:
				var u := i / 16.0
				var p: Vector3 = c.pane.at + side * span * k * (1.0 - 0.26 * sin(PI * u)) - UP * u * float(c.gaze.wall_h)
				out.append(VoxelShape.cube(p, 0.123, tint if i % 3 else INK, 0.87))
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.065
		lens(out, a, side, flat, minf(0.94, float(c.trap.r) * 0.81), t, tint)
		for i in range(-4, 5):
			var p := a - flat * 0.54 + side * 0.164 * i
			out.append(VoxelShape.cube(p + UP * absf(sin(t * 5.3 + i)) * 0.094, 0.088, tint if i % 2 else ROSE, 1.04))
	if c.tower.is_finite():
		var foot: Vector3 = c.tower - UP * float(c.gaze.pipe_h)
		var at: Vector3 = foot.lerp(c.tower, smoothstep(0.0, float(c.gaze.pipe_s), t))
		for k: float in [-1.0, 1.0]:
			for i in 16:
				var u := i / 15.0
				var p := foot.lerp(at, u * 0.89) + side * k * (u * 0.22 + 0.077 * sin(6.29 * u + t * 2.1))
				out.append(VoxelShape.cube(p, 0.134, INK if i % 4 else tint, 0.39))
		lens(out, at, side, UP, 0.714, t, tint)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var dir := flat.rotated(UP, TAU * i / 3.0 + t * 1.61)
			lens(out, c.source.torso.global_position + dir * 0.415, dir.cross(UP), UP, 0.27, t + i * 0.28, tint)
