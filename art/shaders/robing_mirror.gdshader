shader_type spatial;

// The same specular room response as the one-shot RobingProbe. Keep
// local highlights, fog and tonemapping in the regular lighting pass.
uniform samplerCube room : filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color;
uniform float glass_roughness;

void fragment() {
	vec3 direction = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	// Filter a cone proportional to the glass roughness on each face.
	float footprint = float(textureSize(room, 0).x) * glass_roughness;
	vec3 light = textureLod(room, direction, log2(max(1.0, footprint))).rgb;
	// Match the native atlas white balance in front and angled room shots.
	RADIANCE = vec4(light * vec3(1.10, 1.40, 0.76), 1.0);
	ALBEDO = tint;
	METALLIC = 1.0;
	ROUGHNESS = glass_roughness;
}
