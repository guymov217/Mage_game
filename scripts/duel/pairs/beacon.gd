extends "res://scripts/duel/pairs/hanging_lens.gd"
## A lilac body carries one honest white light. It rises when parked.
## Its cast, owner and expiry govern observation for every viewer.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MARK := &"ord_beacons"
const LILAC := Color("e6d8ff")
const SUN := Color("ffe697")
const GOLD := Color("ea9e3c")
var lit := {}
var next_read := 0.0
var follow: Fighter


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	watch = null


func release_look() -> Dictionary:
	return {"chunks":[LILAC,SUN,GOLD],"sparks":[LILAC,SUN],"light":SUN,"n":11}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	if f is Creature and int(f.memory.get("summoner",-1))==source.slot:
		return false
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,at,"levitation"):
		return false
	var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*k),"levitation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.61,1.0))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var look := {"kind":"plaster","colors":[LILAC,SUN,GOLD],"fill":0.12,"size":0.057,
		"emit":0.48,"climb_s":0.12,"burn_s":0.11,"linger_s":0.35}
	pay_off(f,push,float(cfg.push_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"levitation")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if spec.form=="raise":
		follow = f
	splash(at,d,11,2.18,0.053,[SUN,LILAC],1.18)
	note("contact_flash",at)
	return true


func _above(at: Vector3) -> Vector3:
	if not at.is_finite():
		return Vector3.INF
	var floor_ := ground(at,7.0)
	if not floor_.is_finite():
		return at
	var target := floor_+UP*Tuning.f("combo.beacon.height_m")
	if target.y<at.y:
		return at
	var ray := PhysicsRayQueryParameters3D.create(at,target,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		return at.move_toward(hit.position,maxf(0.0,at.distance_to(hit.position)-0.175))
	return target


func _park(q: Dictionary) -> void:
	super(q)
	if not q.has("sky"):
		q["sky"] = _above(q.at)
		note("risen",q.sky)


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="wand":
		if coat<=0.0:
			gates.erase(q)
			return
		q.at = _above(source.torso.global_position)
		return
	super(q,dt)
	if q.mode=="tow":
		q.at = _above(q.at)
	if q.mode=="park" and q in gates:
		if not q.has("sky"):
			_park(q)
		if spec.form=="raise" and is_instance_valid(follow) and follow.alive and is_instance_valid(follow.torso):
			var target := _above(follow.torso.global_position)
			if sees(q.at,target):
				q.sky = target
		# A barrier can be built after the initial survey.
		var next := (q.at as Vector3).move_toward(q.sky,float(cfg.rise_mps)*dt)
		if next!=q.at and not sees(q.at,next):
			q.sky = q.at
			note("stopped",q.at)
		else:
			q.at = next


func nova() -> void:
	var a := source.torso.global_position
	for row_: Array in near(a,float(cfg.ring_m)):
		var p: VoxelPart = row_[2]
		_impact(row_[0],p,p.global_position,a.direction_to(p.global_position),0.79,false)
	_gate(a,a,flat_aim(),float(cfg.nova_m),"park",0.71)


func _open(q: Dictionary) -> void:
	if spec.form=="rune":
		var a: Vector3 = q.at+UP*0.82
		if sees(q.at+UP*0.16,a):
			_gate(a,a,flat_aim(),float(q.r),"park",q.k)
			note("landed",q.at)
		return
	super(q)


func _read(f: Fighter) -> void:
	var id := f.get_instance_id()
	if lit.has(id):
		return
	if not f.has_meta(MARK):
		f.set_meta(MARK,{})
	var sources: Dictionary = f.get_meta(MARK)
	sources[get_instance_id()] = true
	lit[id] = f
	Reveal.mark(self,f)
	note("revealed",id)


func _release_mark(id: int) -> void:
	var f: Variant = lit.get(id)
	lit.erase(id)
	if not is_instance_valid(f):
		return
	Reveal.clear(self,f)
	if f.has_meta(MARK):
		var sources: Dictionary = f.get_meta(MARK)
		sources.erase(get_instance_id())
		if sources.is_empty():
			f.remove_meta(MARK)


func _look_up(f: Fighter,at: Vector3) -> bool:
	if f is Creature or not is_instance_valid(duel) or f.slot<0 or f.slot>=duel.inputs.size():
		return false
	var eye := Sight.point(f)
	if not eye.is_finite() or not sees(eye,at) or at.y<=eye.y:
		return false
	var cam: Variant = duel.inputs[f.slot].cam
	if not is_instance_valid(cam) or float(cam.pitch)<deg_to_rad(Tuning.f("combo.beacon.look_deg")):
		return false
	var sight: Vector3 = -cam.global_basis.z
	return sight.dot(eye.direction_to(at))>0.93


func _scan() -> void:
	var keep := {}
	var radius := Tuning.f("combo.beacon.radius_m")
	for q: Dictionary in gates:
		if q.mode not in ["park","tow","wand"]:
			continue
		var a: Vector3 = q.at
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not court.is_ancestor_of(f.torso):
				continue
			var eye := Sight.point(f)
			if not eye.is_finite():
				eye = f.torso.global_position
			if eye.distance_to(a)>radius or not sees(a,eye):
				continue
			keep[f.get_instance_id()] = true
			_read(f)
			if _look_up(f,a):
				Flash.flash(self,a,radius,float(cfg.glare_s)*Tuning.f("combo.payload_share"),1.0,true,f)
		for other: Node in home._alive():
			if other==self or other.retired:
				continue
			if other.spec.subject in ["illusion","shadow"] or other.spec.payload in ["illusion","shadow"]:
				other.felt("light",a,radius,0.0,ev.tip)
				if other.has_method(&"lit_segment"):
					other.lit_segment(a,a+UP*0.069,radius,source)
	for id: int in lit.keys():
		if not keep.has(id):
			_release_mark(id)


func upkeep(dt: float) -> void:
	super(dt)
	if not retired and age>=next_read:
		next_read = age+float(cfg.scan_s)
		_scan()


func shade(at: Vector3,r: float) -> void:
	for q: Dictionary in gates.duplicate():
		if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at):
			if q.mode=="wand":
				coat = 0.0
			if q.mode=="tow":
				held = -1.0
				jet.clear()
			gates.erase(q)
			note("snuffed",q.at)
	_scan()


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,origin)
		_scan()


func stop_all() -> void:
	for id: int in lit.keys():
		_release_mark(id)
	super()


func _exit_tree() -> void:
	for id: int in lit.keys():
		_release_mark(id)
	super()


func paint(out: Array) -> void:
	if retired:
		return
	# Signal each pending light at its surveyed foot until the gate opens.
	# The mark expires with the actual cast, even if it is interrupted.
	if spec.form=="wall":
		var side := flat_aim().cross(UP)
		for mark: Dictionary in marks:
			var base_: Vector3 = mark.at+UP*0.062
			var u := smoothstep(float(mark.born),float(mark.due),age)
			var star := base_+UP*lerpf(0.34,float(cfg.high_m)-0.06,u)
			Ink.line(out,base_,star,0.067,LILAC,0.78)
			out.append(VoxelShape.cube(star,0.158,SUN,1.31))
			for sign_: float in [-1.0,1.0]:
				var prong := star+side*sign_*0.36
				Ink.line(out,star,prong,0.064,GOLD,1.01)
				Ink.line(out,star,star+UP*sign_*0.45,0.077,SUN,1.19)
				Ink.line(out,prong,star+UP*0.25,0.048,LILAC,0.92)
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		var start: Vector3 = jet.from
		var end: Vector3 = jet.to
		for i in 9:
			Ink.line(out,start.lerp(end,i/9.0),start.lerp(end,(i+1)/9.0),0.084,SUN,1.23)
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var k := 0.57 if q.mode=="wand" else 1.0
		out.append(VoxelShape.cube(a,0.257*k,SUN,1.58))
		for i in 12:
			var d := flat_aim().rotated(UP,TAU*i/12.0+t*1.37)
			var b := a+d*0.231*k
			var top := a+UP*0.42*k
			var base := a-UP*0.313*k
			Ink.line(out,b,top,0.054*k,LILAC,1.12)
			Ink.line(out,b,base,0.039*k,GOLD,0.87)
			Ink.line(out,b,b+d*k*(0.24 if i%2 else 0.13),0.046,SUN,1.27)
			out.append(VoxelShape.cube(b-UP*0.227*k,0.059,GOLD,1.16))
	if not trap.is_empty():
		for j in 5:
			var d := flat_aim().rotated(UP,j*TAU/5.0)
			Ink.line(out,trap.at+UP*0.077,trap.at+d*0.57+UP*0.187,0.071,SUN,0.98)


func glows() -> Array:
	var lights := []
	for q: Dictionary in gates:
		if q.mode!="fall":
			lights.append({"at":q.at,"r":Tuning.f("combo.beacon.radius_m"),"e":2.16,"c":SUN})
		if lights.size()>=3:
			break
	return lights
