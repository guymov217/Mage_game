extends "res://scripts/duel/pairs/root_gate.gd"
## A single claim with changing slack. No time bubble, second hit,
## renewed timer, hidden teleport or automatic reattachment.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
var roots := []
var coils := {}
var coat_spot := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks":[Hedge.BARK,Hedge.LEAF],"light":Hedge.GOLD,"sparks":[Hedge.GOLD,Hedge.JADE],"n":13}


func wall() -> void:
	super()
	for a: Vector3 in posts:
		Hedge.add(self,a,0.48,1.84,age+float(cfg.arm_s),float(cfg.grow_s),age+spec.duration_s)


func raise() -> void:
	var at := spot_ahead()
	if not at.is_finite() or not sees(ev.tip,at+UP*0.17):
		return
	posts.append(at)
	next_post = age+float(cfg.arm_s)
	Hedge.add(self,at,0.56,2.74,next_post,float(cfg.grow_s),age+spec.duration_s)
	cue("root_creep",at)


func imbue() -> void:
	super()
	coat_spot = feet_point()


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	for f: Fighter in others():
		if q.restrict!=0 and f.get_instance_id()!=int(q.restrict):
			continue
		if struck.has(f.get_instance_id()) or flat_gap(f,at)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,at)
		if p!=null and sees(at+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var dust := Hand.print_of()
	dust.colors = [Hedge.BARK,Hedge.LEAF,Hedge.GOLD]
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if controlled.has(id) or Tuning.i("combo.zone_control_hits")<1 or not valid(f) or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var foot := ground(f.torso.global_position)
	if not foot.is_finite() or not sees(f.torso.global_position,foot+UP*0.11):
		return
	var span := float(cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	var style := {"colors":[Hedge.BARK,Hedge.JADE,Hedge.LEAF],"slow":0.81,"bulk":1.06,"width_m":0.043,"emit":0.39,"turns":1.63}
	var knot := hold(f,foot,span,style)
	if knot==null:
		return
	controlled[id] = true
	coils[id] = {"f":f,"at":foot,"knot":knot,"born":age,"stage":0,"end":age+knot.span}
	note("loose",id)


func _drop(id: int,why: String) -> void:
	var q: Dictionary = coils[id]
	coils.erase(id)
	if is_instance_valid(q.knot) and not q.knot.done:
		q.knot.release(why)
	if not retired:
		note(why,id)


func _tighten(id: int,q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not home.can_hit(q.f) or age>=float(q.end) or not is_instance_valid(q.knot) or q.knot.done:
		_drop(id,"released")
		return
	var f: Fighter = q.f
	if DuelDodge.passing(f) or not valid(f) or not sees(q.at+UP*0.19,f.torso.global_position):
		_drop(id,"escaped")
		return
	var gap := flat_gap(f,q.at)
	if gap>float(cfg.tear_m) or int(q.stage)==0 and gap>float(cfg.escape_m):
		_drop(id,"escaped")
		return
	var stage := mini(2,floori((age-float(q.born))/Tuning.f("combo.nature_time.stage_s")))
	if stage<=int(q.stage):
		return
	q.stage = stage
	q.knot.look.slow = 0.42 if stage==1 else 0.0
	q.knot.look.width_m = 0.046+stage*0.027
	q.knot.look.bulk = 1.05+stage*0.24
	q.knot.look.turns = 1.73+stage*0.64
	cue("root_creep",q.at)
	splash(q.at,UP,8,1.71,0.047,[Hedge.BARK,Hedge.LEAF,Hedge.GOLD],0.82)
	note("tight" if stage==1 else "locked",id)


func advance(dt: float) -> void:
	super(dt)
	for id: int in coils.keys():
		_tighten(id,coils[id])
	roots = roots.filter(func(q):return Hedge.living(self,q))
	if roots.is_empty():
		Hedge.detach(self)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	super(a,b,r,why)
	Hedge.sever(self,a,b,r,why)
	for id: int in coils.keys():
		var foot: Vector3 = coils[id].at+UP*0.26
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(foot,a,b)
		if foot.distance_to(near_)<=r+0.37 and sees(near_,foot):
			_drop(id,why)
	for point: Vector3 in posts.duplicate():
		var at: Vector3 = point+UP*0.49
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(at,a,b)
		if at.distance_to(near_)<=r+0.48 and sees(near_,at):
			posts.erase(point)


func felt(school: String,at: Vector3,r: float,_power: float,_from: Vector3) -> void:
	if school=="chaos":
		_sever(at,at+UP*0.11,r,"scrambled")


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if Hedge.stop(self,p,cut):
		return true
	if cut.has("stem") and not roots.has(cut.stem):
		posts.erase(cut.stem.at)
	return false


func moving() -> bool:
	return super() or not coils.is_empty() or not roots.is_empty()


func release_all() -> void:
	for id: int in coils.keys():
		_drop(id,"spent")
	Hedge.detach(self)
	roots.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	var t := 0.0 if quiet else age
	Hedge.draw(self,out,t)
	for q: Dictionary in coils.values():
		for i: int in int(q.stage)+1:
			var ring: Vector3 = q.at+UP*(0.139+i*0.17)
			for n in 9:
				var d := flat_aim().rotated(UP,TAU*n/9.0+t*0.51)
				var a := ring+d*(0.49-0.064*i)
				Ink.line(out,a,a+d.cross(UP)*0.147+UP*0.071,0.073,Hedge.GOLD if n%3==0 else Hedge.LEAF,0.87)
	if coat>0.0 and coat_spot.is_finite() and source.torso.global_position.distance_to(coat_spot+UP*0.91)<1.12:
		for n in 5:
			var a := coat_spot+flat_aim().rotated(UP,n*TAU/5.0)*0.46
			_branch(out,a+UP*0.051,a+UP*minf(0.91,0.19+age*0.64))
