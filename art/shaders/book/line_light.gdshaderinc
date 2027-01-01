// A line of light (ink_line.gd): the school's colour, glowing white along its middle, and in that middle darts of light that fly
// the way the hand goes. The outer edge stays as sharp as a letter's. COLOR.a says what it is: 1 a line that is drawn,
// 0.8 a shape of light (star, spear), 0.5 flat.
uniform float half_ = 7.0;       // half the line's width
uniform float head = 0.0;        // where the hand's light is on its way along the line, in the line's own units
uniform float glow = 0.0;        // 0: there is none
uniform float trail = 90.0;
uniform float flow = 0.0;        // how many darts pass a place in a second

vec4 light_at(vec4 edge, vec4 tint, float time) {
	vec3 in_ = clamp(0.5 - edge.xyz / max(fwidth(edge.xyz), vec3(1e-4)), 0.0, 1.0);
	float cover = min(in_.x, min(in_.y, in_.z));
	vec3 c = tint.rgb;
	if (tint.a > 0.65) {
		float t = -max(edge.x, max(edge.y, edge.z)) / half_;
		float soft = max(fwidth(t), 1e-3);
		c = mix(c * 0.72, c, smoothstep(0.05, 0.34, t));
		c = mix(c, mix(c, vec3(1.0), 0.45), smoothstep(0.35, 1.0, t));
		if (tint.a > 0.9 && edge.w > -500.0) {
			float f = fract(edge.w / (half_ * 9.0) - time * flow);
			float wide = f < 0.80 ? mix(0.06, 0.52, f / 0.80) : 0.52 * (1.0 - f) / 0.20;
			float dart = clamp(0.5 + (t - 1.0 + wide) / soft, 0.0, 1.0) * smoothstep(0.0, 0.35, f);
			c = mix(c, mix(tint.rgb, vec3(1.0), 0.88), dart);
			float back = head - edge.w;
			if (glow > 0.0 && back >= 0.0) {
				c = mix(c, vec3(1.0, 0.97, 0.86), glow * exp(-back / trail) * smoothstep(0.10, 0.5, t));
			}
		}
	}
	return vec4(c, cover);
}
