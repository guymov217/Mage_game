extends RefCounted
## Loose gilded threads, a slanting thicket of pale streaks and a fraying
## split down the timber. The amber grains vanish if Chaos takes the years.
const AMBER := [Color("744033"), Color("b67938"), Color("edb24d"), Color("ffda84")]
const THREAD := [Color("e0d3b7"), Color("fff7d7"), Color("cadcd7")]
const GREY := [Color("77736b"), Color("5f5b54"), Color("8a857b"), Color("48453f")]
const UP := Vector3.UP
## Laid over the thing's own colours: grey runs down its grain from the side of the wind, and long black cracks open after it.
const WEAR := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_disabled;
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec3 mid = vec3(0.0);
uniform float reach = 1.0;
uniform float when = 0.0;
uniform float split = 0.0;           // how far the long cracks have run, 0..1
uniform bool own = false;            // (a piece of the wreck: the grain goes with it)
varying vec3 w;
varying vec3 wn;
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() { w = own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = own ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL); VERTEX += NORMAL * 0.0015; }
void fragment() {
	vec3 p = w - wn * 0.004;
	bool up = abs(wn.y) > 0.6;
	vec3 along = up ? vec3(0.045, 0.045, 0.34) : vec3(0.045, 0.34, 0.045);
	vec3 cell = floor(p / 0.045);
	vec3 grain = floor(p / along);
	float gone = dot(p - mid, wind) / reach * 0.5 + 0.5;
	float front = when * 1.7 - gone * 0.7 - h(grain) * 0.35;
	float grey = clamp(front * 3.0, 0.0, 1.0);
	float pit = step(0.975, h(cell + 3.0)) * smoothstep(0.5, 0.7, front);
	// The long cracks: few, thin, each of its own length, wandering across the grain and forking; running on from the side of the
	// wind while it still stands. A pale torn lip on one side says it is a split and no stripe.
	float across = up ? p.x : (abs(wn.x) > 0.5 ? p.z : p.x);
	float down = up ? p.z : p.y;
	float jag = (h(vec3(floor(down / 0.09), 5.0, 1.0)) - 0.5) * 0.075 + 0.05 * sin(down * 9.0);
	float lane = floor((across + jag) / 0.27);
	float gap = fract((across + jag) / 0.27) * 0.27 - 0.1;
	float there = step(h(vec3(lane, 9.0, up ? 1.0 : 3.0)), 0.72);
	float ran = split * 1.5 - gone * 0.6 - h(vec3(lane, 2.0, up ? 1.0 : 3.0)) * 0.6;
	float body = h(vec3(floor(down / 0.045), lane, 4.0));
	float wide = (0.006 + 0.02 * body) * clamp(ran * 2.0, 0.0, 1.0);
	float on = there * step(0.0, ran) * step(0.01, split);
	float fork = step(abs(gap - 0.045 * sin(down * 17.0 + lane)), 0.007) * step(0.55, body);
	float crack = on * max(step(abs(gap), wide), fork);
	float lip = on * step(abs(gap - wide - 0.006), 0.006) * (1.0 - crack);
	// Silver-dark old wood, board by board a little different, no light stripe among dark ones.
	vec3 tone = mix(vec3(0.115, 0.108, 0.098), vec3(0.215, 0.205, 0.185), h(grain + 1.0) * 0.35 + h(cell) * 0.3 + h(vec3(lane, 4.0, 8.0)) * 0.35);
	tone = mix(tone, vec3(0.34, 0.325, 0.29), lip);
	ALBEDO = mix(tone, vec3(0.022, 0.018, 0.016), max(crack, pit));
	ALPHA = max(grey * 0.95, max(crack, pit));
	ROUGHNESS = 1.0;
}
"""
static var _shader: Shader


## Lays the years over every mesh of the thing. Given back by `unwear`.
static func wear(b: Breakable, wind: Vector3) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = WEAR
	var box: AABB = b.global_transform * preload("res://scripts/duel/pairs/loose_room.gd").box_of(b)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("wind", wind)
	m.set_shader_parameter("mid", box.get_center())
	m.set_shader_parameter("reach", maxf(0.2, box.size.length() * 0.5))
	m.set_shader_parameter("when", 0.0)
	for g: GeometryInstance3D in _meshes(b):
		g.material_overlay = m
	return m


## What is left of it stays as old as it was.
static func wreck(b: Breakable, m: ShaderMaterial) -> void:
	var old := m.duplicate() as ShaderMaterial
	old.set_shader_parameter("own", true)
	old.set_shader_parameter("mid", Vector3.ZERO)
	old.set_shader_parameter("when", 2.4)
	old.set_shader_parameter("split", 1.0)
	for c: Dictionary in b._chunks:
		if is_instance_valid(c.get("node")) and c.node is GeometryInstance3D:
			(c.node as GeometryInstance3D).material_overlay = old


static func _meshes(b: Breakable) -> Array:
	var out := b.find_children("*", "GeometryInstance3D", true, false)
	if is_instance_valid(b.visual):
		if b.visual is GeometryInstance3D:
			out.append(b.visual)
		out.append_array(b.visual.find_children("*", "GeometryInstance3D", true, false))
	return out


static func unwear(b: Breakable, m: Variant) -> void:
	if m == null:
		return
	for g: GeometryInstance3D in _meshes(b):
		if g.material_overlay == m:
			g.material_overlay = null


## The cloud of a thing that ran down: it drops out of the shape the thing had and runs out low along the floor.
static func cloud(out: Array, q: Dictionary, t: float) -> void:
	var u := clampf((t - float(q.born)) / 1.9, 0.0, 1.0)
	var fell := 1.0 - pow(1.0 - minf(1.0, u * 2.6), 2.0)
	var r := float(q.r) * (0.6 + 1.3 * sqrt(u))
	var low := (q.at as Vector3) - UP * float(q.h) * 0.5
	for i in 110:
		var a := fposmod(i * 2.39996, TAU)
		var k := sqrt(fposmod(i * 0.618, 1.0))
		var h := fposmod(i * 0.377, 1.0)
		var size := (0.022 + 0.055 * fposmod(i * 0.733, 1.0)) * (1.0 - u * u) * minf(1.0, u * 9.0 + 0.25)
		if size > 0.008:
			out.append(VoxelShape.cube(low + Vector3(cos(a), 0.0, sin(a)) * k * r + UP * (lerpf(h * float(q.h), 0.05 + 0.22 * h * (0.4 + u), fell)), size, GREY[i % 4], 0.0, 1.0, 0.0))


## Grey boards over the floor: whole, then cracked and sagging under the first step, then a hole's worth of splinters.
static func planks(out: Array, c: Node, at: Vector3, r: float, creak: float, gone: float) -> void:
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)
	var n := 8
	for i in n:
		var off := (float(i) - (n - 1) * 0.5) * r * 2.0 / n
		var half := sqrt(maxf(0.05, r * r - off * off))
		var steps := maxi(3, int(half * 2.0 / 0.11))
		for j in steps:
			var u := (float(j) + 0.5) / steps
			var near_mid := 1.0 - clampf((Vector2(off, (u - 0.5) * half * 2.0)).length() / r, 0.0, 1.0)
			if gone >= 0.0 and near_mid > 0.35 + 0.2 * sin(i * 3.1 + j):
				continue
			var dark := fposmod(sin(i * 12.98 + j * 78.2) * 43758.5, 1.0)
			var drop := near_mid * (0.05 * creak + (0.16 if gone >= 0.0 else 0.0))
			out.append(VoxelShape.cube(at + side * off + axis * (u - 0.5) * half * 2.0 + UP * (0.055 - drop), 0.105, Color("2a2622") if creak > 0.0 and dark > 0.84 else GREY[(i + (j >> 2)) % 3], 0.0, 1.0, 0.0))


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
	ages(out, c, t)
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


static func ages(out: Array, c: Node, t: float) -> void:
	for e: Dictionary in c.old:
		if e.wear != null:
			var old := t - float(e.born)
			(e.wear as ShaderMaterial).set_shader_parameter("when", clampf(old / float(c.cfg.grey_s) + maxf(0.0, old - float(c.cfg.grey_s)) * 0.12, 0.0, 1.3))
			(e.wear as ShaderMaterial).set_shader_parameter("split", clampf((old - float(c.cfg.grey_s) * 0.5) / float(c.cfg.crack_s), 0.0, 1.0))
	for q: Dictionary in c.clouds:
		cloud(out, q, t)
	if not c.boards.is_empty():
		planks(out, c, c.boards.at, float(c.boards.r), 1.0, float(c.boards.gone))
	elif not c.trap.is_empty():
		planks(out, c, c.trap.at, float(c.trap.r), 0.0, -1.0)


static func glow(c: Node) -> Array:
	if not c.weather_marks.is_empty():
		return [{"at": c.weather_marks.back().at, "c": AMBER[2], "r": 2.47, "e": 0.64}]
	if not c.fronts.is_empty():
		var q: Dictionary = c.fronts[0]
		return [{"at": q.from + q.dir * q.head * 0.81, "c": THREAD[0] if c._scrambled else AMBER[3], "r": 2.71, "e": 0.63}]
	return []
