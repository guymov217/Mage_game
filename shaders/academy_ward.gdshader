shader_type spatial;
// The academy ward (docs/tech/destruction.md section 9.3): the arena's bound, never the player's Ward. Three concept
// looks behind one switch (`style`), all on the same rules:
//   - unshaded, blended by alpha (never additive), colours of C* <= 25 (the academy's brass-parchment, a cool moon-grey for
//     what lies deep, a warm ivory only in the impact core): magic stays the only saturated thing on screen, and the
//     ward never blooms (albedo <= 1, under the glow threshold);
//   - invisible until a wizard comes within show_m of the plane (a soft disc under him, ragged at its rim), and where
//     something strikes it (a ripple from the contact spreading at ripple_mps for ripple_s: a ring that bends the
//     pattern as it passes, a brief bright core, a fading wake);
//   - depth: two or three layers behind the face, offset by the view (parallax: layer_uv = uv + view_t * depth), the
//     deeper ones dimmer, cooler and softer; a veil seen edge-on reads thicker (fresnel);
//   - cheap: the mask (4 wizards, 8 ripples) is computed first and a pixel with nothing to show is discarded before any
//     pattern work; no loops over many steps (the leaded veil's pane search is 2 x 9 cells).
// style 0 WOVEN LIGHT: a loose tapestry of slubbed warp and weft threads, over-under at the crossings, carved rune knots
//   on some crossings, three woven layers at different depths drifting slowly apart; a hit plucks the threads.
// style 1 LEADED VEIL: large irregular panes of faint old glass (streaks, seeds) held in stepped leading whose edges
//   catch the light; in each pane a slowly turning engraved sigil seen through the glass (refracted by the pane's own
//   tilt) and its ghost deeper in; a hit runs cracks of light along the leading.
// style 2 AURORA SCRIPT: a vertical curtain of soft folds and fine rays, an original blocky script rising in columns at
//   two depths, motes climbing; a hit makes the script flare and scatter outward with the ring.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform int style = 0;
uniform vec3 ward_color : source_color = vec3(0.67, 0.62, 0.54);   // the academy's brass-parchment (ward.color_rgb)
uniform vec3 deep_color : source_color = vec3(0.46, 0.46, 0.50);   // what lies deep in the veil (ward.deep_rgb)
uniform vec3 flare_color : source_color = vec3(1.0, 0.97, 0.88);   // the impact core only (ward.flare_rgb)
uniform vec3 plane_n = vec3(0.0, 0.0, 1.0);     // the plane's normal (world)
uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);      // the pattern's axes on the plane (world); v is "up" on the walls
uniform vec3 axis_v = vec3(0.0, 1.0, 0.0);
uniform vec4 wizards[4];                        // xyz, w = 1 when there
uniform vec4 ripples[8];                        // xyz the contact, w its age (s); < 0 none
uniform float ripple_power[8];
uniform float show_m = 3.0;
uniform float near_alpha = 0.35;
uniform float ripple_mps = 6.0;
uniform float ripple_s = 0.6;
uniform float ripple_alpha = 0.6;
uniform float depth_m = 0.32;                   // the deepest layer behind the face (ward.depth_m)
uniform float drift_mps = 0.03;                 // how fast the layers drift (ward.drift_mps)
uniform float weave_m = 0.2;                    // the woven light's thread spacing (ward.weave_m)
uniform float pane_m = 1.0;                     // the leaded veil's pane size (ward.pane_m)
uniform float glyph_m = 0.1;                    // the aurora script's glyph width (ward.glyph_m)

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ------------------------------------------------------------------------------------------------ noise

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 h22(vec2 p) {
	float a = h21(p);
	return vec2(a, h21(p + a * 17.13 + 3.7));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A line of half-width hw at distance d, antialiased over px; thinner than a pixel it fades instead of aliasing.
float aa_line(float d, float hw, float px) {
	return clamp((hw - d) / px + 0.5, 0.0, 1.0) * min(1.0, 2.0 * hw / px + 0.15);
}

// Snap to the voxel grid (vox m) when it is larger than a pixel, so close up the craft reads stepped and far away it
// does not shimmer.
vec2 snap(vec2 p, float vox, float px) {
	vec2 q = (floor(p / vox) + 0.5) * vox;
	return mix(q, p, smoothstep(vox * 0.35, vox * 0.9, px));
}

mat2 rot(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

// ------------------------------------------------------------------------------------------------ 0: woven light

// A rune knot carved at a crossing: four small shapes, picked by k (0..1); q in metres from the crossing.
float knot(vec2 q, float k, float r, float px) {
	float w = 0.007;
	float d;
	if (k < 0.25) {
		d = abs(abs(q.x) + abs(q.y) - r);                                       // a diamond
		d = min(d, length(q) - w * 0.6);
	} else if (k < 0.5) {
		d = abs(max(abs(q.x), abs(q.y)) - r * 0.75);                            // a square ring, a cross through it
		d = min(d, max(min(abs(q.x), abs(q.y)), max(abs(q.x), abs(q.y)) - r * 1.1));
	} else if (k < 0.75) {
		d = abs(length(q) - r * 0.85);                                          // a ring, two ticks
		d = min(d, max(abs(q.x), abs(abs(q.y) - r * 1.15) - r * 0.25));
	} else {
		vec2 a = abs(q);                                                        // a cross of two loops
		d = min(abs(length(vec2(a.x - r * 0.45, a.y)) - r * 0.45), max(abs(a.x - a.y), length(q) - r));
	}
	return aa_line(d, w, px);
}

// One woven layer at p (metres): x = thread coverage (0..1), y = how much of it is a knot (0..1).
vec2 weave(vec2 p, float sp, float seed, float px, float t, float pluck) {
	vec2 c = p / sp;
	vec2 id = floor(c);
	vec2 f = fract(c) - 0.5;
	float pxc = px / sp;
	// Hand-woven: each thread wanders along its length and has its own thickness and slub.
	float hx = h21(vec2(id.x, seed));
	float hy = h21(vec2(seed + 9.1, id.y));
	float wx = (vn(vec2(id.x * 3.7 + seed, c.y * 0.21)) - 0.5) * 0.4 + (vn(vec2(id.x * 1.3, c.y * 0.9 + seed)) - 0.5) * 0.12 + (hx - 0.5) * 0.25;
	float wy = (vn(vec2(c.x * 0.21, id.y * 5.3 + seed * 1.7)) - 0.5) * 0.4 + (vn(vec2(c.x * 0.9 + seed, id.y * 1.9)) - 0.5) * 0.12 + (hy - 0.5) * 0.25;
	float dx = abs(f.x - wx);
	float dy = abs(f.y - wy);
	// A thread of light: a fine bright core in a soft halo; some threads fray away along their length (a loose weave).
	float fx = smoothstep(0.25, 0.45, vn(vec2(id.x * 7.0 + seed, c.y * 0.17)));
	float fy = smoothstep(0.25, 0.45, vn(vec2(c.x * 0.17, id.y * 9.0 + seed)));
	float lw = (aa_line(dx, mix(0.022, 0.05, hx), pxc) + 0.3 * (1.0 - smoothstep(0.0, 0.17, dx))) * step(0.13, hx) * fx;
	float lh = (aa_line(dy, mix(0.02, 0.045, hy), pxc) + 0.3 * (1.0 - smoothstep(0.0, 0.17, dy))) * step(0.13, hy) * fy;
	// Slub and shimmer: brightness bunches along each thread and drifts slowly.
	float sx = 0.45 + 0.55 * vn(vec2(id.x * 11.0 + seed, c.y * 1.6 - t * (0.35 + hx)));
	float sy = 0.45 + 0.55 * vn(vec2(c.x * 1.6 + t * (0.35 + hy), id.y * 13.0 + seed));
	// Over and under: at crossing (i, j) the warp lies on top when i + j is even; the thread beneath dips (dims).
	float top = mod(id.x + id.y, 2.0);
	float dipx = mix(1.0, 0.3 + 0.7 * smoothstep(0.05, 0.3, dy), top);
	float dipy = mix(0.3 + 0.7 * smoothstep(0.05, 0.3, dx), 1.0, top);
	float cov = max(lw * sx * dipx, lh * sy * dipy);
	cov *= 1.0 + 1.6 * pluck;
	// A carved rune knot on about one crossing in five, pulsing slowly.
	float hk = h21(id + seed * 3.1);
	float kn = 0.0;
	if (hk < 0.14) {
		vec2 q = snap((f - vec2(wx, wy)) * sp, 0.0125, px);
		float pulse = 0.75 + 0.25 * sin(t * 1.3 + hk * 31.0);
		kn = max(knot(q, fract(hk * 7.0), sp * 0.28, px), 0.35 * (1.0 - smoothstep(0.0, sp * 0.4, length(q)))) * pulse * fx * fy;
	}
	return vec2(max(cov, kn), kn);
}

vec4 woven(vec2 uv, vec2 vt, float px, float t, float pluck, float glow) {
	// Three layers at three depths, drifting apart; the deeper ones coarser, softer, cooler, dimmer.
	vec2 p0 = uv + vec2(t * drift_mps, 0.0);
	vec2 p1 = rot(0.13) * (uv + vt * depth_m * 0.45) + vec2(-t * drift_mps * 0.7, 3.1);
	vec2 p2 = rot(-0.09) * (uv + vt * depth_m) + vec2(t * drift_mps * 0.45, 7.7);
	vec2 l0 = weave(p0, weave_m, 0.0, px, t, pluck);
	vec2 l1 = weave(p1, weave_m * 1.41, 17.0, px * 1.8, t * 0.8, pluck * 0.6);
	vec2 l2 = weave(p2, weave_m * 2.2, 41.0, px * 3.5 + 0.004, t * 0.6, pluck * 0.3);
	vec3 knot_c = mix(ward_color, flare_color, 0.45);
	vec3 c0 = mix(ward_color, knot_c, l0.y);
	vec3 c1 = mix(mix(ward_color, deep_color, 0.5), knot_c, l1.y * 0.5);
	vec3 c2 = deep_color;
	float a0 = l0.x;
	float a1 = l1.x * 0.6;
	float a2 = l2.x * 0.42;
	// The veil's body: a faint fibrous haze between the threads, densest at the heart of the shimmer.
	float haze = (0.05 + 0.07 * vn(uv * vec2(3.0, 11.0) + vec2(0.0, t * 0.2))) * glow;
	vec3 col = c0 * a0 + (1.0 - a0) * (c1 * a1 + (1.0 - a1) * (c2 * a2 + (1.0 - a2) * deep_color * haze));
	float a = a0 + (1.0 - a0) * (a1 + (1.0 - a1) * (a2 + (1.0 - a2) * haze));
	return vec4(col / max(a, 1e-4), a);
}

// ------------------------------------------------------------------------------------------------ 1: leaded veil

// The panes (irregular, taller than wide): x = distance to the leading (m), yz = the pane's id, w = unused;
// centre (m) out through cen.
vec4 panes(vec2 p, out vec2 cen) {
	vec2 sc = vec2(pane_m, pane_m * 1.35);
	vec2 x = p / sc;
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = 0.25 + 0.5 * h22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = 0.25 + 0.5 * h22(n + g);
			vec2 r = g + o - f;
			vec2 dd = r - mr;
			if (dot(dd, dd) > 1e-6) {
				md = min(md, dot(0.5 * (mr + r), normalize(dd)));
			}
		}
	}
	// The diagram is searched where it is regular (cells of 1 x 1) and stretched onto the wall afterwards.
	cen = p + mr * sc;
	return vec4(md * (sc.x + sc.y) * 0.5, n + mg, 0.0);
}

// An engraved sigil of radius r at q (m): rings, n spokes, a small inner polygon, dots between the spokes.
float sigil_d(vec2 q, float r, float h) {
	float l = length(q);
	float a = atan(q.y, q.x);
	float n = 3.0 + floor(h * 4.0);
	float sec = 6.2831853 / n;
	float as = mod(a + sec * 0.5, sec) - sec * 0.5;
	float d = abs(l - r);
	d = min(d, abs(l - r * 0.62));
	d = min(d, max(abs(sin(as)) * l, max(r * 0.62 - l, l - r)));                // spokes between the rings
	vec2 pq = vec2(cos(as), abs(sin(as))) * l;                                   // the inner polygon (n sides)
	d = min(d, abs(pq.x - r * 0.3 * cos(sec * 0.5)));
	float ad = mod(a, sec) - sec * 0.5;
	d = min(d, length(vec2(cos(ad), sin(ad)) * l - vec2(r * 0.81, 0.0)) - r * 0.035);   // dots between the spokes
	if (h > 0.5) {
		d = min(d, abs(l - r * 1.12));                                          // some carry an outer hairline
	}
	return d;
}

vec4 leaded(vec2 uv, vec2 vt, float px, float t, float crack, float glow, vec3 V) {
	// The leading is hand-bent: the diagram is warped a little, so no came runs quite straight.
	vec2 sq = uv + (vec2(vn(uv * 1.7), vn(uv * 1.7 + 5.3)) - 0.5) * 0.16;
	vec2 cen;
	vec4 pn = panes(sq, cen);
	float e = pn.x;
	vec2 id = pn.yz;
	float hp = h21(id * 1.37 + 5.0);
	vec2 tilt = (h22(id + 2.0) - 0.5) * 0.5;                                   // each pane's glass leans its own way
	// The glass: faint, each pane its own tint and density; old glass streaks and seeds.
	vec2 sp = rot(hp * 6.28) * (uv - cen);
	float streak = vn(sp * vec2(2.5, 21.0) + hp * 40.0);
	float seeds = step(0.965, h21(floor(uv / 0.03) + id)) * 0.6;
	float ga = (0.03 + 0.03 * hp) * (0.4 + 1.2 * streak * streak) * glow;
	vec3 gc = mix(ward_color, deep_color, 0.2 + 0.6 * h21(id + 9.0));
	// Inside the glass (refracted by the pane's lean): the engraved sigil, turning slowly, and its ghost deeper in.
	float r = pane_m * mix(0.24, 0.31, hp);
	float has = step(0.3, fract(hp * 3.7));                                     // not every pane holds a sigil
	float spin = t * mix(0.05, 0.11, h21(id + 4.0)) * (hp > 0.5 ? 1.0 : -1.0);
	vec2 q1 = rot(spin + hp * 6.28) * snap(uv + (vt + tilt) * depth_m * 0.35 - cen, 0.0125, px);
	float s1 = sigil_d(q1, r, hp);
	float sig = aa_line(s1, 0.0045, px) * has;
	float lit = aa_line(sigil_d(q1 + vec2(0.006, -0.006), r, hp), 0.0045, px);   // the engraving's lit lip
	vec2 q2 = rot(-spin * 0.6 + hp * 3.1) * (uv + (vt + tilt * 1.6) * depth_m - cen);
	float ghost = aa_line(sigil_d(q2, r * 1.15, fract(hp * 7.0)), 0.009, px * 2.5 + 0.004) * has;
	float inner = (1.0 - smoothstep(0.0, r * 1.8, length(uv + vt * depth_m - cen))) * (0.1 + 0.15 * has);   // its glow, deep in
	// The leading: a dark-ish came, its two edges catching the light (one side more, as the moon falls).
	float came = aa_line(e, 0.018, px);
	vec2 en = normalize(-(sq - cen) + vec2(1e-4));
	float catch_l = 0.45 + 0.55 * max(0.0, dot(en, normalize(vec2(-0.5, 0.85))));
	float rim = aa_line(abs(e - 0.02), 0.004, px) * catch_l;
	float fres = 1.0 - abs(dot(V, plane_n));
	rim *= 0.75 + 0.6 * fres;
	// A hit runs light along the leading.
	float run = aa_line(e, 0.012 + 0.012 * crack, px) * crack;
	vec3 col = gc;
	float a = ga;
	col = mix(col, mix(deep_color, ward_color, 0.6), inner * glow);
	a = max(a, inner * glow * 0.8);
	col = mix(col, deep_color * 1.1, ghost * 0.8);
	a = a + (1.0 - a) * ghost * 0.35;
	col = mix(col, mix(ward_color, flare_color, 0.3), sig);
	a = a + (1.0 - a) * sig * (0.4 + 0.3 * lit);
	col = mix(col, deep_color * 0.8, came);
	a = a + (1.0 - a) * came * 0.3;
	col = mix(col, mix(ward_color, flare_color, 0.5), max(rim, run));
	a = a + (1.0 - a) * max(rim * 0.85, run);
	a = a + (1.0 - a) * seeds * glow * 0.4;
	return vec4(col, a);
}

// ------------------------------------------------------------------------------------------------ 2: aurora script

// The script at p (m): lines of an original blocky-runic script (glyphs of width gw on a 3 x 4 node grid, strokes,
// diagonals and quarter arcs picked by hash, voxel-stepped), written in phrases with gaps between words, each line
// rising slowly. Returns coverage.
float script(vec2 p, float gw, float seed, float px, float t, float flare) {
	float lh = gw * 3.4;
	float y = p.y - t * gw * 0.9 - seed;
	float ln = floor(y / lh);
	float hl = h21(vec2(ln, seed));
	if (hl < 0.3) {
		return 0.0;                                                             // an empty line
	}
	float sw = gw * 1.35;
	float xs = p.x + hl * 37.0 + t * gw * 0.25 * (hl - 0.65);
	float slot = floor(xs / sw);
	vec2 cell = vec2(slot, ln);
	float phrase = vn(vec2(slot * 0.09 + hl * 13.0, ln));
	float word = h21(cell + seed * 1.3);
	if (phrase < 0.42 || word < 0.18) {
		return 0.0;                                                             // between phrases, between words
	}
	vec2 g = vec2((xs - slot * sw - (sw - gw) * 0.5) / gw, (y - ln * lh - (lh - gw * 1.25) * 0.5) / (gw * 1.25));
	if (g.x < -0.2 || g.x > 1.2 || g.y < -0.2 || g.y > 1.45) {
		return 0.0;
	}
	g = snap(g * gw, gw / 8.0, px) / gw;
	float w = 0.075;
	float pxg = px / gw;
	// Every glyph has a stem (left, middle or right) and one to three branches: a bar, a diagonal, a quarter arc.
	float stem = floor(word * 3.0) * 0.5;
	float cov = aa_line(abs(g.x - stem), w, pxg) * step(-w, g.y) * step(g.y, 1.0 + w);
	for (int k = 0; k < 3; k++) {
		float hb = h21(cell * (3.1 + float(k)) + seed + float(k) * 7.0);
		if (k > 0 && hb < 0.45) { continue; }
		float by = floor(fract(hb * 5.0) * 4.0) / 3.0;                          // the node row it leaves from
		float side = fract(hb * 11.0) > 0.5 ? 1.0 : -1.0;
		if (stem == 0.0) { side = 1.0; }
		if (stem == 1.0) { side = -1.0; }
		vec2 lq = vec2((g.x - stem) * side, g.y - by);                          // along the branch, from the stem
		float kind = fract(hb * 23.0);
		float bd;
		if (kind < 0.4) {
			bd = max(abs(lq.y) * 1.25, max(-lq.x, lq.x - 0.5));                 // a bar
		} else if (kind < 0.75) {
			float dn = fract(hb * 31.0) > 0.5 ? 1.0 : -1.0;                     // a diagonal up or down
			vec2 e = vec2(0.5, dn / 3.0);
			float hh = clamp(dot(lq, e) / dot(e, e), 0.0, 1.0);
			bd = length((lq - e * hh) * vec2(1.0, 1.25));
		} else {
			bd = max(abs(length(lq * vec2(1.0, 1.25) - vec2(0.0, 0.42)) - 0.42), -lq.x);   // a hook
			bd = max(bd, lq.y * 1.25 - 0.42);
		}
		cov = max(cov, aa_line(bd, w, pxg));
	}
	if (fract(word * 13.0) > 0.72) {
		cov = max(cov, aa_line(length((g - vec2(0.5, 1.3)) * vec2(1.0, 1.25)), w * 1.3, pxg));     // a dot above
	}
	// Each glyph breathes on its own; it flares when the ripple passes.
	return cov * (0.6 + 0.4 * sin(t * 1.4 + word * 40.0)) * smoothstep(0.42, 0.55, phrase) * (1.0 + 2.2 * flare);
}

vec4 aurora(vec2 uv, vec2 vt, float px, float t, float flare, float glow, vec2 scatter) {
	// The curtain: folds swaying along the plane, fine rays climbing it; the fold's turned edge is brightest.
	vec2 pc = uv + vt * depth_m * 0.6;
	float sway = 0.45 * sin(pc.y * 0.55 + t * 0.21) + 0.8 * (vn(vec2(pc.y * 0.35, t * 0.07)) - 0.5);
	float x = pc.x + sway;
	float fold = 0.5 + 0.5 * sin(x * 3.1 + 1.7 * vn(vec2(x * 0.6, pc.y * 0.2)));
	float edge = pow(fold, 6.0);
	float rays = vn(vec2(x * 17.0, pc.y * 0.9 - t * 0.35));
	rays = 0.35 + 0.65 * rays * rays;
	float hem = 0.65 + 0.35 * vn(vec2(x * 0.7, pc.y * 0.5 - t * 0.12));
	float body = (0.16 + 0.75 * edge) * rays * hem;
	vec3 cc = mix(deep_color, ward_color, edge * 0.7);
	// The script at two depths: the front one sharp, the deep one larger, slower and cooler; motes between.
	// The lines ride the curtain's sway.
	vec2 sc = scatter + vec2(0.0, 0.1 * sin(uv.x * 1.3 + t * 0.3) + 0.25 * sway);
	float s0 = script(uv + sc, glyph_m, 3.0, px, t, flare);
	float s1 = script(uv + vt * depth_m + sc * 0.5 + vec2(0.37, 0.0), glyph_m * 1.5, 29.0, px * 2.2 + 0.003, t * 0.7, flare * 0.6);
	vec2 pm = uv + vt * depth_m * 0.4 + sc * 1.5;
	vec2 mc = vec2(pm.x / 0.22, (pm.y - t * 0.22) / 0.22);
	vec2 mid = floor(mc);
	vec2 mo = 0.2 + 0.6 * h22(mid + 31.0);
	mo.x += 0.15 * sin(t * 0.9 + mid.y * 2.3 + mid.x);
	vec2 md = abs(fract(mc) - mo) * 0.22;
	float msz = mix(0.006, 0.0125, h21(mid + 7.0));
	float mote = aa_line(max(md.x, md.y), msz, px) * step(0.55, h21(mid + 11.0)) * (0.5 + 0.5 * sin(t * 2.3 + h21(mid) * 30.0));
	vec3 col = cc;
	float a = body * glow;
	col = mix(col, deep_color * 1.15, s1 * 0.7);
	a = a + (1.0 - a) * s1 * 0.4;
	col = mix(col, mix(ward_color, flare_color, 0.25 + 0.4 * flare), min(s0, 1.0));
	a = a + (1.0 - a) * min(s0 * 0.85, 1.0);
	col = mix(col, mix(ward_color, flare_color, 0.5), mote);
	a = a + (1.0 - a) * mote * 0.8;
	return vec4(col, a);
}

// ------------------------------------------------------------------------------------------------ the ward

void fragment() {
	vec2 uv = vec2(dot(wp, axis_u), dot(wp, axis_v));
	vec2 duv = fwidth(uv);
	float px = max(duv.x, duv.y);
	// The mask first: the shimmer under each wizard near the plane, then the ripples.
	float near = 0.0;
	for (int i = 0; i < 4; i++) {
		if (wizards[i].w < 0.5) { continue; }
		vec3 d = wizards[i].xyz - wp;
		float dp = abs(dot(d, plane_n));
		float lat = length(d - dot(d, plane_n) * plane_n);
		float k = clamp((show_m - dp) / (show_m - 0.5), 0.0, 1.0);
		near = max(near, near_alpha * k * (1.0 - smoothstep(0.0, 2.5, lat)));
	}
	float ring = 0.0;
	float wake = 0.0;
	float core = 0.0;
	vec2 push = vec2(0.0);
	vec2 away = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float age = ripples[i].w;
		if (age < 0.0 || age > ripple_s) { continue; }
		vec3 d3 = wp - ripples[i].xyz;
		float dist = length(d3);
		float rad = age * ripple_mps;
		float fade = 1.0 - age / ripple_s;
		float pw = clamp(ripple_power[i], 0.3, 1.0);
		float band = dist - rad;
		float rg = exp(-band * band / 0.06) * pw * fade;
		ring = max(ring, rg);
		wake = max(wake, pw * fade * fade * smoothstep(rad - 1.6, rad, dist) * (1.0 - smoothstep(rad, rad + 0.2, dist)));
		core = max(core, pw * (1.0 - smoothstep(0.05, 0.3 + 0.25 * pw, dist)) * (1.0 - smoothstep(0.02, 0.07, age)));
		vec2 dir = vec2(dot(d3, axis_u), dot(d3, axis_v)) / max(dist, 1e-3);
		push += dir * pw * fade * exp(-band * band / 0.2) * sin(band * 10.0);
		away += dir * pw * fade * smoothstep(rad + 0.4, rad - 0.3, dist) * min(dist, 1.0);
	}
	float hit = max(ring, wake * 0.55);
	float vis = max(near, ripple_alpha * hit);
	if (vis < 0.004 && core < 0.004) { discard; }
	// The shimmer's rim is ragged, not a clean disc (its heart is the documented rule, untouched).
	float rag = vn(uv * 1.3 + vec2(TIME * 0.05, 0.0));
	float glow = near / max(near_alpha, 1e-3);
	vis *= mix(1.0, smoothstep(0.0, 0.6, rag + glow * 0.8), 1.0 - glow);
	// The view, for parallax and fresnel.
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD);
	float cv = max(abs(dot(V, plane_n)), 0.25);
	vec2 vt = vec2(dot(V, axis_u), dot(V, axis_v)) / cv;
	float fres = 1.0 - cv;
	float t = TIME;
	vec2 suv = uv - push * 0.05;                                                // the ripple bends what it passes
	vec4 pat;
	if (style == 1) {
		pat = leaded(suv, vt, px, t, hit, max(glow, hit), V);
	} else if (style == 2) {
		pat = aurora(suv, vt, px, t, hit, max(glow, hit), -away * 0.22);
	} else {
		pat = woven(suv, vt, px, t, hit, max(glow, hit));
	}
	// Grain: nothing on the ward is perfectly even.
	float grain = 0.82 + 0.36 * vn(uv * 37.0);
	float thick = 0.85 + 0.55 * fres * fres;                                    // a veil seen edge-on is thicker
	float alpha = clamp(vis * pat.a * grain * thick + core * 0.85, 0.0, 1.0);
	if (alpha < 0.003) { discard; }
	vec3 col = mix(pat.rgb, mix(pat.rgb, flare_color, 0.5), clamp(hit * 0.6, 0.0, 1.0));
	ALBEDO = clamp(mix(col, flare_color, core), 0.0, 1.0);
	ALPHA = alpha;
}
