shader_type spatial;
render_mode cull_back;

// One plane for every floor. Dress the perimeter more densely than the
// central duel lane. Inlays and cracks are flush, even at grazing angles.
uniform int hall;
uniform float half_span;
uniform int seat_count;
uniform vec2 seats[8];
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 cell) {
	vec3 v = fract(cell.xyx * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.z) * v.y);
}

float cloud(vec2 uv) {
	vec2 f = fract(uv);
	vec2 s = floor(uv);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(s), hash(s + vec2(1, 0)), f.x),
			mix(hash(s + vec2(0, 1)), hash(s + vec2(1, 1)), f.x), f.y);
}

float band(float d, float radius, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, abs(d - radius));
}

void fragment() {
	vec2 p = world;
	vec2 q = floor(p * 28.0) / 28.0;
	float aa = max(length(fwidth(p)) * 0.6, 0.005);
	float border = half_span - max(abs(p.x), abs(p.y));
	float wear = cloud(q * 0.73) * 0.58 + cloud(q * 5.0) * 0.42;
	float edge = 1.0 - smoothstep(0.0, 4.0, border);
	vec2 tile = hall == 0 ? vec2(1.45,1.45) : (hall == 1 ? vec2(0.96,0.62) : vec2(1.32,0.83));
	vec2 uv = p / tile + 0.5;
	if (hall > 0) {
		uv.x += 0.5 * mod(floor(uv.y), 2.0);
	}
	float stone = hash(floor(uv));
	vec2 join = (0.5 - abs(fract(uv) - 0.5)) * tile;
	float gap = min(join.x, join.y);
	float mortar = smoothstep(0., aa + 0.015 * (1.35 - wear), gap);
	float bevel = band(gap, 0.028, 0.009, aa);
	float radius = length(p);
	float rim = band(border, 0.38, 0.027, aa) + band(border, 0.54, 0.013, aa);
	float seal = 0.0;
	vec3 base;
	vec3 inlay;
	float roughness;
	if (hall == 0) {
		// Blue firebrick kiln tiles. Circular brass collars protect the
		// ceramic at the corners of the old circular distillation table.
		base = mix(vec3(0.067,0.063,0.081), vec3(0.151,0.129,0.133), stone*0.59 + wear*0.41);
		inlay = vec3(0.32,0.19,0.085);
		float bolt = length(join - vec2(0.103));
		seal = band(radius, 3.1, 0.035, aa) + band(radius, 3.25, 0.015, aa)
				+ 0.5 * (1.0 - smoothstep(0.021, 0.032 + aa, bolt));
		float flue = abs(border - 1.92);
		float slots = step(0.33, fract(min(abs(p.x), abs(p.y)) * 4.0));
		base *= 1.0 - (1.0 - smoothstep(0.082, 0.082 + aa, flue)) * (0.32 + 0.36 * slots);
		rim += band(flue, 0.109, 0.019, aa);
		roughness = 0.54;
	} else if (hall == 1) {
		// Moss around the old watering channels. Occlusion from the fern
		// canopy drifts very slightly across the warm terracotta.
		float growth = smoothstep(0.54,0.89, (1.0-mortar)*0.14+wear*0.45+edge*0.63);
		base = mix(vec3(0.149,0.099,0.075),vec3(0.238,0.178,0.132),stone*0.7+wear*0.3);
		base = mix(base,vec3(0.064,0.097,0.051),growth);
		vec2 leaf = q * 1.95 + sin(q.yx + TIME*0.6)*0.105;
		base *= 0.80 + 0.28 * smoothstep(0.39,0.62,cloud(leaf)*0.44 + cloud(q*0.34)*0.56);
		inlay = vec3(0.19,0.267,0.164);
		seal = band(radius,2.75,0.084,aa)*0.66 + band(radius,3.04,0.02,aa);
		roughness = mix(0.72,0.28,smoothstep(0.5,0.76,wear+edge*0.16));
	} else if (hall == 3) {
		// A worn eight-point rug woven into dark turquoise and plum tiles.
		// Read the wide market roads from the double border at their feet.
		vec2 d = abs(p);
		vec2 diag = abs(vec2(p.x + p.y, p.x - p.y)) * 0.70710678;
		float star = min(max(d.x,d.y),max(diag.x,diag.y));
		float trim_distance = min(min(d.x,d.y),min(diag.x,diag.y));
		float textile = 1.0 - smoothstep(2.46-aa,2.46+aa,star);
		base = mix(vec3(0.039,0.071,0.088),vec3(0.122,0.145,0.167),stone*0.55+wear*0.45);
		base = mix(base,vec3(0.164,0.049,0.087)*(0.71+wear*0.32),textile);
		inlay = vec3(0.47,0.288,0.092);
		seal = band(star,2.45,0.049,aa) + band(star,2.26,0.023,aa);
		seal += band(star,1.15,0.031,aa) + band(radius,0.82,0.017,aa);
		seal += band(trim_distance,0.5,0.027,aa) * smoothstep(1.4,1.8,radius)
				* (1.0-smoothstep(2.13,2.22,star));
		rim += band(border,2.15,0.024,aa);
		roughness = 0.63;
	} else {
		// Rain-darkened stone. The last row gives way to moss.
		base = mix(vec3(0.048,0.064,0.080), vec3(0.125,0.153,0.169),stone*0.44+wear*0.56);
		float wet = smoothstep(0.43,0.64,cloud(q * vec2(0.51,0.77))*0.64+wear*0.36);
		base *= 1.0 - 0.25*wet;
		base = mix(base,vec3(0.04,0.070,0.062),smoothstep(0.35,0.83,edge*0.82 + wear*0.29));
		inlay = vec3(0.235,0.237,0.226);
		seal = band(max(abs(p.x),abs(p.y)),2.6,0.039,aa) * smoothstep(0.30,0.63,wear);
		roughness = mix(0.78,0.24,wet);
	}
	float seat = 0.0;
	for (int i = 0; i < seat_count; i++) {
		float r = distance(seats[i], p);
		seat = max(seat, band(r,0.72,0.033,aa) + band(r,0.85,0.013,aa));
	}
	float trim = clamp((rim + seal) * (0.55 + 0.38*wear) + seat, 0., 1.);
	base *= (0.68 + 0.32*mortar + 0.043*bevel) * (0.83+0.31*wear);
	ALBEDO = mix(base, inlay, trim) * (1.0 - 0.19*edge);
	ROUGHNESS = mix(roughness,0.42,trim);
	METALLIC = trim * (hall == 0 ? 0.33 : 0.13);
}
