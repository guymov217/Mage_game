// A spell's line as light caught on a dark page (light_line.gd). Every pixel measures its distance to the line itself, so that the edge
// is as sharp as a letter at every size. From the outside in: a breath of glow, a dark cut, the school's colour, a pale hot core of
// long darts that fly the way the hand goes. Over it: the star where the wand touches down, the diamond where it rests between two
// signs, and what the ending does.
uniform sampler2D legs : filter_nearest, repeat_disable;   // row 0: a, b; row 1: way at a, its part, half width at a and at b
uniform int count = 0;
uniform vec3 hue[3];
uniform float wide = 14.0;
uniform vec3 start = vec3(0.0);        // where, how large (0: none)
uniform vec3 joint = vec3(0.0);
uniform vec4 tip = vec4(0.0);          // where the line ends, and the way it flies
uniform int act = 0;                   // 0 nothing, 1 a spearhead, 2 held: an hourglass in a ring, 3 it bursts, 4 it stops dead
uniform float head = -1000.0;          // where the running light is on its way
uniform float lamp = 0.0;              // how bright it is
uniform float trail = 90.0;
uniform float flow = 1.0;              // the darts fly (0: they stand)
uniform float breath = 1.0;            // how much glow there is round the line
uniform float cell_light = 1.0;

const vec3 GOLD = vec3(1.0, 0.71, 0.27);
const vec3 PALE = vec3(1.0, 0.965, 0.86);

float in_side(float d, float px) { return clamp(0.5 - d / px, 0.0, 1.0); }

// A star of four long points; d < 0 inside.
float star_at(vec2 q, float r, float waist) {
	q = abs(q);
	if (q.y > q.x) { q = q.yx; }
	return dot(q - vec2(r, 0.0), normalize(vec2(waist, r - waist)));
}

// What the line looks like at a place `d` from its edge, `s` along it: colour and cover.
vec4 body_at(vec4 near, float px) {
	vec3 c = hue[int(near.z + 0.5)];
	float from_mid = near.x + near.w;
	float u = fract((near.y - flow * TIME * wide * 2.6) / (wide * 6.2));
	float dart = min(0.10 + pow(u, 1.25) * 0.66, (1.0 - u) * 4.2) * near.w;
	float back = head - near.y;
	float lit = back >= 0.0 ? lamp * exp(-back / trail) : 0.0;          // (the running light fills the core, the rim keeps its colour)
	dart = mix(dart, near.w * 0.74, lit);
	float core = in_side(from_mid - dart, max(px, wide * 0.05));
	vec3 o = mix(c * 0.88, c, smoothstep(near.w * 0.10, near.w * 0.34, -near.x));
	o = mix(o, mix(c, PALE, 0.74 + 0.26 * lit), core);
	return vec4(o, in_side(near.x, px));
}

vec4 light_at(vec2 p, float px) {
	vec4 over = vec4(1e5, 0.0, 0.0, 1.0);          // distance to the edge, way, part, half width
	vec4 under = over;
	vec3 part = vec3(1e5);
	float rim = wide * 0.34;
	for (int i = 0; i < count; i++) {
		vec4 ab = texelFetch(legs, ivec2(i, 0), 0);
		vec4 w = texelFetch(legs, ivec2(i, 1), 0);
		vec2 ba = ab.zw - ab.xy;
		vec2 pa = p - ab.xy;
		float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
		float half_ = mix(w.z, w.w, h);
		float d = length(pa - ba * h) - half_;
		float s = w.x + h * length(ba);
		int k = int(w.y + 0.5);
		part[k] = min(part[k], d);
		if (d < rim && over.x < rim && s - over.y > wide * 6.5) {          // (the line crosses itself: what is drawn later lies on top)
			under = over;
			over = vec4(d, s, w.y, half_);
		} else if (d < over.x) {
			over = vec4(d, s, w.y, half_);
		}
	}
	// the glow, and the cut the light lies in
	vec3 rgb = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		float d = max(part[k], 0.0) / wide;
		rgb += hue[k] * (0.34 * exp(-d * 1.9) + 0.10 * exp(-d * 0.62)) * breath;
	}
	float cut = 1.0 - smoothstep(0.10, 1.0, over.x / (wide * 0.55));
	rgb *= 1.0 - 0.72 * cut;
	float a = 0.80 * cut;
	if (act == 3) {          // it bursts: short rays all round
		vec2 q = p - tip.xy;
		float turn = atan(q.y, q.x) / TAU * 10.0;
		float off = abs(fract(turn) - 0.5) * 2.0;
		float r = length(q) / wide;
		float ray = max(abs(r - 2.15) - 0.75, (1.0 - off) * 0.6 * r - 0.30 + 0.10 * r) * wide;
		float k = in_side(ray, px) * (1.0 - in_side(over.x - rim, px));
		rgb = mix(rgb, mix(hue[2], PALE, 0.4), k);
		a = max(a, k);
	}
	if (under.x < 1e4) {
		vec4 c = body_at(under, px);
		rgb = mix(rgb, c.rgb, c.a);
		a = max(a, c.a);
		float gap = in_side(over.x - rim, px);
		rgb *= 1.0 - gap * 0.86;
		a = max(a, gap);
	}
	vec4 line = body_at(over, px);
	if (act == 1) {          // a spearhead of light
		vec2 q = vec2(dot(p - tip.xy, tip.zw), abs(dot(p - tip.xy, vec2(-tip.w, tip.z)))) / wide;
		float d = q.x > 0.0 ? dot(q - vec2(2.9, 0.0), normalize(vec2(1.18, 2.9))) : dot(q - vec2(0.0, 1.18), normalize(vec2(-0.62, 0.85)));
		float gap = in_side((d - 0.30) * wide, px);
		float fill = in_side(d * wide, px);
		vec3 c = mix(hue[2], PALE, smoothstep(0.0, 0.5, -d));
		rgb = mix(rgb * (1.0 - 0.8 * gap * (1.0 - line.a)), c, fill);
		a = max(a, max(gap * 0.8, fill));
		rgb += hue[2] * 0.30 * exp(-max(d, 0.0) * 1.3) * (1.0 - fill) * breath;
		line.a *= 1.0 - fill;
	}
	rgb = mix(rgb, line.rgb, line.a);
	a = max(a, line.a);
	if (act == 2) {          // held: an hourglass of light stands at its end
		vec2 g = abs(p - tip.xy - tip.zw * wide * 2.5) / wide;
		float glass = max(g.y - 1.45, (g.x - g.y * 0.70 - 0.10) * 0.82);
		float lid = max(abs(g.y - 1.52) - 0.20, g.x - 1.34);
		float d = min(glass, lid);
		float gap = in_side((d - 0.34) * wide, px);
		float fill = in_side(d * wide, px);
		rgb = mix(rgb * (1.0 - 0.8 * gap * (1.0 - line.a)), mix(hue[2], PALE, smoothstep(0.0, 0.35, -d)), fill);
		rgb += hue[2] * 0.30 * exp(-max(d, 0.0) * 1.3) * (1.0 - fill) * breath;
		a = max(a, max(gap * 0.8, fill));
	}
	if (joint.z > 0.0) {          // here the hand rests: a small gold diamond
		vec2 q = abs(p - joint.xy);
		float d = (q.x + q.y) * 0.7071 - joint.z * 0.7071;
		float gap = in_side(d - rim * 0.8, px);
		rgb = mix(rgb, vec3(0.04, 0.05, 0.12), gap);
		rgb = mix(rgb, mix(GOLD, PALE, 0.25), in_side(d, px));
		a = max(a, gap);
	}
	if (start.z > 0.0) {          // and here the wand touches down: a gold star
		vec2 q = p - start.xy;
		vec2 t = vec2(q.x + q.y, q.y - q.x) * 0.7071;
		float d = min(star_at(q, start.z, start.z * 0.23), star_at(t, start.z * 0.50, start.z * 0.19));
		float gap = in_side(d - rim * 0.5, px);
		rgb = mix(rgb, vec3(0.04, 0.05, 0.12), gap);
		float fill = in_side(d, px);
		rgb = mix(rgb, mix(GOLD, PALE, 1.0 - smoothstep(0.10, 0.34, length(q) / start.z)), fill);
		rgb += GOLD * 0.34 * exp(-max(d, 0.0) / wide * 1.2) * (1.0 - gap) * breath;
		a = max(a, gap);
	}
	return vec4(rgb, a);          // (the colour is already weighed by its cover: what has no cover is light that is added)
}

// A cell of light. kind 1: a small block that flickers, its upper face bright; 2: cut into the ground, flat; 3: a stone that stands.
vec4 cell_at(vec2 uv, vec4 c, vec2 kind) {
	if (kind.x > 1.5 && kind.x < 2.5) { return vec4(c.rgb * c.a, c.a) * cell_light; }
	vec3 o = mix(mix(c.rgb, PALE, 0.35), c.rgb * 0.50, step(0.68, uv.y));
	float a = c.a * (kind.x > 2.5 ? 1.0 : 1.0 - 0.35 * flow * (0.5 + 0.5 * sin(TIME * (0.7 + kind.y) + kind.y * 40.0)));
	return vec4(o * a * cell_light, a);
}
