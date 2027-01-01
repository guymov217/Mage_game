shader_type spatial;
// The open leaf of the book in the hand: the academy's parchment (art/book/leaf_*.webp), with a little light of its own.
render_mode specular_disabled, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float own = 0.45;
uniform float dim = 0.85;

void fragment() {
	vec4 c = texture(leaf, UV);
	ALBEDO = c.rgb * dim * (1.0 - own * 0.75);
	EMISSION = c.rgb * dim * own;
	ALPHA = c.a;
	ROUGHNESS = 0.95;
}
