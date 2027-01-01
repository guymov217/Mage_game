shader_type canvas_item;
// A crisp line of light on the open page (ink_line.gd), or on a ribbon: then it bends with the silk (the node stands where the silk does).
#include "res://art/shaders/book/silk_bend.gdshaderinc"
#include "res://art/shaders/book/line_light.gdshaderinc"
uniform bool bent = false;
uniform float tucked = 1.0;
varying vec4 edge;
varying vec4 tint;
varying vec2 at;
varying float lean;

void vertex() {
	edge = CUSTOM0;
	tint = COLOR;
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
	vec4 o = light_at(edge, tint, TIME);
	if (bent) {
		o.rgb *= mix(1.0, silk_light(at.x, lean, 6.0, tucked), 0.6);
		if (at.x < slide) { o.a = 0.0; }
	}
	COLOR = vec4(o.rgb, o.a);
}
