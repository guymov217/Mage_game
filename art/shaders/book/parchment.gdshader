shader_type canvas_item;
// An old leaf of parchment by candle light, for tools/bake_book.gd: the stage's end page (scripts/creatures/ending_page.gd), older and
// darker. side -1: the left leaf, 1: the right one; its inner edge is sewn in and lies in the spine's shade.
uniform vec2 size = vec2(690.0, 756.0);
uniform float side = 1.0;
uniform vec2 lamp = vec2(0.5, 0.35);

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 7.0) * 0.27 + n(p * 4.3 + 3.0) * 0.15 + n(p * 9.1) * 0.08; }

void fragment() {
	vec2 p = UV * size;
	vec2 s = p + side * 311.0;          // (no leaf is like the other)
	float in_x = side > 0.0 ? p.x : size.x - p.x;          // from the spine
	float tear = 7.0 * fbm(s * 0.035) + 3.5 * n(s * 0.19);
	float out_x = size.x - in_x;
	float edge = min(out_x, min(p.y, size.y - p.y)) - tear;
	vec2 cq = vec2(out_x, min(p.y, size.y - p.y));
	edge = min(edge, -(length(max(vec2(30.0) - cq, 0.0)) - 25.0) * 0.9 + 2.0);
	// a bite out of the edge now and then
	edge -= 9.0 * smoothstep(0.70, 0.86, n(s * 0.012 + 40.0));
	float cloud = fbm(s * 0.010 + vec2(3.0, 9.0));
	float fibre = n(vec2(s.x * 0.9, s.y * 0.07)) * 0.5 + n(vec2(s.x * 0.06, s.y * 0.8) + 5.0) * 0.5;
	vec3 c = mix(vec3(0.840, 0.700, 0.465), vec3(0.935, 0.810, 0.580), smoothstep(0.20, 0.80, cloud));
	c *= 0.95 + 0.10 * fibre;
	c *= 1.0 - 0.09 * smoothstep(0.58, 0.76, fbm(s * 0.019 + 31.0));
	float pool = length((UV - lamp) * vec2(0.95, 0.90));          // the candle
	c *= mix(vec3(1.07, 1.05, 1.00), vec3(0.68, 0.57, 0.53), smoothstep(0.10, 0.82, pool));
	float burn = smoothstep(74.0, 0.0, edge + 22.0 * (fbm(s * 0.028 + 4.0) - 0.5));
	c = mix(c, vec3(0.34, 0.185, 0.09), burn * 0.72);
	c = mix(c, vec3(0.10, 0.05, 0.03), smoothstep(8.0, 0.0, edge) * 0.9);
	c *= 1.0 - 0.62 * exp(-in_x / 26.0) - 0.16 * exp(-in_x / 90.0);
	COLOR = vec4(c, smoothstep(0.0, 1.5, edge));
}
