// Ordan telekinesis beam's dark lens hearts (BeamFx, scripts/ordan/vfx/beam_fx.gd; bible 4.3 "TK = a chain of lens rings",
// 2.2 / 2.3: telekinesis is the only school whose heart is darker than what is behind it). One disc inside every lens ring,
// in the ring's own plane: the screen behind it is pulled toward the centre with a stepped swirl and darkened to `darken`
// (bible 2.2: 45%), in stepped bands (voxel-native: crisp steps, never a smooth blur). UV: (0, 0) at the disc's centre, its
// length 1 at the disc's edge, so the heart has no visible boundary where the bright rim cubes sit on it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float darken = 0.45;            // data/vfx.json vfx.distort.lens_darken
uniform float px = 0.012;               // data/vfx.json vfx.distort.px
uniform float pull = 1.0;               // data/vfx.json vfx.distort.strength.lens
uniform float bands = 4.0;              // the heart's stepped bands
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 0.0);
instance uniform float fade = 1.0;

void fragment() {
	float r = clamp(length(UV), 0.0, 1.0);
	float rq = ceil(r * bands) / bands;
	vec2 dir = length(UV) > 0.0001 ? UV / length(UV) : vec2(0.0);
	vec2 off = -dir * (1.0 - rq) * pull * px * fade;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	float dk = mix(1.0, darken, (1.0 - rq * rq) * fade);
	ALBEDO = bg * dk + tint.rgb * tint.a * (1.0 - rq) * fade;
}
