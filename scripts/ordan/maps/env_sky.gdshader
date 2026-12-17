shader_type sky;
render_mode use_debanding;
// The Duel Courtyard's night sky (docs/maps/courtyard_dressing.md, "Sky"): a deep blue gradient with a lighter band above
// the horizon (the skyline reads against it), the moon where the DirectionalLight comes from (full, never a crescent: that is
// the shadow glyph), soft procedural maria and a wide halo, ~1500 hashed stars in three magnitudes, and two thin drifting
// cloud layers with a silver edge toward the moon. Procedural only (no textures). The cubemap pass (reflections) gets the
// gradient and the halo alone.

uniform vec3 zenith : source_color = vec3(0.03, 0.04, 0.09);
uniform vec3 horizon : source_color = vec3(0.09, 0.11, 0.20);
uniform vec3 moon_side : source_color = vec3(0.149, 0.188, 0.353);
uniform vec3 ground : source_color = vec3(0.025, 0.03, 0.045);
uniform vec3 moon_color : source_color = vec3(0.86, 0.90, 1.0);
uniform vec3 cloud_color : source_color = vec3(0.07, 0.08, 0.11);
uniform float sky_gain = 1.0;
uniform float moon_radius_deg = 2.2;
uniform float moon_gain = 3.0;
uniform float halo_gain = 0.35;
uniform float star_gain = 1.0;
uniform float cloud_cover = 0.3;
uniform float cloud_drift = 0.002;
uniform float twinkle = 0.08;

float hash13(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 L = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : vec3(0.0, 0.8, 0.6);
	float el = d.y;
	float cosm = dot(d, L);
	// Gradient: the horizon colour low, the zenith high; the style's sky blue only near the horizon on the moon's side.
	float t = smoothstep(-0.02, 0.55, el);
	float side = clamp(dot(normalize(vec2(d.x, d.z) + 1e-5), normalize(vec2(L.x, L.z) + 1e-5)) * 0.5 + 0.5, 0.0, 1.0);
	vec3 hz = mix(horizon, moon_side, side * side * 0.8);
	vec3 col = mix(hz, zenith, t);
	// The lighter band 0-6 degrees above the horizon.
	col += hz * 0.35 * (1.0 - smoothstep(0.0, 0.105, el)) * step(0.0, el);
	if (el < 0.0) {
		col = mix(hz, ground, smoothstep(0.0, 0.08, -el));
	}
	// The moon's halo, falling off over ~25 degrees.
	float ang = acos(clamp(cosm, -1.0, 1.0));
	float halo = exp(-ang / radians(7.0)) * 0.7 + exp(-ang / radians(1.6)) * 0.3;
	col += moon_color * halo * halo_gain * 0.12;
	float cloud = 0.0;
	if (!AT_CUBEMAP_PASS && el > 0.0) {
		// Clouds: two thin streaky layers on a dome, drifting.
		vec2 uv = d.xz / (el + 0.12);
		vec2 drift = vec2(TIME * cloud_drift * 40.0, TIME * cloud_drift * 12.0);
		float c1 = fbm(vec2(uv.x * 0.55, uv.y * 1.6) + drift);
		float c2 = fbm(vec2(uv.x * 1.3, uv.y * 0.5) * 1.4 - drift * 0.7 + 7.3);
		float th = 1.0 - cloud_cover;
		cloud = smoothstep(th - 0.08, th + 0.18, c1 * 0.65 + c2 * 0.45) * smoothstep(0.02, 0.18, el);
		// Stars: hashed cells on the sphere, three magnitudes, fewer near the horizon, none in the halo or behind clouds.
		vec3 p = d * 260.0;
		vec3 cell = floor(p);
		float h = hash13(cell);
		if (h < 0.0062) {
			vec3 sp = normalize(cell + 0.5 + (vec3(hash13(cell + 1.3), hash13(cell + 2.7), hash13(cell + 4.1)) - 0.5) * 0.5) * 260.0;
			float dist = length(p - sp);
			float mag = h / 0.0062;
			float b = mag < 0.12 ? 1.0 : (mag < 0.45 ? 0.45 : 0.2);
			float tw = 1.0 - twinkle * (0.5 + 0.5 * sin(TIME * (1.3 + mag * 2.0) + h * 6000.0));
			float s = smoothstep(0.55, 0.0, dist) * b * tw;
			s *= smoothstep(0.2, 0.42, el) * (1.0 - smoothstep(0.86, 0.995, cosm)) * (1.0 - cloud);
			col += vec3(0.82, 0.86, 1.0) * s * 0.06 * star_gain;
		}
	}
	// The moon: a full disc, cool white, soft maria; clouds pass over it.
	float r = radians(moon_radius_deg);
	if (ang < r * 1.25) {
		vec3 up = abs(L.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 ax = normalize(cross(up, L));
		vec3 ay = cross(L, ax);
		vec2 q = vec2(dot(d, ax), dot(d, ay)) / sin(r);
		float disc = 1.0 - smoothstep(0.9, 1.0, length(q));
		float maria = smoothstep(0.45, 0.75, fbm(q * 2.2 + 3.0)) * 0.28 + smoothstep(0.5, 0.8, fbm(q * 4.5 + 11.0)) * 0.12;
		float limb = 1.0 - 0.18 * dot(q, q);
		col = mix(col, moon_color * moon_gain * limb * (1.0 - maria), disc * (1.0 - cloud * 0.7));
	}
	// Clouds over everything: dark blue-grey, a silver edge toward the moon.
	float edge = cloud * (1.0 - cloud) * 4.0;
	float toward = pow(max(cosm, 0.0), 12.0);
	vec3 cc = cloud_color * (0.8 + 0.5 * pow(max(cosm, 0.0), 3.0)) + moon_color * edge * toward * 0.25;
	col = mix(col, cc, cloud * 0.85);
	COLOR = col * sky_gain;
}
