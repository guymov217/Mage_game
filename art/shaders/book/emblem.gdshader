shader_type spatial;
// The big emblem on the open spellbook's page: the world's own voxels (shaders/voxel.gdshader, cloth), and its boards come up out of
// the cloth in the order the hand draws them. UV.x: how far along the hand's way a cell lies (-1: it is the cloth and the frame).
uniform float voxel_size = 0.00125;
uniform float grain = 0.06;
uniform float laid = 1e6;        // cells of the way that are there
uniform vec3 cloth = vec3(0.1);  // the cloth's own colour (linear): what is not laid yet is traced on it, a shade darker
varying float there;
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
	there = UV.x < 0.0 ? 1.0 : smoothstep(0.0, 12.0, laid - UV.x);
	VERTEX.z = mix(min(VERTEX.z, voxel_size), VERTEX.z, there);
}

void fragment() {
	vec3 cell = floor(local_pos / voxel_size - local_nrm * 0.5 + 0.0001);
	float n = hash(cell);
	ALBEDO = (there > 0.0 ? COLOR.rgb : cloth * 0.62) * (1.0 + grain * (n - 0.5) * 2.0);
	ROUGHNESS = clamp(0.88 + 0.24 * hash(cell + 17.0), 0.0, 1.0);
	SPECULAR = 0.2;
}
