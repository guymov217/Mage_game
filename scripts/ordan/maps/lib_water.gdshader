shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
// Still dark water (the cistern, the runnels, the catch basins): a deep blue-green body, glossy, its surface moving
// slowly with two layers of drifting value noise (our own, no textures). `flow` moves it along +V (the runnels run to
// the basins). Never bright: the water's own faint glow stays under the style guide's limits.

uniform vec3 deep : source_color = vec3(0.06, 0.12, 0.14);
uniform float flow = 0.0;
uniform float scale_m = 0.35;
uniform float alpha_ = 0.9;
uniform float glow = 0.015;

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
	vec2 p = wpos.xz / scale_m;
	float t = TIME;
	vec2 drift = vec2(0.0, flow * t / scale_m);
	float a = vn(p + drift + vec2(t * 0.11, t * 0.07));
	float b = vn(p * 1.9 - drift * 1.3 + vec2(-t * 0.09, t * 0.13));
	float ex = vn(p + drift + vec2(t * 0.11 + 0.05, t * 0.07)) - a;
	float ez = vn(p + drift + vec2(t * 0.11, t * 0.07 + 0.05)) - a;
	vec3 n = normalize(vec3(-(ex) * 1.6 - (b - 0.5) * 0.15, 1.0, -(ez) * 1.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep * (0.9 + 0.2 * b);
	ROUGHNESS = 0.06;
	METALLIC = 0.2;
	SPECULAR = 0.7;
	EMISSION = deep * glow * 10.0;
	ALPHA = alpha_;
}
