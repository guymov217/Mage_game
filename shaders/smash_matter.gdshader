shader_type spatial;
render_mode cull_disabled;
// The small matter of a smash (scripts/destruction/smash_matter.gd): splinters, shards and chips, thousands of bodies' worth for one
// draw and no work a frame. Each one's whole flight is written down when it leaves (INSTANCE_CUSTOM: its velocity and the
// moment it goes; COLOR.a: how far under it the floor is), so where it is now is a sum: it falls, bounces once,
// skids and lies still in the pose of its own transform. SmashMatter.where() is the same sum on the script's side.
uniform float now = 0.0;
uniform float oldest = -100.0;   // what left before this has sunk away (the pool is full: never a pop)
uniform float glint = 0.0;       // glass and ice: a clean edge
uniform float rough = 0.85;
uniform float fall = 9.8;
uniform float paper = 0.0;       // a loose page: it sways as it drifts down, and does not bounce
const float UPWARD = 0.3;       // of its speed, given back once
const float KEEP = 0.42;         // of its way along the floor after the bounce
const float SKID = 5.0;
varying vec3 tint;
varying float air;               // glass on its way flashes as it turns

mat3 turn(vec3 axis, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t * axis.x * axis.x + c, t * axis.x * axis.y + s * axis.z, t * axis.x * axis.z - s * axis.y),
		vec3(t * axis.x * axis.y - s * axis.z, t * axis.y * axis.y + c, t * axis.y * axis.z + s * axis.x),
		vec3(t * axis.x * axis.z + s * axis.y, t * axis.y * axis.z - s * axis.x, t * axis.z * axis.z + c));
}

void vertex() {
	float G = fall;
	float BOUNCE = UPWARD * (1.0 - paper);
	vec3 v = INSTANCE_CUSTOM.xyz;
	float t0 = INSTANCE_CUSTOM.w;
	float t = now - t0;
	float drop = COLOR.a;
	float down = (v.y + sqrt(v.y * v.y + 2.0 * G * drop)) / G;
	float up = BOUNCE * sqrt(v.y * v.y + 2.0 * G * drop);
	float hop = 2.0 * up / G;
	vec3 p = vec3(0.0);
	float a = clamp(t, 0.0, down);
	p = v * a - vec3(0.0, 0.5 * G * a * a, 0.0);
	float b = clamp(t - down, 0.0, hop);
	p += vec3(v.x, 0.0, v.z) * KEEP * b + vec3(0.0, up * b - 0.5 * G * b * b, 0.0);
	float c = max(0.0, t - down - hop);
	p.xz += v.xz * KEEP * (1.0 - exp(-SKID * c)) / SKID;
	// It turns by its own speed and comes round to the pose it lies in just as it stops.
	float seed = fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 axis = normalize(vec3(-v.z, (seed - 0.5) * 2.0 * length(v.xz) + 0.01, v.x));
	float left = max(0.0, down + hop + 0.12 - max(t, 0.0));
	float w = (4.0 + 11.0 * seed) * min(1.0, length(v) * 0.35);
	w = mix(w, 1.5 + 2.5 * seed, paper);
	float sway = paper * smoothstep(0.0, 0.3, t) * smoothstep(0.0, 0.6, down - t);
	p += sway * vec3(0.13 * sin(t * 4.2 + seed * 40.0), 0.03 * sin(t * 8.4 + seed * 40.0), 0.11 * cos(t * 3.4 + seed * 23.0));
	mat3 r = turn(axis, w * left);
	float there = step(-0.0001, t) * smoothstep(oldest, oldest + 0.6, t0);
	mat3 m = mat3(MODEL_MATRIX);
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX = (r * (m * VERTEX)) * there + o + p;
	NORMAL = normalize(r * (m * NORMAL));
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	tint = COLOR.rgb;
	air = step(0.0, t) * (1.0 - smoothstep(down, down + hop + 0.1, t)) * pow(abs(sin(w * left * 0.5 + seed * 6.0)), 14.0);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = n;
	ALBEDO = tint;
	ROUGHNESS = rough;
	SPECULAR = 0.35 + 0.4 * glint;
	EMISSION = tint * glint * (0.18 * pow(1.0 - abs(dot(n, VIEW)), 2.0) + 0.9 * air);
}
