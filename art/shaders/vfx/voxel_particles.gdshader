// Ordan effect voxels: the GPU process shader of VoxelEmitter (scripts/ordan/vfx/voxel_emitter.gd).
// docs/style/spell_vfx_bible.md 1.2: cubes in three sizes (S/M/L mixed, never uniform), lifetimes varied +-40%, L "hero"
// pieces living twice as long, spin (optionally stepped: earth turns in 90 degree steps), a stepped-position option
// (motion held at a texture rate), energy faded as f^2 and alpha as f (C1), grown in and shrunk out over a few frames (C4).
// Particle data: CUSTOM = (age, age / life, life, random); USERDATA1 = (true position, last step); USERDATA2 = (base colour,
// size); USERDATA3 = (spin rate, phase, axis id, stretch length). COLOR = (colour x energy x f^2, f).
shader_type particles;
render_mode disable_velocity, keep_data;

uniform int emit_shape = 0;              // 0 sphere, 1 ring (local XY, around +Z), 2 box, 3 disc (local XZ), 4 line (local -Z)
uniform vec3 emit_extents = vec3(0.05);  // sphere/ring/disc radius in x (ring thickness in y); box half extents; line length in z
uniform bool emit_surface = false;       // sphere and disc: from the rim only
uniform vec3 direction = vec3(0.0, 0.0, -1.0);
uniform float spread_deg = 30.0;
uniform vec2 speed = vec2(1.0, 2.0);
uniform float radial_speed = 0.0;        // added along the spawn offset (out of the centre; < 0 pulls in)
uniform vec3 gravity = vec3(0.0, -9.8, 0.0);
uniform float gravity_delay = 0.0;       // s before gravity takes hold (lifted stones hang, then drop)
uniform float damping = 0.0;
uniform vec3 voxel_sizes = vec3(0.025, 0.05, 0.1);
uniform vec3 voxel_mix = vec3(0.6, 0.3, 0.1);
uniform float hero_life_mult = 2.0;
uniform float life_var = 0.4;
uniform float life_base = 1.0;           // the base life (s); the node's lifetime is the longest a particle lives
uniform vec4 color_a : source_color = vec4(1.0);
uniform vec4 color_b : source_color = vec4(1.0);
uniform vec4 color_c : source_color = vec4(1.0);
uniform vec3 color_weights = vec3(1.0, 0.0, 0.0);
uniform float energy = 1.0;
uniform float fade_start = 0.5;          // life fraction where the energy fade begins
uniform vec2 spin_rps = vec2(0.0, 1.0);
uniform float rot_step_deg = 0.0;        // > 0: rotation snaps in steps (axis-aligned axes)
uniform float rot_step_s = 0.1;
uniform float pos_step_s = 0.0;          // > 0: the drawn position is held and updated at this period
uniform float stretch = 0.0;             // > 0: the cube is drawn as a streak along its velocity, this many s of path long
uniform float flicker_hz = 0.0;
uniform float flicker_amp = 0.0;
uniform float flicker_levels = 4.0;
uniform float grow_s = 0.05;
uniform float shrink_frac = 0.25;
uniform bool collide_floor = false;
uniform float floor_y = 0.0;
uniform float bounce = 0.25;
uniform float friction = 0.6;
uniform float hang = 1.0;                // x hold-in: 1 = moves freely; 0 = frozen in hitstop (set by the director)
uniform int sub_mode = 0;                // 0 none, 1 at death, 2 along the path (sub_rate per s)
uniform float sub_rate = 0.0;

uint hash(uint x) {
	x = ((x >> uint(16)) ^ x) * uint(73244475);
	x = ((x >> uint(16)) ^ x) * uint(73244475);
	x = (x >> uint(16)) ^ x;
	return x;
}

float rnd(inout uint s) {
	s = hash(s + uint(1013904223));
	return float(s & uint(0xffffff)) / 16777215.0;
}

mat3 axis_angle(vec3 axis, float a) {
	float c = cos(a);
	float s = sin(a);
	float t = 1.0 - c;
	vec3 n = normalize(axis);
	return mat3(
		vec3(t * n.x * n.x + c, t * n.x * n.y + s * n.z, t * n.x * n.z - s * n.y),
		vec3(t * n.x * n.y - s * n.z, t * n.y * n.y + c, t * n.y * n.z + s * n.x),
		vec3(t * n.x * n.z + s * n.y, t * n.y * n.z - s * n.x, t * n.z * n.z + c));
}

vec3 cone_dir(vec3 d, float spread, inout uint s) {
	vec3 n = normalize(d);
	vec3 up = abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 x = normalize(cross(up, n));
	vec3 y = cross(n, x);
	float ca = cos(radians(spread));
	float z = mix(1.0, ca, rnd(s));
	float phi = rnd(s) * 6.2831853;
	float r = sqrt(max(0.0, 1.0 - z * z));
	return normalize(n * z + x * (r * cos(phi)) + y * (r * sin(phi)));
}

void start() {
	uint s = hash(NUMBER * uint(747796405) + RANDOM_SEED);
	// The size class: S, M or L by the mix; L are the heroes (they live longer).
	float pick = rnd(s) * (voxel_mix.x + voxel_mix.y + voxel_mix.z);
	float cls = pick < voxel_mix.x ? 0.0 : (pick < voxel_mix.x + voxel_mix.y ? 1.0 : 2.0);
	float sz = cls < 0.5 ? voxel_sizes.x : (cls < 1.5 ? voxel_sizes.y : voxel_sizes.z);
	sz *= mix(0.85, 1.15, rnd(s));
	float life = life_base * (1.0 + life_var * (rnd(s) * 2.0 - 1.0));
	if (cls > 1.5) {
		life *= hero_life_mult;
	}
	// Where: the emission shape, in the emitter's frame.
	vec3 off = vec3(0.0);
	if (emit_shape == 0) {
		vec3 d = normalize(vec3(rnd(s) - 0.5, rnd(s) - 0.5, rnd(s) - 0.5) + vec3(0.0001));
		off = d * emit_extents.x * (emit_surface ? 1.0 : pow(rnd(s), 0.333));
	} else if (emit_shape == 1) {
		float a = rnd(s) * 6.2831853;
		off = vec3(cos(a), sin(a), 0.0) * (emit_extents.x + (rnd(s) - 0.5) * emit_extents.y);
	} else if (emit_shape == 2) {
		off = (vec3(rnd(s), rnd(s), rnd(s)) * 2.0 - 1.0) * emit_extents;
	} else if (emit_shape == 3) {
		float a = rnd(s) * 6.2831853;
		float r = emit_extents.x * (emit_surface ? 1.0 : sqrt(rnd(s)));
		off = vec3(cos(a) * r, 0.0, sin(a) * r);
	} else {
		off = vec3(0.0, 0.0, -emit_extents.z * rnd(s));
	}
	vec3 dir = cone_dir(direction, spread_deg, s);
	float v = mix(speed.x, speed.y, rnd(s));
	vec3 vel_local = dir * v + (length(off) > 0.0001 ? normalize(off) * radial_speed : vec3(0.0));
	mat3 eb = mat3(EMISSION_TRANSFORM[0].xyz, EMISSION_TRANSFORM[1].xyz, EMISSION_TRANSFORM[2].xyz);
	vec3 pos = RESTART_POSITION ? (EMISSION_TRANSFORM * vec4(off, 1.0)).xyz : TRANSFORM[3].xyz;
	if (RESTART_VELOCITY) {
		VELOCITY = eb * vel_local;
	}
	// The colour, by weight among the three.
	float wsum = color_weights.x + color_weights.y + color_weights.z;
	float cp = rnd(s) * max(wsum, 0.0001);
	vec3 base = cp < color_weights.x ? color_a.rgb : (cp < color_weights.x + color_weights.y ? color_b.rgb : color_c.rgb);
	float spin = mix(spin_rps.x, spin_rps.y, rnd(s)) * 6.2831853 * (rnd(s) < 0.5 ? -1.0 : 1.0);
	float axis_id = floor(rnd(s) * 2.999);
	float phase = rnd(s) * 6.2831853;
	CUSTOM = vec4(0.0, 0.0, life, rnd(s));
	USERDATA1 = vec4(pos, -1.0);
	USERDATA2 = vec4(base, sz);
	USERDATA3 = vec4(spin, phase, axis_id, cls);
	COLOR = vec4(base * energy, 1.0);
	TRANSFORM = mat4(vec4(sz * 0.001, 0.0, 0.0, 0.0), vec4(0.0, sz * 0.001, 0.0, 0.0), vec4(0.0, 0.0, sz * 0.001, 0.0), vec4(pos, 1.0));
}

void process() {
	float dt = DELTA * hang;
	CUSTOM.x += dt;
	float t = CUSTOM.x;
	float life = CUSTOM.z;
	float u = clamp(t / life, 0.0, 1.0);
	CUSTOM.y = u;
	if (t >= life) {
#ifndef ORDAN_NO_SUB_EMISSION
		if (sub_mode == 1) {
			emit_subparticle(TRANSFORM, VELOCITY * 0.2, vec4(1.0), vec4(0.0), FLAG_EMIT_POSITION | FLAG_EMIT_VELOCITY);
		}
#endif
		ACTIVE = false;
	}
	// Motion: gravity (after its delay), damping, the floor.
	vec3 p = USERDATA1.xyz;
	if (t > gravity_delay) {
		VELOCITY += gravity * dt;
	}
	VELOCITY *= max(0.0, 1.0 - damping * dt);
	p += VELOCITY * dt;
	float sz = USERDATA2.w;
	if (collide_floor && p.y < floor_y + sz * 0.5) {
		p.y = floor_y + sz * 0.5;
		if (VELOCITY.y < 0.0) {
			VELOCITY.y = -VELOCITY.y * bounce;
			VELOCITY.xz *= friction;
		}
	}
	USERDATA1.xyz = p;
#ifndef ORDAN_NO_SUB_EMISSION
	if (sub_mode == 2 && hang > 0.0) {
		uint ss = hash(NUMBER * uint(2654435761) + uint(t * 997.0));
		if (rnd(ss) < sub_rate * dt) {
			emit_subparticle(TRANSFORM, VELOCITY * 0.1, vec4(1.0), vec4(0.0), FLAG_EMIT_POSITION | FLAG_EMIT_VELOCITY);
		}
	}
#endif
	vec3 shown = p;
	if (pos_step_s > 0.0) {
		float k = floor(t / pos_step_s);
		if (k != USERDATA1.w) {
			USERDATA1.w = k;
		} else {
			shown = TRANSFORM[3].xyz;
		}
	}
	// Size: grown in over grow_s, shrunk out over the last shrink_frac of life (C4: no pops).
	float g = grow_s > 0.0 ? clamp(t / grow_s, 0.0, 1.0) : 1.0;
	float k_out = shrink_frac > 0.0 ? clamp((1.0 - u) / shrink_frac, 0.0, 1.0) : 1.0;
	float size = sz * g * k_out;
	// Rotation: spin, or snapped steps about an axis-aligned axis.
	mat3 rot;
	vec4 u3 = USERDATA3;
	if (stretch > 0.0 && length(VELOCITY) > 0.01) {
		vec3 z = normalize(VELOCITY);
		vec3 up = abs(z.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 x = normalize(cross(up, z));
		vec3 y = cross(z, x);
		float len = max(size, length(VELOCITY) * stretch);
		rot = mat3(x * size, y * size, z * len);
	} else {
		vec3 axis = u3.z < 0.5 ? vec3(1.0, 0.0, 0.0) : (u3.z < 1.5 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0));
		float a;
		if (rot_step_deg > 0.0) {
			a = radians(rot_step_deg) * floor(t / max(rot_step_s, 0.001)) * sign(u3.x);
		} else {
			axis = normalize(axis + vec3(0.37, 0.21, 0.13) * sin(u3.y));
			a = u3.y + u3.x * t;
		}
		rot = axis_angle(axis, a) * size;
	}
	TRANSFORM = mat4(vec4(rot[0], 0.0), vec4(rot[1], 0.0), vec4(rot[2], 0.0), vec4(shown, 1.0));
	// Energy: fade f, energy f^2 (C1); flicker quantised to a few levels at the texture rate.
	float f = 1.0 - smoothstep(fade_start, 1.0, u);
	float fl = 1.0;
	if (flicker_amp > 0.0) {
		float q = floor(t * 15.0) / 15.0;
		float w = sin(6.2831853 * flicker_hz * q + u3.y * 3.0);
		fl = 1.0 + flicker_amp * floor(w * flicker_levels + 0.5) / flicker_levels;
	}
	COLOR = vec4(USERDATA2.rgb * energy * fl * f * f, f);
}
