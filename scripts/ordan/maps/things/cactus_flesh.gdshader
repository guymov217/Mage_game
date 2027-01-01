shader_type spatial;
render_mode skip_vertex_transform;
// The cactus in voxels, bent in one smooth curve (cactus.gd spine): each voxel is set where it stands on the upright stem and
// carried to where that height of the stem is now. Its colour's alpha: how wet it is. INSTANCE_CUSTOM.x: its own light.
uniform mat4 home;                  // the world into this piece's frame
uniform mat4 place;                 // and back
uniform vec3 spine[25];             // along the bend, up, turned (rad), from `from` to `tip`
uniform bool bent = false;
uniform vec3 way = vec3(0.0, 0.0, 1.0);
uniform float from = 0.55;
uniform float tip = 3.5;
uniform float singe = 0.0;          // burnt black from its foot up to this height
uniform float rim = 0.13;
uniform float thin = 0.0;           // how much of it is left out (the flower on one's own head)
varying vec3 cell;
varying float own;
varying float wet;
varying float high;

void vertex() {
	mat4 to = home * MODEL_MATRIX;
	vec3 p = (to * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(to) * NORMAL);
	high = p.y;
	if (bent && p.y > from) {
		float f = clamp((p.y - from) / (tip - from), 0.0, 1.0) * 24.0;
		int i = min(int(f), 23);
		vec3 c = mix(spine[i], spine[i + 1], f - float(i));
		float more = max(0.0, p.y - tip);
		float s = sin(c.z);
		float k = cos(c.z);
		float w = dot(p, way);
		vec3 side = p - way * w - vec3(0.0, p.y, 0.0);
		p = side + way * (c.x + w * k + more * s) + vec3(0.0, c.y - w * s + more * k, 0.0);
		float nw = dot(n, way);
		vec3 ns = n - way * nw - vec3(0.0, n.y, 0.0);
		n = ns + way * (nw * k + n.y * s) + vec3(0.0, n.y * k - nw * s, 0.0);
	}
	cell = VERTEX * 2.0;
	own = INSTANCE_CUSTOM.x;
	wet = COLOR.a;
	VERTEX = (VIEW_MATRIX * (place * vec4(p, 1.0))).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(place) * n);
}

void fragment() {
	if (thin > 0.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < thin) {
		discard;
	}
	vec3 a = abs(cell);
	float mid = max(min(a.x, a.y), min(max(a.x, a.y), a.z));
	float edge = smoothstep(0.78, 0.97, mid);
	float black = smoothstep(high - 0.15, high + 0.15, singe) * 0.72;
	vec3 tint = COLOR.rgb * (1.0 + rim * edge);
	ALBEDO = mix(tint, vec3(0.03, 0.026, 0.02), black);
	ROUGHNESS = mix(mix(0.72, 0.22, wet), 0.95, black);
	SPECULAR = 0.45;
	BACKLIGHT = tint * 0.10 * (1.0 - black);
	EMISSION = COLOR.rgb * own;
}
