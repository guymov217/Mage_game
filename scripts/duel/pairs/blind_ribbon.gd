extends "res://scripts/duel/pairs/bound_night.gd"
## Arcane first. A white capsule unspools into a fitted strip, not a
## cloud. Only the recipient loses sight. The exposed knot follows the brow.
const VeilMask := preload("res://scripts/duel/pairs/veil.gd")
const TAG := &"blind_ribbon"
var _pane_spent := false


func release_look() -> Dictionary:
	return {"chunks":[DARK[0],WHITE,SEAM],"light":SEAM,"sparks":[WHITE],"n":12}


func bolt() -> void:
	_cast(ev.aim_dir,1.0)


func burst() -> void:
	for i in range(-1,2):
		_cast(ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.burst_deg))*i),1.0/3.0)


func _cast(dir: Vector3,k: float) -> void:
	var p := throw_body("arcane",budget*k,_arrived.bind(k),_flight,ev.tip,dir,by_size("wisp_mps"))
	if p==null:
		return
	p.mass_kg = k*0.3
	# No shadow travel flutter on a white force body.
	p.set_meta(&"wisp_heard",true)
	p.g = 0.0
	p.hits = p.bounces+1
	p.can_sever = false


func _flight(t: float,speed: float) -> Array:
	var out := []
	var phase := 0.0 if _quiet else t*5.19
	for i in 42:
		var u := i/41.0
		var a := TAU*u*2.5+phase
		var r := 0.236*sin(PI*u)
		var p := Vector3(cos(a)*r,sin(a)*r,u*0.48-0.25)
		out.append(VoxelShape.cube(p,0.145,WHITE,1.28))
	for j in 30:
		var u := j/29.0
		var a := u*TAU*2.0+phase
		var p := Vector3(0.297*cos(a),sin(a)*0.297,minf(1.17,0.25+t*speed)*u-0.17)
		out.append(VoxelShape.cube(p,0.146-0.074*u,DARK[j%2],0.0))
		out.append(VoxelShape.cube(p+UP*0.071,0.036,SEAM,0.54))
	return out


func _cross(q: Dictionary) -> void:
	if q.kind=="wall" and _pane_spent:
		return
	super(q)


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if not targetable(f) or (spec.form=="wall" and _pane_spent):
		return
	super(f,p,at,way,k)
	if not struck.has(f.get_instance_id()):
		return
	if spec.form=="wall":
		_pane_spent = true
		for q: Dictionary in mounts:
			q.alive = false
		posts.clear()
		note("pane",f.get_instance_id())
	if spec.form=="raise" and rise.is_finite():
		_remembered[f.get_instance_id()].looks = Brow.sees(self,f,rise+UP*1.43)


func stream_path(line: Dictionary) -> void:
	var f: Fighter = line.hit.get("fighter")
	if not is_instance_valid(f) or not struck.has(f.get_instance_id()):
		super(line)
		return
	if not _settled.has(f.get_instance_id()) or not eligible(f) or warded(f,line.dir,line.to,"arcane"):
		return
	var part: VoxelPart = line.hit.part
	if not is_instance_valid(part) or part.missing or part.severed or part.fighter!=f:
		return
	# Spend only what remains of the beam on this body. Keep pushing
	# during a steady channel without placing another band on its eyes.
	var left := minf(left_for(f),budget*0.081)
	if left>0.05:
		var h := blow(f,part,line.to,line.dir,left,"arcane")
		if h!=null:
			h.set_meta(&"school_trial",true)
			h.set_meta(&"bone_safe",true)
			h.set_meta(PROOF,get_instance_id())
			h.set_meta(&"night_repeat",true)
			eats(h,float(cfg.pit_m)*0.29)
	var axis: Vector3 = line.dir.slide(UP).normalized()
	# stream_path is quantized at beat_s, not called each physics frame.
	carry(f,axis*float(cfg.beam_push),3.53,float(cfg.beat_s))
	note("press",f.get_instance_id())


func tell(f: Fighter,_p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if not _remembered.has(id) or knots.has(id) or f.has_meta(TAG) or home.blinded(f):
		return
	if spec.form in ["nova","raise"] and not _remembered[id].looks:
		note("averted",id)
		return
	var p := Brow.brow(f)
	var span := float(cfg.glare_s)*Tuning.f("combo.payload_share")*clampf(spec.power,0.61,1.0)*float(home.room.dazes(f))
	if not is_instance_valid(p) or not f.alive or span<=0.0 or Knockback.guarded(f) or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	f.set_meta(TAG,get_instance_id())
	var q := {"id":id,"p":p,"f":f,"born":age,"end":age+span,"clock":f.get_meta(&"pair_blind"),"veil":null}
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
		var v := VeilMask.over(home,home.room,f,Tuning.value("light.glare"),span,_quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",DARK[0])
		q.veil = v
	knots[id] = q
	note("band",id)
	cue("hand_close",p.global_position)


func keep(q: Dictionary) -> bool:
	return q.f.get_meta(TAG,-1)==get_instance_id() and q.f.get_meta(&"pair_blind",-1.0)==q.clock


func unwind(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.get_meta(TAG,-1)==get_instance_id():
		q.f.remove_meta(TAG)
		if q.f.get_meta(&"pair_blind",-1.0)==q.clock:
			q.f.remove_meta(&"pair_blind")
	if is_instance_valid(q.veil):
		q.veil.hide()
		q.veil.queue_free()


func caught(h: HitEvent,f: Fighter,p: VoxelPart) -> void:
	if h.kind!="blunt" or not knots.has(f.get_instance_id()) or h.momentum()<Tuning.f("combo.arcane_shadow.knock_off_impulse"):
		return
	var q: Dictionary = knots[f.get_instance_id()]
	if q.p==p:
		note("knocked",q.id)
		_drop(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school=="light":
		for q: Dictionary in knots.values():
			if is_instance_valid(q.p) and at.distance_to(q.p.global_position)<=r+0.22 and sees(at,q.p.global_position):
				_drop(q)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in knots.values():
		if not is_instance_valid(q.p):
			continue
		var eye: Vector3 = q.p.global_position
		if q.f==skin or eye.distance_to(Geometry3D.get_closest_point_to_segment(eye,a,b))<width+0.19:
			_drop(q)


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in knots.values():
		if not is_instance_valid(q.p) or not is_instance_valid(q.f):
			continue
		var head: VoxelPart = q.p
		var origin := Brow.point(q.f)
		if not origin.is_finite():
			continue
		var pose := head.global_basis
		if not q.f is Creature and is_instance_valid(head.mmi):
			pose = head.mmi.global_basis
			origin = head.mmi.global_position + UP*0.033
		var k := smoothstep(0.0,0.116,age-float(q.born))
		var radius := maxf(float(cfg.ribbon_m),maxf(head.half_ext.x,head.half_ext.z)+0.038)
		for i in 32:
			var a := TAU*i*k/31.0
			var p := origin+pose*Vector3(cos(a)*radius,0,sin(a)*radius)
			out.append(VoxelShape.cube(p,0.102,DARK[0] if i%3 else DARK[1],0.0))
			out.append(VoxelShape.cube(p+pose.y*0.061,0.032,WHITE,0.38))
		for side: float in [-1.0,1.0]:
			for j in 12:
				var u := j/11.0
				var flap := 0.0 if _quiet else 0.056*sin(age*6.2+u*5.0)
				var p := origin+pose*Vector3(radius+0.234*u,-0.23*u+flap*side,u*side*0.107)
				out.append(VoxelShape.cube(p,0.081,DARK[1],0.0))
