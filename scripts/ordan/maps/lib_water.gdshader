shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
// Still dark water (the cistern, the runnels, the catch basins): a deep blue-green body, glossy, its surface moving
// slowly with a broad, low-contrast ripple (two layers of drifting value noise, our own, no textures). `flow` moves it
// along +V (the runnels run to the basins). It reads as water from 12 m by a soft cool rim (Fresnel: the moonlit hall
// mirrored at grazing angles) and broad dim highlights, never by glints: each light's highlight is desaturated toward
// neutral (not candle orange) and clamped, so the water never sparkles (the bar's gate 7: no ice or fire signature in
// the ambient scene) and stays well under the magic's brightness.

uniform vec3 deep : source_color = vec3(0.06, 0.12, 0.14);
uniform vec3 rim : source_color = vec3(0.30, 0.36, 0.46);   // the cool hall the water mirrors at grazing angles
uniform float rim_k = 0.55;
uniform float flow = 0.0;
uniform float scale_m = 0.35;
uniform float alpha_ = 0.9;
uniform float glow = 0.015;
uniform float spec_max = 0.05;      // the most one light's highlight adds (linear)

varying vec3 wpos;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz / (scale_m * 2.2);
	float t = TIME;
	vec2 drift = vec2(0.0, flow * t / scale_m);
	float a = vn(p + drift + vec2(t * 0.06, t * 0.04));
	float b = vn(p * 1.7 - drift * 1.3 + vec2(-t * 0.05, t * 0.07));
	float ex = vn(p + drift + vec2(t * 0.06 + 0.08, t * 0.04)) - a;
	float ez = vn(p + drift + vec2(t * 0.06, t * 0.04 + 0.08)) - a;
	vec3 n = normalize(vec3(-ex * 0.7 - (b - 0.5) * 0.06, 1.0, -ez * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep * (0.92 + 0.12 * b);
	ROUGHNESS = 0.2;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = deep * glow * 10.0 + rim * rim_k * fres;
	ALPHA = alpha_;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * ndl / PI;
	vec3 hv = normalize(VIEW + LIGHT);
	float s = pow(max(dot(NORMAL, hv), 0.0), 40.0) * ndl;
	vec3 lc = ATTENUATION * LIGHT_COLOR / PI;
	vec3 neutral = mix(vec3(dot(lc, vec3(0.2126, 0.7152, 0.0722))), lc, 0.3);
	SPECULAR_LIGHT += min(neutral * s * 0.6, vec3(spec_max));
}
