shader_type spatial;
render_mode unshaded, cull_disabled;
// Leaded glass for the Great Library's windows (our own procedural shader, no texture files): diamond panes 0.22 m
// across in dark lead, each pane its own pale cool tint, lit from outside by `glow` (the moonlit north windows a little,
// the south ones barely). `shape` 0: a round-headed lancet (UV 0..1 over size_m, the head a half circle); 1: a disc.

uniform vec2 size_m = vec2(1.4, 3.6);
uniform int shape = 0;
uniform float glow = 0.2;
uniform vec3 tint : source_color = vec3(0.62, 0.70, 0.82);
uniform float pane_m = 0.22;
uniform float lead_m = 0.018;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 m = (UV - 0.5) * size_m;          // metres from the centre, y down
	m.y = -m.y;
	if (shape == 0) {
		float r = size_m.x * 0.5;
		float spring = size_m.y * 0.5 - r;
		if (m.y > spring && length(m - vec2(0.0, spring)) > r) discard;
	} else {
		if (length(m) > size_m.x * 0.5) discard;
	}
	// Diamond lattice: rotate 45 degrees, square cells.
	vec2 q = vec2(m.x + m.y, m.x - m.y) / (pane_m * 1.41421);
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * pane_m * 1.41421;
	float lead = 1.0 - smoothstep(lead_m * 0.6, lead_m, edge);
	float n = h21(cell + 7.0);
	vec3 pane = tint * (0.78 + 0.32 * n);
	// Brighter toward the top (the sky), a soft gradient; the frame's rim darker.
	float up = clamp(0.5 + m.y / size_m.y, 0.0, 1.0);
	pane *= glow * (0.7 + 0.5 * up);
	vec3 c = mix(pane, vec3(0.015, 0.016, 0.02), lead);
	ALBEDO = c;
}
