shader_type spatial;
// A slab of the lake on its edge: snow and frost on what was its top, clear blue beneath, black water running down it. COLOR: each
// voxel's own colour, a: how clear it is. In its own frame x goes up the slab, y out of its snowy side.
render_mode cull_back;
uniform float up_s = 100.0;           // since it came out of the water
uniform float wide = 1.2;
uniform vec3 glow : source_color = vec3(0.30, 0.78, 1.0);
uniform float glow_power = 0.0;       // the light out of the crack at its foot
varying vec3 at;
varying vec3 face;

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void vertex() {
	at = VERTEX;
	face = NORMAL;
}

void fragment() {
	float clear_ = COLOR.a;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 body = COLOR.rgb;
	// Water: every strip of voxels has its own rill, that starts as a sheet and thins out.
	float strip = floor(at.z * 16.0 + face.z * 0.5);
	float n = hash1(strip + 31.0 * step(0.0, face.y));
	float sheet = exp(-up_s * (0.9 + 0.9 * n));
	float run = fract(at.x / wide * (0.7 + 0.6 * n) + up_s * (0.55 + 0.5 * n) + n * 7.0);
	float rill = step(0.38, n) * smoothstep(0.35, 0.0, abs(run - 0.5)) * exp(-up_s * 0.16);
	float foot = smoothstep(0.34, 0.02, at.x) * 0.75;
	float wet = clamp(max(max(sheet, rill * 0.85), foot * min(up_s * 2.0, 1.0)), 0.0, 1.0) * step(0.0, up_s);
	body = mix(body, body * vec3(0.10, 0.20, 0.28), wet * 0.86);
	// The light goes into the clear part of it, most at its foot and at its broken edges.
	float thin = pow(1.0 - facing, 2.0);
	float low = exp(-max(at.x, 0.0) * 2.6);
	ALBEDO = body;
	EMISSION = clear_ * body * (0.07 + 0.25 * thin) + glow * glow_power * (0.20 + clear_) * low * (1.0 - 0.5 * wet);
	ROUGHNESS = mix(mix(0.88, 0.16, clear_), 0.05, wet);
	SPECULAR = mix(0.4, 0.75, max(wet, clear_));
}
