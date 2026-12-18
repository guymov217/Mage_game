shader_type spatial;
render_mode cull_back, depth_draw_always;
// (Ordan) A spell's ice (sp_wall_ice, Breakable "ice"; scripts/game/voxel_art.gd picks this for the "ice" material).
// The voxel shader's grain per voxel, but glass-like: what is behind shows through, bent a little per voxel; the faces
// turned away from the eye go pale and bright (fresnel); a few voxels are milky (trapped air, cracks); a faint cold light
// of its own so it reads at night. Model-space cells, so it stays put on falling pieces.

uniform float voxel_size = 0.1;
uniform float grain : hint_range(0.0, 0.5) = 0.03;
uniform float roughness : hint_range(0.0, 1.0) = 0.1;
uniform float specular : hint_range(0.0, 1.0) = 0.9;
uniform float emission = 0.22;
uniform float bend = 0.035;          // how far what is behind is shifted (screen fraction)
uniform vec3 deep = vec3(0.10, 0.30, 0.48);
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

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
}

void fragment() {
	vec3 cell = floor(local_pos / voxel_size - local_nrm * 0.5 + 0.0001);
	float n = hash(cell);
	float n2 = hash(cell + 17.0);
	float n3 = hash(floor(cell / 3.0) + 5.0);
	vec3 c = COLOR.rgb * (1.0 + grain * (n - 0.5) * 2.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.5);
	float milky = smoothstep(0.82, 0.97, n) * 0.8 + smoothstep(0.7, 1.0, n3) * 0.25;
	vec2 off = (NORMAL.xy * 0.6 + vec2(n - 0.5, n2 - 0.5)) * bend;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, 1.5).rgb;
	ALBEDO = mix(c * 0.35, c, clamp(fres + milky, 0.0, 1.0));
	ROUGHNESS = clamp(roughness * (0.6 + 0.8 * n2) + milky * 0.5, 0.0, 1.0);
	METALLIC = 0.0;
	SPECULAR = specular;
	// What is behind, seen through and tinted cold (less of it where it is milky or seen edge on).
	vec3 through = behind * mix(vec3(0.55, 0.8, 0.95), deep * 2.0, 0.35) * (1.0 - clamp(fres * 1.2 + milky, 0.0, 0.85));
	EMISSION = through + c * emission * (0.6 + 0.8 * fres + milky);
	ALPHA = 1.0;
}
