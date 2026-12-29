extends MeshInstance3D
## One folded wing intrudes from one margin, below the pen and sight.
## No global blindness, camera shake or overlay on another player's view.
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float edge = 1.0;
uniform float ink = 0.65;
void vertex() { POSITION=vec4(VERTEX.xy*2.0,1.0,1.0); }
void fragment() {
	vec2 p=floor(SCREEN_UV*vec2(120.0,68.0))/vec2(120.0,68.0);
	float x=(p.x-0.5)*edge;
	float y=abs(p.y-0.49);
	float fold=fract((p.y+0.42*x)*10.0);
	float wing=0.186+y*y*1.34+0.066*fold;
	float band=smoothstep(wing,wing+0.024,x);
	ALBEDO=mix(vec3(0.069,0.025,0.119),vec3(0.64,0.39,0.96),step(0.81,fold));
	ALPHA=band*ink;
}
"""


func place(c: Node,f: Fighter,s: float) -> void:
	mesh = QuadMesh.new()
	custom_aabb = AABB(Vector3.ONE*-1000.0,Vector3.ONE*2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = MagisterCam.caster_layer(f.slot)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = LOOK
	m.render_priority = -20
	material_override = m
	m.set_shader_parameter("ink",0.43 if c.quiet else 0.66)
	c.add_child(self)
	turn(s)


func turn(s: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("edge",s)
