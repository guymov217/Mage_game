shader_type canvas_item;
// A small drawing on the open page as blocks (book_view.gd, _in_cells: the medals).
#include "res://art/shaders/book/cells_flat.gdshaderinc"

void fragment() {
	vec2 p = UV * grid;
	COLOR = blocks(p, fwidth(p), 1.0) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
