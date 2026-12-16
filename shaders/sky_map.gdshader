shader_type sky;
// The campaign maps' sky (scripts/game/arena_maps.gd): a richer one than the colosseum's. Three bands of colour
// from the zenith to the horizon, the glow of the sun along its side of the horizon with streaks of light in it,
// a flattened sun, thick clouds that are lit on the side toward the sun and dark under it (their edges are found by
// looking at the noise a little toward the sun), a high thin layer of streaks that catches the last light, the
// stars of the real night sky coming out overhead at dusk, and a crescent moon.

uniform vec3 top_color : source_color = vec3(0.04, 0.07, 0.22);
uniform vec3 mid_color : source_color = vec3(0.34, 0.17, 0.38);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.45, 0.25);
uniform vec3 glow_color : source_color = vec3(1.0, 0.6, 0.24);
uniform vec3 ground_color : source_color = vec3(0.12, 0.08, 0.08);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.62, 0.45);
uniform vec3 cloud_shade : source_color = vec3(0.22, 0.14, 0.28);
uniform float cover : hint_range(0.0, 1.0) = 0.5;
uniform float wind = 0.008;
uniform float cirrus : hint_range(0.0, 1.0) = 0.6;
uniform float glow_amount = 1.0;
uniform float sun_size = 1.0;
uniform float rays : hint_range(0.0, 1.0) = 0.5;
uniform float stars_amount : hint_range(0.0, 1.0) = 0.5;
uniform float star_gain = 6.0;
uniform float moon : hint_range(0.0, 1.0) = 0.8;
uniform vec3 moon_dir = vec3(-0.45, 0.62, 0.64);
uniform float haze : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D clouds_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D stars : source_color, filter_linear_mipmap;

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * texture(clouds_noise, p).r;
		p = p * 2.03 + vec2(0.17, 0.31);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	float t = clamp(up, 0.0, 1.0);
	// The bands: horizon to violet to the deep zenith.
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.22, t));
	col = mix(col, top_color, smoothstep(0.16, 0.85, t));
	vec3 sdir = LIGHT0_DIRECTION;
	float sun_dot = max(dot(d, sdir), 0.0);
	vec2 sh = normalize(sdir.xz + vec2(1e-5));
	vec2 dh = normalize(d.xz + vec2(1e-5));
	float az = max(dot(dh, sh), 0.0);
	// The glow along the horizon on the sun's side, thinning upward, with streaks of light fanned out of the sun.
	float low = exp(-max(up, 0.0) * 3.2);
	float ang = atan(d.x * sh.y - d.z * sh.x, d.x * sh.x + d.z * sh.y);
	float streak = 0.55 + 0.45 * sin(ang * 26.0 + 2.0 * sin(ang * 7.0));
	col += glow_color * (pow(az, 2.6) * low * 0.85 + pow(az, 7.0) * low * 0.7) * glow_amount;
	col += glow_color * rays * pow(sun_dot, 5.0) * streak * 0.5 * glow_amount * smoothstep(-0.05, 0.12, up);
	// A band of haze low down all round.
	col = mix(col, horizon_color * 1.05, haze * pow(1.0 - t, 5.0) * 0.55);
	if (up < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-up * 3.0, 0.0, 1.0));
	}
	float clouds_mask = 0.0;
	if (!AT_CUBEMAP_PASS && up > 0.0) {
		vec2 p = d.xz / (up + 0.09) * 0.1 + vec2(TIME * wind, TIME * wind * 0.4);
		vec2 toward = sh * 0.045;
		float n = fbm(p);
		float n2 = fbm(p + toward);
		float c = smoothstep(1.0 - cover, 1.0 - cover + 0.26, n);
		float thick = smoothstep(1.0 - cover, 1.0, n);
		// The side toward the sun is lit: where the cloud is thicker than it is a step toward the sun, it is in the shade of that.
		float edge = clamp((n2 - n) * 7.0 + 0.5, 0.0, 1.0);
		float lit = clamp(0.2 + 0.7 * edge * (0.45 + 0.55 * az) + 0.35 * (1.0 - thick) + 0.3 * pow(sun_dot, 4.0), 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_light, lit);
		cc += cloud_light * pow(edge, 3.0) * pow(az, 2.0) * 0.5;   // the silver lining
		cc = mix(cc, horizon_color, (1.0 - t) * (1.0 - t) * 0.5);
		float fade = smoothstep(0.0, 0.16, up);
		col = mix(col, cc, c * fade * 0.94);
		clouds_mask = c * fade;
		// The high thin streaks, long across the wind, lit more than anything below.
		vec2 q = vec2(d.x * 0.22 + d.z * 0.1, d.z * 1.9 - d.x * 0.5) / (up + 0.25) * 0.09 + vec2(TIME * wind * 0.5, 0.0);
		float s1 = texture(clouds_noise, q).r;
		float s2 = texture(clouds_noise, q * 2.3 + 0.4).r;
		float cs = smoothstep(0.52, 0.82, s1 * 0.7 + s2 * 0.45) * cirrus * smoothstep(0.03, 0.3, up);
		vec3 cl = cloud_light * (1.1 + 0.9 * pow(az, 2.0)) ;
		col = mix(col, mix(col, cl, 0.8), cs * (0.35 + 0.65 * pow(az, 1.5)) * (1.0 - clouds_mask * 0.8));
		clouds_mask = max(clouds_mask, cs * 0.5);
	}
	// The stars, from the real photograph, above the glow and between the clouds.
	if (stars_amount > 0.0 && up > 0.0) {
		vec2 uv = vec2(atan(d.x, -d.z) / (2.0 * PI) + 0.5, acos(clamp(up, -1.0, 1.0)) / PI);
		vec3 st = texture(stars, uv).rgb;
		st = max(st - vec3(0.22), vec3(0.0)) * 1.3;
		st *= st;
		col += st * star_gain * stars_amount * smoothstep(0.32, 0.78, up) * (1.0 - clouds_mask) * (1.0 - az * 0.7);
	}
	// A crescent moon: a pale disc with a second, nearer one taken out of it.
	if (moon > 0.0) {
		vec3 md = normalize(moon_dir);
		float m1 = smoothstep(0.99935, 0.99965, dot(d, md));
		float m2 = smoothstep(0.99935, 0.99965, dot(d, normalize(md + vec3(0.006, -0.004, 0.0))));
		col += vec3(0.92, 0.94, 1.0) * max(m1 - m2, 0.0) * 2.4 * moon * (1.0 - clouds_mask * 0.9);
		col += vec3(0.6, 0.65, 0.85) * pow(max(dot(d, md), 0.0), 220.0) * 0.12 * moon;
	}
	// The sun, flattened and large, with the halo about it.
	if (LIGHT0_ENABLED) {
		vec3 sc = LIGHT0_COLOR * LIGHT0_ENERGY;
		float r = 1.0 - sun_dot;
		float disc = smoothstep(0.00028 * sun_size, 0.00016 * sun_size, r);
		col += sc * (disc * 12.0 + pow(sun_dot, 120.0) * 0.8 + pow(sun_dot, 24.0) * 0.18 + pow(sun_dot, 6.0) * 0.07);
	}
	COLOR = col;
}
