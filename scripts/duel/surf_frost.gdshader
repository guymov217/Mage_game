shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

instance uniform vec3 channel;
instance uniform float progress;
varying vec3 ice;

void vertex() {
	bool star = channel.z > 1.5;
	float radius = channel.y;
	float span = channel.x;
	float seed = UV.y;
	float reach = star ? length(VERTEX.xz) : (0.5+0.5*VERTEX.z);
	// All ground facets appear at contact. Spines sprout behind a moving
	// freezing front then sink just before the slick melts.
	float height = VERTEX.y;
	float growth = smoothstep(.0,.125,progress - .105*reach);
	float melt = smoothstep(.78,1.0,progress + seed*.055);
	if (!star) {
		VERTEX.z = clamp(VERTEX.z, -1., 1.);
		float z = VERTEX.z * (0.5*span + radius);
		float cap = max(0.0, abs(z) - 0.5*span) / radius;
		VERTEX.x = clamp(VERTEX.x, -1., 1.) * sqrt(max(0.0, 1.0 - cap*cap));
	} else {
		VERTEX.xz /= max(1.,reach);
	}
	VERTEX.y *= (.15+.85*growth)*(1.0-melt);
	ice = vec3(reach, height, growth);
}

void fragment() {
	float seed = UV.y;
	float d = ice.x;
	float u = ice.z;
	float flash = 1.0-smoothstep(.0,.15,abs(d-fract(progress*1.7)*1.48+.25));
	float fade = 1.-smoothstep(.79,1.0,progress + seed*.055);
	float wink = pow(.5+.5*cos(seed*53.+progress*21.),12.);
	vec3 color = mix(COLOR.rgb*COLOR.rgb, COLOR.rgb, .34);
	float alpha;
	if (UV.x < 1.5) {
		bool scattered = UV.x > .5;
		float channel_cut = sin(18.*d+seed*4.)*.06;
		alpha = scattered ? (.24 + .19*seed) : (.66 + .13*seed);
		color *= (.73 + .24*seed + channel_cut);
		color += vec3(.10,.21,.28)*flash + .035*wink;
	} else {
		float crest = smoothstep(.08,.34,ice.y);
		alpha = .84+.13*crest;
		color += vec3(.17,.18,.20)*crest + vec3(.19,.32,.40)*flash + .13*wink;
	}
	ALBEDO = color;
	ALPHA = alpha*fade*(.63+.37*u);
}
