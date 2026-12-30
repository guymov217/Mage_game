shader_type spatial;
render_mode specular_schlick_ggx;
// A person of the academy (docs/tech/academy_people.md, scripts/ordan/hub/academy_person.gd): one mesh, posed here (both
// arms at the shoulder and the elbow, the head, the back, the feet and the robe over them as he walks, the eyelids) and painted from his own colours.
//   CUSTOM0  the tile's corner on the fine grid (xyz) and its colour slot (+128: the head's own grid, +64: the other arm)
//   CUSTOM1  how far the corner goes with the arm, the forearm, the head, the skirt
//   COLOR    the tile's own shade, the shade the shape lies in, the folds' shade

uniform vec3 paint[23] : source_color;
uniform vec3 shoulder;
uniform vec3 elbow;
uniform vec3 neck;
uniform float tall = 1.0;
uniform float grain : hint_range(0.0, 0.5) = 0.17;
uniform float tile_edge : hint_range(0.0, 0.5) = 0.13;
uniform float glow = 2.4;
uniform float fill : hint_range(0.0, 1.0) = 0.15;    // the little light the cloth keeps in the shade of the night
uniform float blink_s = 4.3;
uniform vec3 shoulder2;
uniform vec3 elbow2;

instance uniform vec4 arm_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 elbow_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 arm2_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 elbow2_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec2 gaze = vec2(0.0);             // the head's yaw and pitch
instance uniform vec4 gait = vec4(0.0);             // the stride's phase, how much he walks, half a step (m), the breath
instance uniform vec4 spine = vec4(0.0);            // the back's pitch, yaw, roll, and the weight on one leg
instance uniform float who = 0.0;

const float STANCE = 0.6;                           // (scripts/ordan/hub/people_motion.gd)

varying flat int slot;
varying vec3 tile;
varying vec3 shade;

vec3 turn(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

vec4 part(vec4 q, float k) {
	return normalize(mix(vec4(0.0, 0.0, 0.0, 1.0), q, k));
}

vec4 euler(vec3 e) {                                // yaw, then pitch, then roll, as Godot's
	vec3 c = cos(e * 0.5), s = sin(e * 0.5);
	return vec4(s.x * c.y * c.z + c.x * s.y * s.z, c.x * s.y * c.z - s.x * c.y * s.z, c.x * c.y * s.z - s.x * s.y * c.z, c.x * c.y * c.z + s.x * s.y * s.z);
}

// Where a foot is in its stride: ahead of the hip (in half steps), above the floor (0..1), and how it is tipped (heel up +).
vec3 foot(float at) {
	float f = fract(at);
	if (f < STANCE) {
		float k = f / STANCE;                       // on the floor: it stays, he goes on
		return vec3(1.0 - 2.0 * k, 0.0, 0.62 * smoothstep(0.72, 1.0, k) - 0.24 * (1.0 - smoothstep(0.0, 0.16, k)));
	}
	float k = (f - STANCE) / (1.0 - STANCE);
	float e = k * k * (3.0 - 2.0 * k);
	return vec3(2.0 * e - 1.0, sin(PI * k), mix(0.62, -0.24, smoothstep(0.0, 0.8, k)));
}

void vertex() {
	vec4 lat = CUSTOM0 * 255.0;
	slot = int(lat.w + 0.5);
	if (slot >= 128) {
		slot -= 128;
	}
	bool other = slot >= 64;
	if (other) {
		slot -= 64;
	}
	tile = lat.xyz;
	shade = COLOR.rgb;
	vec4 b = CUSTOM1;
	float high = VERTEX.y / tall;                   // (as he stands: what is bent below never asks where it has been moved to)
	bool arm = b.x > 0.004 || b.y > 0.004;
	if (arm) {
		vec3 el = other ? elbow2 : elbow;
		vec3 sh = other ? shoulder2 : shoulder;
		vec4 q = part(other ? elbow2_turn : elbow_turn, b.y);
		VERTEX = el + turn(q, VERTEX - el);
		NORMAL = turn(q, NORMAL);
		q = part(other ? arm2_turn : arm_turn, b.x);
		VERTEX = sh + turn(q, VERTEX - sh);
		NORMAL = turn(q, NORMAL);
	}
	if (b.z > 0.004) {
		float cy = cos(gaze.x * 0.5), sy = sin(gaze.x * 0.5), cp = cos(gaze.y * 0.5), sp = sin(gaze.y * 0.5);
		vec4 q = vec4(cy * sp, sy * cp, -sy * sp, cy * cp);
		VERTEX = neck + turn(q, VERTEX - neck);
		NORMAL = turn(q, NORMAL);
	}
	bool boot = slot == 13 || (slot == 7 && high < 0.03);
	float go = gait.y;
	float up = (arm || b.z > 0.5) ? 1.0 : smoothstep(0.88, 1.32, high);      // how far up the back it hangs
	if (up > 0.0) {
		vec3 hip = vec3(0.0, 0.95 * tall, 0.0);
		vec4 q = euler(spine.xyz * up);
		VERTEX = hip + turn(q, VERTEX - hip);
		NORMAL = turn(q, NORMAL);
		// The chest fills.
		float chest = up * (1.0 - smoothstep(1.36, 1.46, high)) * (arm ? 0.0 : 1.0);
		VERTEX.z += 0.005 * gait.w * chest * step(0.0, NORMAL.z);
	}
	vec3 one = foot(gait.x), two = foot(gait.x + 0.5);
	if (boot) {
		float side = sign(VERTEX.x);
		vec3 f = side > 0.0 ? one : two;
		vec3 ankle = vec3(side * 0.08, 0.075, -0.01) * tall;
		float tip = f.z * go * smoothstep(0.05, 0.26, gait.z / tall) * (1.0 - smoothstep(0.1, 0.24, high));
		float ct = cos(tip), st = sin(tip);
		vec3 p = VERTEX - ankle;
		p.yz = vec2(ct * p.y - st * p.z, st * p.y + ct * p.z);
		VERTEX = ankle + p;
		NORMAL.yz = vec2(ct * NORMAL.y - st * NORMAL.z, st * NORMAL.y + ct * NORMAL.z);
		// The leg hangs from the hip: its top goes less far than its foot.
		VERTEX.z += f.x * gait.z * go * (1.0 - max(0.0, high - 0.07) / 0.9);
		VERTEX.y += go * (f.y * 0.075 + (0.15 * max(st, 0.0) + 0.05 * max(-st, 0.0))) * tall;
	} else {
		// The body rises over the standing leg, sinks between steps and leans over the foot that holds it.
		float lift = 0.014 * cos(2.0 * TAU * (gait.x - 0.3)) - 0.012;
		float over = 0.02 * cos(TAU * (gait.x - 0.3)) * go + 0.035 * spine.w;
		float hips = smoothstep(0.1, 0.9, high);
		VERTEX.y += lift * go * tall * smoothstep(0.0, 0.5, high);
		VERTEX.x += over * tall * hips;
		if (!arm && b.w > 0.004) {
			// The hips turn with the leading leg, and the legs push the cloth before them and drag it after.
			float a = -0.1 * cos(TAU * gait.x) * go * smoothstep(0.3, 0.9, high) * (1.0 - up);
			VERTEX.xz = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * VERTEX.xz;
			float w = go * (1.0 - smoothstep(0.55, 0.95, high));
			float reach = 1.0 - high / 0.95;
			for (int i = 0; i < 2; i++) {
				float side = i == 0 ? 1.0 : -1.0;
				vec3 f = i == 0 ? one : two;
				float leg = f.x * gait.z * reach;
				float off = (VERTEX.x / tall - side * 0.085) / 0.125;
				float near = exp(-off * off) * w;
				float front = max(0.0, leg + 0.1 * tall - VERTEX.z) * smoothstep(-0.02, 0.1, VERTEX.z / tall);
				float back = max(0.0, VERTEX.z - (leg - 0.1 * tall)) * smoothstep(-0.02, 0.1, -VERTEX.z / tall);
				VERTEX.z += (front - back) * near;
				VERTEX.y += f.y * 0.03 * near * reach * tall;
			}
			VERTEX.z -= 0.05 * w * reach * smoothstep(0.1, 0.3, gait.z) * tall;
			VERTEX.x += (0.012 * b.w * b.w + 0.012 * w * reach) * sin(TIME * 1.3 + who * 5.0 + VERTEX.z * 6.0);
		}
	}
}

void fragment() {
	// The tile this point is on, and how near its rim: the one coordinate that stands still is the way the tile faces.
	vec3 q = tile + 0.002;
	vec3 fw = fwidth(tile);
	vec3 cell = floor(q);
	float seed = fract(sin(dot(cell, vec3(21.52, 16.42, 37.216))) * 837.132);
	vec3 rim = min(fract(q), 1.0 - fract(q));
	rim = mix(rim, vec3(1.0), step(fw, vec3(max(fw.x, max(fw.y, fw.z)) * 0.02)));
	float near = 1.0 - smoothstep(0.25, 0.8, max(fw.x, max(fw.y, fw.z)));
	float line = 1.0 - smoothstep(0.0, 0.13, min(rim.x, min(rim.y, rim.z)));
	int s = slot;
	float own = shade.r * 1.9922;
	if (s >= 5 && s <= 7 && FRAGCOORD.w > 0.0) {
		float t = fract(TIME / (blink_s + who) + who * 7.31);
		if (t < 0.03 && s != 7) {
			s = 0;
			own = 0.72;
		}
	}
	vec3 c = paint[s] * own * (shade.b * 1.9922);
	c *= 1.0 + grain * (seed - 0.5) * mix(0.35, 1.0, near);
	c *= 1.0 - tile_edge * line * near;
	float hollow = mix(0.38, 1.0, shade.g);
	c *= mix(vec3(hollow), vec3(1.0), vec3(0.12, 0.0, 0.05) * (1.0 - hollow));
	ALBEDO = c;
	AO = hollow;
	bool metal = s == 19;
	ROUGHNESS = metal ? 0.38 : (s == 5 || s == 7 ? 0.25 : (s <= 1 ? 0.62 : 0.88));
	SPECULAR = metal ? 0.8 : (s == 5 || s == 7 ? 0.6 : 0.25);
	METALLIC = metal ? 0.45 : 0.0;
	EMISSION = c * (s == 20 ? glow : fill * shade.g);
	if (s <= 1) {
		BACKLIGHT = vec3(0.16, 0.05, 0.03);
	}
}
