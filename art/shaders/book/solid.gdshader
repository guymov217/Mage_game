shader_type spatial;
// Leather, brass and paper of the book in the hand, out of its one picture. COLOR.r: how much of the light is the page's own (the
// courtyard is dark and the signs must be read), COLOR.g: shade where sheets and boards meet.
render_mode specular_disabled, cull_back;
uniform sampler2D skin : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float bright = 1.0;

void fragment() {
	vec3 c = texture(skin, UV).rgb * pow(COLOR.g, 1.8);
	ALBEDO = c * (1.0 - COLOR.r * 0.86);
	EMISSION = c * COLOR.r * bright;
	ROUGHNESS = 0.9;
}
