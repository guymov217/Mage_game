shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_burley, specular_disabled;
// The dust of a smash (SmashMatter.puff). One quad a puff, its whole life written down when it leaves (INSTANCE_CUSTOM: its
// velocity and the moment it goes; the instance's first column: how wide, how high over the floor, how long it lasts):
// it is thrown, the air stops it, it spreads, is torn to wisps and is gone. Lit by the place, so at night it never glows,
// and it thins towards the floor instead of being cut by it.
uniform float now = 0.0;
const float DRAG = 3.2;
varying vec4 tint;
varying float age;
varying float seed;
varying float over;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 v = INSTANCE_CUSTOM.xyz;
	float t = now - INSTANCE_CUSTOM.w;
	float wide = MODEL_MATRIX[0].x, high = MODEL_MATRIX[0].y, life = max(0.1, MODEL_MATRIX[0].z);
	age = t / life;
	seed = fract(sin(dot(v + MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 o = MODEL_MATRIX[3].xyz + v * (1.0 - exp(-DRAG * max(t, 0.0))) / DRAG;
	// (It settles: never up and away.)
	float up = max(0.12 * wide, high + (o.y - MODEL_MATRIX[3].y) - 0.10 * t * t);
	o.y = MODEL_MATRIX[3].y - high + up;
	float r = wide * mix(0.45, 2.0, 1.0 - exp(-2.6 * max(t, 0.0))) * step(0.0, t) * step(age, 1.0);
	float a = seed * 6.283 + (seed - 0.5) * t * 0.8;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * r;
	vec3 p = o + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y * 0.8;
	over = p.y - (MODEL_MATRIX[3].y - high);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0) + vec3(0.0, 0.0, 0.7));
	tint = COLOR;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float n = noise(c * 1.7 + seed * 40.0) * 0.5 + noise(c * 3.9 - seed * 17.0 + age * 0.6) * 0.32 + noise(c * 8.3 + seed * 9.0) * 0.18;
	float body = 1.0 - dot(c, c);
	// Torn to wisps as it ages: the noise eats it from its edge.
	float a = smoothstep(0.0, 0.75, body - mix(0.55, 1.25, age) * (1.0 - n) * 1.25);
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = a * tint.a * smoothstep(0.0, 0.06, age) * (1.0 - age) * smoothstep(0.0, 0.22, over);
}
