extends "res://scripts/duel/pairs/root_gate.gd"
## A crown stays over its own trunk. The rider is never teleported,
## welded to the tree or given a different gravity setting.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const OWNER := &"ord_treetop"
const VIOLET := Color("dcb3ff")
var roots := []
var riders := {}
var drops := {}


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[VIOLET,Hedge.LEAF],"light":VIOLET,"n":15}


func valid(f: Fighter) -> bool:
	if not super(f) or friend(f):
		return false
	if f is Creature:
		var owner := int(f.memory.get("summoner",-1))
		if owner>=0 and (owner==source.slot or SpellHits.teammate(owner,source)):
			return false
	return true


func _free(f: Fighter) -> bool:
	if not is_instance_valid(f.torso) or f.torso.freeze or not f.alive or is_instance_valid(f.grabbed_by) or f.holding!=null or DuelDodge.passing(f):
		return false
	if f.has_meta(&"floor_door_cast") or f.has_meta(&"ord_mooring") or Knockback.guarded(f):
		return false
	if f is Creature:
		return not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0
	return f.state=="stand"


func _plant(f: Fighter) -> void:
	var id := f.get_instance_id()
	if controlled.has(id) or f.has_meta(OWNER) or not _free(f) or roots.size()>=int(cfg.max_stems):
		return
	var mid := f.torso.global_position
	var a := ground(mid,3.42)
	if not a.is_finite() or not sees(a+UP*0.17,mid):
		return
	for seed: Dictionary in roots:
		if a.distance_squared_to(seed.at)<0.089:
			return
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")
	if f!=source:
		span *= clampf(float(home.room.dazes(f)),0.0,1.0)
		if span<0.09 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
			return
	controlled[id] = true
	Hedge.add(self,a,float(cfg.stalk_m),0.12,age-0.08,0.05,age+span,id)
	var trunk: Dictionary = roots.back()
	riders[id] = {"f":f,"stem":trunk,"base":mid,"stature":mid.y-a.y,"peak":mid.y,"stop":INF}
	f.set_meta(OWNER,get_instance_id())
	note("ride" if f==source else "lifted",id)
	cue("root_creep",a)


func raise() -> void:
	var a := feet_point()
	_plant(source)
	_race(a,ev.lock_point,0.73,true)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	if spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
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
	dust.colors = [Hedge.BARK,Hedge.LEAF,VIOLET]
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	else:
		_plant(f)


func _unseat(id: int,reason: String,fall: bool) -> void:
	var q: Dictionary = riders[id]
	riders.erase(id)
	roots.erase(q.stem)
	if is_instance_valid(q.f) and q.f.get_meta(OWNER,0)==get_instance_id():
		q.f.remove_meta(OWNER)
		if fall and q.f!=source and float(q.peak)-q.base.y>float(cfg.drop_m):
			drops[id] = {"f":q.f,"stature":q.stature,"peak":q.peak,"end":age+float(cfg.drop_s),"speed":0.0}
	if not retired:
		note(reason,id)
		var top: Vector3 = q.stem.at+UP*float(q.stem.high)
		splash(top,UP,11,1.56,0.086,[Hedge.LEAF,Hedge.JADE,VIOLET],0.64)


func _support(id: int,q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.f) or q.f.get_meta(OWNER,0)!=get_instance_id() or not _free(q.f) or (q.f!=source and not valid(q.f)):
		_unseat(id,"escaped",false)
		return
	var f: Fighter = q.f
	var stem: Dictionary = q.stem
	if not roots.has(stem) or age>=float(stem.end):
		_unseat(id,"dropped",true)
		return
	var mid := f.torso.global_position
	var side: Vector3 = (mid-stem.at).slide(UP)
	var reach := float(cfg.drift_m) if spec.form=="imbue" else float(cfg.canopy_m)
	if side.length()>reach or not sees(stem.at+UP*0.15,mid):
		_unseat(id,"stepped_off",true)
		return
	var y := mid.y-float(q.base.y)
	var cap := minf(Tuning.f("combo.nature_levitation.height_m"),Tuning.f("levitation.max_drift_m"))
	var head := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	var probe := head.global_position+UP*(head.half_ext.y+float(cfg.roof_m))
	if not sees(head.global_position,probe):
		q.stop = minf(float(q.stop),maxf(y,0.0))
		note("roof",probe)
	var h := minf(cap,float(q.stop))
	var speed := float(cfg.grow_mps)
	# Follow the body as it rises so a stalled rider never clips into
	# the crown. Only the observed fall from this position can hurt.
	stem.high = clampf(y+0.13,0.095,cap)
	q.peak = maxf(float(q.peak),minf(mid.y,float(q.base.y)+cap))
	if f is Creature:
		var body := (f as Creature).reactor()
		body.reel_t = maxf(body.reel_t,dt*2.0)
	Lift._drive(f,clampf((h-y)*5.1,-1.37,speed),dt,true)
	if f==source or side.length()<=float(cfg.catch_m):
		return
	var inward := -side.normalized()*minf(dt*4.73,side.length()-float(cfg.catch_m))
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.freeze and not part.missing and not part.severed:
			part.apply_central_impulse(inward*part.mass)


func _landing(id: int,q: Dictionary) -> void:
	if age>=float(q.end) or not is_instance_valid(q.f) or not valid(q.f) or not _free(q.f) or q.f.has_meta(OWNER):
		drops.erase(id)
		return
	var f: Fighter = q.f
	var mid := f.torso.global_position
	q.speed = maxf(float(q.speed),-f.torso.linear_velocity.y)
	var soil := ground(mid,4.9)
	if not soil.is_finite() or mid.y-soil.y>float(q.stature)+0.09:
		return
	if not f is Creature and not f.on_ground:
		return
	drops.erase(id)
	var actual := minf(float(q.peak)-mid.y,Tuning.f("combo.nature_levitation.height_m"))
	var p := leg(f)
	if actual<float(cfg.drop_m) or not is_instance_valid(p) or p.freeze or p.missing or p.severed or p.fighter!=f or not sees(soil+UP*0.17,p.global_position):
		return
	var fraction := clampf(actual/Tuning.f("combo.nature_levitation.height_m"),0.0,1.0)
	var force := minf(budget*float(cfg.land_k)*fraction,float(q.speed)*Knockback.body_mass(f)*0.12)
	var h := blow(f,p,p.global_position,-UP,force,"nature")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.bruise_m)*fraction)
		cue("root_snap",soil)
		note("landing",force)
		note("lost_height",actual)


func advance(dt: float) -> void:
	super(dt)
	if coat>0.0 and source.in_air() and source.jump_t>0.0 and not controlled.has(source.get_instance_id()):
		_plant(source)
	for id: int in riders.keys():
		_support(id,riders[id],dt)
	for id: int in drops.keys():
		_landing(id,drops[id])
	if roots.is_empty():
		Hedge.detach(self)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	super(a,b,r,why)
	Hedge.sever(self,a,b,r,why)
	for id: int in riders.keys():
		if not roots.has(riders[id].stem):
			_unseat(id,"dropped",true)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	var blocked_shot := Hedge.stop(self,p,cut)
	if cut.has("stem") and not roots.has(cut.stem) and riders.has(int(cut.stem.zone)):
		_unseat(int(cut.stem.zone),"dropped",true)
	return blocked_shot


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="gravity":
		return
	for id: int in riders.keys():
		var q: Dictionary = riders[id]
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var mid: Vector3 = q.f.torso.global_position
		var foot: Vector3 = q.stem.at+UP*0.19
		if (at.distance_to(mid)<=r+0.52 and sees(at,mid)) or (at.distance_to(foot)<=r+float(cfg.stalk_m) and sees(at,foot)):
			_unseat(id,"grounded",true)


func moving() -> bool:
	return super() or not riders.is_empty() or not drops.is_empty()


func release_all() -> void:
	for id: int in riders.keys():
		_unseat(id,"released",false)
	roots.clear()
	drops.clear()
	Hedge.detach(self)
	super()


func _sapling(out: Array,a: Vector3,t: float,u: float) -> void:
	var tip := a+UP*u+flat_aim()*(0.072*sin(3.6*t+a.x))
	Ink.line(out,a,tip,0.136,Hedge.BARK)
	for i in 5:
		var d := flat_aim().rotated(UP,TAU*i/5.0)
		var twig := tip+d*0.28+UP*0.17
		Ink.line(out,a.lerp(tip,0.54),twig,0.089,Hedge.JADE)
		Ink.line(out,twig,twig+d*0.084+UP*0.21,0.108,Hedge.LEAF,0.73)
		out.append(VoxelShape.cube(twig,0.098,VIOLET,0.91))


func paint(out: Array) -> void:
	if retired:
		return
	var t := 0.0 if quiet else age
	for foot: Vector3 in posts:
		_sapling(out,foot,t,0.75)
	if not trap.is_empty():
		_sapling(out,trap.at,t,0.12)
	if coat>0.0 and is_instance_valid(source.torso):
		var a := source.torso.global_position
		for j: int in [-1,1]:
			_sapling(out,a+flat_aim().cross(UP)*j*0.41-UP*0.27,t,0.39)
	if not jet.is_empty():
		var a: Vector3 = jet.from
		for i in 34:
			var u := fposmod(i/34.0+t*1.25,1.0)
			out.append(VoxelShape.cube(a.lerp(jet.to,u),0.072,Hedge.LEAF if i%3 else VIOLET,1.09))
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			var point: Vector3 = q.road[i]+UP*0.049
			Ink.line(out,q.road[i-1]+UP*0.048,point,0.104,Leaf.BARK[i%4])
			if i%3==0:
				var bud: Vector3 = point+UP*0.21+q.d.cross(UP)*(0.11 if i%2 else -0.11)
				Ink.line(out,point,bud,0.067,Hedge.LEAF)
				out.append(VoxelShape.cube(bud,0.084,VIOLET,1.03))
	for q: Dictionary in riders.values():
		var a: Vector3 = q.stem.at
		var h := float(q.stem.high)
		var top := a+UP*h
		var kink := a.lerp(top,0.63)+flat_aim()*0.07
		for i in 6:
			var d := flat_aim().rotated(UP,i*TAU/6.0)
			Ink.line(out,a+d*0.13,kink+d*0.14,0.157,Leaf.BARK[i%4])
			Ink.line(out,kink+d*0.14,top+d*0.17,0.137,Leaf.BARK[(i+1)%4])
			Ink.line(out,a+d*0.13,a+d*0.63+UP*0.048,0.12,Hedge.BARK)
			var tilt := 0.082*sin(4.5*t+i*1.7)
			var fork := top+d*0.56+UP*(0.12+tilt)
			Ink.line(out,kink+d*0.14,fork,0.13,Hedge.BARK)
			for j: int in [-1,1]:
				var point := fork+d.rotated(UP,0.52*j)*0.38+UP*(0.41+tilt)
				Ink.line(out,fork,point,0.083,Hedge.JADE)
				Ink.line(out,point,point+d*0.21+UP*0.16,0.16,Hedge.LEAF,0.54)
				Ink.line(out,point,point-d*0.047+UP*0.32,0.061,VIOLET,0.87)
				out.append(VoxelShape.cube(point,0.193,VIOLET if i%2 else Hedge.JADE,0.51))
