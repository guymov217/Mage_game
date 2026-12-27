extends MeshInstance3D
## World-only cloth. No CanvasLayer, input listener, flash or camera change.
## Keep a lower escape route visible and lift it with the actual free hand.
const FILM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float pressure = 0.0;
uniform float depth = 0.62;
uniform float density = 0.94;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 cell = floor(SCREEN_UV * vec2(192.0, 108.0));
	vec2 uv = (cell + 0.5) / vec2(192.0, 108.0);
	float x = 2.0 * uv.x - 1.0;
	float notch = 0.097 * (1.0 - smoothstep(0.0, 0.23, abs(x - 0.26)));
	float brim = depth - 0.116 * x - 0.064 * x * x + 0.039 * sin(6.0 * x) - notch;
	float edge = pressure * brim - uv.y;
	float fold = 0.55 + 0.39 * sin(x * 12.0 + 3.7 * uv.y);
	float weave = mod(cell.x + cell.y, 3.0) * 0.0017;
	vec3 velvet = mix(vec3(0.009, 0.004, 0.017), vec3(0.045, 0.021, 0.067), fold) + vec3(weave);
	float hem = smoothstep(0.0, 0.009, edge) * (1.0 - smoothstep(0.028, 0.054, edge));
	float stitch = step(0.56, fract(uv.x * 26.0 - edge * 4.5)) * (1.0 - smoothstep(0.004, 0.009, abs(edge - 0.024)));
	ALBEDO = mix(mix(velvet, vec3(0.178, 0.092, 0.261), hem), vec3(0.73, 0.48, 0.21), stitch);
	ALPHA = density * smoothstep(0.0, 0.19, pressure) * smoothstep(-0.01, 0.005, edge);
}
"""
var still := false


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mesh = q
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = FILM
	m.render_priority = -20
	if still:
		m.set_shader_parameter("depth", 0.43)
		m.set_shader_parameter("density", 0.72)
	material_override = m


func lower(value: float) -> void:
	var m := material_override as ShaderMaterial
	m.set_shader_parameter("pressure", clampf(value, 0.0, 1.0 if still else 1.08))
