// The ground a spell's line shines on (scripts/ordan/book/spell_seal.gd): burnt into the parchment, its edge singed, a hair of gold
// leaf inside the edge, and round it the floor sigils' band: broken cuts and script made of cells that give off light. p is measured
// from the middle of the ground, in the line's own units; `k` is how large a page unit is there.
uniform vec2 room = vec2(500.0, 300.0);      // the ground itself, without what is singed round it
uniform float around = 40.0;                 // how far the picture reaches over it
uniform float k = 1.0;
uniform float cell = 3.5;
uniform sampler2D band : filter_nearest, repeat_disable;          // r: how bright, g: the way round, b: this cell's own chance
uniform vec2 grid = vec2(1.0);
uniform sampler2D halo : filter_linear_mipmap, repeat_disable;    // the line's own light, blurred by its mipmaps
uniform vec3 first = vec3(1.0);
uniform vec3 second = vec3(1.0);
uniform float band_light = 0.62;
uniform float halo_light = 1.0;
uniform float breath = 0.0;                  // 1: the band breathes and a light runs round it

float s_hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }
float s_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1, 0)), f.x), mix(s_hash(i + vec2(0, 1)), s_hash(i + vec2(1, 1)), f.x), f.y);
}
float s_edge(vec2 p) {
	float r = min(room.x, room.y) * 0.17;
	vec2 q = abs(p) - room * 0.5 + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
vec3 s_soft(vec2 uv, float lod) {          // (four looks, so that no square of a mipmap is seen)
	vec2 t = 0.5 * exp2(lod) / vec2(textureSize(halo, 0));
	return (textureLod(halo, uv + t, lod).rgb + textureLod(halo, uv - t, lod).rgb
		+ textureLod(halo, uv + vec2(t.x, -t.y), lod).rgb + textureLod(halo, uv + vec2(-t.x, t.y), lod).rgb) * 0.25;
}
vec3 s_lit(vec2 c) {          // one cell of the band
	if (c.x < 0.0 || c.y < 0.0 || c.x >= grid.x || c.y >= grid.y) { return vec3(0.0); }
	vec3 b = texelFetch(band, ivec2(c), 0).rgb;
	float turn = 1.0 - smoothstep(0.0, 0.16, fract(TIME * 0.06 - b.g));
	float e = b.r * (0.80 + 0.30 * b.b) * (1.0 + breath * (0.10 * sin(TIME * 1.7) + 0.9 * turn));
	vec3 tint = mix(first, second, 0.5 - 0.5 * cos(b.g * 6.2832 - 1.5708 * 3.0));
	return mix(tint, vec3(1.0), 0.10 + 0.25 * breath * turn) * e;
}

vec4 seal_at(vec2 p) {
	float d = s_edge(p);
	float px = max(fwidth(d), 1e-4);
	float rough = (s_noise(p / (9.0 * k)) - 0.5) * 5.0 * k + (s_noise(p / (2.6 * k)) - 0.5) * 2.2 * k;
	float e = d + rough;
	// what is singed round it
	float far = max(e, 0.0) / k;
	vec4 o = vec4(mix(vec3(0.10, 0.045, 0.03), vec3(0.36, 0.17, 0.06), smoothstep(0.0, 13.0, far)), 0.92 * exp(-far / 7.0));
	// the ground: night, a little different from stone to stone, deeper where the upper edge throws its shade
	float in_ = clamp(0.5 - e / px, 0.0, 1.0);
	vec2 stone = floor(p / (cell * 4.0));
	vec3 g = mix(vec3(0.070, 0.078, 0.165), vec3(0.040, 0.040, 0.095), smoothstep(0.1, 0.6, length(p / room)));
	g *= 0.93 + 0.14 * s_hash(stone);
	float shade = s_edge(p - vec2(5.0, 7.0) * k) / k;
	g *= mix(0.45, 1.0, smoothstep(0.0, -12.0, shade));
	g += vec3(0.16, 0.085, 0.04) * smoothstep(-5.0, 0.0, e / k);          // (the burnt edge itself)
	// gold leaf, rubbed away here and there
	float leaf = abs(d + 5.5 * k) - 0.95 * k;
	float worn = smoothstep(0.22, 0.40, s_noise(p / (16.0 * k) + 9.0));
	g = mix(g, mix(vec3(0.55, 0.34, 0.12), vec3(1.0, 0.80, 0.42), 0.5 + 0.5 * s_noise(p / (30.0 * k))), clamp(0.5 - leaf / px, 0.0, 1.0) * worn);
	// the band: every cell lies in a groove of its own
	vec2 c = p / cell + grid * 0.5;
	vec2 q = floor(c);
	vec3 lit = s_lit(q);
	if (dot(lit, vec3(1.0)) > 0.0) {
		g = lit * band_light * (fract(c.y) < 0.28 ? 1.18 : 1.0);
	} else {
		float near = dot(s_lit(q - vec2(0, 1)) + s_lit(q - vec2(1, 0)) + s_lit(q + vec2(0, 1)) + s_lit(q + vec2(1, 0)), vec3(1.0));
		g *= near > 0.0 ? 0.45 : 1.0;
	}
	vec2 uv = p / room + 0.5;
	vec3 glow = s_soft(uv, 1.3) * 0.34 + s_soft(uv, 2.6) * 0.55 + s_soft(uv, 3.8) * 0.75;
	g += glow * halo_light;
	o = mix(o, vec4(g, 1.0), in_);
	return o;
}
