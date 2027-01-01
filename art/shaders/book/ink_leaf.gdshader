shader_type spatial;
// The same ink on a leaf of the book in the hand: UV runs over `area` page units.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
#include "res://art/shaders/book/ink.gdshaderinc"
uniform vec2 area = vec2(100.0);
uniform float bright = 1.0;

void fragment() {
	vec3 glow;
	vec2 p = UV * area;
	vec4 c = ink_here(p, max(max(fwidth(p.x), fwidth(p.y)), 0.02) * 0.75, glow);
	float g = clamp(max(glow.r, max(glow.g, glow.b)), 0.0, 1.0);
	float a = max(c.a, g * 0.85);
	ALBEDO = pow(max(c.rgb * c.a / max(a, 1e-4) + glow / max(a, 0.2), vec3(0.0)), vec3(2.2)) * bright;          // (the sums are sRGB, as on the page)
	ALPHA = a;
}
