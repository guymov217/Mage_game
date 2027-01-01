shader_type spatial;
// The same line (ink_line.gd) on a leaf or a ribbon of the book in the hand.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/book/silk_bend.gdshaderinc"
uniform bool bent = false;
uniform float metre = 0.00053;   // metres per page unit
uniform float lift = 0.0;          // metres above the silk's middle
uniform float own = 0.8;
uniform float head = 0.0;
uniform float glow = 0.0;
uniform float trail = 5.0;
uniform float rim = 0.5;            // how much of the line stays dark beside the light, from either edge
varying vec4 edge;
varying vec2 at;
varying float lean;

void vertex() {
	edge = CUSTOM0;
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
	vec3 in_ = clamp(0.5 - edge.xyz / max(fwidth(edge.xyz), vec3(1e-4)), 0.0, 1.0);
	float cover = min(in_.x, min(in_.y, in_.z));
	vec3 c = COLOR.rgb;
	float back = head - edge.w;
	if (glow > 0.0 && back >= 0.0 && edge.w > -500.0) {          // a bright core: the line keeps its edge and its colour
		float deep = -max(edge.x, max(edge.y, edge.z)) - rim;
		float core = clamp(0.5 + deep / max(fwidth(deep), 1e-4), 0.0, 1.0);
		c = mix(c, vec3(1.0, 0.90, 0.50), core * glow * exp(-back / trail));
	}
	if (bent) {
		c *= silk_light(at.x, lean, 18.0, 1.0);
		if (at.x < slide) { cover = 0.0; }
	}
	ALBEDO = pow(c, vec3(2.2)) * own;
	ALPHA = cover;
}
