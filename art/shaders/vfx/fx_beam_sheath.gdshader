// Ordan beam sheath (BeamFx, scripts/ordan/vfx/beam_fx.gd; bible 4.3): the school's continuous texture round the core, on a
// strip that turns to face the eye about the beam's axis (so it is never a flat card seen edge-on), or, for air, on two
// thin helical ribbons (mode "helix": UV.y < 0.5 is the first strand, >= 0.5 the second). It is cut on the effect-voxel
// grid: every cell is drawn opaque or discarded, so its edges stair-step and nothing is a soft additive smear (bible 1.2,
// 1.5). The pattern runs along the beam at the school's flow, on the effect's own clock (no TIME): replays match.
// UV.x = metres from the wand; UV.y = 0..1 across. Energies go through the soft knee knee x (1 - exp(-E / knee)) (1.5).
// Every pattern's numbers come from data/vfx_beam.json (the school's sheath.pk, four values per pattern, named there):
//   0 fire tongues: pk = (falloff across, inner band, mid band, outer energy share); inner and mid in the body colour
//   1 water body: pk = (fill across, crest band from the top, crest cover, crest energy): a shaded-dark blue mass in two
//     tones (c_c body, c_b deep) at `energy`, its crest a broken strip of c_a on its UPPER edge only (up_side)
//   2 earth grit: pk = (falloff across, spark share, spark energy, -): sparse dark cells, rare seam sparks in c_c
//   4 ice: pk = (facet length m, edge band from the rim, cut width in cells, glint share): dark edge lines on both rims and
//     a dark cut line across every facet length, rare glints in c_c
//   6 air ribbon: pk = (dash period m, dash share, back strand energy share, -): the two strands dashed
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform int pattern = 0;
uniform vec4 c_a : source_color = vec4(1.0);
uniform vec4 c_b : source_color = vec4(1.0);
uniform vec4 c_c : source_color = vec4(1.0);
uniform float vox = 0.025;
uniform float cover = 1.0;
uniform vec4 pk = vec4(0.0);
uniform float knee = 0.0;
uniform float glint_e = 3.0;            // pattern 4: a glint's energy
uniform float edge_cover = 0.7;         // pattern 4: the share of facet lengths whose rim line is drawn
instance uniform float width_m = 0.3;
instance uniform float flow = 0.0;
instance uniform float tstep = 0.0;
instance uniform float energy = 1.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
instance uniform float up_side = 1.0;    // +1: the UV.y = 1 edge is the upper one; -1: the UV.y = 0 edge is

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float soft(float e) {
	return knee > 0.0 ? knee * (1.0 - exp(-e / knee)) : e;
}

void fragment() {
	float dist = UV.x;
	float along = dist - flow;
	float ia = floor(along / vox);
	float n_across = max(1.0, floor(width_m / vox + 0.5));
	float ib = floor(clamp(UV.y, 0.0, 0.999) * n_across);
	float vc = (ib + 0.5) / n_across;
	float mid = abs(vc - 0.5) * 2.0;
	float r = h21(vec2(ia, ib) + tstep * 0.173);
	float rs = h21(vec2(ia, ib));
	float on = 0.0;
	vec3 col = c_a.rgb;
	float e = energy;
	if (pattern == 0) {
		on = step(r, cover * (1.0 - mid * pk.x));
		col = mid < pk.z ? c_a.rgb : c_b.rgb;
		e = energy * (mid < pk.y ? 1.0 : pk.w);
	} else if (pattern == 1) {
		float vu = up_side > 0.0 ? vc : 1.0 - vc;          // 0 at the lower edge, 1 at the upper
		float body = step(mid, pk.x) * step(r, cover);
		on = body;
		col = rs < 0.5 ? c_c.rgb : c_b.rgb;
		if (vu < 0.5) {
			col = c_b.rgb;                                    // the underside in the deep tone (bible 1.2 bevel)
		}
		float crest = step(1.0 - pk.y, vu) * step(h21(vec2(ia, 17.0) + tstep * 0.173), pk.z);
		if (crest > 0.5) {
			on = 1.0;
			col = c_a.rgb;
			e = pk.w;
		}
	} else if (pattern == 2) {
		on = step(r, cover * (1.0 - mid * pk.x));
		col = rs < 0.5 ? c_a.rgb : c_b.rgb;
		if (rs > 1.0 - pk.y) {
			col = c_c.rgb;
			e = pk.z;
			on = 1.0;
		}
	} else if (pattern == 4) {
		float seg = floor(along / pk.x);
		float in_seg = along - seg * pk.x;
		float cut = step(in_seg, vox * pk.z) * step(mid, 1.0 - pk.y);
		float edge = step(1.0 - pk.y, mid) * step(h21(vec2(seg, vc > 0.5 ? 3.0 : 5.0)), edge_cover);
		float glint = step(1.0 - pk.w, rs) * step(mid, 0.5);
		on = max(max(edge, cut), glint);
		col = glint > 0.5 ? c_c.rgb : c_a.rgb;
		e = glint > 0.5 ? glint_e : energy;
	} else if (pattern == 6) {
		bool first = UV.y < 0.5;
		on = step(fract((along + (first ? 0.0 : pk.x * 0.5)) / pk.x), pk.y);
		col = first ? c_a.rgb : c_b.rgb;
		e = energy * (first ? 1.0 : pk.z);
	}
	if (on < 0.5) {
		discard;
	}
	ALBEDO = col * soft(max(e, 0.0)) * fade * fade;
}
