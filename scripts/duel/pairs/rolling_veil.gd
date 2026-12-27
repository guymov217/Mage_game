extends MeshInstance3D
## Two wind-brushed edges on the affected player's view. Centre, pen,
## cast feedback and controls stay untouched. No camera displacement.
const VIEW := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}
void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	float shear = sin(p.y * 36.0 + p.x * 5.0) * 0.045 + sin(p.y * 51.0 + p.x * 8.0) * 0.016;
	float fringe = smoothstep(0.19, 0.47, abs(p.x) + p.y * p.y * 0.53 + shear);
	ALBEDO = mix(vec3(0.055, 0.031, 0.119), vec3(0.017, 0.012, 0.041), fringe);
	ALPHA = amount * fringe;
}
"""
var effect: ShaderMaterial
var strength := 0.0


func setup(slot: int, calm: bool) -> void:
	layers = MagisterCam.caster_layer(slot)
	strength = 0.25 if calm else 0.49
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	custom_aabb = AABB(-Vector3.ONE * 1000.0, Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect = ShaderMaterial.new()
	effect.shader = Shader.new()
	effect.shader.code = VIEW
	effect.render_priority = -20
	material_override = effect


func level(k: float) -> void:
	effect.set_shader_parameter("amount", strength * clampf(k, 0.0, 1.0))
