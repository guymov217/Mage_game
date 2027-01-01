shader_type canvas_item;
// Ink on the open page (a ColorRect of the size `area`).
#include "res://art/shaders/book/ink.gdshaderinc"
uniform vec2 area = vec2(100.0);

void fragment() {
	vec3 glow;
	vec2 p = UV * area;
	vec4 c = ink_here(p, max(fwidth(p.x), 0.02) * 0.75, glow);
	float g = clamp(max(glow.r, max(glow.g, glow.b)), 0.0, 1.0);
	float a = max(c.a, g * 0.85);
	COLOR = vec4(mix(c.rgb * c.a / max(a, 1e-4), vec3(0.0), 0.0) + glow / max(a, 0.2), a) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
