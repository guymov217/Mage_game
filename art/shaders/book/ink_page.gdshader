shader_type canvas_item;
// A drawing on the open page as blocks of ink (BookLook.ink).
#include "res://art/shaders/book/cells_flat.gdshaderinc"

void fragment() {
	vec2 p = UV * grid;
	COLOR = blocks(p, fwidth(p), 1.0) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
