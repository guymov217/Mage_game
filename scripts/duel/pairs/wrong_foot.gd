extends "res://scripts/duel/pairs/fire_front.gd"
## The returning drone opposes a step along the listener's own forward
## axis. It cannot turn, steer, or reverse a stationary listener.
const PINK := Color("ff9cd4")
var listeners := {}
var kicks := []


func start() -> void:
	hot_voice = false
	super()


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,PINK],"sparks":[MINT,PINK],"light":MINT,"n":12}


func water(_at: Vector3,_r: float) -> void: pass


func _control(_f: Fighter,_k: float) -> void: pass


func _hears(f: Fighter) -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_clear_mind"):
		return false
	if not is_instance_valid(f) or not f.alive or not eligible(f) or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) or f.state in ["down","rising"] or DuelDodge.passing(f):
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	for c: Node in home._alive():
		if c!=self and not c.retired and c.has_method(&"deafens") and c.deafens(f):
			return false
	return true


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if not _hears(f) or Tuning.i("combo.zone_control_hits")<1:
		return true
	var reach := float(cfg.beam_m)
	var share := clampf(1.0-ev.tip.distance_to(pt)/reach,0.0,1.0)
	var cap := minf(Tuning.f("psychic.confusion_s"),Tuning.f("psychic.motion_cap_s"))
	var span := cap*sqrt(share)*clampf(k*home.room.dazes(f),0.0,1.0)
	if span<float(cfg.tell_s)+0.04 or not RuneTrap.claim_control(f,span):
		return true
	var id := f.get_instance_id()
	listeners[id] = {"f":f,"id":id,"next":age+float(cfg.tell_s),"end":age+span,"used":0}
	f.stagger = maxf(f.stagger,minf(span,float(cfg.stagger_s)*k))
	note("heard",span)
	return true


func _axis(f: Fighter) -> Vector3:
	if f is Creature and f.brain!=null:
		return f.brain.gaze_axis().slide(UP).normalized()
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f==f:
			return Vector3(sin(w.face_yaw),0.0,cos(w.face_yaw))
	return Vector3(sin(f.torso.global_rotation.y),0.0,cos(f.torso.global_rotation.y))


func _wrong_beat(q: Dictionary) -> void:
	var f: Fighter = q.f
	var n := _axis(f)
	q.next = age+float(cfg.echo_s)
	q.used += 1
	if f.in_air() or RuneTrap._roots.has(q.id):
		return
	var approach := Knockback.com_velocity(f).dot(n)
	if absf(approach)<float(cfg.walk_mps):
		note("side_step",q.id)
		return
	var speed := minf(absf(approach)*0.88,float(cfg.counter_mps))*clampf(home.room.yields(f),0.0,1.0)
	var kick := Knockback._cap(f,-signf(approach)*n*speed)
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.missing and not limb.severed and not limb.freeze:
			limb.apply_central_impulse(kick*limb.mass)
	kicks.append({"at":f.torso.global_position,"axis":kick.normalized(),"born":age})
	cue("fuse_spit",f.torso.global_position)
	note("velocity",approach*n)
	note("answer",kick)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	kicks = kicks.filter(func(q):return age-float(q.born)<0.26)
	for q: Dictionary in listeners.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _hears(q.f) or int(q.used)>=int(cfg.beats):
			listeners.erase(q.id)
		elif age>=float(q.next):
			_wrong_beat(q)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	for q: Dictionary in listeners.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var at: Vector3 = q.f.torso.global_position
		var point := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(at,a,b)
		if point.distance_to(at)<=r+0.36 and sees(point,at):
			listeners.erase(q.id)
			note("settled",q.id)


func gust(at: Vector3,r: float) -> void:
	super(at,r)
	lit_segment(at,at,r,null)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)
	else:
		super(school,at,r,energy,from_)


func active() -> bool:
	return super() or not listeners.is_empty() or not kicks.is_empty()


func retire() -> void:
	listeners.clear()
	kicks.clear()
	super()


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in listeners.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position-UP*0.29
		var axis := _axis(q.f)
		var side := axis.cross(UP)
		var gap := 0.42+0.29*clampf((float(q.next)-age)/float(cfg.echo_s),0.0,1.0)
		for i: int in [-1,1]:
			var b := a+axis*gap*i
			for j: int in [-1,1]:
				Ink.line(out,b,b+side*j*0.29+axis*i*0.21,0.068,PINK,1.05)
	for q: Dictionary in kicks:
		for i: int in [-1,0,1]:
			var a: Vector3 = q.at+UP*i*0.21
			Ink.line(out,a,a+q.axis*0.77,0.059,MINT,1.22)
