shader_type spatial;
// The academy ward (docs/tech/destruction.md section 9.3): a fixed regular lattice of fine hexagons with small runic
// nodes at the vertices, 0.25 m cells, unshaded, blended by alpha (never additive), in the academy's brass-parchment
// (low chroma: magic is the only saturated thing on screen). Invisible until a wizard comes within show_m of the plane
// (a soft disc under him), and where something strikes it (a ripple ring spreading at ripple_mps for ripple_s, a bright
// core for the impact's first frames, then a fading hexagonal afterimage).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec3 ward_color : source_color = vec3(0.67, 0.62, 0.54);
uniform vec3 plane_n = vec3(0.0, 0.0, 1.0);     // the plane's normal (world)
uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);      // the lattice's axes on the plane (world)
uniform vec3 axis_v = vec3(0.0, 1.0, 0.0);
uniform vec4 wizards[4];                        // xyz, w = 1 when there
uniform vec4 ripples[8];                        // xyz the contact, w its age (s); < 0 none
uniform float ripple_power[8];
uniform float cell_m = 0.25;
uniform float show_m = 3.0;
uniform float near_alpha = 0.35;
uniform float ripple_mps = 6.0;
uniform float ripple_s = 0.6;
uniform float ripple_alpha = 0.6;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Distance to the nearest hexagon edge (0 on an edge) and to the nearest vertex, for a lattice of cell size s.
vec2 hex(vec2 p, float s) {
	vec2 q = p / s;
	const vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(q, r) - h;
	vec2 b = mod(q - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 ga = abs(g);
	float edge = 0.5 - max(dot(ga, normalize(vec2(1.0, 1.7320508))), ga.x);
	// The six vertices of the cell (pointy-top): the nearest one.
	float vd = 10.0;
	for (int i = 0; i < 6; i++) {
		float ang = 3.14159265 / 3.0 * float(i) + 3.14159265 / 6.0;
		vec2 v = vec2(cos(ang), sin(ang)) * 0.57735;
		vd = min(vd, length(g - v));
	}
	return vec2(edge * s, vd * s);
}

void fragment() {
	vec2 uv = vec2(dot(wp, axis_u), dot(wp, axis_v));
	vec2 hx = hex(uv, cell_m);
	float px = fwidth(uv.x) + fwidth(uv.y);
	float line = 1.0 - smoothstep(0.004, 0.004 + px * 1.5, hx.x);
	float node = 1.0 - smoothstep(0.018, 0.018 + px * 1.5, hx.y);
	float ring_node = (1.0 - smoothstep(0.03, 0.03 + px, hx.y)) - node;
	float lattice = max(line * 0.7, max(node, ring_node * 0.8));
	float a = 0.0;
	for (int i = 0; i < 4; i++) {
		if (wizards[i].w < 0.5) { continue; }
		vec3 d = wizards[i].xyz - wp;
		float dp = abs(dot(d, plane_n));
		float lat = length(d - dot(d, plane_n) * plane_n);
		float k = clamp((show_m - dp) / (show_m - 0.5), 0.0, 1.0);
		a = max(a, near_alpha * k * (1.0 - smoothstep(0.0, 2.5, lat)));
	}
	float core = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = ripples[i].w;
		if (age < 0.0 || age > ripple_s) { continue; }
		float dist = length(ripples[i].xyz - wp);
		float rad = age * ripple_mps;
		float fade = 1.0 - age / ripple_s;
		float pw = clamp(ripple_power[i], 0.3, 1.0);
		float ring = 1.0 - smoothstep(0.0, 0.18, abs(dist - rad));
		float after = (1.0 - smoothstep(rad * 0.6, rad, dist)) * 0.45;   // the hexagonal afterimage inside the ring
		a = max(a, ripple_alpha * pw * fade * max(ring, after));
		if (age < 0.03) {
			core = max(core, (1.0 - smoothstep(0.05, 0.35, dist)) * pw);
		}
	}
	float alpha = a * lattice + core * 0.85;
	if (alpha < 0.003) { discard; }
	ALBEDO = mix(ward_color, vec3(1.0, 0.97, 0.88), core);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
