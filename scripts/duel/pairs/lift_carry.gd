extends "res://scripts/duel/pairs/door_cast.gd"
## Ordinary forces raise and support the passenger. Crossing needs
## real height, the original floor ring and a still-clear destination.
const Trip := preload("res://scripts/duel/pairs/ring_shuttle.gd")
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const LILAC := Color("d9b3fd")


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var n := marks.size()
	super(at,r,k,wait,single)
	if n==marks.size():
		return
	var q: Dictionary = marks.back()
	var axis := flat_aim()
	if spec.form=="nova":
		axis = (at-source.torso.global_position).slide(UP).normalized()
		if axis.is_zero_approx():
			axis = flat_aim()
	var side := axis.cross(UP)
	# Aim to either edge of the stance to choose the side. Centred
	# shots send straight on. The destination freezes with the chime.
	var best := r
	var bias := 0.0
	for f: Fighter in others():
		if not eligible(f,single) or not is_instance_valid(f.torso):
			continue
		var gap := flat_gap(f,at)
		if gap<best:
			best = gap
			bias = (at-f.torso.global_position).dot(side)
	if absf(bias)>0.16 and spec.form not in ["nova","burst"]:
		axis = side*signf(bias)
	var reach := minf(float(cfg.offset_m),Tuning.f("combo.lift_carry.range_m"))
	var point := ground(at+axis*reach+UP*0.72)
	q["to"] = Vector3.INF
	q["seat"] = {}
	q["countered"] = false
	if point.is_finite() and absf(point.y-at.y)<1.51 and Trip.Exit._stand(self,point) and sees(at+UP*0.92,point+UP*0.92):
		q.to = point
		note("landing",point)


func _start_ride(q: Dictionary,f: Fighter) -> void:
	if q.countered or not q.to.is_finite() or not q.seat.is_empty() or not Trip.eligible(self,f) or f.in_air():
		return
	var base := ground(f.torso.global_position)
	if not Trip.passable(self,f,base,base,float(cfg.hold_m)) or not Trip.passable(self,f,base,q.to,float(cfg.hold_m)):
		note("obstructed",q.to)
		return
	var interval := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		interval *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if interval<=0.0:
			return
	if interval<0.26 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,interval):
		note("immune",q.at)
		return
	q.seat = {"f":f,"y":f.torso.global_position.y,"base":base,"passed":false}
	q.end = age+interval
	f.set_meta(Trip.OWNER,get_instance_id())
	note("lifted",f.get_instance_id())


func _under(q: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := leg(f)
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.global_position.y>float(q.at.y)+1.62 or not sees(q.at+UP*0.12,p.global_position):
			continue
		var h := blow(f,p,p.global_position,UP,budget*float(cfg.hit_k)*float(q.k),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		_start_ride(q,f)
		pay_off(f,UP,float(cfg.push_mps)*sqrt(float(q.k)),Lip.mark(false),"space")
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		if spec.form not in ["wall","raise"]:
			break


func unfold(q: Dictionary) -> void:
	if spec.form=="wall":
		# A wall can receive a later entrant, like Gaze Tunnel. A real
		# seat takes over its own expiry and the cast still marks struck.
		q.end = age+minf(1.67,spec.duration_s)
	_under(q)


func _cross(q: Dictionary,f: Fighter) -> bool:
	var base := ground(f.torso.global_position)
	if not base.is_finite() or base.distance_to(q.at)>float(cfg.escape_m) or int(q.gate.passes)>=mini(2,int(Tuning.value("lab.snatch").pass_limit)):
		return false
	if not Trip.passable(self,f,base,q.to,0.14) or not sees(f.torso.global_position,q.exit):
		note("obstructed",q.to)
		return false
	var by: Vector3 = q.to-base
	if by.slide(UP).length()>Tuning.f("combo.lift_carry.range_m"):
		return false
	Trip.move(f,by)
	q.gate.passes = int(q.gate.passes)+1
	q.seat.passed = true
	q.seat.y = float(q.seat.y)+by.y
	cue("bubble_out",q.to)
	note("carried",f.get_instance_id())
	note("rise",f.torso.global_position.y-float(q.seat.y))
	return true


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	if q.seat.is_empty():
		if read and spec.form in ["wall","raise"]:
			_under(q)
		return
	if q.countered or not is_instance_valid(q.seat.f):
		finish(q)
		return
	var f: Fighter = q.seat.f
	if not eligible(f) or f.get_meta(Trip.OWNER,0)!=get_instance_id() or not is_instance_valid(f.torso) or f.holding!=null or is_instance_valid(f.grabbed_by):
		finish(q)
		return
	var lift := f.torso.global_position.y-float(q.seat.y)
	if (not f is Creature and f.state!="stand") or lift>Tuning.f("levitation.max_drift_m"):
		finish(q)
		return
	if not q.seat.passed:
		if flat_gap(f,q.at)>float(cfg.escape_m):
			finish(q)
			return
		if lift>=float(cfg.rise_m) and not _cross(q,f):
			finish(q)
			return
	var target := float(cfg.climb_mps)
	if q.seat.passed:
		target = clampf((float(cfg.hold_m)-lift)*3.65,-1.2,1.38)
	Lift._drive(f,target,dt,true)


func closed(q: Dictionary) -> void:
	if q.get("seat",{}).is_empty():
		return
	if is_instance_valid(q.seat.f) and q.seat.f.get_meta(Trip.OWNER,0)==get_instance_id():
		q.seat.f.remove_meta(Trip.OWNER)
	note("released",q.at)
	q.seat.clear()


func near_door(q: Dictionary,at: Vector3,r: float) -> bool:
	return super(q,at,r) or q.to.is_finite() and (q.to+UP*float(cfg.hold_m)).distance_to(at)<=r+1.04


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="gravity":
		return
	for q: Dictionary in marks+fields:
		var touches := near_door(q,at,r)
		if not q.seat.is_empty() and is_instance_valid(q.seat.f):
			touches = touches or q.seat.f.torso.global_position.distance_to(at)<=r+0.76
		if touches:
			q.countered = true
			note("grounded",q.at)
			if q in fields:
				finish(q)


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("69cffc"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in marks+fields:
		Lip.lip(out,q.at+UP*0.064,UP,0.79,t,0.81)
		if q.countered:
			continue
		Lip.lip(out,q.exit,UP,0.72,t,0.89)
		if q.to.is_finite():
			Lip.lip(out,q.to+UP*float(cfg.hold_m),UP,0.71,t,0.83)
		for i in 12:
			var d := flat_aim().rotated(UP,TAU*i/12.0+t*0.75)
			var position_: Vector3 = q.at+d*0.63+UP*float(cfg.drop_m)*fposmod(i/12.0+t*0.92,1.0)
			out.append(VoxelShape.cube(position_,0.085,LILAC,1.14))
