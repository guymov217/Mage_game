// THE TORN FLOOR, its matter (scripts/duel/passage_art.gd): the nine slabs round one mouth, the wedges that ram shut across
// it, and the grains that fall for ever from the upper mouth into the lower one. One MultiMesh of cubes whose places never
// change; everything that moves, moves here.
// INSTANCE_CUSTOM: r sector / 16, g its own number 0..1, b kind (0 slab, 0.33 wedge, 0.66 grain), a 1: beside a seam.
// COLOR: r the stone's noise, g 1: soil. The stone's colours are the floor's own, so one mesh serves every map.
shader_type spatial;
render_mode world_vertex_coords, cull_back;

uniform vec3 at;                     // the mouth's middle in the world
uniform float radius = 1.4;
uniform float side_y = 1.0;          // 1: the slabs stand up off the floor; -1: they hang
uniform float lift[9];               // how high each slab's inner edge stands (m)
uniform float jaw[9];                // as in passage_hole
uniform float grow = 1.0;            // how much of the ring is there
uniform float wedge = 0.0;           // 1: the wedges are drawn
uniform float shock = -1.0;          // seconds since a body struck the shut slabs (< 0: not yet)
uniform vec3 shock_at;
uniform float shock_k = 1.0;
uniform float gone = 0.0;            // 0..1: the pieces go
uniform float glow = 1.0;
uniform float clock = 0.0;
uniform float span = 3.0;            // how far the grains fall
uniform float grains = 0.0;
uniform float rush = 1.0;
uniform vec3 stone_a;
uniform vec3 stone_b;
uniform vec3 stone_c;
uniform vec3 soil = vec3(0.075, 0.048, 0.03);
uniform vec3 seam = vec3(0.033, 1.0, 0.68);
uniform vec4 clear_at = vec4(0.0);   // nothing is drawn within w of xyz (an eye that came too near)

uniform vec4 window = vec4(0.0);     // where the wearer's own eye looks: a direction, and the cosine within which nothing stands in its way

varying float shade;
varying float hot;

float h11(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 rel = VERTEX - mid;
	int s = int(INSTANCE_CUSTOM.r * 16.0 + 0.5);
	float id = INSTANCE_CUSTOM.g;
	float kind = INSTANCE_CUSTOM.b;
	vec3 off = mid - at;
	float r = length(off.xz);
	vec3 out_ = r > 0.001 ? vec3(off.x, 0.0, off.z) / r : vec3(1.0, 0.0, 0.0);
	float open = jaw[s];
	float size = 1.0;
	hot = 0.0;
	if (kind > 0.5) {
		// A grain: out of the upper mouth, down between, into the lower one, and out of the upper one again.
		float u = fract(clock * (0.55 + 0.5 * id) * rush + h11(id * 91.0));
		float y = span * (1.0 - u * u);
		off = out_ * r * mix(1.0, 0.72, u) + vec3(0.0, y, 0.0);
		size = step(id, grains) * smoothstep(0.0, 0.06, u);
		size *= mix(1.0, 0.6, step(0.6, h11(id * 17.0)));
		rel.y *= 1.0 + 2.4 * u * rush;
		hot = step(0.78, h11(id * 53.0)) * 0.9;
	} else if (kind > 0.2) {
		// A wedge: the slab itself. Open, it has slid back under the ring; shut, it lies across the hole.
		float a = (float(s) + 0.5) * TAU / 9.0;
		off += vec3(cos(a), 0.0, sin(a)) * open * radius * 1.03;
		float rr = length(off.xz);
		off.y += side_y * (lift[s] * 0.55 * smoothstep(0.0, radius, rr) + open * 0.03);
		size = wedge * step(rr, radius * 1.0);
		hot = INSTANCE_CUSTOM.a * 0.85 * step(0.4, h11(id * 7.0));
	} else {
		// The ring: its inner edge is thrown up, its outer edge stays in the floor.
		float w = clamp(1.0 - (r - radius) / 0.36, 0.0, 1.0);
		off += out_ * max(open - 1.0, 0.0) * radius;
		// (what lies together moves together: three or four blocks are one broken piece, higher or lower than the next)
		float bit = COLOR.r - 0.42;
		off += out_ * bit * 0.09;
		off.y += side_y * (lift[s] * (0.15 + 0.85 * w) + bit * 0.10 * w * step(0.001, lift[s]));
		size = step(id, grow);
		hot = INSTANCE_CUSTOM.a * 0.8 * step(0.42, h11(id * 11.0));
	}
	float pit = 1.0;
	if (shock >= 0.0 && kind < 0.5) {
		// Struck from above: the slabs jump whole, the nearest highest, turn over once in the air and lie where they fall.
		vec3 mid_ = at + off;
		vec2 cell = floor((mid_.xz - at.xz) / 0.36);
		vec2 own = at.xz + (cell + 0.5) * 0.36;
		float n1 = h11(dot(cell, vec2(3.7, 11.3)) + 0.7);
		float n2 = h11(dot(cell, vec2(9.1, 2.9)) + 4.1);
		vec2 from = own - shock_at.xz;
		float far = length(from);
		float k = shock_k * clamp(1.2 - far / (radius * 1.05), 0.0, 1.0);
		float v = k * (2.2 + 2.9 * n1 * n1);
		float air = v / 4.9;
		float t = min(shock, air);
		vec2 way = far > 0.02 ? from / far : vec2(1.0, 0.0);
		// (nothing stays under him: what he struck is driven out from there)
		float push = k * (0.6 + 1.3 * n2) + 1.4 * smoothstep(0.55, 0.0, far) * k;
		float done = air > 0.001 ? smoothstep(0.75, 1.0, shock / air) : 1.0;
		float turn = mix((n2 - 0.5) * 11.0 * t, (0.12 + 0.5 * n2) * k, done) * step(0.001, k);
		vec3 arm = vec3(mid_.x - own.x, mid_.y - at.y, mid_.z - own.y) + rel;
		vec3 ax = normalize(vec3(-way.y, 0.0, way.x) + vec3(n1 - 0.5, 0.0, 0.0));
		float ca = cos(turn);
		float sa = sin(turn);
		arm = arm * ca + cross(ax, arm) * sa + ax * dot(ax, arm) * (1.0 - ca);
		arm.xz += way * push * t;
		arm.y += v * t - 4.9 * t * t;
		off = vec3(own.x, at.y, own.y) + arm - rel - at;
		// (They come to rest as a bowl: the middle driven in and dark, each slab leaning towards it, a lip pushed up outside.)
		float bowl = 1.0 - smoothstep(0.1, 0.78, far / radius);
		float edge = (far / radius - 0.92) / 0.2;
		float lip = exp(-edge * edge);
		off.y += shock_k * done * (0.075 * lip * (0.4 + n1) - 0.13 * bowl);
		pit = 1.0 - 0.6 * bowl * done * shock_k;
		hot *= max(0.0, 1.0 - shock * 5.0);
	}
	size *= 1.0 - smoothstep(id * 0.6, id * 0.6 + 0.4, gone * 1.001);
	vec3 where = at + off;
	if (clear_at.w > 0.0 && distance(where, clear_at.xyz) < clear_at.w) {
		size = 0.0;
	}
	if (window.w > 0.0) {
		// (His rival stays in sight past the mouth over his head: what hangs before the crosshair shrinks to crumbs, then to nothing.)
		float c = dot(normalize(where - clear_at.xyz), window.xyz);
		size *= 1.0 - smoothstep(window.w - 0.03, window.w, c);
	}
	VERTEX = where + rel * size;
	hot *= glow;
	shade = pit + 0.2 * clamp(dot(NORMAL, normalize(vec3(-0.6, 1.0, 0.2))), -1.0, 1.0);
}

void fragment() {
	vec3 rock = COLOR.r < 0.33 ? stone_a : (COLOR.r < 0.75 ? stone_b : stone_c);
	vec3 col = mix(rock, soil, step(0.5, COLOR.g)) * (0.84 + 0.3 * fract(COLOR.r * 7.0));
	ALBEDO = col * vec3(0.46, 0.41, 0.45) * shade * (1.0 - min(hot, 1.0));
	EMISSION = seam * hot;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
