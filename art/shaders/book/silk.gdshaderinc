#include "res://art/shaders/book/stroke.gdshaderinc"
// A ribbon of dyed silk. Along it: 0 where it was sewn in .. cloth.x at its swallow tail; across: -cloth.y/2 .. cloth.y/2.
// `slide` units of it are still inside the book. Beyond `free_at` nothing holds it up: it bends, hangs and sways.
uniform vec2 cloth = vec2(150.0, 54.0);
uniform vec3 dye : source_color = vec3(0.3, 0.1, 0.1);
uniform vec3 thread : source_color = vec3(1.0, 0.93, 0.76);
uniform sampler2D weave : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float slide = 0.0;
uniform float free_at = 60.0;
uniform float droop = 0.0;
uniform float sway = 0.0;
uniform float swing = 0.0;
uniform float phase = 0.0;
uniform float lit = 0.0;         // 0 .. 1: the page that is open, or the pointer over it
uniform float loose = 0.0;       // 1: a ribbon that lies on the page, a swallow tail at both ends
uniform float pulled = 0.0;      // 1: hemmed straight at its foot, no slit it comes out of
uniform float pad = 14.0;

float silk_angle(float u) {
	return droop * u * u + sway * u * sin(TIME * 1.25 + phase - u * 2.0) + swing * u;
}

// Where a point of the cloth is, seen from the slit: x away from the book, y down.
vec2 silk_place(vec2 at, out float lean) {
	float s = at.x - slide;
	float f = max(s - free_at, 0.0);
	float span = max(cloth.x - free_at, 1.0);
	vec2 c = vec2(min(s, free_at), 0.0);
	for (int k = 0; k < 8; k++) {
		float a = silk_angle((float(k) + 0.5) * f / 8.0 / span);
		c += f / 8.0 * vec2(cos(a), sin(a));
	}
	lean = silk_angle(f / span);
	return c + at.y * vec2(-sin(lean), cos(lean));
}

float silk_edge(vec2 at) {
	float half_w = cloth.y * 0.5;
	float across = abs(at.y) / half_w;
	float cut = cloth.y * 0.36 * (1.0 - across);
	float far = (at.x - (cloth.x - cut)) * 0.81;
	float near = loose > 0.5 ? (cut - at.x) * 0.81 : -at.x;
	return max(abs(at.y) - half_w, max(far, near));
}

// Cloth, its stitched edge, the signs sewn on it and its shadow. aa: a pixel in cloth units.
vec4 silk_here(vec2 at, float lean, float aa, float shadow) {
	float s = at.x - slide;
	float half_w = cloth.y * 0.5;
	float tex = texture(weave, vec2(at.x / 256.0, at.y / 64.0 + 0.5 + phase * 0.13)).r;
	float d = silk_edge(at) + (tex - 0.6) * 0.9;
	float across = at.y / half_w;
	vec3 c = dye * (0.16 + 1.42 * tex);
	// it bellies a little between its edges, and ripples along itself
	float ripple = sin(at.x * 0.085 + across * 0.9 + phase * 3.0) * 0.5 + sin(at.x * 0.19 - across * 0.6 + phase) * 0.25;
	float light = 1.05 - 0.26 * pow(abs(across), 3.0) - 0.15 * across + 0.10 * ripple - 0.55 * max(sin(lean), 0.0) + 0.25 * max(-sin(lean), 0.0);
	c *= light;
	c += (dye * 0.55 + 0.10) * pow(max(0.0, 1.0 - abs(across + 0.34 + 0.16 * ripple) * 2.1), 3.0) * 0.42 * tex;
	// folds: out of the slit, and down over the cover's edge
	if (pulled < 0.5 && loose < 0.5) {
		c *= mix(0.24, 1.0, smoothstep(0.0, 13.0, s));
		c *= 1.0 + 0.30 * exp(-pow((s - free_at + 7.0) / 4.5, 2.0)) - 0.40 * exp(-pow((s - free_at - 2.0) / 5.0, 2.0));
	}
	// the hem: two thread-wide rows, sewn
	float rail = half_w - 4.6;
	float y = abs(at.y);
	c *= 1.0 - 0.34 * smoothstep(rail - 0.5, rail + 3.0, y);
	float along = mod(at.x + (at.y > 0.0 ? 2.5 : 0.0), 8.0) - 4.0;
	float e = max(abs(along) - 2.5, abs(y - rail) - 0.75);
	float sew = 1.0 - smoothstep(-aa, aa, e);
	c *= 1.0 - 0.40 * (1.0 - smoothstep(0.0, 1.6, e - 0.2)) * (1.0 - sew);
	c = mix(c, thread * vec3(1.0, 0.86, 0.58) * (0.66 + 0.40 * tex) * light, sew * 0.92);
	// the signs, in satin stitch
	if (line_n > 1) {
		vec2 away;
		vec4 n = line_near(vec2(-at.x, at.y), away);
		float deep = clamp(-n.x / max(n.w, 0.01), 0.0, 1.0);
		float hatch = 0.5 + 0.5 * sin(n.y * 2.3 + n.z * 1.1);
		float fine = smoothstep(1.1, 0.35, aa);
		vec3 yarn = thread * (0.93 + (0.13 * hatch - 0.06) * fine) * (0.80 + 0.28 * deep - 0.22 * dot(away, vec2(0.5, 0.8)) * (1.0 - deep)) * mix(light, 1.0, 0.65);
		c *= 1.0 - 0.58 * (1.0 - smoothstep(0.0, 3.4, n.x - 1.6 * dot(away, vec2(0.5, 0.8))));
		c = mix(c, yarn * (1.0 + 0.22 * lit), 1.0 - smoothstep(-aa, aa, n.x));
	}
	c *= 1.0 + 0.34 * lit;
	c += dye * 0.20 * lit;
	float cover = 1.0 - smoothstep(-aa, aa, d);
	// its shadow on what lies under it, and a warm rim when it is lit
	float fall = (1.0 - smoothstep(-5.0, 6.5, silk_edge(at - vec2(-2.5, 4.5)))) * shadow;
	float warm = lit * 0.55 * exp(-max(d, 0.0) / 3.6);
	vec4 under = vec4(mix(vec3(0.10, 0.045, 0.02), vec3(1.0, 0.74, 0.34), warm / max(warm + fall, 1e-3)), max(fall, warm));
	float a = cover + under.a * (1.0 - cover);
	vec4 o = vec4((c * cover + under.rgb * under.a * (1.0 - cover)) / max(a, 1e-4), a);
	if (loose < 0.5) { o.a *= smoothstep(-aa, aa, s); }
	return o;
}
