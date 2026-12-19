// Ordan distortion (FxDistort, scripts/ordan/vfx/fx_distort.gd), bible 1.1: air and telekinesis only, and heat shimmer above
// great fire. A bounded camera-facing quad that bends the screen behind it; the offset falls to zero at its edge, so there
// is never a visible boundary. Modes: 0 heat haze (rising stepped shimmer), 1 pressure ring (an expanding ring that pushes
// outward), 2 telekinetic lens (swirl and pull; its heart darkens the world behind it, the only school that does), 3 gust
// (air, fix round 1: the pressure band cut into `arcs` open arcs of `arc_deg` that turn by `spin` (turns) as they spread:
// a spiral of pushed air, never a closed ring, so at 12 m it reads neither as a reticle nor as telekinesis's lens).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int mode = 0;
instance uniform float strength = 1.0;
uniform float px = 0.012;
instance uniform float ring_r = 0.5;              // the ring's radius as a fraction of the quad's half size (mode 1)
uniform float ring_w = 0.12;
uniform float darken = 0.45;             // the lens heart: background x this (mode 2)
instance uniform float fade = 1.0;
uniform vec4 rim : source_color = vec4(0.0);
uniform float ring_cover = 0.35;
uniform float arcs = 3.0;                // mode 3: open arcs round the gust
uniform float arc_deg = 80.0;            // mode 3: each arc's span
instance uniform float spin = 0.0;       // mode 3: the arcs' turn so far (turns)         // mode 1: how much of the bent copy shows (the copy never matches the frame's tone exactly)

void vertex() {
	// Face the camera (a billboard that keeps its world size).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float edge = 1.0 - smoothstep(0.6, 1.0, r);
	vec2 off = vec2(0.0);
	float dk = 1.0;
	vec3 add = vec3(0.0);
	float k = strength * fade * px;
	if (mode == 0) {
		float tq = floor(TIME * 15.0) / 15.0;
		off = vec2(sin(p.y * 14.0 + tq * 9.0), cos(p.x * 11.0 - tq * 7.0)) * k * edge * (0.5 + 0.5 * (1.0 - UV.y));
	} else if (mode == 1) {
		float band = 1.0 - smoothstep(0.0, ring_w, abs(r - ring_r));
		off = (r > 0.0001 ? p / r : vec2(0.0)) * band * k * 2.0;
		add = rim.rgb * rim.a * band * fade;
	} else if (mode == 3) {
		// (each arc also winds outward a little along its length: a gust's arm, not a broken circle)
		float ang = atan(p.y, p.x) / 6.2831853 + spin;
		float seg = fract(ang * arcs);
		float span = arc_deg / (360.0 / arcs);
		float on = step(seg, span) * smoothstep(0.0, 0.08, seg) * (1.0 - smoothstep(span - 0.08, span, seg));
		float rr = ring_r * (0.85 + 0.3 * seg / max(span, 0.001));
		float band = (1.0 - smoothstep(0.0, ring_w, abs(r - rr))) * on;
		off = (r > 0.0001 ? p / r : vec2(0.0)) * band * k * 2.0;
		add = rim.rgb * rim.a * band * fade;
	} else {
		float a = (1.0 - r) * 2.2 * strength;
		mat2 sw = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		vec2 q = sw * p * (0.75 + 0.25 * r);
		off = (q - p) * 0.5 * edge * fade;
		dk = mix(1.0, darken, (1.0 - smoothstep(0.0, 0.62, r)) * fade);
		float band = 1.0 - smoothstep(0.0, 0.06, abs(r - 0.62));
		add = rim.rgb * rim.a * band * fade;
	}
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALBEDO = bg * dk + add;
	// (the copy of the screen never matches the frame exactly (tone, glow): the quad shows only where it bends, fading
	// to nothing round it, so it never reads as a grey disc or a reticle)
	float cover = edge;
	if (mode == 1) {
		cover = 1.0 - smoothstep(0.0, ring_w * 1.5, abs(r - ring_r));
	} else if (mode == 3) {
		float ang2 = atan(p.y, p.x) / 6.2831853 + spin;
		float seg2 = fract(ang2 * arcs);
		float span2 = arc_deg / (360.0 / arcs);
		float rr2 = ring_r * (0.85 + 0.3 * seg2 / max(span2, 0.001));
		cover = step(seg2, span2) * (1.0 - smoothstep(0.0, ring_w * 1.5, abs(r - rr2)));
	}
	ALPHA = clamp(cover * fade * (mode == 1 || mode == 3 ? ring_cover : 1.0), 0.0, 1.0);
}
