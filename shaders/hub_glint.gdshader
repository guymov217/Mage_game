shader_type spatial;
// The seam glint at the end of a repair (docs/style/hud_hub.md B5): a brass rim over the intact piece, a few frames.
render_mode unshaded, blend_add, cull_back, depth_draw_never, depth_test_disabled;

instance uniform float strength = 1.0;
uniform vec3 brass = vec3(1.0, 0.82, 0.5);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = brass * (0.25 + 1.4 * rim) * strength;
}
