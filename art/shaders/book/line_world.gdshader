shader_type spatial;
// The same line of light (ink_line.gd) on a leaf or a ribbon of the book in the hand.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/book/silk_bend.gdshaderinc"
#include "res://art/shaders/book/line_light.gdshaderinc"
uniform bool bent = false;
uniform float metre = 0.00053;   // metres per page unit
uniform float lift = 0.0;          // metres above the silk's middle
uniform float own = 1.0;
varying vec4 edge;
varying vec4 tint;
varying vec2 at;
varying float lean;

void vertex() {
	edge = CUSTOM0;
	tint = COLOR;
	at = VERTEX.xy;
	lean = 0.0;
	if (bent) {          // (made in page units, x to the left of the slit, y up)
		at = vec2(-VERTEX.x, -VERTEX.y);
		float bend;
		vec2 q = silk_place(at, bend);
		lean = bend;
		VERTEX = vec3(-q.x * metre, -q.y * metre, lift - 0.012 * smoothstep(free_at - 6.0, free_at + 60.0, at.x - slide));
	}
}

void fragment() {
	vec4 o = light_at(edge, tint, TIME);
	if (bent && at.x < slide) { o.a = 0.0; }
	ALBEDO = pow(o.rgb, vec3(2.2)) * own;
	ALPHA = o.a;
}
