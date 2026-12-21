shader_type spatial;
render_mode unshaded, shadows_disabled;

void vertex(){
	float seed = float(INSTANCE_ID)*11.871;
	VERTEX.x += 0.41*sin(seed+0.32*TIME);
	VERTEX.y += 0.56*cos(seed*0.32+0.18*TIME);
	VERTEX.z += 0.23*sin(2.8*seed+0.5*TIME);
}

void fragment(){
	ALBEDO = vec3(0.55,0.40,0.24);
}
