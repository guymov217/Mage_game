// Ordan effect voxels, matter (docs/style/spell_vfx_bible.md 1.3): shaded cubes lit by the scene and by the spell's own light
// (earth chunks and dust, droplets, ice facets, smoke, lifted stones). The world's voxel bevel: the top and left faces lit,
// the bottom and right in shade. An optional under-glow (telekinesis lifts stones on a violet line) lights the bottom face.
shader_type spatial;
render_mode cull_back;

uniform float roughness_v = 0.85;
uniform float bevel = 0.22;
uniform vec4 underglow : source_color = vec4(0.0);
uniform float underglow_energy = 0.0;
uniform float sheen = 0.0;               // wet matter: a little specular
varying float face;
varying float bottom;

void vertex() {
	face = 1.0 + bevel * clamp(dot(NORMAL, normalize(vec3(-0.6, 1.0, 0.2))), -1.0, 1.0);
	bottom = clamp(-NORMAL.y, 0.0, 1.0);
}

void fragment() {
	// COLOR.rgb is the base colour times the (unit) energy fade; the cube shrinks out rather than fading (crisp).
	ALBEDO = clamp(COLOR.rgb, vec3(0.0), vec3(1.0)) * face;
	ROUGHNESS = mix(roughness_v, 0.25, sheen);
	SPECULAR = mix(0.3, 0.7, sheen);
	EMISSION = underglow.rgb * underglow_energy * bottom * COLOR.a;
}
