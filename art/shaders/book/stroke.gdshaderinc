// A drawn line as the book knows it: up to 64 corners with the arc length and the half width at each. Every pixel asks for the
// nearest piece, so joints are round, the width may breathe, and the place along the line (the drawing order) is known.
// scripts/ordan/book/book_look.gd fills it. Used by ink on paper and by thread on silk, flat and in the world.
uniform vec4 line_at[64];        // x, y, arc length, half width (a negative width begins a new line: no piece leads to it)
uniform int line_n = 0;
uniform float line_long = 1.0;

// (signed distance to the line's edge, arc length, which side and how far from the middle, half width); away: from the middle out
vec4 line_near(vec2 p, out vec2 away) {
	vec4 best = vec4(1e5, 0.0, 0.0, 1.0);
	away = vec2(0.0, -1.0);
	for (int i = 1; i < line_n; i++) {
		vec4 b = line_at[i];
		if (b.w < 0.0) { continue; }
		vec4 a = line_at[i - 1];
		vec2 ab = b.xy - a.xy;
		float h = clamp(dot(p - a.xy, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
		vec2 q = p - a.xy - ab * h;
		float w = mix(abs(a.w), b.w, h);
		float r = length(q);
		if (r - w < best.x) {
			best = vec4(r - w, mix(a.z, b.z, h), r * sign(ab.x * q.y - ab.y * q.x), w);
			away = r > 1e-4 ? q / r : vec2(0.0, -1.0);
		}
	}
	return best;
}
