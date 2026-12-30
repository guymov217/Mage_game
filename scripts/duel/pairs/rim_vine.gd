extends "res://scripts/duel/pairs/door_cast.gd"
## The chime marks a fixed opening. A healthy friend can walk through
## unharmed. A wounded friend receives one stitch. For a hostile body
## the actual leg hit is the only one the ring can tether.
const Sutures := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const STEM := Color("316537")
const LEAF := Color("abf877")
const BUD := Color("fff5aa")
var sweep := 0.0
var patched := {}
var knots := []
var ribbons := []


func release_look() -> Dictionary:
	return {"chunks":[STEM,LEAF],"light":Lip.JADE,"sparks":[Lip.JADE,BUD],"n":11}


func exit_vector(_at: Vector3) -> Vector3:
	return -flat_aim().rotated(UP,float(cfg.angle_rad)+sweep)*float(cfg.offset_m)+UP*float(cfg.height_m)


func burst() -> void:
	var foot := feet_point()
	var target := ground(ev.lock_point)
	if not foot.is_finite() or not target.is_finite():
		return
	var at := ground(foot+(target-foot).slide(UP).limit_length(float(cfg.blast_m))+UP*0.32)
	if not at.is_finite() or not sees(ev.tip,at+UP*0.6):
		return
	for i: int in [0,-1,1]:
		sweep = i*TAU/3.0
		_point(at,float(cfg.burst_m),0.74)
	sweep = 0.0


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	q["helped"] = {}
	note("opened",q.exit)


func _mend(q: Dictionary,f: Fighter) -> void:
	var id := f.get_instance_id()
	if q.single!=0 or q.helped.has(id) or not Sutures.friendly(self,f) or f==source or not is_instance_valid(f.torso):
		return
	var limit := 3 if spec.form=="burst" else 1
	if int(patched.get(id,0))>=limit or not sees(source.torso.global_position,f.torso.global_position):
		return
	var list := Sutures.wounds(f)
	if list.is_empty():
		return
	var p: VoxelPart = list[0]
	if p.global_position.distance_to(q.exit)>float(cfg.range_m) or not sees(q.exit,p.global_position) or not Sutures.close(p):
		return
	q.helped[id] = true
	patched[id] = int(patched.get(id,0))+1
	ribbons.append({"p":p,"a":q.exit,"end":age+0.31})
	cue("root_creep",p.global_position)
	splash(p.global_position,UP,11,1.31,0.057,[LEAF,Lip.JADE,BUD],0.82)
	note("stitch",p.get_instance_id())


func _lace(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()):
		return
	var p := brushes(f,q.exit,float(cfg.range_m)) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.freeze or p.missing or p.severed:
		return
	var at := p.to_global(p.to_local(q.exit).clamp(-p.half_ext,p.half_ext))
	if at.distance_to(q.exit)>float(cfg.range_m) or not sees(q.exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
		return
	var d: Vector3 = q.exit.direction_to(at)
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*float(q.k),"life")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"exit_point",q.exit)
	eats(h,float(cfg.pit_m)*clampf(sqrt(float(q.k)*spec.power),0.59,1.13))
	pay_off(f,d.slide(UP).normalized(),float(cfg.push_mps)*clampf(spec.power,0.42,1.0),Lip.mark(false),"life")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if not mobile(f) or f.in_air() or Tuning.i("combo.zone_control_hits")<1:
		return
	var anchor := ground(at)
	if not anchor.is_finite() or absf(anchor.y-q.at.y)>0.31 or not sees(q.exit,anchor+UP*0.16):
		return
	var span := Tuning.f("life.grip_s")*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.06:
		return
	var knot := hold(f,anchor,span,{"limbs":[p],"colors":[STEM,LEAF,Lip.JADE],"turns":2.76,"emit":0.61})
	if knot==null:
		return
	q.end = maxf(float(q.end),age+span)
	knots.append({"q":q,"f":f,"p":p,"knot":knot,"anchor":anchor})
	cue("root_creep",at)
	note("laced",knot)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d() or flat_gap(f,q.at)>float(q.r):
			continue
		if Sutures.friendly(self,f):
			_mend(q,f)
		else:
			_lace(q,f)


func _untie(k: Dictionary,why: String) -> void:
	knots.erase(k)
	if is_instance_valid(k.knot) and not k.knot.done:
		k.knot.release(why)
	note(why,k.anchor)


func after(_dt: float) -> void:
	ribbons = ribbons.filter(func(q):return age<float(q.end) and is_instance_valid(q.p) and not q.p.severed and not q.p.missing)
	for k: Dictionary in knots.duplicate():
		if not is_instance_valid(k.knot) or k.knot.done or not is_instance_valid(k.f) or not eligible(k.f) or not is_instance_valid(k.p) or k.p.fighter!=k.f or k.p.severed or k.p.missing or not sees(k.q.exit,k.p.global_position):
			_untie(k,"released")


func closed(q: Dictionary) -> void:
	for k: Dictionary in knots.duplicate():
		if is_same(q,k.q):
			_untie(k,"unbound")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for k: Dictionary in knots.duplicate():
		var anchor: Vector3 = k.anchor+UP*0.22
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(anchor,a,b)
		if near_.distance_to(anchor)<r+0.34 and sees(near_,anchor):
			_untie(k,"cut")


func flame(p: Vector3,r: float) -> void:
	for k: Dictionary in knots.duplicate():
		var at: Vector3 = k.anchor+UP*0.21
		if at.distance_to(p)<r+0.48 and sees(p,at):
			_untie(k,"burnt")
	for q: Dictionary in marks+fields:
		if p.distance_to(q.exit)>r+0.56 or not sees(p,q.exit):
			continue
		if q in marks:
			marks.erase(q)
		else:
			finish(q)
		note("scorched",p)


func retire() -> void:
	for k: Dictionary in knots.duplicate():
		_untie(k,"released")
	ribbons.clear()
	super()


func _stem(out: Array,a: Vector3,b: Vector3,t: float) -> void:
	var x := (b-a).cross(UP).normalized()
	var last := a
	for i in range(1,9):
		var u := i/8.0
		var tip := a.lerp(b,u)+(UP*0.32+x*(0.183*sin(t+i*1.34)))*sin(PI*u)
		var end := tip+x*(0.138 if i%2 else -0.138)+UP*0.074
		Ink.line(out,last,tip,0.066,STEM,0.37)
		Ink.line(out,tip,end,0.056,LEAF,0.81)
		Ink.line(out,end,last,0.032,Lip.JADE,0.77)
		last = tip


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("b5ff7d"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*3.57
	for q: Dictionary in fields:
		Lip.lip(out,q.exit,q.dir,0.37,t,0.87)
		for i in 5:
			var d: Vector3 = UP.rotated(q.dir,TAU*i/5.0)
			var a: Vector3 = q.exit+d*0.35
			Ink.line(out,a,a+q.dir*0.187+d*0.14,0.072,LEAF,0.82)
	for k: Dictionary in knots:
		if is_instance_valid(k.p):
			_stem(out,k.q.exit,k.p.global_position,t)
			Lip.lip(out,k.anchor+UP*0.058,UP,0.28,t,0.94)
	for q: Dictionary in ribbons:
		if is_instance_valid(q.p):
			_stem(out,q.a,q.p.global_position,t)
