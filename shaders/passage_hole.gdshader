// THE TORN FLOOR, the opening (scripts/duel/passage_art.gd). One flat quad in the plane of a broken floor; every pixel walks
// the cells behind it (a voxel march through `plan`), so the hole has a real torn wall, ledges and a floor far below from
// every side. The quad's local -y is the inside. The same shader draws both mouths: the lower one looks down a shaft to the
// next floor, the upper one (turned over) looks up through its slab into the light.
// The body that goes through is drawn by its own voxels on this side of the plane; what has gone in already is drawn here,
// as cells, from `body_a/body_b` (round limbs in the hole's own frame).
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D plan : filter_nearest, repeat_disable; // r: how far out (the edge at 0.5), g: sector / 16, b: the stone's own noise, a: 1 beside a crack
uniform float side_m = 3.6;          // the quad's side
uniform float cell = 0.06;
uniform float jaw[9];                // how far each slab stands open (1: to the edge, above 1: it bit further)
uniform float crack = 0.0;           // how far out the cracks have run (0..1)
uniform float lid = 0.0;             // 1: shut slabs are drawn as stone; 0: the arena's own floor shows
uniform float through_m = 3.0;       // how far below the next floor lies
uniform float upper = 0.0;           // 1: the mouth overhead
uniform int ledges = 6;
uniform int steps = 72;
uniform float glow = 1.0;
uniform float clock = 0.0;
uniform vec3 stone_a;
uniform vec3 stone_b;
uniform vec3 stone_c;
uniform vec3 soil = vec3(0.075, 0.048, 0.03);
uniform vec3 seam = vec3(0.033, 1.0, 0.68);
uniform vec3 deep = vec3(0.002, 0.013, 0.02);
uniform vec3 far_light = vec3(0.10, 0.42, 0.42);
uniform vec4 isle[3];                // solid stone under whoever the hole does not take (x, z, radius, on)
uniform vec4 body_a[40];
uniform vec4 body_b[40];
uniform vec4 body_c[40];
uniform vec4 copy_ball[4];           // who is there, whole: a ball round each of his pictures,
uniform vec4 copy_rows[4];           // and which rows are his (from, to)
uniform int copies = 0;
uniform vec4 window = vec4(0.0);     // the wearer's own eye at the far mouth: where it looks (in this frame), and the cosine within which nothing stands in its way
uniform float near_m = 0.0;          // and how near it the thin broken edge is left out
uniform vec4 plug[4];                // seen from above, the broken lid that hides where he is cut (x, z, radius, on)

varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

vec4 plan_at(vec2 xz) {
	// (the mouth overhead lies turned over: the same outline above the same outline)
	return textureLod(plan, vec2(xz.x, upper > 0.5 ? -xz.y : xz.y) / side_m + 0.5, 0.0);
}

// Whether the matter still stands in this cell, `d` metres in.
bool solid(ivec3 c, out float edge) {
	vec2 xz = (vec2(c.xz) + 0.5) * cell;
	vec4 k = plan_at(xz);
	float d = (float(-c.y - 1) + 0.5) * cell;
	float ledge = floor(d / 0.45);
	float open = jaw[int(k.g * 16.0 + 0.5)];
	// (each ledge a little narrower, its upper lip sticking out a cell)
	open *= 1.0 - 0.075 * ledge;
	if (fract(d / 0.45) < 0.2 && ledge > 0.5) {
		open -= 0.045;
	}
	edge = k.r * 2.0 - open;
	for (int i = 0; i < 3; i++) {
		if (isle[i].w > 0.5 && distance(xz, isle[i].xy) < isle[i].z) {
			return true;
		}
	}
	return edge > 0.0 || abs(xz.x) > side_m * 0.5 || abs(xz.y) > side_m * 0.5;
}

vec3 stone(float n) {
	return (n < 0.33 ? stone_a : (n < 0.75 ? stone_b : stone_c)) * 0.62;
}

// A round limb from a to b, thinner or wider at its end (a sleeve, a skirt, a hat): the first meeting along the ray, or -1.
float limb(vec3 ro, vec3 rd, vec3 a, vec3 b, float ra, float rb, out vec3 n) {
	n = vec3(0.0);
	vec3 ba = b - a;
	vec3 oa = ro - a;
	vec3 ob = ro - b;
	float rr = ra - rb;
	float m0 = dot(ba, ba);
	float m1 = dot(ba, oa);
	float m2 = dot(ba, rd);
	float m3 = dot(rd, oa);
	float d2 = m0 - rr * rr;
	float k2 = d2 - m2 * m2;
	float k1 = d2 * m3 - m1 * m2 + m2 * rr * ra;
	float k0 = d2 * dot(oa, oa) - m1 * m1 + m1 * rr * ra * 2.0 - m0 * ra * ra;
	float h = k1 * k1 - k0 * k2;
	if (h >= 0.0 && d2 > 0.0 && abs(k2) > 1e-7) {
		float t = (-sqrt(h) - k1) / k2;
		float y = m1 - ra * rr + t * m2;
		if (y > 0.0 && y < d2) {
			n = normalize(d2 * (oa + t * rd) - ba * y);
			return t;
		}
	}
	float m6 = dot(ob, rd);
	float h1 = m3 * m3 - dot(oa, oa) + ra * ra;
	float h2 = m6 * m6 - dot(ob, ob) + rb * rb;
	float best = -1.0;
	if (h1 > 0.0) {
		best = -m3 - sqrt(h1);
		n = (oa + best * rd) / ra;
	}
	if (h2 > 0.0) {
		float t = -m6 - sqrt(h2);
		if (best < 0.0 || t < best) {
			best = t;
			n = (ob + t * rd) / rb;
		}
	}
	return best;
}

void fragment() {
	vec3 rd = normalize(at - eye);
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 col = vec3(0.0);
	vec3 lit = vec3(0.0);
	float ao = 1.0;
	vec4 k0 = plan_at(at.xz);
	float e0 = k0.r * 2.0;
	ivec3 c = ivec3(floor(vec3(at.x / cell, -0.5, at.z / cell)));
	float edge;
	bool shut = solid(c, edge);
	if (eye.y < 0.0) {
		// From behind (only the mouth overhead has a back): the slab's broken top.
		if (e0 > 1.02 * max(jaw[int(k0.g * 16.0 + 0.5)], 0.98)) {
			discard;
		}
		// (One looks down through it: only round him who is passing just now does a piece of it still stand.)
		bool held = false;
		for (int i = 0; i < 4; i++) {
			held = held || (plug[i].w > 0.5 && distance((floor(at.xz / cell) + 0.5) * cell, plug[i].xy) < plug[i].z * (0.9 + 0.2 * k0.b));
		}
		if (!held && e0 < 0.94) {
			discard;
		}
		// (Pushed close by a wall behind him, his own eye stands just over the edge: seen flat, a few of its cells lay as a band across
		// the whole picture and over his rival. Near the eye and before the crosshair it goes, cell by cell.)
		if (!held && near_m > 0.0) {
			vec2 mid = (floor(at.xz / cell) + 0.5) * cell;
			vec3 to = vec3(mid.x, 0.0, mid.y) - eye;
			if (length(to) < near_m * (0.85 + 0.3 * k0.b) || dot(normalize(to), window.xyz) > window.w) {
				discard;
			}
		}
		col = mix(soil, stone_a, step(0.6, k0.b)) * (0.6 + 0.6 * k0.b);
		n = vec3(0.0, -1.0, 0.0);
	} else if (shut) {
		// Stone at the surface: shut slabs, an island under his feet, a crack that is only running.
		bool line = k0.a > 0.5 && e0 < crack && crack > 0.0;
		if (e0 > 1.0 || (lid < 0.5 && !line && jaw[int(k0.g * 16.0 + 0.5)] <= 0.0)) {
			discard;
		}
		if (edge > 0.0 && e0 > max(jaw[int(k0.g * 16.0 + 0.5)], 0.0) && lid < 0.5 && !line) {
			discard;
		}
		col = stone(k0.b) * (0.86 + 0.24 * hash(vec3(c)));
		if (line) {
			float beat = smoothstep(0.0, 0.35, crack - e0);
			col = deep;
			lit = seam * glow * (0.35 + 0.65 * (1.0 - beat)) * (k0.b > 0.4 ? 1.0 : 0.3);
		}
	} else {
		// The walk through the cells.
		vec3 step_ = sign(rd);
		vec3 inv = 1.0 / max(abs(rd), vec3(1e-5));
		vec3 p = vec3(at.x, 0.0, at.z) / cell;
		vec3 base = vec3(c);
		vec3 far = (step_ * 0.5 + 0.5 + step_ * (base - p)) * inv;
		far.y = rd.y < 0.0 ? (p.y - base.y) * inv.y : 1e9;
		vec3 q = base;
		float t = 0.0;
		bool hit = false;
		int axis = 1;
		float floor_y = -float(ledges) * 0.45 / cell;
		for (int i = 0; i < steps; i++) {
			if (far.x < far.y && far.x < far.z) {
				q.x += step_.x; t = far.x; far.x += inv.x; axis = 0;
			} else if (far.y < far.z) {
				q.y += step_.y; t = far.y; far.y += inv.y; axis = 1;
			} else {
				q.z += step_.z; t = far.z; far.z += inv.z; axis = 2;
			}
			if (q.y < floor_y) {
				break;
			}
			if (solid(ivec3(q), edge)) {
				hit = true;
				break;
			}
		}
		float t_m = t * cell;
		if (hit) {
			n = axis == 0 ? vec3(-step_.x, 0.0, 0.0) : (axis == 1 ? vec3(0.0, -step_.y, 0.0) : vec3(0.0, 0.0, -step_.z));
			float d = (-q.y - 0.5) * cell;
			float ledge = floor(d / 0.45);
			float h = hash(q);
			vec4 kq = plan_at((q.xz + 0.5) * cell);
			vec3 rock = stone(fract(kq.b + h * 0.35)) * (0.75 + 0.4 * h);
			vec3 dirt = mix(soil, stone_a * 0.5, step(0.8, h)) * (0.65 + 0.8 * h);
			col = d < 0.36 ? rock : mix(dirt, rock * 0.55, step(0.72, hash(floor(q / 3.0))));
			float dark = pow(0.76, ledge);
			ao = dark;
			col *= dark;
			// Light comes up the shaft: every ledge wears a thin bright lip, and the wall across the hole glows with it.
			float lip = fract(d / 0.45);
			bool rim = (ledge > 0.5 && lip < cell / 0.45) || (axis == 1 && edge < 0.07);
			float beat = 0.82 + 0.18 * sin(clock * 9.0 - ledge * 1.7);
			if (rim && h > 0.4) {
				lit = seam * glow * beat * mix(1.0, 0.34, ledge / float(max(ledges, 1)));
				col = deep;
			} else {
				float up_light = smoothstep(0.0, 1.0, d) * (axis == 1 ? 0.4 : 1.0);
				lit = mix(col, seam * 0.09, 0.45) * glow * 1.5 * up_light * dark + col * 0.32;
			}
		} else {
			// Past the last ledge: the far side of the same torn floor, one fall further on.
			float t_f = through_m / max(-rd.y, 1e-4);
			vec2 xz = at.xz + rd.xz * t_f;
			vec2 qz = (floor(xz / (cell * 1.6)) + 0.5) * cell * 1.6;
			vec4 kf = plan_at(qz);
			float ef = kf.r * 2.0;
			bool inside = abs(qz.x) < side_m * 0.5 && abs(qz.y) < side_m * 0.5;
			if (upper > 0.5) {
				float ray = 0.75 + 0.25 * step(0.5, fract(atan(at.z, at.x) * 2.86 + hash(vec3(floor(at.xz / 0.12), 1.0)) * 0.3));
				lit = far_light * glow * ray * (inside && ef < 0.92 ? 1.25 : 0.55);
				if (inside && abs(ef - 0.96) < 0.07) {
					lit = seam * glow * 1.1;
				}
				col = vec3(0.0);
			} else if (!inside || ef > 1.0) {
				float nf = inside ? kf.b : hash(vec3(floor(qz / 0.4), 3.0));
				col = stone(nf) * 0.35;
				lit = mix(stone(nf) * 0.30, seam * 0.10, 0.4) * glow;
			} else {
				col = deep;
				lit = ef > 0.86 ? seam * glow * 0.75 : deep * 1.2 + seam * 0.03 * smoothstep(0.2, 0.86, ef);
			}
			t_m = t_f;
			ao = 0.5;
		}
		// Who has gone in already goes on falling there.
		// (Where the hole has no far side of its own, the cheap one, he is seen all the way.)
		float best = !hit && through_m < 1.5 ? 1e6 : t_m;
		for (int k = 0; k < copies; k++) {
		vec3 oc = copy_ball[k].xyz - at;
		float along = dot(oc, rd);
		if (dot(oc, oc) - along * along > copy_ball[k].w * copy_ball[k].w) {
			continue;
		}
		for (int i = int(copy_rows[k].x); i < int(copy_rows[k].y); i++) {
			vec3 nb;
			float tb = limb(at, rd, body_a[i].xyz, body_b[i].xyz, body_a[i].w, body_b[i].w, nb);
			if (tb > 0.0 && tb < best) {
				vec3 hb = at + rd * tb;
				best = tb;
				vec3 cq = floor(hb / 0.0275);
				float hh = hash(cq);
				// (round like his own cloth, in cells as small as his own: each turned a little its own way)
				n = normalize(nb + 0.34 * (vec3(hh, hash(cq + 7.0), hash(cq + 13.0)) - 0.5));
				float sink = clamp(-hb.y / 3.0, 0.0, 1.0);
				col = body_c[i].rgb * (0.86 + 0.24 * hh) * mix(1.0, 0.45, sink);
				lit = col * 0.12 + seam * 0.010 * glow;
				ao = 1.0;
			}
		}
		}
	}
	ALBEDO = col;
	EMISSION = lit;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
