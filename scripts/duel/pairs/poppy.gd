extends "res://scripts/duel/pairs/living_scale.gd"
## A pod bursts at the old head position. A player who backs away
## avoids the breath. Its direction never changes the player's aim.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const TIRED := &"ord_poppy"
const RED := Color("eb384a")
const CORAL := Color("ff9869")
const GREEN := Color("67ac40")
const RIM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float dose = 0.0;
void vertex(){POSITION=vec4(VERTEX.xy*2.0,1.0,1.0);}
void fragment(){
	vec2 uv = floor(SCREEN_UV * vec2(128.0,72.0)) / vec2(128.0,72.0);
	float dist = length((uv-vec2(0.5))*vec2(1.5,1.0));
	ALBEDO=vec3(0.059,0.008,0.025);
	ALPHA=dose*smoothstep(0.33,0.68,dist);
}
"""
var flowers := []
var doses := {}
var tested := {}
var planted := 0
var check_at := 0.0


func palette() -> Array:
	return [GREEN,RED,CORAL,Color("ffda77")]


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _puff(a: Vector3,stem := false) -> void:
	if not a.is_finite() or planted>=int(cfg.stems):
		return
	for q: Dictionary in flowers:
		if a.distance_to(q.at)<0.72:
			return
	var foot := ground(a,3.7) if stem else Vector3.INF
	var drift := flat_aim()*float(cfg.drift_mps) if spec.form=="raise" else Vector3.ZERO
	flowers.append({"at":a,"start":a,"foot":foot,"drift":drift,"born":age,"end":age+Tuning.f("combo.poppy.cloud_s")})
	planted += 1
	note("cloud",a)
	if planted==1:
		cue("root_creep",a)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	var face := Garden.Sight.point(f)
	if face.is_finite() and not f.has_meta(&"ord_clear_mind") and sees(_at,face):
		_puff(face,spec.form in ["rune","wall","raise"])


func on_surface(hit: Dictionary,_k: float) -> void:
	var a: Vector3 = hit.at+hit.get("normal",UP)*0.13
	var foot := ground(a,4.1)
	if foot.is_finite() and sees(a,foot+UP*float(cfg.face_m)):
		_puff(foot+UP*float(cfg.face_m),true)


func _sweep(q: Dictionary) -> void:
	if q.get("planted",false) and not flowers.any(func(cloud):return cloud.start==q.at+UP*float(cfg.face_m)):
		return
	super(q)


func setup_site(q: Dictionary) -> void:
	q["planted"] = spec.form in ["wall","raise","rune"]
	if spec.form in ["wall","rune","raise"]:
		var b: Vector3 = q.at+UP*float(cfg.face_m)
		if sees(q.at+UP*0.11,b):
			_puff(b,true)
	elif spec.form=="nova":
		for a: Vector3 in ring(6,2.16):
			if sees(a+UP*0.1,a+UP*float(cfg.face_m)):
				_puff(a+UP*float(cfg.face_m))


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or planted>=int(cfg.stems):
		return
	var a: Vector3 = jet.from
	var d: Vector3 = jet.dir
	var length := 1.04+1.51*planted
	if a.distance_to(jet.to)<length:
		return
	var pt := a+d*length
	var foot := ground(pt,4.13)
	if foot.is_finite() and sees(pt,foot+UP*float(cfg.face_m)):
		_puff(foot+UP*float(cfg.face_m))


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


func _breathe(f: Fighter,from: Vector3) -> void:
	var id := f.get_instance_id()
	if tested.has(id) or f.has_meta(TIRED) or f.has_meta(&"ord_clear_mind") or not eligible(f) or not mobile(f):
		return
	var nose := Garden.Sight.point(f)
	if not nose.is_finite() or absf(nose.y-from.y)>float(cfg.nose_m) or (nose-from).slide(UP).length()>float(cfg.cloud_m) or not sees(from,nose):
		return
	tested[id] = true
	var span := control(f,float(cfg.breath_s))
	if span<=0.0:
		return
	f.set_meta(TIRED,get_instance_id())
	doses[id] = {"f":f,"born":age,"end":age+span,"mask":_rim(f)}
	note("drowsy",id)


func _wake(id: int,why: String) -> void:
	var q: Dictionary = doses[id]
	doses.erase(id)
	if is_instance_valid(q.f) and q.f.get_meta(TIRED,0)==get_instance_id():
		q.f.remove_meta(TIRED)
	if is_instance_valid(q.mask):
		q.mask.hide()
		q.mask.queue_free()
	note(why,id)


func upkeep(dt: float) -> void:
	var read := age>=check_at
	if read:
		check_at = age+float(cfg.read_s)
	for q: Dictionary in flowers.duplicate():
		if age>=float(q.end):
			flowers.erase(q)
			continue
		if q.drift!=Vector3.ZERO:
			var b: Vector3 = q.at+q.drift*dt
			if sees(q.at,b) and sees(q.start,b):
				q.at = b
			else:
				q.drift = Vector3.ZERO
		if read and age-float(q.born)>=float(cfg.delay_s):
			for f: Fighter in others():
				_breathe(f,q.at)
	for id: int in doses.keys():
		var q: Dictionary = doses[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or q.f.has_meta(&"ord_clear_mind") or not Garden.opponent(self,q.f) or q.f.get_meta(TIRED,0)!=get_instance_id():
			_wake(id,"awake")
			continue
		if is_instance_valid(q.mask):
			q.mask.visible = home.room.mine(q.f)
			var k := minf(1.0,minf(age-float(q.born),float(q.end)-age)*6.42)
			q.mask.material_override.set_shader_parameter("dose",k*float(cfg.quiet_shade if quiet else cfg.shade))


func _clear(at: Vector3,r: float,why: String) -> void:
	for q: Dictionary in flowers.duplicate():
		if q.at.distance_to(at)>r+float(cfg.cloud_m) or not sees(q.at,at):
			continue
		flowers.erase(q)
		note(why,q.at)
		splash(q.at,UP,9,1.37,0.047,palette(),0.56)


func gust(at: Vector3,r: float) -> void:
	if not retired:
		_clear(at,r,"scattered")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	_clear(at,r,"burnt")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("burnt",at)


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	if retired:
		return
	for f: Fighter in others():
		if not eligible(f):
			continue
		var nose := Garden.Sight.point(f)
		if not nose.is_finite():
			continue
		var point := a if a==b else Geometry3D.get_closest_point_to_segment(nose,a,b)
		if skin!=f and (point.distance_to(nose)>r+0.33 or not sees(point,nose)):
			continue
		var id := f.get_instance_id()
		tested[id] = true
		if doses.has(id):
			_wake(id,"cleared")


func felt(school: String,at: Vector3,r: float,_j: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func extra() -> bool:
	return not flowers.is_empty() or not doses.is_empty()


func stop_all() -> void:
	for id: int in doses.keys():
		_wake(id,"awake")
	flowers.clear()


func paint(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	# Each warning grows at the real planting site. At bloom its live actor takes over.
	var across := flat_aim().cross(UP)
	for site: Dictionary in marks:
		var foot: Vector3 = site.at+UP*0.055
		var reach := clampf(float(site.r)*0.63,0.32,0.55)
		var pulse := 0.65 if quiet else clampf((age-float(site.born))/maxf(0.01,float(site.due)-float(site.born)),0.0,1.0)
		var bend := foot+UP*0.40-across*reach*0.30
		var bud := foot+UP*(0.84+0.18*pulse)+across*reach*0.23
		Ink.line(out,foot,bend,0.064,GREEN,0.18)
		Ink.line(out,bend,bud,0.064,GREEN,0.34)
		for petal in 5:
			var tilt := TAU*petal/5.0+0.25
			var edge := across*sin(tilt)+UP*cos(tilt)
			out.append(VoxelShape.cube(bud+edge*reach*(0.21+0.17*pulse),0.19,RED if petal%2 else CORAL,0.61))
		out.append(VoxelShape.cube(bud,0.127,Color("ffdb60"),0.99))
	details(out)


func details(out: Array) -> void:
	var channeling: bool = spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty()
	if channeling:
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,CORAL if segment%4==1 else Color("ffeaba"),1.09)
	# Keep the warm beam and flowers bright against the drifting pollen.
	var pollen_red := Color("b22c53") if channeling else RED
	var pollen_gold := Color("bc6244") if channeling else CORAL
	var pollen_glow := 0.40 if channeling else 0.68
	var t := 0.0 if quiet else age
	for q: Dictionary in flowers:
		var a: Vector3 = q.at
		var k := clampf((age-float(q.born))/float(cfg.delay_s),0.0,1.0)
		var foot: Vector3 = q.foot
		if foot.is_finite():
			Ink.line(out,foot,q.start,0.079,GREEN)
		for j in 6:
			var d := flat_aim().rotated(UP,j*TAU/6.0)
			var pt: Vector3 = q.start+d*(0.21+0.19*k)-UP*0.17
			Ink.line(out,q.start-UP*0.24,pt,0.124,RED,0.44)
			Ink.line(out,pt,pt+d*0.077+UP*0.141,0.134,CORAL,0.56)
		for i in 38:
			var angle := i*2.38+t*0.56
			var d := flat_aim().rotated(UP,angle)
			var m := sqrt(float(i+1)/38.0)*float(cfg.cloud_m)*k
			var puff := a+d*m+UP*sin(t*1.53+i*3.72)*float(cfg.nose_m)
			out.append(VoxelShape.cube(puff,0.051 if i%3 else 0.076,pollen_red if i%2 else pollen_gold,pollen_glow))
	for q: Dictionary in doses.values():
		var eye := Garden.Sight.point(q.f)
		if not eye.is_finite():
			continue
		for j in 3:
			var d := flat_aim().cross(UP)
			var a := eye+d*(j-1)*0.28+UP*(0.24+0.11*j+0.047*sin(t*3.14+j))
			Ink.line(out,a,a+d*0.16-UP*0.082,0.053,CORAL,0.74)
			Ink.line(out,a+d*0.16-UP*0.082,a+d*0.26+UP*0.019,0.053,RED,0.81)
