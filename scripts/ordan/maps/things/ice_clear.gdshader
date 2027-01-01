shader_type spatial;
// Clear lake ice, seen into: what is behind it, bent and cooled by the way through; the lantern's light standing in it like
// breath; its far edges; a white frost on what was sawn and broken. COLOR.a: frost, COLOR.r: each voxel's own number.
render_mode cull_back, depth_draw_always;
uniform vec3 middle = vec3(0.0);      // of this piece, in its own frame
uniform vec3 half_size = vec3(0.6, 0.75, 0.6);
uniform vec3 lamp = vec3(0.0, -1.2, 0.0);   // the light, in its own frame
uniform vec3 lamp_tint : source_color = vec3(1.0, 0.52, 0.20);
uniform float lamp_power = 0.0;
uniform vec3 cold = vec3(0.10, 0.42, 0.62);
uniform float cold_power = 0.0;       // light out of the lake under it
uniform float voxel = 0.1;
uniform float sheath = 0.0;           // ice took hold of it
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 at;
varying vec3 face;
varying vec3 eye;

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	at = VERTEX;
	face = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float own = COLOR.r;
	float frost = clamp(COLOR.a + sheath * (0.35 + 0.5 * own), 0.0, 1.0);
	vec3 way = normalize(at - eye);
	vec3 tilt = (vec3(hash3(floor(at / voxel - face * 0.5) + 3.0), own, hash3(floor(at / voxel - face * 0.5) + 9.0)) - 0.5) * 0.035;
	vec3 in_way = refract(way, normalize(face + tilt), 1.0 / 1.31);
	// How far it goes through, and where it comes out.
	vec3 p = at - middle;
	vec3 inv = 1.0 / (sign(in_way) * max(abs(in_way), vec3(1e-4)));
	vec3 far3 = (sign(in_way) * half_size - p) * inv;
	float through = clamp(min(far3.x, min(far3.y, far3.z)), 0.0, 3.0);
	vec3 out_at = p + in_way * through;
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(out_at + middle + way * 1.6, 1.0);
	vec4 here = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(at + way * 1.6, 1.0);
	vec2 off = (clip.xy / clip.w - here.xy / here.w) * 0.5;
	vec2 uv = clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998));
	if (textureLod(depth_tex, uv, 0.0).r > FRAGCOORD.z + 0.00002) {      // (somebody stands before it there)
		uv = SCREEN_UV;
	}
	vec3 behind = textureLod(screen_tex, uv, 0.6 + 4.0 * frost).rgb;
	vec3 clear_ = behind * exp(-through * vec3(1.25, 0.46, 0.26));
	// The light that stands in it: the lamp's along this way through the ice.
	vec3 to = lamp - at;
	float b = dot(to, in_way);
	float h = sqrt(max(dot(to, to) - b * b, 0.0) + 0.045);
	float lit = (atan((through - b) / h) + atan(b / h)) / h;
	vec3 glow = lamp_tint * lamp_power * lit * 0.10;
	float deep = clamp(1.0 - (out_at.y + p.y) * 0.5 / half_size.y, 0.0, 2.0);
	glow += cold * cold_power * deep * (0.25 + through) * 0.55;
	glow += vec3(0.004, 0.034, 0.056) * through;
	// The far edges of it, and the seams the saw left on the far side.
	vec3 e = abs(out_at) / half_size;
	float second = max(min(e.x, e.y), min(max(e.x, e.y), e.z));
	float edge = smoothstep(0.90, 0.985, second);
	vec3 rim = mix(vec3(0.45, 0.78, 0.95), lamp_tint, clamp(lit * lamp_power * 0.10, 0.0, 0.8));
	glow += rim * edge * (0.10 + 0.03 * lamp_power);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float veil = pow(1.0 - facing, 4.0);
	float grain = 0.75 + 0.5 * own;
	vec3 white = vec3(0.66, 0.84, 0.95) * grain;
	ALBEDO = white * (frost * 0.75 + 0.05 * veil);
	EMISSION = (clear_ + glow) * (1.0 - frost * 0.72) * (1.0 - veil * 0.6) + white * frost * (0.05 + (lamp_tint * lamp_power * 0.10 + cold * cold_power * 0.12) / (0.3 + dot(to, to)));
	ROUGHNESS = mix(0.04, 0.55, frost);
	SPECULAR = 0.55;
	ALPHA = 1.0;
}
