shader_type spatial;
render_mode cull_back;
// The fountain's water (docs/maps/courtyard_dressing.md, "Fountain"): dark deep blue-teal (never the water school's saturated
// blue), two scrolling ripple layers, rings where the four streams land, a broad moon streak (no sparkle points), a faint glow.

uniform vec3 deep : source_color = vec3(0.05, 0.11, 0.14);
uniform float glow = 0.05;
uniform float roughness = 0.12;
uniform float ripple = 0.35;
uniform float ring_r = 0.95;      // where the streams land (m from the fountain's axis)
uniform float rings = 1.0;        // 1: the basin (the streams fall into it), 0: the upper bowl

varying vec3 wpos;

float h(vec2 p, float t) {
	float v = sin(p.x * 7.0 + t * 1.1) * 0.5 + sin(p.y * 6.0 - t * 0.9) * 0.5;
	v += sin((p.x + p.y) * 11.0 + t * 1.7) * 0.35 + sin((p.x - p.y) * 13.0 - t * 1.3) * 0.3;
	if (rings > 0.5) {
		for (int k = 0; k < 4; k++) {
			float a = 0.785398 + float(k) * 1.570796;
			vec2 c = vec2(cos(a), sin(a)) * ring_r;
			float d = length(p - c);
			v += sin(d * 42.0 - t * 7.0) * exp(-d * 5.0) * 1.4;
		}
	}
	return v;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float e = 0.01;
	float h0 = h(p, t);
	float hx = h(p + vec2(e, 0.0), t);
	float hz = h(p + vec2(0.0, e), t);
	vec3 nw = normalize(vec3(-(hx - h0) / e * 0.004 * ripple, 1.0, -(hz - h0) / e * 0.004 * ripple));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = deep * glow * 4.0;
}
