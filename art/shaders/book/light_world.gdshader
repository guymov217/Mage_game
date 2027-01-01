shader_type spatial;
// The same line on a leaf of the book in the hand (1 unit = a cell, y goes down in the line's own measure).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/book/light_line.gdshaderinc"
uniform float bright = 1.0;
varying vec2 at;

void vertex() { at = vec2(VERTEX.x, -VERTEX.y); }

void fragment() {
	vec4 o = line_light(at, max(0.5 * (length(vec2(dFdx(at.x), dFdy(at.x))) + length(vec2(dFdx(at.y), dFdy(at.y)))), 1e-4));
	ALBEDO = pow(o.rgb, vec3(2.2)) * bright;
	ALPHA = o.a;
}
