// How a ribbon hangs. Along it: 0 where it was sewn in .. cloth.x at its tail; across: -cloth.y/2 .. cloth.y/2 (page units).
// `slide` units of it are still inside the book. Beyond `free_at` nothing holds it up: it bends, hangs and sways.
uniform vec2 cloth = vec2(150.0, 54.0);
uniform float slide = 0.0;
uniform float free_at = 60.0;
uniform float droop = 0.0;
uniform float sway = 0.0;
uniform float swing = 0.0;
uniform float phase = 0.0;
uniform float lit = 0.0;         // 0 .. 1: the page that is open, or the pointer over it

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

// Light on the cloth, a column of cells at a time: it ripples, dips dark into the slit, and breaks over the cover's edge.
float silk_light(float along, float lean, float cell, float tucked) {
	float x = (floor(along / cell) + 0.5) * cell;
	float s = x - slide;
	float o = 1.0 + 0.07 * sin(x * 0.10 + phase * 3.0) - 0.45 * max(sin(lean), 0.0) + 0.2 * max(-sin(lean), 0.0);
	o = mix(o, o * mix(0.42, 1.0, smoothstep(-2.0, 20.0, s)), tucked);
	o *= 1.0 + tucked * (0.10 * exp(-pow((s - free_at + 5.0) / 6.0, 2.0)) - 0.30 * exp(-pow((s - free_at - 5.0) / 7.0, 2.0)));
	return o * (1.0 + 0.12 * lit);
}
