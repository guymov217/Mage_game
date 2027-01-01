shader_type canvas_item;
// A ribbon of the open book: BookLook.ribbon() gives the grid (UV 0..1) and the node stands where the ribbon leaves the leaf.
#include "res://art/shaders/book/silk.gdshaderinc"
uniform float side = -1.0;       // (-1: it runs to the left)
varying vec2 at;
varying float lean;

void vertex() {
	at = (UV * (cloth + 2.0 * pad) - vec2(pad, pad + cloth.y * 0.5));
	float bent;
	vec2 q = silk_place(at, bent);
	lean = bent;
	VERTEX = vec2(q.x * side, q.y);
}

void fragment() {
	COLOR = silk_here(at, lean, max(length(fwidth(at)) * 0.55, 0.02), 0.52) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
