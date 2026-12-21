shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

instance uniform vec3 channel;
instance uniform float progress;
varying vec4 water;
varying float drop;

float hash_cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex(){
	float span = channel.x;
	float radius = channel.y;
	float half_length = 0.5 * span + radius;
	float p = progress;
	float alive = 1.0 - smoothstep(.80, 1.0, p);
	drop = 0.0;
	if (UV.x > 0.5) {
		float t = fract(UV.y * 13.8 + p * 2.65);
		float peak = .13 + .24 * fract(UV.y * 33.2);
		VERTEX.y += (0.07 + 4.0*t*(1.0-t)*peak)*alive;
		VERTEX.z += t * 0.27;
		VERTEX.x *= 0.80 + 0.20*t;
		drop = pow(sin(3.14159*t), .4);
	}
	float z = VERTEX.z * half_length;
	float end = max(0.0, abs(z) - span*0.5) / radius;
	float w = sqrt(max(0.0, 1.0 - end*end));
	float x = VERTEX.x;
	// Breaking edges feed small lateral streams. Crests are curved across
	// the channel and travel towards its far end rather than expanding.
	float flow = z - p*4.16;
	float bend = sin(3.8*z + x*2.3 - p*4.7);
	float meander = .10*bend + .064*sin(6.5*flow + x*3.7);
	float width = .85 + .085*sin(8.6*z + x*4.2 - p*6.5) + .064*sin(15.7*z - 12.0*p + x);
	VERTEX.x = clamp(x*width + meander*(1.0-x*x), -1.0, 1.0)*w;
	float run = flow + .34*x*x + .07*sin(5.2*x - 4.4*flow);
	float peak = 0.5 + 0.5*cos(run*5.1);
	float curl = pow(peak, 4.4);
	float edge = 1.0-smoothstep(.75,1.0,abs(x));
	float height = .028 + .043*sin(3.1*run)*sin(3.1*run);
	height += curl*(.14 + .065*bend) + pow(abs(x),3.5)*.076;
	if (UV.x < .5) {
		VERTEX.y = height * alive * w * (.24+.76*edge);
		// Keep the crest displacement inside the straight section so
		// projecting the hemispherical tips cannot overshoot the hitbox.
		float free_span = max(0., span*.5 - abs(z));
		VERTEX.z += clamp(.108 * curl - .034, -free_span, free_span) / half_length;
	}
	water = vec4(x, run, VERTEX.y, bend);
}

void fragment(){
	float x = water.x;
	float run = water.y;
	vec2 q = vec2(x*6.4, run*5.3);
	float seed = hash_cell(floor(q));
	float rough = sin(x*20. + run*8.)*.045 + seed*.08;
	float peak = cos(5.1*run) + rough;
	float broken = .58 + .4 * sin(x*15. - run*5.);
	float edge = smoothstep(.75,1.0,abs(x) + rough);
	float breaker = smoothstep(.89,1.055,peak);
	float froth = max(breaker*(.60 + .39*broken), edge*(.41+.35*broken));
	float bubbles = step(.71,seed)*(1.-smoothstep(.06,.24,length(fract(q)-.50)));
	vec3 slope = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float glint = pow(abs(dot(slope,normalize(vec3(.14,.6,.75)))),10.);
	float streak = sin(28.*x + sin(run*6.3)*1.7 + water.w*4.1);
	vec3 col = mix(vec3(.006,.035,.18),vec3(.014,.37,.66),clamp(water.z*2.55+.14+.12*streak+.13*glint,0.,1.));
	col += vec3(.07,.21,.26)*glint;
	col = mix(col,vec3(.51,.98,1.),max(bubbles,froth));
	float dissolve = 1.0-smoothstep(.81,1.0,progress+.024*seed);
	float a = .62 + .26*max(froth,bubbles);
	if (UV.x>.5) {
		col = COLOR.rgb;
		a = drop;
	}
	ALBEDO = col;
	ALPHA = a*dissolve;
}
