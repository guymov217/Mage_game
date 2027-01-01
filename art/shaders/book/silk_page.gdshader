shader_type canvas_item;
// A ribbon of the open book, woven of cells (BookLook.silk). The node stands where the ribbon leaves the leaf; it runs to the left.
#include "res://art/shaders/book/cells_flat.gdshaderinc"
#include "res://art/shaders/book/silk_bend.gdshaderinc"
uniform float cell = 6.0;
uniform float tucked = 1.0;      // 1: it comes out of a slit, 0: it lies on the page
varying vec2 at;
varying float lean;

void vertex() {
	at = UV * (cloth + 2.0 * cell) - vec2(cell, cell + cloth.y * 0.5);
	float bent;
	vec2 q = silk_place(at, bent);
	lean = bent;
	VERTEX = vec2(-q.x, q.y);
}

void fragment() {
	vec2 p = vec2((cloth.x - at.x) / cell + 1.0, at.y / cell + grid.y * 0.5);
	vec4 o = blocks(p, fwidth(p), silk_light(at.x, lean, cell, tucked));
	if (at.x < slide) { o.a = 0.0; }
	COLOR = o * vec4(1.0, 1.0, 1.0, COLOR.a);
}
