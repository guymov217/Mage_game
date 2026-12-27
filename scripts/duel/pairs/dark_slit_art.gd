extends RefCounted
## The blade bends the scene on its convex edge. The suspended cut
## stays flat and still, with short, torn threads at each end.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
const UP := Vector3.UP
const DARK := [Color("0b0816"), Color("181225"), Color("302339")]
const HEM := Color("a388be")
const PEARL := Color("eadcf7")
static var _ripple: ShaderMaterial
const LENS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	vec2 shift = NORMAL.xy * 0.006 + vec2(0.004, -0.003);
	vec3 behind = textureLod(scene, SCREEN_UV + shift, 0.0).rgb;
	ALBEDO = behind * vec3(0.84, 0.78, 0.9);
	ALPHA = 0.86;
}
"""


static func ripple() -> ShaderMaterial:
	if _ripple == null:
		_ripple = ShaderMaterial.new()
		_ripple.shader = Shader.new()
		_ripple.shader.code = LENS
	return _ripple


static func _blade(out: Array, at: Vector3, way: Vector3, width: float, tilt: float, t: float) -> void:
	var edge := Blade.edge(way, tilt)
	var normal := way.cross(edge)
	for i in range(-10, 11):
		var u := i * 0.1
		var broad := 1.0 - u * u
		var p := at + (edge * u + way * (broad * 0.79 - 0.5)) * width
		var size := width * (0.113 + 0.046 * broad)
		out.append(VoxelShape.cube(p, size, DARK[2], 0.0))
		if absf(u) < 0.86:
			out.append(VoxelShape.cube(p - way * size, size * 1.28, DARK[0], 0.0))
		if i % 2 == 0:
			var ripple_ := p - way * size * 2.8 + normal * size * 0.76 * sin(u * PI - t * 12.0)
			out.append(VoxelShape.cube(ripple_, size * 0.69, DARK[1], 0.0))


static func flight(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	_blade(out, Vector3.ZERO, Vector3.FORWARD, half_m * 1.83, turn, t)
	return out


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for panel in c.slits:
		var l: float = panel.extent.x
		var h: float = panel.extent.y
		var n := clampi(ceili(l * 8.2), 3, 42)
		for i in n:
			var u := (i + 0.5) / n
			var v := absf(0.5 - u) * 2.0
			var sel := 1.0 if i % 2 else -1.0
			var point: Vector3 = panel.origin + panel.axes.x * (l * (u * 2.0 - 1.0))
			var thread: Vector3 = panel.across * h * sel
			out.append(VoxelShape.cube(point + thread, minf(0.055, h * 0.36), HEM if i % 4 == 0 else DARK[2], 0.16))
			if v > 0.62:
				var end := point - thread
				for j in 3:
					end += thread * (0.14 * sin(j + i)) + panel.axes.x * signf(u - 0.5) * 0.038
					out.append(VoxelShape.cube(end, minf(h * 0.24, 0.039), PEARL if j == 2 and i % 3 == 1 else DARK[1], 0.14))
	for s: Dictionary in c.ink:
		if not Lips.live(s):
			continue
		var part: VoxelPart = s.p
		var v := smoothstep(0.0, 0.45, float(s.end) - t)
		for i in range(-5, 6):
			var offset: Vector3 = s.a + s.out * 0.015 + s.edge * (float(s.len) * i * 0.19)
			out.append(VoxelShape.cube(part.to_global(offset), (0.045 - absf(i) * 0.003) * v, DARK[0], 0.0))
	for i in c.posts.size():
		var p: Vector3 = c.posts[i]
		for j in 4:
			var shift := fposmod(t * 0.81 + j * 0.25 + i * 0.15, 1.0)
			var tooth := p + UP * (0.09 + shift * 1.91)
			_blade(out, tooth, way, 0.125, -PI / 6.0, t)
			out.append(VoxelShape.cube(tooth + side * 0.12, 0.051, HEM, 0.28))
	if not c.lash.is_empty():
		var u := clampf((t - float(c.lash.born)) / 0.23, 0.0, 1.0)
		var a: Vector3 = c.lash.a
		var b: Vector3 = c.lash.b
		for i in 18:
			var k := i / 17.0
			var p := a.lerp(b, k) + UP * sin(k * PI) * 0.36 * u
			out.append(VoxelShape.cube(p, 0.17 * (1.0 - u), HEM if i % 4 == 1 else DARK[1], 0.18))
	if c.hunt.is_finite():
		var h := smoothstep(0.0, float(c.cfg.hunt_s), t) * float(c.cfg.rise_m)
		_blade(out, c.hunt + UP * h, UP, 0.47, t * 3.0, t)
		for i in 16:
			var p: Vector3 = c.hunt + UP * (h * i / 16.0)
			out.append(VoxelShape.cube(p, 0.114, DARK[1] if i % 4 else HEM, 0.16))
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.062
		for i in range(-10, 11):
			var x := i * 0.067
			var p := a + side * x + way * x * x
			out.append(VoxelShape.cube(p, 0.111, DARK[1], 0.0))
			if i % 2 == 0:
				out.append(VoxelShape.cube(p - way * 0.078, 0.072, HEM if t > float(c.trap.arm) else DARK[2], 0.33))
	if c.fan.is_finite():
		var u := minf(1.0, t / float(c.cfg.ring_s))
		for i in 14:
			var d := way.rotated(UP, TAU * i / 14.0 + u * 0.63)
			var tip: Vector3 = c.fan + d * u * float(c.spec.radius_m) + UP * u * 0.62
			_blade(out, tip, d, 0.32, 0.0, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		for i in 12:
			var p := a.lerp(b, fposmod(i / 12.0 + t * 2.23, 1.0))
			_blade(out, p, c.saw.dir, 0.19, sin(t * 14.0) * 0.6, t)
	for e: Dictionary in c.stuck:
		if is_instance_valid(e.b):
			_blade(out, e.b.to_global(e.a), e.b.global_basis * e.d, 0.29, 0.0, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.missing and not p.severed:
				_blade(out, p.global_position + UP * 0.09, way, 0.24, t * 1.7, t)
