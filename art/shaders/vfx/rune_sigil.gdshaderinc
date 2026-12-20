// Ordan rune sigil plate (scripts/ordan/vfx/rune_sigil.gd; docs/style/rune_sigils.md 2-4): the carved, layered seal of a
// waiting rune, one cached set of cell textures per school and size, everything that moves driven by uniforms (no texture is
// made or changed per frame). The cell grid is the effect voxel S (2.5 cm): every texel is one cell (stepped edges, bible 1.2).
//   t_alb   the baked stone: groove, moon-lit lip, shaded walls, scorch, the school's residue on the floor (rgba over the floor)
//   t_emi   the inlay at its energy rank (rgb), a = the layer code x 32 (1 band, 2 script, 3 geometry, 4 focal, 5 spine, 6 channel)
//   t_dat   r = carve order (0..1, inside out), g = chase coordinate (1 = none), b = cut depth in steps x 32, a = r / R
//   t_far   the far LOD (4.1): the inlay pre-filtered to `down` cells a texel, widened, the script merged to one band line
//   t_salb, t_semi   the scar (3.5): dead cuts wearing the school's residue, and what of it still glows
// Depth (2.1, critic fix 2): steep parallax over the stepped height map, full within par_near, flat by par_far (from the foe's
// camera a 1-step cut is under a pixel past 4 m); the wall it hits is lit or shaded by the moon's side, the inlay lives at the
// bottom of the cut and only spills on the walls.

uniform sampler2D t_alb : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_emi : source_color, filter_nearest, repeat_disable;
uniform sampler2D t_dat : filter_nearest, repeat_disable;
uniform sampler2D t_far : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_salb : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_semi : source_color, filter_nearest, repeat_disable;

uniform float extent_m = 2.0;       // the plate's side (m)
uniform float cell_m = 0.025;
uniform float carve_u = 10.0;       // carve progress in carve-order units (> 1: carved, still cooling)
uniform float hot_w = 0.33;         // how long (carve units) a fresh cut stays white-hot
uniform float settle = 1.0;         // the floor's marks (scorch, soot, residue) come in with the settle
uniform float energy = 1.0;         // the inlay's emission (breath, range, charge, dim)
uniform float hot_e = 2.0;
uniform float warn_u = -1.0;        // the warning beat 0..1 (layers light centre-out), < 0 none
uniform float trig_e = 3.0;
uniform float drain = 0.0;          // after the peak, 0..1
uniform float chase_phase = 0.0;
uniform float chase_w = 0.2;
uniform float chase_gain = 0.5;
uniform float chase_dim = 1.0;
uniform float air_fill = 0.0;       // air: its pale cuts read by value, a dim fill, never a glow
uniform vec3 core_col : source_color = vec3(1.0);
uniform float near_m = 8.0;
uniform float far_m = 14.0;
uniform float far_floor = 0.4;
uniform float par_near = 4.0;
uniform float par_far = 8.0;
uniform float wall_lit = 0.6;
uniform float wall_shade = 0.22;
uniform float spill = 0.18;
uniform vec2 moon_xz = vec2(-0.95, 0.32);
uniform float scar = 0.0;           // 1: the scar textures
uniform float scar_glow = 0.0;
uniform float dry = 0.0;            // water's scar dries from the rim inward, ice's rime melts (0..1)
uniform float fade = 1.0;
uniform float mode = 0.0;           // 0 the plate, 1 the lifting script ring (crescendo), 2 the caster's ghost (band + geometry)
uniform vec4 holes[4];              // the floor broken under it (xz local m, r m): those cells are gone (critic fix 3)

varying vec3 v_cam;

void vertex() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_cam = cam - VERTEX;
}

float code_of(vec4 e) {
	return floor(e.a * 255.0 / 32.0 + 0.5);
}

float depth_at(vec2 uv) {
	vec4 d = textureLod(t_dat, uv, 0.0);
	if (d.r > carve_u + 0.002) {
		return 0.0;
	}
	return floor(d.b * 255.0 / 32.0 + 0.5) * cell_m;
}

void fragment() {
	vec2 uv = UV;
	vec2 lp = (uv - vec2(0.5)) * extent_m;
	for (int k = 0; k < 4; k++) {
		if (holes[k].z > 0.0 && distance(lp, holes[k].xy) < holes[k].z) {
			discard;
		}
	}
	float dist = length(v_cam);
	float farmix = smoothstep(near_m, far_m, dist);
	float pk = (1.0 - smoothstep(par_near, par_far, dist)) * (1.0 - scar * 0.5);
	bool wall = false;
	float wall_l = 1.0;
	if (pk > 0.02 && mode < 0.5) {
		vec3 lv = normalize(v_cam);
		const int NST = 8;
		float hm = 3.0 * cell_m * pk;
		float dh = hm / float(NST);
		vec2 st = -(lv.xz / max(lv.y, 0.18)) * dh / extent_m;
		float ray = 0.0;
		if (depth_at(uv) * pk > 0.0) {
			for (int s = 0; s < NST; s++) {
				if (ray >= depth_at(uv) * pk - 0.0001) {
					break;
				}
				uv += st;
				ray += dh;
			}
			if (depth_at(uv) * pk < ray - dh * 0.5) {
				wall = true;
				vec2 nrm = length(st) > 0.0 ? normalize(-st) : vec2(0.0, 1.0);
				wall_l = dot(nrm, normalize(moon_xz)) > 0.0 ? wall_lit : wall_shade;
			}
		}
	}
	vec4 dat = textureLod(t_dat, uv, 0.0);
	vec4 emi = textureLod(t_emi, uv, 0.0);
	float code = code_of(emi);
	bool cut = floor(dat.b * 255.0 / 32.0 + 0.5) > 0.0;
	bool carved = dat.r <= carve_u + 0.002;
	vec4 alb = scar > 0.5 ? texture(t_salb, uv) : texture(t_alb, uv);
	if (cut && !carved) {
		alb.a = 0.0;
	} else if (!cut) {
		alb.a *= settle;
	}
	if (scar > 0.5 && code > 5.5 && dat.a > 1.0 - dry) {
		alb.a *= 0.25;       // (dried from the rim inward)
	}
	vec3 col = emi.rgb;
	float e = energy;
	float cm = 1.0;
	if (scar < 0.5 && dat.g < 0.996 && cut) {
		float x = fract(dat.g - chase_phase);
		cm = x < chase_w ? 1.0 + chase_gain : chase_dim;
	}
	if (scar > 0.5) {
		col = texture(t_semi, uv).rgb;
		e = scar_glow;
	} else {
		if (!carved || code < 0.5) {
			col = vec3(0.0);
		}
		if (code > 0.5) {
			e *= cm;
		}
		float age = carve_u - dat.r;
		if (carved && code > 0.5 && age < hot_w) {
			float hk = 1.0 - max(age, 0.0) / hot_w;
			col = mix(col, core_col, hk);
			e = mix(e, hot_e, hk);
		}
		if (warn_u >= 0.0 && code > 0.5) {
			float thr = code > 3.5 && code < 5.5 ? 0.0 : (code > 2.5 ? 0.333 : 0.666);
			if (warn_u >= thr) {
				col = mix(col, core_col, 0.85);
				e = trig_e;
			}
		}
		e *= 1.0 - drain;
	}
	if (mode > 0.5) {
		bool keep = mode < 1.5 ? (code > 0.5 && code < 2.5) : (code > 0.5 && code < 3.5);
		if (!keep) {
			discard;
		}
		ALBEDO = vec3(0.0);
		EMISSION = col * e;
		ALPHA = fade;
	} else {
		vec3 far_c = texture(t_far, UV).rgb * max(energy, far_floor) * (1.0 - drain);
		vec3 near_c = col * e * (wall ? spill : 1.0);
		vec3 em = mix(near_c, scar > 0.5 ? near_c : far_c, farmix);
		ALBEDO = alb.rgb * (wall ? wall_l : 1.0);
		em += alb.rgb * air_fill * alb.a * (cut ? cm : 0.6) * (1.0 - drain) * settle;
		float a = alb.a;
		float lum = max(em.r, max(em.g, em.b));
		if (a < 0.004 && lum < 0.004) {
			discard;
		}
		ALPHA = clamp(max(a, min(lum * 4.0, 1.0)), 0.0, 1.0) * fade;
		EMISSION = em;
		ROUGHNESS = 0.92;
		SPECULAR = 0.25;
	}
}
