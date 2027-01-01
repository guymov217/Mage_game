#include "res://art/shaders/book/stroke.gdshaderinc"
// Iron-gall ink with the school's colour in it: dark where it dried at the rims, glossy on top, and now and then a light runs along
// the line the way the wand must go. A vermilion bead says where to begin; vermilion barbs say where the ending flies.
uniform vec3 pigment = vec3(0.2, 0.2, 0.3);
uniform vec3 shine = vec3(1.0, 0.8, 0.5);
uniform sampler2D dense : repeat_enable, filter_linear_mipmap;
uniform float head = -1.0;       // where the light is, in arc length (below 0: nowhere)
uniform float bead = 0.0;        // the start's bead: its radius
uniform vec4 barb[4];            // the ending's red pieces: from x, y to z, w
uniform int barb_n = 0;
uniform float barb_w = 3.0;
uniform float mottle = 1.0;      // how uneven the ink dried (small signs seen from afar: nearly even)
uniform float aged = 0.0;        // 1: an old faint note, without gloss or light

const vec3 VERMILION = vec3(0.72, 0.105, 0.065);

vec4 lay(vec4 under, vec4 top) {
	float a = top.a + under.a * (1.0 - top.a);
	return vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / max(a, 1e-4), a);
}

// Colour and cover of the ink at p (page units); aa: a pixel's size there. glow comes back as light to add.
vec4 ink_here(vec2 p, float aa, out vec3 glow) {
	vec2 away;
	vec4 s = line_near(p, away);
	float rough = mix(0.66, texture(dense, vec2(s.y / 260.0, 0.5 + s.z / 46.0)).r, mottle);
	float d = s.x + (rough - 0.55) * 0.9 * min(1.0, s.w * 0.25);
	float deep = clamp(-d / max(s.w, 0.01), 0.0, 1.0);
	float gloss = smoothstep(2.2, 4.0, s.w) * (1.0 - aged);
	vec3 c = mix(pigment * 0.50, pigment * (0.72 + 0.62 * rough), smoothstep(0.0, 0.55, deep));
	vec2 lean = away * (1.0 - deep) * 0.95;
	float spec = pow(max(dot(normalize(vec3(lean, 1.0)), normalize(vec3(-0.42, -0.60, 1.0))), 0.0), 26.0);
	c += (shine * 0.35 + 0.16) * spec * gloss * (0.55 + 0.6 * rough);
	c *= 1.0 - 0.35 * gloss * max(dot(away, vec2(0.5, 0.75)), 0.0) * (1.0 - deep);
	vec4 o = vec4(c, (1.0 - smoothstep(-aa, aa, d)) * mix(0.80 + 0.32 * rough, 0.62, aged));
	// what the paper drank round the line
	float drank = exp(-max(d, 0.0) / (1.5 + s.w * 0.22)) * 0.26 * (1.0 - aged);
	o = lay(vec4(pigment, drank * step(0.0, d)), o);
	glow = vec3(0.0);
	if (head >= 0.0) {
		float back = head - s.y;
		float run = back > 0.0 ? exp(-back / (line_long * 0.085 + 8.0)) : exp(back * back / -60.0);
		run *= smoothstep(0.0, 24.0, head) * smoothstep(line_long * 1.16, line_long, head);
		float inside = 1.0 - smoothstep(-s.w, 0.3, s.x);
		glow = run * (shine * (inside * 0.70 + 0.30 * exp(-max(d, 0.0) / 5.0)) + vec3(1.0, 0.86, 0.55) * inside * inside * 0.55);
	}
	for (int i = 0; i < barb_n; i++) {
		vec2 a = barb[i].xy, ab = barb[i].zw - a;
		float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		float e = length(p - a - ab * h) - barb_w * (i == 0 ? 0.92 : mix(1.0, 0.62, h));
		vec3 red = VERMILION * (0.85 + 0.35 * rough) * mix(0.72, 1.06, smoothstep(0.0, -barb_w * 0.7, e));
		o = lay(o, vec4(red, 1.0 - smoothstep(-aa, aa, e)));
	}
	if (bead > 0.0) {
		vec2 q = p - line_at[0].xy;
		float r = length(q);
		o = lay(o, vec4(1.0, 0.93, 0.76, (1.0 - smoothstep(-aa, aa, r - bead * 1.34)) * 0.96));
		o = lay(o, vec4(0.25, 0.10, 0.04, (1.0 - smoothstep(0.0, bead * 0.5, abs(r - bead * 1.05))) * 0.35));
		float dome = sqrt(max(0.0, 1.0 - r * r / (bead * bead)));
		vec3 n = normalize(vec3(q / bead, dome + 0.25));
		vec3 red = VERMILION * (0.62 + 0.62 * max(dot(n, normalize(vec3(-0.46, -0.62, 0.64))), 0.0));
		red += vec3(1.0, 0.85, 0.7) * pow(max(dot(n, normalize(vec3(-0.25, -0.38, 1.0))), 0.0), 40.0) * 0.55;
		o = lay(o, vec4(red, 1.0 - smoothstep(-aa, aa, r - bead)));
	}
	return o;
}
