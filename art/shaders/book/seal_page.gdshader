shader_type canvas_item;
// A spell's ground on the open page.
#include "res://art/shaders/book/seal_ground.gdshaderinc"

void fragment() {
	vec4 o = seal_at((UV - 0.5) * (room + 2.0 * around));
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
