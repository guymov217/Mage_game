shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// A moon shaft (the Great Library: from a north clerestory window down to its patch on the floor), drawn as a volume:
// the mesh is a unit box sheared by its transform into the beam's parallelepiped (x across the window, y up the window,
// z along the moonlight). For each pixel the view ray is cut against the box and against the scene's depth (a wall, a
// wizard or the floor in front ends it), and the light along that chord is summed in 10 steps: soft at the beam's edges
// (in the box's own frame), fading in under the window, a slow drifting density (value noise in world space: dust).
// Additive and low: it never hides a wizard. Our own shader, no textures.

uniform vec3 color : source_color = vec3(0.55, 0.62, 0.85);
uniform float strength = 0.03;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 dw = normalize(wp - cam);
	// The scene behind (its distance along the ray).
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	float scene = length(v.xyz);
	mat4 inv = inverse(MODEL_MATRIX);
	vec3 o = (inv * vec4(cam, 1.0)).xyz;
	vec3 dl = (inv * vec4(dw, 0.0)).xyz;
	vec3 inv_d = 1.0 / dl;
	vec3 t1 = (vec3(-0.5) - o) * inv_d;
	vec3 t2 = (vec3(0.5) - o) * inv_d;
	vec3 tmn = min(t1, t2);
	vec3 tmx = max(t1, t2);
	float tn = max(max(max(tmn.x, tmn.y), tmn.z), 0.0);
	float tf = min(min(min(tmx.x, tmx.y), tmx.z), scene);
	if (tf <= tn) discard;
	float sum = 0.0;
	float dt = (tf - tn) / 10.0;
	for (int i = 0; i < 10; i++) {
		float t = tn + dt * (float(i) + 0.5);
		vec3 p = o + dl * t;
		float e = (1.0 - smoothstep(0.22, 0.5, abs(p.x))) * (1.0 - smoothstep(0.25, 0.5, abs(p.y)));
		float s = smoothstep(-0.5, -0.38, p.z);
		vec3 q = cam + dw * t;
		float n = vn(q * 1.1 + vec3(TIME * 0.05, -TIME * 0.02, TIME * 0.03)) * 0.7 + vn(q * 2.7 - vec3(0.0, TIME * 0.04, 0.0)) * 0.3;
		sum += e * s * (0.45 + 0.8 * n) * dt;
	}
	ALBEDO = color * strength * sum;
}
