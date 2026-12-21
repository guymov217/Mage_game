extends MeshInstance3D
## One shared plane and material. The host supplies the same centre segment
## and radius used for foot contact. Only the age changes after spawning.
static var _plane: PlaneMesh
var _age := 0.0
var _life := 1.0

const SURFACE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Length and radius in metres, then material (water, ice, frost star).
instance uniform vec3 channel;
instance uniform float progress;
varying vec2 point_m;

void vertex() {
	point_m = VERTEX.xz * vec2(2.0 * channel.y, channel.x + 2.0 * channel.y);
	point_m.y += channel.x * 0.5;
}

float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float branch(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

// Fold six sectors around the impact. Branches taper into the crystal tips.
float crystal(vec2 p, float aa) {
	float r = length(p);
	float angle = mod(atan(p.y, p.x + 0.00001) + PI / 6.0, PI / 3.0) - PI / 6.0;
	vec2 q = r * vec2(cos(angle), abs(sin(angle)));
	float spine = q.y - 0.045 * (1.0 - q.x);
	float fork = branch(q, vec2(0.30, 0.0), vec2(0.54, 0.26)) - 0.019;
	fork = min(fork, branch(q, vec2(0.58, 0.0), vec2(0.76, 0.19)) - 0.014);
	float tip = abs(q.x - 0.80) * 0.41 + q.y - 0.056;
	float star = min(min(spine, fork), tip);
	float cut = 1.0 - smoothstep(-aa, aa, star);
	float heart = 1.0 - smoothstep(0.22, 0.25, q.x + 2.0 * q.y);
	float gleam = 1.0 - smoothstep(0.0, 0.13, abs(r - fract(progress * 1.8)));
	return max(cut, heart) * (0.71 + 0.29 * gleam);
}

void fragment() {
	float radius = channel.y;
	vec2 p = point_m;
	float aa = clamp(length(fwidth(p)) * 0.45, 0.002, 0.055);
	float inset = radius - length(vec2(p.x, p.y - clamp(p.y, 0.0, channel.x)));
	float cover = smoothstep(0.0, 2.0 * aa, inset);
	float lip = 1.0 - smoothstep(0.009, 0.027 + aa, abs(inset - 0.028));
	vec3 col;
	float opacity;
	if (channel.z < 0.5) {
		// The crest travels in the shot direction. Its centre outruns the
		// shallows on either side. Small broken flecks ride the same front.
		float across = p.x / radius;
		float flow = p.y - progress * 3.5;
		float wave = flow + 0.34 * across * across + 0.047 * sin(p.x * 8.0 + flow * 3.3);
		float tide = 0.5 + 0.5 * sin(wave * 7.5 + 0.40 * sin(10.0 * p.x - flow * 3.5));
		float crest = abs(fract(wave * 1.18 + 0.5) - 0.5);
		float curl = 1.0 - smoothstep(0.010, 0.058 + aa, crest);
		float broken = smoothstep(-0.65, 0.56, sin(12.0 * p.x + flow * 4.2) + 0.5 * sin(flow * 8.0));
		vec2 cells = vec2(p.x * 7.0 + 0.27 * sin(flow * 6.0), wave * 4.72);
		float seed = hash_cell(floor(cells));
		vec2 fleck = fract(cells) - vec2(0.22 + 0.55 * seed, 0.40);
		float bubbles = (1.0 - smoothstep(0.06, 0.21 + aa, length(fleck))) * step(0.64, seed);
		float foam = max(curl * (0.28 + 0.61 * broken), bubbles);
		float wash = 0.5 + 0.5 * sin(22.0 * inset + wave * 5.1);
		foam = max(foam, lip * (0.38 + 0.51 * wash));
		col = mix(vec3(0.009, 0.054, 0.23), vec3(0.015, 0.33, 0.56), tide * 0.73 + wash * 0.27);
		col = mix(col, vec3(0.56, 0.94, 1.0), foam);
		opacity = 0.27 + 0.14 * tide + 0.39 * foam;
	} else {
		// Static triangular faces, a travelling reflection and a few sharp
		// glints. Unlike a water crest the fracture pattern stays in place.
		vec2 grid = vec2(2.72 * p.x + 0.57 * p.y, 1.87 * p.y - 0.74 * p.x);
		grid += 0.14 * sin(grid.yx * 2.20);
		vec2 cell = floor(grid);
		vec2 uv = fract(grid);
		float diagonal = uv.x + uv.y - 1.0;
		float facet = hash_cell(cell + vec2(0.31, 0.59) * step(0.0, diagonal));
		float seam = 1.0 - smoothstep(0.008, 0.032 + aa, abs(diagonal));
		float sweep = p.y + p.x * 0.62 - mix(-2.6, channel.x + 2.6, progress);
		float sheen = 1.0 - smoothstep(0.0, 0.50, abs(sweep));
		vec2 spark = abs(uv - vec2(0.41, 0.59));
		float ray = min(spark.x, spark.y) * 5.2 + max(spark.x, spark.y);
		float wink = pow(max(0.0, cos(hash_cell(cell) * 34.0 + progress * 15.0)), 12.0);
		float glint = (1.0 - smoothstep(0.08, 0.30 + aa, ray)) * wink;
		float shine = max(lip * 0.64, max(glint, seam * (0.19 + 0.36 * facet)));
		if (channel.z > 1.5) {
			shine = max(shine, crystal(p / radius, aa / radius));
		}
		col = mix(vec3(0.024, 0.13, 0.28), vec3(0.24, 0.72, 0.88), 0.65 * facet + 0.35 * sheen);
		col = mix(col, vec3(0.75, 0.97, 1.0), shine);
		opacity = 0.30 + 0.17 * facet + 0.38 * shine;
	}
	ALBEDO = col;
	ALPHA = cover * opacity * (1.0 - smoothstep(0.76, 1.0, progress));
}
"""


static func patch(court: Node3D, kind: String, start: Vector3, end: Vector3, radius: float, duration: float) -> void:
	if DisplayServer.get_name() == "headless" or duration <= 0.0 or radius <= 0.0:
		return
	if _plane == null:
		var shader := Shader.new()
		shader.code = SURFACE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE
		_plane.material = mat
	var fx := new()
	fx._life = duration
	fx.mesh = _plane
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var delta := Vector3(end.x - start.x, 0, end.z - start.z)
	var span := delta.length()
	var axis := delta / span if span > 0.0001 else Vector3.FORWARD
	var basis_m := Basis(Vector3.UP.cross(axis) * (2.0 * radius), Vector3.UP, axis * (span + 2.0 * radius))
	var style := 0.0 if kind == "water" else (2.0 if kind == "frost_star" else 1.0)
	court.add_child(fx)
	fx.global_transform = Transform3D(basis_m, start + delta * 0.5 + Vector3.UP * 0.026)
	fx.set_instance_shader_parameter(&"channel", Vector3(span, radius, style))


func _process(dt: float) -> void:
	_age += dt
	if _age >= _life:
		queue_free()
	else:
		set_instance_shader_parameter(&"progress", _age / _life)
