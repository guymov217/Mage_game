shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Doves turning over the arena (Arena._build_birds): one MultiMesh, each bird's circle in its custom data (x: where on it it starts, y: the circle's radius, z: its height, w: how fast it goes round and which way).
// The instances' own transforms are the identity and the node sits at the origin, so the model space is the world's; the bird is put on its circle here, nose along the way it goes, its wings beating.

varying vec3 tone;

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float rad = INSTANCE_CUSTOM.y;
	float hgt = INSTANCE_CUSTOM.z;
	float spd = INSTANCE_CUSTOM.w;
	float a = ph + TIME * spd;
	vec3 pos = vec3(sin(a) * rad, hgt + sin(a * 2.7 + ph * 3.0) * 1.8, cos(a) * rad);
	vec3 fwd = normalize(vec3(cos(a), 0.0, -sin(a)) * sign(spd));
	vec3 right = vec3(-fwd.z, 0.0, fwd.x);
	float flap = sin(TIME * (7.5 + fract(ph * 7.0) * 3.0) + ph * 9.0);
	vec3 v = VERTEX;
	v.y += abs(v.x) * 0.7 * flap;
	VERTEX = pos + right * v.x + vec3(0.0, 1.0, 0.0) * v.y + fwd * v.z;
	tone = mix(vec3(0.97, 0.96, 0.92), vec3(0.58, 0.56, 0.52), step(0.82, fract(ph * 5.31)));
}

void fragment() {
	ALBEDO = tone;
}
