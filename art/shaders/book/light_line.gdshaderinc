// A spell's line as light (light_line.gd): a white-hot spine in the school's colour, as crisp as print at every size; what it throws on
// the wall behind it falls cell by cell, as all light in this world does. Everything is measured from the line itself, per pixel.
//   the way of the hand: chevrons cut into the light, and a comet that runs      the start: a gold star
//   the end: a spear of light, a held ring with its hourglass, or sparks that fly apart
const int MOST = 200;
uniform vec4 pts[MOST];          // x, y, way along the whole line, part (+ 0.5: this point begins a new part)
uniform int count = 0;
uniform vec3 body[3];
uniform vec3 core[3];
uniform vec3 throws = vec3(1.0); // how much light each part throws (air gives none to speak of)
uniform float wide = 14.0;
uniform vec3 star = vec3(0.0);   // x, y, how large (0: none)
uniform vec4 tip = vec4(0.0);    // the last point and the way it goes
uniform int ending = 0;          // 0 nothing, 1 spear, 2 hold, 3 let go here
uniform int last = 2;            // the part that carries the tip
uniform vec4 chev[24];           // x, y, direction
uniform int chevs = 0;
uniform vec3 knot = vec3(0.0);   // where the hand stops between two signs: x, y, how large
uniform vec4 bridge = vec4(0.0); // from .. to, when the second sign stands apart
uniform float cell = 6.0;
uniform vec2 grid_at = vec2(0.0);
uniform float head = -1e6;
uniform float glow = 0.0;
uniform float trail = 90.0;
uniform float ground = 0.55;     // how dark the cut is round the line
uniform float halo = 1.0;
uniform bool alive = true;
const vec3 GOLD = vec3(1.0, 0.74, 0.28);
const vec3 INK = vec3(0.028, 0.035, 0.085);

float hash21(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453); }

// A four-pointed star, r long: < 0 inside.
float star_far(vec2 p, float r) {
	p = abs(p) + 1e-4;
	vec2 s = sqrt(p);
	float a = s.x + s.y;
	float g = a * a - r;
	return max(min(g / length(a / s), length(p) - r * 0.36), length(p) - r);
}

float kite(vec2 q, float w) {          // q: along, across. The spear's blade: shoulders, a long point, a notch behind
	float y = abs(q.y);
	float front = dot(vec2(q.x - 3.3 * w, y), normalize(vec2(1.22, 3.3)));
	float back = dot(vec2(q.x + 0.25 * w, y), normalize(vec2(-1.22, 0.55)));
	return max(front, back);
}

void over(inout vec4 sum, vec3 c, float a) { sum = vec4(mix(sum.rgb, c, a), a + sum.a * (1.0 - a)); }

// Two tones and a spine, as the seals on the floor have: lit from the upper left.
vec3 rod(int part, float d, vec2 away, float half_, float px, float hot) {
	float lit = dot(away, vec2(-0.45, -0.89));
	vec3 c = mix(body[part] * 0.62, body[part], clamp(0.5 + lit * half_ / px * 0.6, 0.0, 1.0));
	float spine = half_ * (0.46 + 0.30 * hot);
	c = mix(c, mix(core[part], vec3(1.0), hot * 0.7), clamp(0.5 + (spine - d) / px, 0.0, 1.0));
	return c;
}

vec4 line_light(vec2 p, float px) {
	float h = wide * 0.5;
	vec2 c = (floor((p - grid_at) / cell) + 0.5) * cell + grid_at;
	vec3 d = vec3(1e5);
	vec3 dc = vec3(1e5);
	vec3 way = vec3(0.0);
	vec2 away[3] = vec2[3](vec2(0.0), vec2(0.0), vec2(0.0));
	for (int i = 1; i < count; i++) {
		if (fract(pts[i].w) > 0.25) { continue; }
		int k = int(pts[i].w);
		vec2 a = pts[i - 1].xy;
		vec2 b = pts[i].xy - a;
		float n = max(dot(b, b), 1e-6);
		float u = clamp(dot(p - a, b) / n, 0.0, 1.0);
		vec2 o = p - a - b * u;
		float l = length(o);
		if (l < d[k]) {
			d[k] = l;
			way[k] = mix(pts[i - 1].z, pts[i].z, u);
			away[k] = o / max(l, 1e-4);
		}
		dc[k] = min(dc[k], length(c - a - b * clamp(dot(c - a, b) / n, 0.0, 1.0)));
	}
	float near = min(d.x, min(d.y, d.z));
	float n1 = hash21(floor((p - grid_at) / cell));
	vec2 f = abs(fract((p - grid_at) / cell) - 0.5) * cell;          // (from the middle of this cell)
	vec4 sum = vec4(0.0);
	// the light on the wall, a whole cell at a time
	vec3 wash = vec3(0.0);
	for (int k = 0; k < 3; k++) {
		if (dc[k] > 1e4) { continue; }
		float far = max(dc[k] - h, 0.0);
		wash += body[k] * throws[k] * (0.40 * exp(-far / (wide * 0.9)) + 0.15 * exp(-far / (wide * 3.6)));
	}
	wash *= halo * (0.72 + 0.50 * n1);
	float wa = clamp(max(wash.r, max(wash.g, wash.b)), 0.0, 0.92);
	sum = vec4(wash / max(wa, 1e-3), wa);
	sum.rgb = min(sum.rgb, vec3(1.0));
	// sparks: single cells of light, never mistaken for the line
	vec2 dir = tip.zw;
	vec2 tc = c - tip.xy;
	vec2 tq = vec2(dot(tc, dir), dot(tc, vec2(-dir.y, dir.x))) / wide;
	float spark = 0.0;
	float r1 = hash21(floor((p - grid_at) / cell) + 31.0);
	if (ending == 3) {
		float r = length(tc) / wide;
		spark = step(2.5, r) * step(r, 4.3) * step(0.72, r1) * (1.0 - r / 5.2);
	}
	if (spark > 0.0) {
		float blink = alive ? 0.72 + 0.28 * sin(TIME * (2.0 + 3.0 * r1) + n1 * 40.0) : 0.9;
		float in_ = clamp(0.5 + (cell * 0.43 - max(f.x, f.y)) / px, 0.0, 1.0);
		over(sum, mix(body[last], core[last], step(0.6, n1)), in_ * spark * blink);
	}
	// over to a second sign that stands apart: small gold diamonds, each a little larger than the last
	if (bridge.z != 0.0 || bridge.w != 0.0) {
		vec2 b = bridge.zw - bridge.xy;
		float l = length(b);
		float n = max(floor(l / (wide * 1.5)), 1.0);
		float u = clamp(floor(dot(p - bridge.xy, b) / (l * l) * n) + 0.5, 0.5, n - 0.5) / n;
		vec2 o = abs(p - bridge.xy - b * u);
		float far = (o.x + o.y) * 0.7071 - wide * (0.14 + 0.12 * u);
		if (l > wide * 1.5) { over(sum, GOLD * 0.92, clamp(0.5 - far / px, 0.0, 1.0)); }
	}
	// the cut, and the line in it: the first sign lies on top
	for (int k = 2; k >= 0; k--) {
		if (d[k] > 1e4) { continue; }
		float half_ = h;
		over(sum, INK, ground * smoothstep(half_ * 1.75, half_ * 1.05, d[k]));
		float back = head - way[k];
		float hot = back >= 0.0 ? glow * exp(-back / trail) : 0.0;
		vec3 col = rod(k, d[k], away[k], half_, px, hot);
		if (k == last && ending == 1) {
			vec2 q = vec2(dot(p - tip.xy, dir), dot(p - tip.xy, vec2(-dir.y, dir.x)));
			float e = kite(q, wide);
			over(sum, INK, ground * smoothstep(wide * 0.38, 0.0, e));
			float in_ = clamp(0.5 + (half_ - d[k]) / px, 0.0, 1.0);
			over(sum, col, in_);
			float side = dot(vec2(-dir.y, dir.x), vec2(-0.45, -0.89)) * sign(q.y);
			vec3 blade = mix(body[k] * (side > 0.0 ? 1.0 : 0.66), mix(core[k], vec3(1.0), hot), clamp(0.5 + (-e - wide * 0.26) / px, 0.0, 1.0));
			blade *= 1.0 - 0.10 * step(side, 0.0);
			over(sum, blade, clamp(0.5 - e / px, 0.0, 1.0));
		} else {
			over(sum, col, clamp(0.5 + (half_ - d[k]) / px, 0.0, 1.0));
		}
	}
	// which way the hand goes
	for (int i = 0; i < chevs; i++) {
		vec2 o = p - chev[i].xy;
		if (abs(o.x) + abs(o.y) > wide * 1.6) { continue; }
		vec2 q = vec2(dot(o, chev[i].zw), abs(dot(o, vec2(-chev[i].w, chev[i].z))));
		float bar = abs(q.x + q.y * 0.95 - h * 0.42) * 0.725 - wide * 0.125;
		bar = max(bar, q.y - h * 1.02);
		over(sum, INK, 0.88 * clamp(0.5 - bar / px, 0.0, 1.0));
	}
	// the stop between two signs: a diamond the line runs through
	if (knot.z > 0.0) {
		vec2 o = abs(p - knot.xy);
		float e = (o.x + o.y) * 0.7071 - wide * 0.74 * knot.z;
		over(sum, INK, ground * smoothstep(wide * 0.3, 0.0, e));
		over(sum, GOLD, clamp(0.5 - e / px, 0.0, 1.0));
		over(sum, vec3(1.0, 0.96, 0.80), clamp(0.5 - (e + wide * 0.34) / px, 0.0, 1.0));
	}
	// let go here: short rays of light all round the line's end
	if (ending == 3) {
		vec2 o = p - tip.xy;
		float turn = atan(o.y, o.x) / 6.28319 * 8.0 + 0.5;
		float one = (floor(turn)) * 0.785398;
		vec2 q = vec2(dot(o, vec2(cos(one), sin(one))), abs(dot(o, vec2(-sin(one), cos(one)))));
		float long_ = mod(floor(turn), 2.0) == 0.0 ? 2.75 : 2.25;
		float e = max(max(wide * 1.15 - q.x, q.x - wide * long_), q.y - wide * 0.26 * clamp((wide * long_ - q.x) / (wide * 1.1), 0.0, 1.0));
		over(sum, INK, ground * smoothstep(wide * 0.3, 0.0, e));
		over(sum, vec3(1.0, 0.95, 0.80), clamp(0.5 - e / px, 0.0, 1.0));
	}
	// held: the ring that closes round the wand's tip, and the time it takes
	if (ending == 2) {
		vec2 o = p - tip.xy;
		float e = length(o) - wide * 1.95;
		over(sum, INK, clamp(0.5 - e / px, 0.0, 1.0));
		float ring = abs(e + wide * 0.20) - wide * 0.20;
		over(sum, INK, ground * smoothstep(wide * 0.35, 0.0, ring));
		over(sum, mix(body[last], core[last], clamp(0.5 - (ring + wide * 0.11) / px, 0.0, 1.0)), clamp(0.5 - ring / px, 0.0, 1.0));
		vec2 a = abs(o);
		float glass = max(a.x * 0.80 - a.y * 0.60 - wide * 0.07, a.y - wide * 0.86);
		over(sum, core[last], clamp(0.5 - glass / px, 0.0, 1.0));
	}
	// here the wand touches down
	if (star.z > 0.0) {
		vec2 o = p - star.xy;
		float r = wide * 2.0 * star.z;
		over(sum, INK, max(ground, 0.8) * smoothstep(wide * 0.55, wide * 0.10, star_far(o, r)));
		over(sum, GOLD, clamp(0.5 - star_far(o, r) / px, 0.0, 1.0));
		over(sum, vec3(1.0, 0.98, 0.88), clamp(0.5 - star_far(o, r * 0.58) / px, 0.0, 1.0));
	}
	// the comet
	if (glow > 0.0 && head > -1e5) {
		for (int i = 1; i < count; i++) {
			if (fract(pts[i].w) > 0.25 || head < pts[i - 1].z || head > pts[i].z) { continue; }
			vec2 at = mix(pts[i - 1].xy, pts[i].xy, (head - pts[i - 1].z) / max(pts[i].z - pts[i - 1].z, 1e-4));
			float l = length(p - at);
			over(sum, vec3(1.0, 0.93, 0.66), glow * 0.55 * exp(-pow(l / (wide * 0.95), 2.0)));
			over(sum, vec3(1.0), glow * clamp(0.5 + (wide * 0.50 - l) / px, 0.0, 1.0));
			break;
		}
	}
	return sum;
}
