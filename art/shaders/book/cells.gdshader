shader_type spatial;
// The spellbook's cells (scripts/ordan/book/book_cells.gd), shaded as the world's voxels are (shaders/voxel.gdshader): flat matte
// colour, a little different from cell to cell, darker in the corners where blocks meet. own: how much of the light is the book's
// own; a court at night is dark and the signs must be read.
render_mode specular_disabled;
uniform float own = 0.0;
uniform float bright = 1.0;
uniform vec4 lamp = vec4(0.0);     // the light of the spell in this leaf's niche: where, in cells, and how strong
uniform vec3 lamp_colour = vec3(0.0);
uniform float calm = 0.0;        // 0 .. 1: pale cells are held back, so that paper does not outshine the spells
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
	vec3 mid = floor(local_pos - local_nrm * 0.5 + 0.0001) + 0.5;
	float n = hash(mid - 0.5);
	bool flame = COLOR.a > 0.95;          // (a cell that gives light itself)
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (flame ? 1.0 : 1.0 + COLOR.a * (n - 0.5) * 4.0);
	if (!flame) { c *= mix(0.50, 1.0, UV.x); }
	c *= 1.0 - calm * smoothstep(0.30, 0.62, dot(c, vec3(0.3, 0.59, 0.11)));
	float face = mix(0.62, 1.0, clamp(local_nrm.z * 0.8 + local_nrm.y * 0.35 - local_nrm.x * 0.15 + 0.2, 0.0, 1.0));
	vec3 to = lamp.xyz - mid;
	float far = length(to);
	vec3 spell = lamp_colour * lamp.w * (0.75 + 0.5 * n) * (0.25 + 0.75 * clamp(dot(to / max(far, 0.01), local_nrm), 0.0, 1.0)) * exp(-far / 11.0);
	ALBEDO = flame ? vec3(0.0) : c * (1.0 - own * 0.75);
	EMISSION = flame ? c * 1.5 : c * own * bright * face + (c + 0.06) * spell;
	ROUGHNESS = 0.95;
}
