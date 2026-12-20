// Ordan trails and beams (FxRibbon, scripts/ordan/vfx/fx_ribbon.gd): "the trail speaks" (DESIGN "השובל מדבר", bible 2.2).
// A camera-facing ribbon, tapered from the head to the tail, cut on the effect-voxel grid: every cell is either drawn
// (opaque, emissive) or discarded, so the edges stair-step like the world's voxels and nothing is a soft additive smear.
// UV.x: 0 at the head, 1 at the tail; UV.y: across. UV2 = (local width m, distance from the head m).
// Patterns: 0 fire tongues, 1 water crest, 2 earth grit, 3 air twin strands, 4 ice glint line, 5 telekinesis braid, 6 blades.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform int pattern = 0;
uniform vec4 c_core : source_color = vec4(1.0);
uniform vec4 c_body : source_color = vec4(1.0);
uniform vec4 c_edge : source_color = vec4(1.0);
uniform vec4 c_accent : source_color = vec4(1.0);
instance uniform float energy = 1.5;
instance uniform float fade = 1.0;
uniform float vox = 0.025;
uniform float scroll = 0.0;              // m per s the pattern runs along the ribbon
uniform float step_hz = 15.0;
instance uniform float seed = 0.0;
instance uniform float beam = 0.0;                // 1: a beam (full along its length; no tail fade)

varying vec2 meta;

void vertex() {
	meta = UV2;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float w = max(meta.x, vox);
	float dist = meta.y;
	float u = UV.x;
	float tq = floor(TIME * step_hz) / step_hz;
	float along = dist + scroll * tq;
	float ia = floor(along / vox);
	float n_across = max(1.0, floor(w / vox + 0.5));
	float ib = floor(clamp(UV.y, 0.0, 0.999) * n_across);
	float vc = (ib + 0.5) / n_across;          // the cell's centre across, 0..1
	float r = h21(vec2(ia, ib) + floor(tq * step_hz) * 0.173);
	float r_static = h21(vec2(ia, ib));
	float tail = beam > 0.5 ? 1.0 : (1.0 - u);
	float cover = 0.0;
	vec3 col = c_body.rgb;
	float e = energy;
	float mid = abs(vc - 0.5) * 2.0;           // 0 on the centre line, 1 at the edge
	if (pattern == 0) {
		// Fire: tongues flicker at 15 Hz; the head is the core, then the body, then red edges, then dark smoke.
		cover = step(r, tail * 1.15 - mid * 0.7);
		col = u < 0.12 ? c_core.rgb : (u < 0.55 ? (mid < 0.45 ? c_body.rgb : c_edge.rgb) : c_edge.rgb);
		if (u > 0.7) {
			col = c_accent.rgb;
			e = 0.0;
		}
	} else if (pattern == 1) {
		// Water: a dark heavy body with a white crest riding one edge; spray specks.
		float crest = step(0.78, vc);
		cover = step(r * 0.6, tail - mid * 0.35) * step(mid, 0.95);
		col = crest > 0.5 ? c_core.rgb : (vc < 0.3 ? c_edge.rgb : c_body.rgb);
		e = crest > 0.5 ? energy : energy * 0.18;
		if (r_static > 0.93 && u < 0.5) {
			col = c_accent.rgb;
			e = energy * 0.8;
			cover = 1.0;
		}
	} else if (pattern == 2) {
		// Earth: sparse grit and a dusty wake, never glowing; dark gaps every few cells.
		float gap = step(0.82, fract(along / 0.08));
		cover = step(r, 0.45 * tail) * (1.0 - gap);
		col = r_static < 0.5 ? c_body.rgb : c_accent.rgb;
		e = energy * 0.12;
	} else if (pattern == 3) {
		// Air: two thin strands winding round an empty centre (3 turns per s, 2.5 per m), broken into dashes.
		float ph = 6.2831853 * (dist * 2.5 - tq * 3.0);
		float s1 = 0.5 + 0.42 * sin(ph);
		float s2 = 0.5 + 0.42 * sin(ph + 3.14159);
		float on1 = step(abs(vc - s1), 0.6 / n_across);
		float on2 = step(abs(vc - s2), 0.6 / n_across);
		float dash = step(fract(along / 0.18), 0.62);
		cover = max(on1, on2) * dash * step(0.15, tail + 0.15);
		col = on1 > 0.5 ? c_body.rgb : c_edge.rgb;
		e = energy * (0.55 + 0.45 * tail);
	} else if (pattern == 4) {
		// Ice: a hard thin line; star glints every 15 cm flash and hang.
		float line = step(mid, 0.34);
		float glint = step(fract(dist / 0.15), vox / 0.15) * step(mid, 0.7);
		cover = max(line * step(0.05, tail), glint);
		col = glint > 0.5 ? c_core.rgb : (mid < 0.1 ? c_accent.rgb : c_edge.rgb);
		e = glint > 0.5 ? energy * 1.6 : energy * 0.8;
	} else if (pattern == 6) {
		// Blades. Each stroke sweeps across the wake once, leaving a gap before the next.
		// Use distance in cells so the teeth stay attached to the missile through hitstop.
		float tooth = mod(ia, 9.0);
		float offset = abs(ib - floor(min(tooth / 6.0, 1.0) * (n_across - 1.0)));
		cover = step(offset, 1.0) * step(tooth, 6.0);
		col = offset < 0.5 ? (tooth == 6.0 ? c_edge.rgb : c_core.rgb) : c_accent.rgb;
		e = energy * (offset < 0.5 ? 1.0 : 0.32);
	} else {
		// Telekinesis: two strands braiding at 2 Hz, violet, with the rim colour on the crossings.
		float ph = 6.2831853 * (dist * 1.6 - TIME * 2.0);
		float s1 = 0.5 + 0.3 * sin(ph);
		float s2 = 0.5 - 0.3 * sin(ph);
		float on1 = step(abs(vc - s1), 0.7 / n_across);
		float on2 = step(abs(vc - s2), 0.7 / n_across);
		cover = max(on1, on2) * step(0.1, tail + 0.1);
		col = (on1 > 0.5 && on2 > 0.5) ? c_core.rgb : c_body.rgb;
		e = energy * 0.9;
	}
	if (cover < 0.5) {
		discard;
	}
	float k = fade * fade * (beam > 0.5 ? 1.0 : tail * tail);
	ALBEDO = col * max(e, 0.0) * k + (e <= 0.0 ? col * 0.35 * fade : vec3(0.0));
}
