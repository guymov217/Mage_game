// Ordan air beam's refraction tube (BeamFx, scripts/ordan/vfx/beam_fx.gd; bible 4.3 "air = a refraction tube with 2 spiral
// ribbons", 1.1 Distortion: air and telekinesis only, in a bounded mesh). An open cylinder round the beam (radius = the
// body's), drawn from the inside and out: the screen behind it is bent across the tube's axis, strongest where the tube's
// surface turns away from the eye (its silhouette) and nothing where it faces the eye, so the tube shows as two bent edges
// with a clear middle, never a grey rod. The bend is cut into rings along the beam that scroll with the school's flow and
// step on the 15 Hz texture clock (voxel-native: the shimmer steps). Off at low graphics (BeamFx hides it).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float px = 0.012;               // screen offset (UV units) at strength 1 (data/vfx.json vfx.distort.px)
uniform float strength = 0.9;           // bible 2.2 air: 0.9 of the TK lens
uniform float ring_m = 0.25;            // the bend's rings along the beam (m)
uniform float ring_share = 0.6;         // the share of each ring that bends
instance uniform float len_m = 1.0;
instance uniform float flow = 0.0;
instance uniform float tstep = 0.0;
instance uniform float fade = 1.0;

varying float along;

void vertex() {
	along = (VERTEX.y + 0.5) * len_m;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ring = step(fract((along - flow) / ring_m + tstep * 0.25), ring_share);
	vec2 dir = normalize(NORMAL.xy + vec2(0.0001));
	vec2 off = dir * rim * rim * ring * strength * px * fade;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALBEDO = bg;
	ALPHA = clamp(rim * ring * fade, 0.0, 1.0);
}
