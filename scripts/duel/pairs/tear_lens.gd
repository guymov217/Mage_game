extends MeshInstance3D
## One player's peripheral water. Sample the opaque world before the
## transparent pen and HUD. Never move the view or darken its centre.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float level = 0.0;
uniform float age_s = 0.0;
uniform float calm = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = age_s * (1.0 - calm);
	float d = length((uv - 0.5) * vec2(1.35, 1.0));
	float outer = smoothstep(0.20, 0.42, d);
	float bead = 0.5 + 0.5 * sin(uv.x * 52.0 + sin(uv.x * 18.0) * 1.9 + uv.y * 3.0 - t * 1.9);
	float drift = (1.0 + 0.45 * bead) * (1.0 - 0.46 * calm);
	vec2 step_uv = vec2(0.001, 0.007) * drift;
	vec3 smear = texture(scene, uv).rgb * 0.23;
	smear += texture(scene, uv + step_uv).rgb * 0.23;
	smear += texture(scene, uv - step_uv).rgb * 0.23;
	smear += texture(scene, uv - step_uv * 2.6).rgb * 0.18;
	smear += texture(scene, uv + step_uv * 1.9).rgb * 0.13;
	ALBEDO = smear + vec3(0.014, 0.037, 0.047) * bead;
	ALPHA = level * outer;
}
"""
var film: ShaderMaterial


func setup(seat: int, reduced: bool) -> void:
	layers = MagisterCam.caster_layer(seat)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film = ShaderMaterial.new()
	film.shader = Shader.new()
	film.shader.code = LOOK
	film.render_priority = -20
	film.set_shader_parameter("calm", 1.0 if reduced else 0.0)
	material_override = film


func level(alpha: float, secs: float) -> void:
	film.set_shader_parameter("age_s", secs)
	film.set_shader_parameter("level", alpha)
	visible = alpha > 0.001
