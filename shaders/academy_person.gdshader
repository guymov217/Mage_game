shader_type spatial;
render_mode specular_schlick_ggx;
// A person of the academy (docs/tech/academy_people.md, scripts/ordan/hub/academy_person.gd): one mesh, posed here (the free
// arm at the shoulder and the elbow, the head, the skirt as he walks, the eyelids) and painted from his own colours.
//   CUSTOM0  the tile's corner on the fine grid (xyz) and its colour slot (+128: the head's own grid)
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
uniform float stride = 0.06;

instance uniform vec4 arm_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec4 elbow_turn = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec2 gaze = vec2(0.0);             // the head's yaw and pitch
instance uniform float step_phase = 0.0;
instance uniform float who = 0.0;

varying flat int slot;
varying vec3 tile;
varying vec3 shade;

vec3 turn(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

vec4 part(vec4 q, float k) {
	return normalize(mix(vec4(0.0, 0.0, 0.0, 1.0), q, k));
}

void vertex() {
	vec4 lat = CUSTOM0 * 255.0;
	slot = int(lat.w + 0.5);
	if (slot >= 128) {
		slot -= 128;
	}
	tile = lat.xyz;
	shade = COLOR.rgb;
	vec4 b = CUSTOM1;
	if (b.y > 0.004) {
		vec4 q = part(elbow_turn, b.y);
		VERTEX = elbow + turn(q, VERTEX - elbow);
		NORMAL = turn(q, NORMAL);
	}
	if (b.x > 0.004) {
		vec4 q = part(arm_turn, b.x);
		VERTEX = shoulder + turn(q, VERTEX - shoulder);
		NORMAL = turn(q, NORMAL);
	}
	if (b.z > 0.004) {
		float cy = cos(gaze.x * 0.5), sy = sin(gaze.x * 0.5), cp = cos(gaze.y * 0.5), sp = sin(gaze.y * 0.5);
		vec4 q = vec4(cy * sp, sy * cp, -sy * sp, cy * cp);
		VERTEX = neck + turn(q, VERTEX - neck);
		NORMAL = turn(q, NORMAL);
	}
	if (b.w > 0.004) {
		float side = clamp(VERTEX.x / (0.09 * tall), -1.0, 1.0);
		float w = b.w * b.w;
		VERTEX.z += step_phase * side * w * stride * (slot == 13 || slot == 7 ? 2.2 : 1.0);
		VERTEX.y += max(0.0, step_phase * side) * w * stride * (slot == 13 || slot == 7 ? 0.9 : 0.12);
		VERTEX.x += 0.012 * w * sin(TIME * 1.3 + who * 5.0 + VERTEX.z * 6.0);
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
