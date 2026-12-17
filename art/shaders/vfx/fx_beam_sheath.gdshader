// Ordan beam sheath (BeamFx, scripts/ordan/vfx/beam_fx.gd; bible 4.3): the school's continuous texture around the core, on a
// strip that turns to face the eye about the beam's axis (so it is never a flat card seen edge-on), cut on the
// effect-voxel grid: every cell is drawn opaque or discarded, so its edges stair-step and nothing is a soft additive smear
// (bible 1.2, 1.5). The pattern runs along the beam at the school's flow, on the effect's own clock (no TIME): replays match.
// UV.x = metres from the wand; UV.y = 0..1 across.
// Patterns: 0 fire tongues (bright inside, red edges, flicker), 1 water's white sheath (broken crest lines on both edges and
// spray specks), 2 earth grit (sparse dark cells, rare seam sparks), 3 air twin strands (a corkscrew seen from the side,
// dashed), 4 ice hard edge lines and star glints (still), 5 telekinesis braid (two strands crossing, bright where they meet).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform int pattern = 0;
uniform vec4 c_a : source_color = vec4(1.0);
uniform vec4 c_b : source_color = vec4(1.0);
uniform vec4 c_c : source_color = vec4(1.0);
uniform float vox = 0.025;
uniform float cover = 1.0;
uniform float turns_m = 1.6;
instance uniform float width_m = 0.3;
instance uniform float flow = 0.0;
instance uniform float tstep = 0.0;
instance uniform float energy = 1.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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
		on = step(r, cover * (1.0 - mid * 0.85));
		col = mid < 0.35 ? c_c.rgb : (mid < 0.7 ? c_a.rgb : c_b.rgb);
		e = energy * (mid < 0.35 ? 1.2 : (mid < 0.7 ? 1.0 : 0.7));
	} else if (pattern == 1) {
		float edge = step(0.72, mid);
		float dashv = step(fract(along / 0.3 + rs * 0.2), cover);
		on = edge * dashv;
		col = vc > 0.5 ? c_a.rgb : c_b.rgb;
		if (edge < 0.5 && rs > 0.965 && mid > 0.35) {
			on = 1.0;
			col = c_b.rgb;
			e = energy * 0.7;
		}
	} else if (pattern == 2) {
		on = step(r, cover * (1.0 - mid * 0.6));
		col = rs < 0.5 ? c_a.rgb : c_b.rgb;
		e = energy;
		if (rs > 0.985) {
			col = c_c.rgb;
			e = 2.0;
			on = 1.0;
		}
	} else if (pattern == 3) {
		float ph = 6.2831853 * (along * turns_m);
		float s1 = 0.5 + 0.42 * sin(ph);
		float s2 = 0.5 + 0.42 * sin(ph + 3.14159);
		float on1 = step(abs(vc - s1), 0.6 / n_across);
		float on2 = step(abs(vc - s2), 0.6 / n_across);
		float dashv = step(fract(along / 0.22), 0.6);
		on = max(on1, on2) * dashv * cover;
		col = on1 > 0.5 ? c_a.rgb : c_b.rgb;
		// (the strand in front is brighter than the one behind: it reads as a corkscrew, not a zig-zag)
		e = energy * (on1 > 0.5 ? (cos(ph) > 0.0 ? 1.0 : 0.55) : (cos(ph) < 0.0 ? 1.0 : 0.55));
	} else if (pattern == 4) {
		// (ice: two frost edges broken into facet-long pieces, crisp and still between flow steps; a rare glint inside)
		float line = step(0.78, mid) * step(mid, 0.93) * step(0.38, h21(vec2(ia, vc > 0.5 ? 3.0 : 5.0)));
		float glint = step(0.985, rs) * step(mid, 0.6);
		on = max(line, glint);
		col = glint > 0.5 ? c_c.rgb : c_a.rgb;
		e = glint > 0.5 ? energy * 3.0 : energy;
	} else {
		float ph = 6.2831853 * (along * 0.9);
		float s1 = 0.5 + 0.34 * sin(ph);
		float s2 = 0.5 - 0.34 * sin(ph);
		float on1 = step(abs(vc - s1), 0.7 / n_across);
		float on2 = step(abs(vc - s2), 0.7 / n_across);
		on = max(on1, on2) * cover;
		col = (abs(s1 - s2) < 0.12) ? c_c.rgb : (on1 > 0.5 ? c_a.rgb : c_b.rgb);
		e = energy * ((abs(s1 - s2) < 0.12) ? 1.8 : 1.0);
	}
	if (on < 0.5) {
		discard;
	}
	ALBEDO = col * max(e, 0.0) * fade * fade;
}
