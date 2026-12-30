extends "res://scripts/duel/pairs/scar_dart.gd"
## This changes an intention, never the camera, an impact or a resting
## body. No second command is bought by the same cast.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const CHASE := &"ord_frenzy"
const ROSE := Color("ff8ebe")
const RIM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float dose = 0.0;
void vertex(){POSITION=vec4(VERTEX.xy*2.0,1.0,1.0);}
void fragment(){
	vec2 uv = floor(SCREEN_UV * vec2(128.0,72.0)) / vec2(128.0,72.0);
	float dist = length((uv-vec2(0.5))*vec2(1.5,1.0));
	ALBEDO=vec3(0.48,0.013,0.041);
	ALPHA=dose*smoothstep(0.33,0.68,dist);
}
"""
var chases := {}


func eligible(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[2]],"light":ROSE,"sparks":[ROSE],"n":14}


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 13:
		var a := TAU*i/13.0
		out.append(VoxelShape.cube(Vector3(0.291*cos(a),0.139*sin(a),0.092),0.072,ROSE,1.16))
	return out


func _rim(f: Fighter) -> MeshInstance3D:
	if f is Creature or not home.room.mine(f) or DisplayServer.get_name()=="headless":
		return null
	var shape := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	shape.mesh = quad
	shape.layers = MagisterCam.caster_layer(f.slot)
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.custom_aabb = AABB(-Vector3.ONE*1000.0,Vector3.ONE*2000.0)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = RIM
	mat.render_priority = -20
	shape.material_override = mat
	add_child(shape)
	return shape


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if retired or not is_instance_valid(f) or not eligible(f):
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	super(f,p,at,dir)
	if first and struck.has(id):
		_challenge(f,at)


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or result.is_empty() or result.get("cocoon",false) or result.get("blocked",false) or result.get("clot",false):
		return
	if h.get_meta(&"red_eye",0)!=get_instance_id() and chases.has(f.get_instance_id()) and h.momentum()>0.0:
		_drop(f.get_instance_id(),"broken")


func _shut(_f: Fighter,_p: VoxelPart,_at: Vector3) -> void:
	pass


func _challenge(f: Fighter,at: Vector3) -> void:
	if f.has_meta(CHASE) or f.has_meta(&"ord_clear_mind") or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state!="stand" or Tuning.i("combo.zone_control_hits")<1:
		return
	if not Garden.Sight.sees(self,f,Garden.Sight.point(source)) or not sees(Garden.Sight.point(f),at):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := Tuning.f("combo.frenzy.s")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	f.set_meta(CHASE,self)
	chases[f.get_instance_id()] = {"f":f,"born":age,"end":age+span,"mask":_rim(f)}
	note("frenzy",f.get_instance_id())
	cue("orb_seat",at)
	splash(at,UP,11,2.46,0.061,[ROSE,INK[2]],1.23)


func approach(f: Fighter,wish: Vector3) -> Vector3:
	if retired or not is_instance_valid(f) or not is_instance_valid(f.torso) or not is_instance_valid(source) or not is_instance_valid(source.torso) or not source.alive:
		return wish
	var q: Dictionary = chases.get(f.get_instance_id(),{})
	if q.is_empty() or not Garden.still_opposed(source,f) or age>=float(q.end) or f.has_meta(&"ord_clear_mind"):
		return wish
	var move := wish.slide(UP)
	if move.is_zero_approx():
		return wish
	var inward := (source.torso.global_position-f.torso.global_position).slide(UP)
	if inward.length()<float(cfg.lean_m):
		return UP*wish.y
	inward = inward.normalized()
	var arc := deg_to_rad(Tuning.f("combo.frenzy.cone_deg"))
	var yaw := inward.signed_angle_to(move.normalized(),UP)
	if absf(yaw)>PI-0.001:
		yaw = 0.0
	return inward.rotated(UP,clampf(yaw,-arc,arc))*move.length()+UP*wish.y


func _drop(id: int,why: String) -> void:
	var q: Dictionary = chases[id]
	chases.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(CHASE) and q.f.get_meta(CHASE)==self:
		q.f.remove_meta(CHASE)
	if is_instance_valid(q.mask):
		q.mask.hide()
		q.mask.queue_free()
	note(why,id)


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for id: int in chases.keys():
		var f: Fighter = chases[id].f
		if not is_instance_valid(f):
			continue
		var face := Garden.Sight.point(f)
		if not face.is_finite():
			continue
		var n := a if a==b else Geometry3D.get_closest_point_to_segment(face,a,b)
		if skin==f or (n.distance_to(face)<=r+0.38 and sees(n,face)):
			_drop(id,"cleared")


func work(dt: float) -> void:
	super(dt)
	for id: int in chases.keys():
		var q: Dictionary = chases[id]
		if age>=float(q.end) or not Garden.still_opposed(source,q.f) or q.f.state!="stand" or q.f.has_meta(&"ord_clear_mind") or not q.f.has_meta(CHASE) or q.f.get_meta(CHASE)!=self:
			_drop(id,"released")
			continue
		if is_instance_valid(q.mask):
			q.mask.visible = home.room.mine(q.f)
			var k := clampf(minf(age-float(q.born),float(q.end)-age)*8.5,0,1)
			q.mask.material_override.set_shader_parameter("dose",k*float(cfg.tint)*(0.67 if calm else 1.0))


func busy() -> bool:
	return super() or not chases.is_empty()


func retire() -> void:
	for id: int in chases.keys():
		_drop(id,"released")
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,ROSE if filament%3==1 else Color("ffd9ea"),1.09)
		_paint_frenzy_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*4.6+root_point.dot(gate_axis)*2.0)
			for tooth: int in 3:
				var crest := root_point+UP*elevation*(0.44+0.49*tooth)+flat_aim()*0.09*sway
				var flare := 0.28+tooth*0.062
				for sign_i: int in [-1,1]:
					var heel := crest-UP*elevation*0.31+wing*sign_i*flare-flat_aim()*0.17
					Ink.line(out,heel,crest,0.106,INK[2] if tooth%2 else ROSE,0.83)
					out.append(VoxelShape.cube(heel,0.119,INK[1],0.41))
				out.append(VoxelShape.cube(crest,0.117,ROSE,1.01))
		_paint_frenzy_contacts(out)
		return
	super(out)
	_paint_frenzy_contacts(out)


func _paint_frenzy_contacts(out: Array) -> void:
	var t := 0.0 if calm else age
	for q: Dictionary in chases.values():
		var origin := Garden.Sight.point(q.f)
		if not origin.is_finite() or not is_instance_valid(source) or not is_instance_valid(source.torso):
			continue
		var dir := (source.torso.global_position-origin).slide(UP).normalized()
		var side := dir.cross(UP)
		for i in 4:
			var u := fposmod(1.14*t+i*0.25,1.0)
			var at := origin+dir*(0.34+1.13*u)-UP*(0.18+0.36*u)
			if sees(origin,at):
				for j: int in [-1,1]:
					Ink.line(out,at,at-dir*0.173+side*0.199*j,0.082,INK[2] if i%2 else ROSE,1.24)
		for i in 12:
			var a := i*TAU/12.0
			out.append(VoxelShape.cube(origin+UP*(0.26+sin(a)*0.137)+side*cos(a)*0.28,0.081,ROSE,0.81))
