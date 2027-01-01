shader_type spatial;
// A spell's ground on a leaf of the book in the hand.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "res://art/shaders/book/seal_ground.gdshaderinc"
uniform float own = 0.9;

void fragment() {
	vec4 o = seal_at((UV - 0.5) * (room + 2.0 * around));
	ALBEDO = pow(max(o.rgb, vec3(0.0)), vec3(2.2)) * own;
	ALPHA = o.a;
}
