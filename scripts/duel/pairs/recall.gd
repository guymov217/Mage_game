extends "res://scripts/duel/pairs/door_cast.gd"
## A gold silhouette previews a recent real position. A dodge, fall,
## occupied threshold or hostile marker vetoes the body passage.
const Tape := preload("res://scripts/duel/pairs/grave_tape.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Safe := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffc254")
const PAPER := Color("fff3b3")
var echoes := []


func release_look() -> Dictionary:
	return {"chunks":[GOLD,Lip.ABYSS],"sparks":[PAPER,Lip.JADE],"light":GOLD,"n":13}


func exit_vector(at: Vector3) -> Vector3:
	var d := -flat_aim()
	if spec.form=="nova":
		d = (at-feet_point()).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
	return d.rotated(UP,float(cfg.angle_rad))*float(cfg.offset_m)+UP*float(cfg.height_m)


func _old(f: Fighter,lag: float) -> Dictionary:
	if not home.has_meta(Tape.KEY):
		return {}
	var tape: Tape = home.get_meta(Tape.KEY)
	var id := f.get_instance_id()
	var point := tape.behind(id,lag)
	if not point.is_finite():
		return {}
	var prev := point
	var face := f.yaw
	var first := true
	for row_: Dictionary in tape.footprints.get(id,[]):
		if float(row_.t)<tape.clock-lag:
			continue
		if not row_.get("feet",false) or prev.distance_to(row_.at)>float(cfg.rift_m) or absf(point.y-row_.at.y)>0.47:
			return {}
		if first:
			first = false
			face = float(row_.yaw)
		prev = row_.at
	if first or prev.distance_to(f.torso.global_position)>float(cfg.rift_m):
		return {}
	return {"at":point,"yaw":face}


func _unsafe(f: Fighter,to: Vector3) -> bool:
	# Bot perception can miss a trap hidden in fog. Ask the cast itself.
	for c: Node in home._alive():
		if c==self or c.retired or c.source==f:
			continue
		if c.hazard(to).is_finite() or c.hazard(to+UP*0.86).is_finite():
			return true
	for rune: RuneTrap in RuneTrap.waiting:
		if is_instance_valid(rune) and rune.is_inside_tree() and court.is_ancestor_of(rune) and rune.caster!=f and rune.state in ["wait","warn","hold"] and near_flat(rune.global_position,to,rune.R+0.39):
			return true
	return false


func _safe(f: Fighter,base: Vector3,to: Vector3) -> bool:
	if not base.is_finite() or not to.is_finite() or absf(base.y-to.y)>0.18:
		return false
	var length := base.distance_to(to)
	if length>float(cfg.return_m) or not Safe.clear(self,f,base,to,0.025) or _unsafe(f,to):
		return false
	if not sees(base+UP*0.36,to+UP*0.36) or not sees(base+UP*1.09,to+UP*1.09):
		return false
	var steps := ceili(length/0.24)
	for i in range(1,steps):
		var floor_ := Safe._floor(self,base.lerp(to,float(i)/steps))
		if not floor_.is_finite() or absf(floor_.y-base.y)>0.17:
			return false
	return true


func _snap(f: Fighter,q: Dictionary) -> void:
	if not Trip.allowed(self,f) or not mobile(f):
		return
	var past := _old(f,Tuning.f("combo.recall.lag_s"))
	var base := ground(f.torso.global_position)
	var to := ground(past.at) if not past.is_empty() else Vector3.INF
	if base.is_finite() and to.is_finite() and base.distance_to(to)<float(cfg.still_m):
		note("stood",f.get_instance_id())
		return
	var safe := _safe(f,base,to)
	var duration := control(f,float(cfg.snap_s))
	if duration<=0.0:
		return
	f.stagger = maxf(f.stagger,duration)
	if not safe or not Mouth.pass_once(self,q.gate):
		note("refused",f.get_instance_id())
		return
	var delta := to-base
	for part: RigidBody3D in Safe.limbs(f):
		part.global_position += delta
		part.snap_drawing()
	# Only the afterimage turns to the recorded heading. Aim stays live.
	echoes.append({"from":base,"to":to,"yaw":past.yaw,"born":age})
	splash(to+UP*0.31,UP,11,1.83,0.052,[GOLD,Lip.JADE,PAPER])
	cue("bubble_out",to)
	note("recalled",to)


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	note("opened",q.exit)


func _press(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or not is_instance_valid(f.torso) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
		return
	var exit: Vector3 = q.exit
	var p := brushes(f,exit,float(cfg.range_m)) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze:
		return
	var face := skin_at(f,exit) if f is Creature else p.global_position
	var way := exit.direction_to(face)
	if way.dot(q.dir)<0.23 or face.distance_to(exit)>float(cfg.range_m) or not sees(exit,face) or Mouth.guarded(self,f,q.gate,face,"space"):
		return
	_snap(f,q)
	if not f is Creature:
		face = p.global_position
	else:
		face = skin_at(f,exit)
	var h := blow(f,p,face,way,budget*float(cfg.hit_k)*float(q.k),"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",exit)
	eats(h,float(cfg.pit_m))
	pay_off(f,way.slide(UP).normalized(),float(cfg.push_mps)*sqrt(float(q.k)),Ink.pay(true),"space")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read or not q.has("sampled"):
		q["sampled"] = true
		for f: Fighter in others():
			_press(q,f)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["chaos","arcane"]:
		arcane(at,r)


func after(_dt: float) -> void:
	echoes = echoes.filter(func(q):return age-float(q.born)<0.39)


func busy() -> bool:
	return super() or not echoes.is_empty()


func _outline(out: Array,a: Vector3,yaw: float,shine: float) -> void:
	var face := Vector3(sin(yaw),0,cos(yaw))
	var side := face.cross(UP)
	var waist := a+UP*0.82
	for i: int in [-1,1]:
		Ink.line(out,a+side*i*0.16,waist,0.075,GOLD,shine)
		Ink.line(out,waist,waist+UP*0.44+side*i*0.23,0.077,PAPER,shine)
		Ink.line(out,waist+UP*0.44+side*i*0.23,waist+UP*0.18+side*i*0.31+face*0.2,0.068,GOLD,shine)
	out.append(VoxelShape.cube(waist+UP*0.63,0.24,GOLD,shine))
	out.append(VoxelShape.cube(waist+UP*0.64+face*0.13,0.091,PAPER,shine))


func details(out: Array) -> void:
	const ThreadInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var head: Vector3 = jet.from
		var point: Vector3 = jet.to
		for strip in 9:
			ThreadInk.line(out,head.lerp(point,strip/9.0),head.lerp(point,(strip+1)/9.0),0.071,Color("8de8d1"),1.04)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in fields:
		Lip.lip(out,q.exit,q.dir,0.53,t,1.0)
	for q: Dictionary in marks:
		for f: Fighter in others():
			if not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r)+0.31:
				continue
			var past := _old(f,maxf(0.04,Tuning.f("combo.recall.lag_s")-(float(q.due)-age)))
			if not past.is_empty() and sees(q.exit,past.at):
				var foot := ground(past.at)
				if foot.is_finite():
					_outline(out,foot,past.yaw,0.64)
					Lip.lip(out,foot+UP*0.065,UP,0.51,t,0.93)
			break
	for q: Dictionary in echoes:
		var u := clampf((age-float(q.born))/0.39,0.0,1.0)
		_outline(out,q.from.lerp(q.to,u),q.yaw,1.2-u)
		Lip.lip(out,q.to+UP*0.065,UP,0.42+0.31*u,t,1.0-u)
