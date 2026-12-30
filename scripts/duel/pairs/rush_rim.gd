extends MeshInstance3D
## The caster layer is the victim's own. No second viewport, camera
## transform, drawing sensitivity or aim change. The central field stays clear.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D image : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float weight = 0.0;
uniform float blur_strength = 0.0;
void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}
void fragment() {
	vec2 offset = SCREEN_UV * 2.0 - vec2(1.0);
	float edge = smoothstep(0.65, 1.12, length(offset));
	vec3 view = textureLod(image, SCREEN_UV, edge * blur_strength).rgb;
	ALBEDO = mix(view, vec3(0.57, 0.024, 0.06), 0.64);
	ALPHA = edge * weight;
}
"""


static func attach(c: Node,f: Fighter) -> MeshInstance3D:
	if f is Creature or not c.home.room.mine(f) or DisplayServer.get_name()=="headless":
		return null
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	screen.mesh = quad
	screen.layers = MagisterCam.caster_layer(f.slot)
	screen.custom_aabb = AABB(Vector3.ONE*-1000.0,Vector3.ONE*2000.0)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LOOK
	mat.render_priority = -20
	mat.set_shader_parameter("blur_strength",0.0 if c.calm else 1.42)
	screen.material_override = mat
	c.add_child(screen)
	return screen
