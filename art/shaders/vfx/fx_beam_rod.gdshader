// Ordan beam core (BeamFx, scripts/ordan/vfx/beam_fx.gd; bible 4.3 "a solid core", 1.1 Core): a rod with a SQUARE
// cross-section (a BoxMesh stretched along the beam, never a flat card seen edge-on), 0.08 m wide (the bible's core), cut
// on the effect-voxel grid along its length. Every cell of `vox` metres is one colour and one energy, re-rolled on the
// 15 Hz texture step and carried along the beam by the school's flow (the effect's own clock, so replays match: no TIME).
// Across each face the cells step from the white-hot centre line to the school's outer colour (only the core reaches
// white, bible 1.1). Gaps between dashes are discarded: crisp, opaque, never an additive smear (bible 1.2, 1.5).
// Energy: `energy` (the beam's own curve: a peak on the strike, lower while held; BeamFx sets it) through the soft knee
// knee x (1 - exp(-E / knee)) (bible 1.5), so the outer cells stay the school's colour and only the centre line whitens.
// matter = 1 (water): the rod is shaded matter (a dark jet that takes the scene's light, glossy), and its upper faces carry
// the emissive crest in dashes (bible 1.3: a dark school's bright accent).
// Colours are source_color uniforms (already linear in the shader).
// Local frame: the unit box; -Z runs from the wand (z = +0.5) to the far end (z = -0.5); +Y is up.
shader_type spatial;
render_mode cull_back;

uniform vec4 c_in : source_color = vec4(1.0);
uniform vec4 c_out : source_color = vec4(1.0);
uniform vec4 c_crest : source_color = vec4(1.0);
uniform float crest_e = 2.0;
uniform float crest_cover = 0.75;       // the share of upper-face cells that carry the crest (matter = 1)
uniform int matter = 0;
uniform float vox = 0.05;
uniform float dash = 1.0;               // the share of cells drawn
uniform int levels = 8;                 // quantised brightness steps (bible 1.2)
uniform float knee = 0.0;               // the soft knee's ceiling (0: off)
uniform float centre_k = 1.0;           // the centre line's share of the rod's energy before the knee
instance uniform float len_m = 1.0;
instance uniform float width_m = 0.1;
instance uniform float flow = 0.0;      // metres the pattern has travelled from the wand
instance uniform float tstep = 0.0;     // the 15 Hz texture step
instance uniform float energy = 2.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
instance uniform float jitter = 0.35;   // how far a cell's brightness wanders (0 = steady)

varying float along;
varying vec3 lpos;
varying vec3 lnorm;

void vertex() {
	along = (0.5 - VERTEX.z) * len_m;
	lpos = VERTEX;
	lnorm = NORMAL;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float soft(float e) {
	return knee > 0.0 ? knee * (1.0 - exp(-e / knee)) : e;
}

void fragment() {
	float cell = floor((along - flow) / vox);
	float r_static = h21(vec2(cell, 7.0));
	if (r_static > dash) {
		discard;
	}
	// across the face: 0 on its centre line, 1 at the rod's edge, stepped in cells of vox / 2
	float acr = abs(lnorm.x) > 0.5 ? abs(lpos.y) : abs(lpos.x);
	if (abs(lnorm.z) > 0.5) {
		acr = max(abs(lpos.x), abs(lpos.y));
	}
	float n_across = max(1.0, floor(width_m / (vox * 0.5) * 0.5 + 0.5));
	float a = floor(acr * 2.0 * n_across) / n_across;
	float r = h21(vec2(cell, tstep * 0.37 + 3.0));
	float lv = float(levels - 1);
	float wobble = floor((1.0 - jitter + jitter * r) * lv + 0.5) / lv;
	if (matter == 1) {
		vec3 body = mix(c_in.rgb, c_out.rgb, step(0.5, r));
		ALBEDO = body;
		ROUGHNESS = 0.2;
		SPECULAR = 0.7;
		bool upper = lnorm.y > 0.5 || (abs(lnorm.y) < 0.5 && lpos.y > 0.2);
		float crest_on = step(h21(vec2(cell, tstep * 0.37 + 11.0)), crest_cover);
		if (upper && crest_on > 0.5) {
			EMISSION = c_crest.rgb * soft(crest_e * wobble) * fade * fade;
		}
	} else {
		vec3 col = mix(c_in.rgb, c_out.rgb, clamp(a * 1.2, 0.0, 1.0));
		float e = energy * wobble * (a < 0.01 ? centre_k : 1.0);
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = col * soft(e) * fade * fade;
	}
}
