shader_type spatial;
// Cut stone and old bone in voxels: every cell's edge catches a little light, a fine grain lies over it. UV is the cell's face
// (`tiles`: how many faces share the square, 3 x 2 on the engine's own box).
uniform float edge = 0.16;
uniform float grain = 0.14;
uniform vec2 tiles = vec2(1.0);
varying vec3 own;

void vertex() {
	own = VERTEX;
}

void fragment() {
	vec2 at = fract(UV * tiles);
	vec2 d = min(at, 1.0 - at);
	float rim = 1.0 - smoothstep(0.02, 0.13, min(d.x, d.y));
	vec3 p = fract(floor(own * 70.0) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	float g = fract((p.x + p.y) * p.z);
	ALBEDO = COLOR.rgb * (1.0 - grain * 0.5 + grain * g) * (1.0 + edge * rim);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
