extends "res://scripts/duel/pairs/gravity_cast.gd"
## Only real drops enter marks. The two lavender shadows are world-space
## drawings with no sounds, callbacks, collision shapes, damage or traps.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const DUST := Color("ffdc91")
const SHADE := Color("282137")
const LILAC := Color("b597ec")
const AMBER := Color("eeac61")
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[LILAC,SHADE,DUST],"sparks":[AMBER,LILAC],"light":DUST,"n":11}


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _phantoms(at: Vector3,r: float) -> Array:
	var out := []
	var side := flat_aim().cross(UP).normalized()
	var origin := feet_point()
	for i: int in mini(2,Tuning.i("combo.phantom_discs")):
		var sign_ := 1.0 if i==0 else -1.0
		var off := side.rotated(UP,0.87*(rnd(cast_id,i)-0.5))*sign_*r*(1.52+0.41*rnd(i,cast_id))
		if spec.form=="wall":
			off = side*sign_*r*1.89
		if spec.form=="nova":
			off = origin+(at-origin).rotated(UP,sign_*TAU/3.0)-at
		if spec.form=="burst":
			off = (side*sign_*0.88+flat_aim()*(1.44 if side.dot(at-origin)>0.0 else -1.44))*r
		for attempt in 5:
			var p := ground(at+off.rotated(UP,attempt*1.24))
			if not p.is_finite() or p.distance_to(at)>r*3.0 or not sees(at+UP*0.44,p+UP*0.44) or not sees(p+UP*0.08,p+UP*float(cfg.drop_m)):
				continue
			if out.is_empty() or p.distance_to(out[0])>r:
				out.append(p)
				break
	return out


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var n := marks.size()
	super(at,r,k,wait,single)
	if marks.size()==n:
		return
	var q: Dictionary = marks.back()
	if spec.form=="rune" and trap.has("echoes"):
		q["echoes"] = trap.echoes
	else:
		q["echoes"] = _phantoms(at,r)
	note("phantoms",q.echoes.size())


func burst() -> void:
	var foot := feet_point()
	var mid := foot+flat_aim()*float(cfg.ring_m)
	for side: int in [-1,1]:
		var a := ground(mid+flat_aim().cross(UP)*float(cfg.fan_m)*side)
		if a.is_finite() and sees(foot+UP*0.34,a+UP*0.34):
			_point(a,float(cfg.burst_m),0.69)


func wall() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.49):
		_point(a,float(cfg.wall_m),0.84)


func nova() -> void:
	var foot := feet_point()
	var a := ground(foot+flat_aim()*float(cfg.ring_m))
	if a.is_finite() and sees(foot+UP*0.46,a+UP*0.46):
		_point(a,float(cfg.nova_m),0.79)


func rune() -> void:
	super()
	if not trap.is_empty():
		trap["echoes"] = _phantoms(trap.at,trap.r)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	var a := ground(jet.to-jet.dir*0.09 if not jet.hit.is_empty() else ev.lock_point)
	if a.is_finite() and sees(jet.from,a+UP*0.51):
		_sampled = true
		_point(a,float(cfg.bolt_m),0.89)


func strike(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		h.set_meta(&"bone_safe",true)
	return h


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in marks+([trap] if not trap.is_empty() else []):
		if not q.has("echoes") or q.echoes.is_empty():
			continue
		for p: Vector3 in q.echoes+[q.at]:
			var foot := p+UP*0.11
			var near_ := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(foot,a,b)
			var found := near_.distance_to(foot)<=width+float(q.r) and sees(near_,foot)
			if not found and q.has("due"):
				# Light can cross the visible falling mass above a dark floor.
				var u := _fall_fraction(q)
				var rock := p+UP*(0.069+float(cfg.drop_m)*(1.0-u*u))
				near_ = a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(rock,a,b)
				found = near_.distance_to(rock)<=width+0.39 and sees(near_,rock)
			if found:
				q.echoes.clear()
				note("revealed",p)
				break


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)
	else:
		super(school,at,r,energy,from)


func _fall_fraction(q: Dictionary) -> float:
	if q.lifted:
		return 0.0
	return clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)


func _rim(out: Array,at: Vector3,r: float,real: bool,u: float,drop: bool) -> void:
	var t := 0.0 if quiet else age
	var base := at+UP*0.069
	var tint := AMBER if real else LILAC
	var rock := base+UP*float(cfg.drop_m)*(1.0-u*u)
	for j in 12:
		var d := flat_aim().rotated(UP,j*TAU/12.0)
		var edge := base+d*r
		Ink.line(out,base+d*r*0.13,edge,r*0.12,SHADE,0.18)
		Ink.line(out,edge,edge-d*r*0.27+UP*0.14,0.052,tint,1.03)
		if real:
			var grit := fposmod(t*3.3+0.613*j,1.0)
			var a := edge+d.cross(UP)*(grit-0.5)*0.49+UP*(0.13+0.29*grit)
			out.append(VoxelShape.cube(a,0.044+0.058*(1.0-grit),DUST,1.21))
		if drop and j%2==0:
			var side := rock+d*0.39
			Ink.line(out,side,rock+UP*0.42,0.176,SHADE,0.41)
			Ink.line(out,side,rock-UP*0.18,0.137,tint,0.91)


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var stem_a: Vector3 = jet.from
		var stem_b: Vector3 = jet.to
		for link: int in 9:
			Ink.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,LILAC,1.13)
	if retired:
		return
	for q: Dictionary in marks+([trap] if not trap.is_empty() else []):
		var falling := q.has("due")
		var u := _fall_fraction(q) if falling else 0.0
		_rim(out,q.at,q.r,true,u,falling)
		for at: Vector3 in q.get("echoes",[]):
			_rim(out,at,q.r,false,u,falling)
	for q: Dictionary in fields:
		var u := clampf((age-float(q.t))/float(cfg.span_s),0.0,1.0)
		for i in 16:
			var d := flat_aim().rotated(UP,TAU*i/16.0)
			var foot: Vector3 = q.at+d*float(q.r)*u
			Ink.line(out,foot,foot+d*0.19+UP*0.57*(1.0-u),0.086,DUST)
	if coat>0.0 and is_instance_valid(casting_arm()):
		var a := casting_arm().global_position
		for j in 3:
			var d := flat_aim().rotated(UP,TAU*j/3.0)
			Ink.line(out,a+d*0.23,a+d*0.23+UP*0.29,0.083,DUST if j==0 else LILAC,1.09)


func glows() -> Array:
	return []
