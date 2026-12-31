shader_type spatial;
// One puff of the boiler's steam (or of dust): a soft, lit ball with torn edges. INSTANCE_CUSTOM: seed, alpha, dust, fire under it.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
varying vec4 own;

float hash2(vec2 q) {
	vec3 p = fract(q.xyx * vec3(0.1073, 0.1121, 0.0981));
	p += dot(p, p.zxy + 31.79);
	return fract((p.x + p.y) * p.z);
}

float soft(vec2 p) {
	vec2 c = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash2(c), hash2(c + vec2(1, 0)), t.x), mix(hash2(c + vec2(0, 1)), hash2(c + vec2(1, 1)), t.x), t.y);
}

void vertex() {
	own = INSTANCE_CUSTOM;
	float width = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= width;
}

void fragment() {
	vec2 pos = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float turn = own.x * 6.28;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * pos;
	float n = 0.6 * soft(at * 2.4 + own.x * 37.0) + 0.4 * soft(at * 5.3 + own.x * 91.0);
	float r = length(pos) + 0.62 * (n - 0.5);
	float body = 1.0 - smoothstep(0.50, 0.86, r);
	// Lit from above and a little from the left; the folds are darker.
	float light = clamp(0.58 + 0.34 * pos.y - 0.12 * pos.x + 0.75 * (n - 0.5), 0.0, 1.0);
	vec3 steam = mix(vec3(0.42, 0.43, 0.52), vec3(0.97, 0.96, 0.95), light);
	vec3 dust = mix(vec3(0.21, 0.18, 0.20), vec3(0.62, 0.54, 0.52), light);
	vec3 fire = mix(vec3(0.95, 0.42, 0.13), vec3(1.0, 0.86, 0.55), light);
	ALBEDO = mix(mix(steam, dust, own.z), fire, own.w);
	ALPHA = body * own.y;
}
