extends "res://scripts/duel/pairs/living_scale.gd"
## A radial impulse restrains only motion away from the knot. Gravity
## compensation never writes a limb's settings or changes the camera.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LEASE := &"ord_mooring"
const LILAC := Color("cfa8ff")
var lines := {}
var roots := []
var jumped := false


func palette() -> Array:
	return [Hedge.BARK,Hedge.LEAF,LILAC,Hedge.GOLD]


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		Hedge.add(self,q.at,0.47,1.68 if spec.form=="wall" else 2.39,age,float(cfg.grow_s),q.end)


func _tie(f: Fighter,helping: bool) -> void:
	var id := f.get_instance_id()
	if lines.has(id) or f.has_meta(LEASE) or f.has_meta(&"floor_door_cast") or f.holding!=null or is_instance_valid(f.grabbed_by) or f.state!="stand" or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return
	if not helping and (not eligible(f) or not mobile(f) or Tuning.i("combo.zone_control_hits")<1):
		return
	var a := ground(f.torso.global_position,4.1)
	if not a.is_finite() or not sees(a+UP*0.13,f.torso.global_position):
		return
	var start_at := f.torso.global_position
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")
	var radius := float(cfg.short_m) if f==source else Tuning.f("combo.tether.length_m")
	if start_at.distance_to(a)>radius+float(cfg.slack_m):
		return
	if not helping:
		span = control(f,span)
	if span<=0.0:
		return
	f.set_meta(LEASE,get_instance_id())
	lines[id] = {"f":f,"at":a,"start":start_at,"r":radius,"tied":true,"help":helping,"end":age+span,"born":age}
	note("ally" if helping else "tethered",id)
	cue("root_creep",a)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form!="imbue":
		_tie(f,false)


func aid(f: Fighter,_p: VoxelPart,_d: Vector3) -> void:
	_tie(f,true)


func _release(id: int,why: String) -> void:
	var q: Dictionary = lines[id]
	lines.erase(id)
	if is_instance_valid(q.f) and q.f.get_meta(LEASE,0)==get_instance_id():
		q.f.remove_meta(LEASE)
	note(why,id)


func _loosen(q: Dictionary,why: String) -> void:
	if not q.tied:
		return
	q.tied = false
	note(why,q.at)
	cue("root_snap",q.at)
	splash(q.at+UP*0.16,UP,9,1.9,0.053,[Hedge.LEAF,LILAC,Hedge.BARK],0.51)


func _float(id: int,q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or q.f.get_meta(LEASE,0)!=get_instance_id() or age>=float(q.end):
		_release(id,"released")
		return
	var f: Fighter = q.f
	if f.state!="stand" or DuelDodge.passing(f) or is_instance_valid(f.grabbed_by) or f.holding!=null or f.has_meta(&"floor_door_cast"):
		_release(id,"released")
		return
	if (q.help and not Suture.friendly(self,f)) or (not q.help and (not eligible(f) or not mobile(f))):
		_release(id,"released")
		return
	var mid := f.torso.global_position
	var gap := mid.distance_to(q.start)
	if gap>Tuning.f("levitation.max_drift_m"):
		_release(id,"drift_limit")
		return
	if q.tied and not sees(q.at+UP*0.16,mid):
		_loosen(q,"snagged")
	var top := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	var roof := top.global_position+UP*(top.half_ext.y+float(cfg.roof_m))
	var lift := float(cfg.lift_mps)
	if not sees(top.global_position,roof):
		lift = 0.0
	if q.tied:
		if spec.form=="beam" and held>=0.0 and not jet.is_empty() and jet.hit.get("fighter")==f:
			q.r = maxf(float(cfg.beam_stop_m),float(q.r)-dt*float(cfg.reel_mps))
			note("reeled",q.r)
		var offset: Vector3 = mid-q.at
		var radius := float(q.r)
		var high := sqrt(maxf(0.0,radius*radius-offset.slide(UP).length_squared()))
		lift = clampf((high-offset.y)*3.61,-1.19,lift)
		var normal := offset.normalized()
		var excess := offset.length()-radius
		var outward := maxf(0.0,f.torso.linear_velocity.dot(normal))
		if excess>-float(cfg.slack_m):
			var dv := minf(float(cfg.pull_mps2)*dt,maxf(0.0,outward+excess*4.86))
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
					p.apply_central_impulse(-normal*dv*p.mass)
			if dv>0.0:
				note("taut",id)
	else:
		lift = minf(0.47,lift)
	if f is Creature:
		var body := (f as Creature).reactor()
		body.reel_t = maxf(body.reel_t,dt*2.0)
	Lift._drive(f,lift,dt,true)


func upkeep(dt: float) -> void:
	if coat>0.0 and not jumped and source.jump_t>0.0 and source.in_air():
		jumped = true
		_tie(source,true)
	for id: int in lines.keys():
		_float(id,lines[id],dt)
	roots = roots.filter(func(q):return Hedge.living(self,q))
	if roots.is_empty():
		Hedge.detach(self)


func _cut(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if retired:
		return
	Hedge.sever(self,a,b,r,why)
	for q: Dictionary in lines.values():
		if not q.tied or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var near_ := Geometry3D.get_closest_points_between_segments(a,b,q.at+UP*0.11,q.f.torso.global_position)
		if near_[0].distance_to(near_[1])<=r+0.18 and sees(near_[0],near_[1]):
			_loosen(q,why)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_cut(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	_cut(at,at+UP*0.081,r,"burnt")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("burnt",at)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="gravity":
		return
	for id: int in lines.keys():
		var q: Dictionary = lines[id]
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var mid: Vector3 = q.f.torso.global_position
		if (mid.distance_to(at)<=r+0.61 and sees(at,mid)) or (q.tied and q.at.distance_to(at)<=r+0.23 and sees(at,q.at+UP*0.16)):
			_release(id,"grounded")


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	return Hedge.stop(self,p,cut)


func extra() -> bool:
	return not lines.is_empty() or not roots.is_empty()


func stop_all() -> void:
	for id: int in lines.keys():
		_release(id,"spent")
	Hedge.detach(self)
	roots.clear()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("a7ffb3"),1.02)
	var t := 0.0 if quiet else age
	Hedge.draw(self,out,t)
	for q: Dictionary in lines.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var mid: Vector3 = q.f.torso.global_position
		var side := flat_aim().cross(UP)
		if q.tied:
			var foot: Vector3 = q.at+UP*0.04
			var last := foot
			var bend := clampf(float(q.r)-mid.distance_to(foot),0.0,0.46)
			for i in range(1,19):
				var u := i/18.0
				var at := foot.lerp(mid,u)+side*sin(PI*u)*(bend*0.54+0.054)*cos(3.2*t+u*9.0)
				Ink.line(out,last,at,0.062,Hedge.BARK if i%3 else Hedge.GOLD)
				if i%3==0:
					var d := side*(1.0 if i%2 else -1.0)
					Ink.line(out,at,at+d*0.19+UP*0.074,0.071,Hedge.LEAF,0.74)
				last = at
		for i in 7:
			var d := side.rotated(UP,TAU*i/7.0+t*1.1)
			var tip := mid+d*0.47+UP*(0.12+0.087*sin(2.62*t+i))
			Ink.line(out,tip,tip+d*0.062+UP*0.167,0.071,LILAC,1.17)
			out.append(VoxelShape.cube(tip+UP*0.23,0.047,Hedge.LEAF,0.77))
