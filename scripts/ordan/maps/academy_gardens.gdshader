shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Flex is stored in metres, so wind travels through neighbouring patches
// without moving the roots or distorting the stone. No transparent layer.
varying vec3 dye;
varying vec2 plan;

void vertex() {
	plan = VERTEX.xz;
	float warmth = UV.y;
	float gust = sin(TIME*1.61 + dot(plan,vec2(1.8,0.94)));
	VERTEX.xz += vec2(0.103,-0.042)*gust*UV.x;
	float pulse = 0.93+0.07*sin(TIME*3.36+dot(plan,vec2(3.1,0.71)));
	dye = COLOR.rgb*COLOR.rgb*(0.72+warmth*pulse*2.25);
}

void fragment() {
	vec3 h = fract(floor(plan.xyx*17.0)*vec3(0.1031,0.1030,0.0973));
	h += dot(h, h.yzx + 33.33);
	float fleck = fract((h.x+h.y)*h.z);
	ALBEDO = dye*(0.89+0.21*fleck);
}
