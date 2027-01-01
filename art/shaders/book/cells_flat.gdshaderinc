// One layer of cells on the page, one texel a cell: every cell a small block, `rise` cells high, seen as the baked pictures are
// (tools/bake_book.gd): a little of its lower face, a shadow to the lower right, no cell quite like the next.
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D when : filter_nearest, repeat_disable;
uniform vec2 grid = vec2(8.0);
uniform float rise = 0.45;
uniform float fall = 0.34;       // how dark its shadow is
uniform float head = -1.0;       // where the light is on its way along the line (0 .. 1), below 0: nowhere
uniform vec3 shine = vec3(1.0, 0.85, 0.5);

vec4 cell_at(vec2 c) {
	if (c.x < 0.0 || c.y < 0.0 || c.x >= grid.x || c.y >= grid.y) { return vec4(0.0); }
	return texelFetch(cells, ivec2(c), 0);
}

float cell_hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

// light: what the cloth's folds do to it.
vec4 block_at(vec2 p, float light) {
	vec2 c = floor(p + vec2(0.0, rise));
	vec4 t = cell_at(c);
	float face = 1.0;
	if (t.a < 0.5) {
		c = floor(p);
		t = cell_at(c);
		face = 0.55;
	}
	if (t.a > 0.5) {
		vec3 o = t.rgb * (0.965 + 0.07 * cell_hash(c)) * face * light;
		if (face > 0.9 && cell_at(c - vec2(0.0, 1.0)).a < 0.5 && fract(p.y + rise) < 0.22) { o *= 1.13; }
		if (face < 0.9) { o *= vec3(0.94, 0.90, 1.10); }
		if (head >= 0.0) {
			float back = head - texelFetch(when, ivec2(c), 0).r;
			float run = back >= 0.0 ? exp(-back * 11.0) : 0.0;
			run *= smoothstep(1.18, 1.0, head);
			o = mix(o, shine * (face > 0.9 ? 1.0 : 0.7), min(0.92, run));
		}
		return vec4(o, 1.0);
	}
	float s = cell_at(floor(p - vec2(0.50, 0.55))).a * 0.6 + cell_at(floor(p - vec2(0.9, 1.0))).a * 0.4;
	return vec4(0.10, 0.04, 0.09, s * fall);
}

// Four looks at every pixel, so that the cells' edges stay even at every size of the window.
vec4 blocks(vec2 p, vec2 px, float light) {
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 o = block_at(p + px * (vec2(float(i & 1), float(i >> 1)) - 0.5) * 0.5, light);
		sum += vec4(o.rgb * o.a, o.a);
	}
	return vec4(sum.rgb / max(sum.a, 1e-4), sum.a * 0.25);
}
