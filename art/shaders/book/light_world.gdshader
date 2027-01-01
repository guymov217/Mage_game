shader_type spatial;
// The same line of light (light_line.gd) on a leaf of the book in the hand.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/book/light_line.gdshaderinc"
uniform float own = 0.86;          // (and a deeper tone: the film's curve bleaches what shines)
varying flat vec2 kind;
varying vec2 at;
varying vec4 tone;

void vertex() {
	at = UV;
	kind = CUSTOM0.xy;
	tone = COLOR;
}

void fragment() {
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	vec4 o = kind.x > 0.5 ? cell_at(at, tone, kind) : light_at(at, max(length(dx), length(dy)));
	ALBEDO = pow(max(o.rgb, vec3(0.0)), vec3(2.45)) * own;
	ALPHA = clamp(o.a, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = 1.0;
}
