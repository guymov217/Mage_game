shader_type spatial;
// Blocks of ink on a leaf of the book in the hand: cells.gdshader with a light that runs along the line (UV.y).
render_mode specular_disabled, shadows_disabled;
uniform float own = 0.9;
uniform float head = -1.0;
uniform vec3 shine = vec3(1.0, 0.85, 0.5);
varying vec3 nrm;

void vertex() { nrm = NORMAL; }

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float face = nrm.z > 0.5 ? 1.0 : (nrm.y > 0.5 || nrm.x < -0.5 ? 0.62 : 0.34);
	float back = head - UV.y;
	float run = head >= 0.0 && back >= 0.0 ? exp(-back * 9.0) * smoothstep(1.18, 1.0, head) : 0.0;
	c = mix(c, pow(shine, vec3(2.2)) * 1.3, min(run, 0.92)) * face;
	ALBEDO = c * (1.0 - own * 0.75);
	EMISSION = c * own;
	ROUGHNESS = 0.95;
}
