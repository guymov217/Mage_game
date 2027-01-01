shader_type canvas_item;
// A crisp line on the open page (ink_line.gd), or on a ribbon: then it bends with the silk (the node stands where the silk does).
#include "res://art/shaders/book/silk_bend.gdshaderinc"
uniform bool bent = false;
uniform float tucked = 1.0;
uniform float head = 0.0;        // where the light is on its way along the line, in the line's own units
uniform float glow = 0.0;        // 0: there is none
uniform float trail = 90.0;
uniform float rim = 0.5;            // how much of the line stays dark beside the light, from either edge
varying vec4 edge;
varying vec2 at;
varying float lean;

void vertex() {
	edge = CUSTOM0;
	at = VERTEX;
	lean = 0.0;
	if (bent) {
		at = vec2(-VERTEX.x, VERTEX.y);
		float bend;
		vec2 q = silk_place(at, bend);
		lean = bend;
		VERTEX = vec2(-q.x, q.y);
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
		c *= silk_light(at.x, lean, 6.0, tucked);
		if (at.x < slide) { cover = 0.0; }
	}
	COLOR = vec4(c, cover * COLOR.a);
}
