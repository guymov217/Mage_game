shader_type canvas_item;
// A spell's line of light on the open page.
#include "res://art/shaders/book/light_line.gdshaderinc"
uniform vec4 area;               // the quad's corner and size, in the line's own units
varying vec2 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec4 o = line_light(at, max(length(vec2(dFdx(at.x), dFdy(at.x))), 1e-4));
	vec2 rim = min(at - area.xy, area.xy + area.zw - at);
	COLOR = vec4(o.rgb, o.a * COLOR.a * smoothstep(0.0, cell, min(rim.x, rim.y)));
}
