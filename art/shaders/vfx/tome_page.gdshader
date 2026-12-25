shader_type spatial;
render_mode world_vertex_coords, cull_back, specular_disabled;
// The half of the library's floor that the Open Tome turns: one thick sheet of fine voxels, bent about its fold
// (scripts/creatures/tome_page.gd). INSTANCE_CUSTOM: x across the fold, distance from the fold, a random number, how near the edge.
uniform float fold_z = 0.0;
uniform float side = 1.0;
uniform float reach = 8.7;
uniform float shown = 0.0;   // 0..1: how far from the fold it has whitened
uniform float turn = 0.0;    // radians it has turned
uniform float curl = 0.0;    // how far its free edge curls up while it still lies
uniform float fade = 0.0;    // 0 whole .. 1 gone to crumbs
varying float shade;

vec3 bent(vec3 p) {
	float r = p.y;
	float u = clamp(r / reach, 0.0, 1.0);
	float lip = smoothstep(0.80, 1.0, u);
	float a = turn * (0.35 + 0.65 * u) + curl * lip * lip * (0.7 + 0.3 * sin(p.x * 0.9));
	float lie = 0.02 + 0.02 * sin(p.x * 0.8 + r * 0.6);
	return vec3(p.x, lie + r * sin(a) + p.z * cos(a), fold_z + side * (r * cos(a) - p.z * sin(a)));
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec3 mid = bent(vec3(own.x, own.y, 0.05));
	vec3 at = bent(vec3(VERTEX.x, (VERTEX.z - fold_z) * side, VERTEX.y));
	float u = own.y / reach;
	float a = turn * (0.35 + 0.65 * u);
	float nz = NORMAL.z * side;
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y * cos(a) + nz * sin(a), side * (nz * cos(a) - NORMAL.y * sin(a))));
	float whole = 1.0 - smoothstep(0.0, 1.0, clamp(fade * 1.7 - own.z * 0.7, 0.0, 1.0));
	whole *= step(u + own.z * 0.05, shown * 1.06);
	whole *= step(2.4, distance(mid, CAMERA_POSITION_WORLD));
	float loose = clamp(fade * 1.7 - own.z * 0.7, 0.0, 1.0);
	vec3 off = vec3(sin(own.z * 91.0), 1.4 - 4.2 * loose, cos(own.z * 57.0)) * loose * (0.7 + own.z);
	VERTEX = mid + (at - mid) * whole + off;
	shade = 0.90 + 0.10 * clamp(NORMAL.y, 0.0, 1.0);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0))) * shade;
	ROUGHNESS = 0.92;
}
