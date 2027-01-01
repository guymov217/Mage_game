// A line of light (ink_line.gd), cut as the floor sigils are cut (docs/style/rune_sigils.md): two flat faces that meet in a ridge, the one
// towards the lamp pale, the other in the school's full colour. Along it the light lies in blocks, no two quite alike, and runs in waves
// the way the hand goes, the brightest block in front. The outer edge stays as sharp as a letter's. COLOR.a says what it is: 1 a line
// that is drawn, 0.8 a cut shape (spear, ring), 0.5 flat.
uniform float half_ = 7.0;       // half the line's width
uniform float head = 0.0;        // where the hand's light is on its way along the line, in the line's own units
uniform float glow = 0.0;        // 0: there is none
uniform float trail = 90.0;
uniform float flow = 0.0;        // how many waves pass a place in a second

vec4 light_at(vec4 edge, vec4 tint, float time) {
	vec3 in_ = clamp(0.5 - edge.xyz / max(fwidth(edge.xyz), vec3(1e-4)), 0.0, 1.0);
	float cover = min(in_.x, min(in_.y, in_.z));
	vec3 c = tint.rgb;
	if (tint.a > 0.65) {
		float deep = max(edge.x, max(edge.y, edge.z));
		float t = -deep / half_;
		vec2 out_ = vec2(dFdx(deep), dFdy(deep));
		float face = dot(out_ / max(length(out_), 1e-5), normalize(vec2(-0.55, -0.83)));
		vec3 pale = mix(c, vec3(1.0), 0.52);
		vec3 full = c * 0.90;
		float lit = smoothstep(-0.12, 0.12, face);
		c = mix(full, pale, lit);
		c = mix(c, tint.rgb * 0.62, (1.0 - smoothstep(0.10, 0.24, t)) * (1.0 - lit));          // (the foot of the dark face)
		if (tint.a > 0.9 && edge.w > -500.0) {
			float long = half_ * 1.55;
			float b = floor(edge.w / long);
			float n = fract(sin(b * 12.9898 + 4.0) * 43758.5453);
			c *= 0.90 + 0.16 * n;
			float wave = fract(b / 8.0 - floor(time * flow * 8.0) / 8.0 + 0.001);
			wave = wave * wave;
			c = mix(c, mix(tint.rgb, vec3(1.0), mix(0.55, 0.96, lit)), wave * 0.88);
			float back = head - edge.w;
			if (glow > 0.0 && back >= 0.0) {
				c = mix(c, vec3(1.0, 0.97, 0.86), glow * exp(-back / trail) * 0.9);
			}
		}
	}
	return vec4(c, cover);
}
