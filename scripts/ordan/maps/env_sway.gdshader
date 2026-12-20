shader_type spatial;
// Cloth that sways (the banners): the voxel shading of shaders/voxel.gdshader, and a slow sway of the cloth below its rod,
// growing toward the hem (docs/maps/courtyard_dressing.md: <= 4 cm at the hem, 0.2-0.35 Hz, rod fixed, seeded phase).

uniform float voxel_size = 0.05;
uniform float grain : hint_range(0.0, 0.5) = 0.06;
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.2;
uniform float emission = 0.0;
uniform float flicker = 0.0;
uniform float top_y = 3.74;       // the cloth hangs from here (model frame)
uniform float hem_y = 1.3;
uniform float amp = 0.04;
uniform float freq = 0.27;
uniform float phase = 0.0;

varying vec3 local_pos;
varying vec3 local_nrm;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
	float k = clamp((top_y - VERTEX.y) / (top_y - hem_y), 0.0, 1.0);
	float w = TIME * freq * 6.2831853 + phase;
	VERTEX.z += amp * k * k * (sin(w + VERTEX.y * 1.1) * 0.8 + sin(w * 1.7 + VERTEX.x * 3.0) * 0.2);
	VERTEX.x += amp * 0.25 * k * k * sin(w * 0.8 + 1.3);
}

void fragment() {
	vec3 cell = floor(local_pos / voxel_size - local_nrm * 0.5 + 0.0001);
	float n = hash(cell);
	float n2 = hash(cell + 17.0);
	vec3 c = COLOR.rgb * (1.0 + grain * (n - 0.5) * 2.0);
	ALBEDO = c;
	ROUGHNESS = clamp(roughness * (0.88 + 0.24 * n2), 0.0, 1.0);
	METALLIC = metallic;
	SPECULAR = specular;
}
