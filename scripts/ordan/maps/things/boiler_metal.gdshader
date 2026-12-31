shader_type spatial;
// Copper, iron, oak and stone of the boiler in voxels. INSTANCE_CUSTOM: glow, metal. The rim of each voxel catches the light.
uniform float metal = 0.0;
uniform float rough = 0.85;
uniform float rim = 0.10;
varying float warmth;
varying float gleam;
varying vec3 cell;

void vertex() {
	warmth = INSTANCE_CUSTOM.x;
	gleam = metal + INSTANCE_CUSTOM.y;
	cell = VERTEX * 2.0;
}

void fragment() {
	vec3 a = abs(cell);
	float mid = max(min(a.x, a.y), min(max(a.x, a.y), a.z));     // (the second greatest: 1 on an edge)
	float edge = smoothstep(0.80, 0.97, mid);
	ALBEDO = COLOR.rgb * (1.0 + rim * edge);
	METALLIC = min(gleam, 0.6);
	ROUGHNESS = rough - 0.3 * min(gleam, 1.0);
	EMISSION = COLOR.rgb * warmth;
}
