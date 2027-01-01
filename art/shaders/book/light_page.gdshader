shader_type canvas_item;
// A line of light on the open page (light_line.gd).
render_mode blend_premul_alpha, unshaded;
#include "res://art/shaders/book/light_line.gdshaderinc"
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
	COLOR = kind.x > 0.5 ? cell_at(at, tone, kind.y) : light_at(at, max(length(dx), length(dy)));
}
