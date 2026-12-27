extends MeshInstance3D
## A transparent soot smear inside the affected player's own view.
## The pen, centre of aim and HUD are always readable. No camera motion.
const VIEW := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}
void fragment() {
	vec2 z = SCREEN_UV - 0.5;
	float fleck = sin(z.y*44.0 + sin(z.x*20.0)*1.6)*0.065 + sin(z.x*12.0-z.y*26.0)*0.086;
	float rim = smoothstep(0.12, 0.39, length(z*vec2(1.21,1.0)) + fleck);
	ALBEDO = vec3(0.033,0.019,0.022);
	ALPHA = amount * rim;
}
"""
var film: ShaderMaterial
var depth := 0.0


func setup(seat: int, calm: bool) -> void:
	layers = MagisterCam.caster_layer(seat)
	depth = 0.29 if calm else 0.53
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	custom_aabb = AABB(-Vector3.ONE * 1000.0,Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film = ShaderMaterial.new()
	film.shader = Shader.new()
	film.shader.code = VIEW
	film.render_priority = -20
	material_override = film


func level(k: float) -> void:
	film.set_shader_parameter("amount",k * depth)
