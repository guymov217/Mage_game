extends MultiMeshInstance3D
## The existing steam simulation supplies the rising 3D centres. A shared
## mesh draws a soft, turbulent wisp at each, in one pass for the whole field.
const CLOUD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
instance uniform vec2 timer;
varying vec2 billow;

float hash2(vec2 q) {
	vec3 p = fract(q.xyx * vec3(0.1073, 0.1121, 0.0981));
	p += dot(p, p.zxy + 31.79);
	return fract((p.x + p.y) * p.z);
}

float curl(vec2 p) {
	vec2 c = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash2(c), hash2(c+vec2(1,0)), t.x),
		mix(hash2(c+vec2(0,1)), hash2(c+vec2(1,1)), t.x), t.y);
}

void vertex() {
	billow = INSTANCE_CUSTOM.xy;
	float width = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= width * vec2(1.0, 1.15);
}

void fragment() {
	float time_s = timer.x;
	vec2 pos = UV * 2.0 - 1.0;
	vec2 flow = pos * 2.7 + vec2(billow.x * 33.0, time_s * 1.48);
	float drift = curl(flow);
	float lace = curl(flow * 2.2 + drift * 1.73 + vec2(time_s * 0.51, 0.0));
	float n = 0.68 * drift + 0.32 * lace;
	vec2 warped = pos + vec2(0.31 * (drift - 0.5), 0.23 * (lace - 0.5));
	float hollow = 1.0 - smoothstep(0.13, 0.63 + 0.44 * n, length(warped));
	float density = hollow * smoothstep(0.08, 0.71, n);
	vec3 cool = mix(vec3(0.27,0.38,0.48), vec3(0.86,0.94,0.98), 0.57 * (1.0 - UV.y) + 0.43 * n);
	ALBEDO = mix(cool, vec3(0.95,0.67,0.44), billow.y * smoothstep(0.32,0.82,UV.y) * 0.71);
	ALPHA = density * 0.63 * timer.y;
}
"""
static var _quad: QuadMesh


static func begin(holder: VoxelShape, age: float, fade: float) -> MultiMesh:
	if DisplayServer.get_name() == "headless" or not holder.is_inside_tree():
		return null
	var fx := holder.get_node_or_null("Steam") as MultiMeshInstance3D
	if fx == null:
		if _quad == null:
			var shader := Shader.new()
			shader.code = CLOUD
			var mat := ShaderMaterial.new()
			mat.shader = shader
			_quad = QuadMesh.new()
			_quad.size = Vector2.ONE
			_quad.material = mat
		fx = MultiMeshInstance3D.new()
		fx.name = "Steam"
		fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.extra_cull_margin = 1.6
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad
		mm.instance_count = 84
		fx.multimesh = mm
		holder.add_child(fx)
	fx.set_instance_shader_parameter(&"timer", Vector2(age, fade))
	fx.multimesh.visible_instance_count = 0
	return fx.multimesh


static func puff(mm: MultiMesh, p: Vector3, w: float, warm: bool) -> void:
	if mm == null:
		return
	var i := mm.visible_instance_count
	if i >= mm.instance_count:
		return
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * w * 4.35), p))
	mm.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 1.0 if warm else 0.0, 0.0, 0.0))
	mm.visible_instance_count = i + 1
