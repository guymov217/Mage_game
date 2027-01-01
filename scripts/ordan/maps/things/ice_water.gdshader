shader_type spatial;
// Open water in a hole of the lake: black, with the sky in it, and rings running out while it is still being stirred.
uniform float open_s = 100.0;         // since the hole is there
uniform vec3 glow : source_color = vec3(0.35, 0.85, 1.0);
uniform float glow_power = 0.0;
varying vec3 world;
varying vec2 own;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = VERTEX.xz;
}

void fragment() {
	vec2 p = floor(world.xz * 40.0) / 40.0;
	float far = length(floor(own * 40.0) / 40.0);
	float stir = exp(-open_s * 0.55);
	float ring = sin(far * 34.0 - open_s * 15.0) * stir;
	float calm = sin(p.x * 13.0 + TIME * 1.3 + sin(p.y * 9.0 + TIME)) * cos(p.y * 21.0 - TIME * 0.9);
	float foam = smoothstep(0.55, 0.95, ring + 0.25 * calm) * stir;
	ALBEDO = vec3(0.004, 0.018, 0.034) + vec3(0.40, 0.66, 0.76) * foam;
	EMISSION = vec3(0.004, 0.030, 0.042) * (1.0 + 0.5 * calm) + glow * glow_power * exp(-far * 2.2) * (0.35 + 0.5 * foam);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ring * 0.16 + calm * 0.03, 0.0, calm * 0.05 - ring * 0.10, 0.0)).xyz);
	ROUGHNESS = 0.06 + 0.3 * foam;
	SPECULAR = 0.7;
}
