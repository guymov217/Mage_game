shader_type spatial;
render_mode cull_disabled;
// The small whole things that come off what breaks (scripts/destruction/smash_loose.gd): a book, a board, a stone. Their
// colours are in their vertices, their faces as flat as everything here.
void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.86;
	SPECULAR = 0.3;
}
