extends "res://scripts/duel/pairs/fire_front.gd"
## A travelling front makes a short fold along its actual direction.
## Pressure lands once. A blocked step cannot turn into a wall slam.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Rim := preload("res://scripts/duel/pairs/portal_lip.gd")
var steps := []
var ripples := []


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,MINT],"sparks":[Rim.JADE,HOT],"light":MINT,"n":12}


func water(_at: Vector3,_r: float) -> void: pass


# The single control claim belongs to the step and the settling beat.
func _control(_f: Fighter,_k: float) -> void: pass


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if not Trip.allowed(self,f) or Tuning.i("combo.zone_control_hits")<1:
		return true
	var foot := ground(f.torso.global_position)
	if not foot.is_finite():
		return true
	var way := d.slide(UP).normalized()
	if way.is_zero_approx() or spec.form=="wall":
		way = flat_aim()
	var reach := Tuning.f("combo.displace.m")
	var to := Path._floor(self,foot+way*reach)
	if not to.is_finite() or absf(to.y-foot.y)>0.13:
		note("blocked_step",f.get_instance_id())
		return true
	steps.append({"f":f,"id":f.get_instance_id(),"at":foot,"to":to,"way":way,"due":age+float(cfg.count_s),"k":k})
	note("step_at",foot)
	note("step_to",to)
	return true


func fold_mouths() -> Array:
	var out := []
	for q: Dictionary in steps:
		out.append(q.at+UP*0.25)
		out.append(q.to+UP*0.25)
	return out


func _permitted(f: Fighter,base: Vector3,to: Vector3) -> bool:
	if not base.is_finite() or not to.is_finite() or absf(to.y-base.y)>0.13:
		return false
	if not sees(f.torso.global_position,to+UP*0.91):
		return false
	# Boxes overlap along the entire route. Check the original limbs,
	# the held wand, standing support and other occupants at each sample.
	var count := maxi(1,ceili(base.distance_to(to)/0.42))
	for i in range(1,count+1):
		var next := base.lerp(to,i/float(count))
		if not Path.clear(self,f,base,next,0.067):
			return false
	return true


func _cross(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not eligible(f) or not Trip.allowed(self,f) or flat_gap(f,q.at)>float(cfg.answer_m):
		note("escaped",q.id)
		return
	var base := ground(f.torso.global_position)
	if not _permitted(f,base,q.to):
		note("blocked_step",q.id)
		return
	var beat := float(cfg.stagger_s)*clampf(float(q.k),0.51,1.0)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if beat<0.047 or not RuneTrap.claim_control(f,beat):
		note("immune",q.id)
		return
	var before := f.jump_t
	var original := {}
	for body: RigidBody3D in Path.limbs(f):
		original[body] = body.linear_velocity
	Path.move(self,{"f":f,"base":base,"to":q.to,"rise":0.0,"bone":{}})
	f.jump_t = before
	for body: RigidBody3D in original:
		body.linear_velocity = original[body]
	f.stagger = maxf(f.stagger,beat)
	ripples.append({"at":base,"to":q.to,"way":q.way,"born":age})
	cue("bubble_out",q.to+UP)
	splash(q.to+UP*0.35,UP,13,1.64,0.064,[SKY,MINT,Rim.JADE],0.93)
	note("folded",q.id)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for q: Dictionary in steps.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso):
			steps.erase(q)
		elif age>=float(q.due):
			steps.erase(q)
			_cross(q)
	ripples = ripples.filter(func(p):return age-float(p.born)<0.33)


func _disrupt(at: Vector3,r: float,why: String) -> void:
	for q: Dictionary in steps.duplicate():
		for point: Vector3 in [q.at+UP*0.25,q.to+UP*0.25]:
			if at.distance_to(point)<r+0.58 and sees(at,point):
				steps.erase(q)
				note(why,q.id)
				break


func gust(at: Vector3,r: float) -> void:
	_disrupt(at,r,"broken")
	super(at,r)


func arcane(at: Vector3,r: float) -> void:
	_disrupt(at,r,"sealed")


func active() -> bool:
	return super() or not steps.is_empty() or not ripples.is_empty()


func retire() -> void:
	steps.clear()
	ripples.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var x := flat_aim().cross(UP)
	for i in 3:
		var v := at+UP*k*(0.22+0.34*i)+flat_aim()*0.077*sin(t*5.83+i+seed)
		Ink.line(out,v-x*0.23,v+UP*0.16,0.073,MINT,0.92)
		Ink.line(out,v+UP*0.16,v+x*0.23,0.073,SKY,0.88)


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in steps+ripples:
		var x: Vector3 = q.way.cross(UP)
		var u := clampf((age-float(q.get("born",age)))/0.33,0.0,1.0)
		Rim.lip(out,q.at+UP*0.31,q.way,0.43,t,1.0-u)
		Rim.lip(out,q.to+UP*0.31,-q.way,0.43,t,1.0-u)
		for i in 3:
			var p: Vector3 = q.at.lerp(q.to,0.21+i*0.29)+UP*(0.14+0.94*u)
			for j: int in [-1,1]:
				Ink.line(out,p+x*(j*0.187),p+q.way*0.17,0.071,MINT,1.04)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in steps:
		lamps.append({"at":q.to+UP*0.42,"c":Rim.JADE,"e":0.81,"r":1.84})
		if lamps.size()==2:
			break
	return lamps
