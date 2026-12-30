extends "res://scripts/duel/pairs/living_scale.gd"
## The two thresholds belong to the same living seed. Only a new step
## counts. Opening under a stationary foot never hijacks its owner.
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LEAF := Color("99ec73")
const STEM := Color("327541")
var passage := {}
var spent := false
var travelled := {}


func palette() -> Array:
	return [STEM,LEAF,Lip.JADE,Color("fae078")]


func _valid_route(p: Vector3,q: Vector3) -> bool:
	return p.is_finite() and q.is_finite() and absf(p.y-q.y)<0.23 and p.distance_to(q)>float(cfg.step_m)*2.4 and p.distance_to(q)<=Tuning.f("space.max_range") and Path._stand(self,p) and Path._stand(self,q) and sees(p+UP*0.88,q+UP*0.88)


func _seed(at: Vector3) -> void:
	if retired or spent or not passage.is_empty() or not is_instance_valid(source):
		return
	var a := ground(at)
	var foot := feet_point()
	if not foot.is_finite() or not a.is_finite():
		return
	for rot: float in [1.57,-1.57,3.14,0.0]:
		var offset := flat_aim().rotated(UP,rot)*Tuning.f("combo.life_space.exit_m")
		var b := Path._floor(self,foot+offset)
		if not _valid_route(a,b) or not sees(foot+UP*0.74,b+UP*0.74):
			continue
		passage = {"at":a,"exit":b,"inside":{},"ready":age+float(cfg.tell_s),"end":age+float(cfg.open_s)*Tuning.f("combo.payload_share"),"n":0}
		cue("root_creep",a)
		cue("charge_hum_rise",b)
		note("garden",a)
		note("home",b)
		for f: Fighter in _visitors():
			passage.inside[f.get_instance_id()] = _side(f)
		return


func fold_mouths() -> Array:
	return [] if passage.is_empty() else [passage.at+UP*0.14,passage.exit+UP*0.14]


func _close(why: String) -> void:
	if passage.is_empty():
		return
	spent = true
	for p: Vector3 in fold_mouths():
		splash(p,UP,11,1.36,0.061,palette(),0.84)
	passage.clear()
	note(why)


func _touch_mouth(p: Vector3,r: float,why: String) -> void:
	for at: Vector3 in fold_mouths():
		if p.distance_to(at)<=r+float(cfg.step_m) and sees(p,at):
			_close(why)
			break


func arcane(p: Vector3,r: float) -> void:
	_touch_mouth(p,r,"sealed")


func flame(p: Vector3,r: float) -> void:
	_touch_mouth(p,r,"scorched")


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	_seed(f.torso.global_position)


func aid(f: Fighter,_p: VoxelPart,_d: Vector3) -> void:
	_seed(f.torso.global_position)


func on_surface(hit: Dictionary,_k: float) -> void:
	_seed(hit.at+hit.normal*0.15)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or spent:
		return
	var a := ground(jet.to-jet.dir*0.19)
	if not a.is_finite() or not sees(jet.from,a+UP*0.38):
		return
	if passage.is_empty():
		if not told.has("ward"):
			_seed(a)
	elif _valid_route(a,passage.exit) and a.distance_to(passage.at)>0.14:
		passage.at = a
		passage.ready = age+float(cfg.tell_s)
		note("drawn",a)


func nova() -> void:
	super()
	var best := INF
	var target := Vector3.INF
	for f: Fighter in _visitors():
		if f==source or not Suture.friendly(self,f):
			continue
		var p := f.torso.global_position
		if p.distance_to(ev.tip)<best and sees(ev.tip,p):
			best = p.distance_to(ev.tip)
			target = p
	if target.is_finite():
		_seed(target)


func _visitors() -> Array:
	var list := []
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d():
			continue
		if is_instance_valid(f.grabbed_by) or f.holding!=null or not (Suture.friendly(self,f) or eligible(f)):
			continue
		if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
			continue
		list.append(f)
	return list


func _side(f: Fighter) -> int:
	if flat_gap(f,passage.at)<float(cfg.step_m):
		return 1
	return 2 if flat_gap(f,passage.exit)<float(cfg.step_m) else 0


func _step_in(f: Fighter,side: int) -> void:
	var id := f.get_instance_id()
	if travelled.has(id) or f.state!="stand" or DuelDodge.passing(f) or f.in_air() or Knockback.guarded(f) or f.has_meta(&"floor_door_cast"):
		return
	var a: Vector3 = passage.at if side==1 else passage.exit
	var b: Vector3 = passage.exit if side==1 else passage.at
	var base := ground(f.torso.global_position)
	if not base.is_finite() or absf(a.y-base.y)>0.23 or not sees(f.torso.global_position,a+UP*0.69) or not Path.clear(self,f,base,b,0.092):
		note("occupied",id)
		return
	Path.move(self,{"f":f,"base":base,"to":b,"rise":0.092,"bone":{}})
	travelled[id] = true
	passage.n += 1
	cue("bubble_out",b+UP*0.7)
	splash(b+UP*0.17,UP,16,1.77,0.057,palette(),0.82)
	var cuts := Suture.wounds(f)
	if not cuts.is_empty() and Suture.close(cuts[0]):
		note("stitch",cuts[0].get_instance_id())
	note("outward" if side==2 else "returning",id)
	if int(passage.n)>=int(Tuning.value("lab.freefall").pass_limit):
		_close("spent")


func upkeep(_dt: float) -> void:
	if passage.is_empty():
		return
	if age>=float(passage.end) or not _valid_route(passage.at,passage.exit):
		_close("withered")
		return
	# Watch only contiguous eligible samples. A dodging or carried
	# visitor can regain control inside a threshold without stepping.
	var prior: Dictionary = passage.inside
	passage.inside = {}
	for f: Fighter in _visitors():
		var id := f.get_instance_id()
		var side := _side(f)
		var before := int(prior.get(id,side))
		passage.inside[id] = side
		if side!=0 and before==0 and age>=float(passage.ready):
			_step_in(f,side)
			if passage.is_empty():
				break


func extra() -> bool:
	return not passage.is_empty()


func stop_all() -> void:
	passage.clear()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("a8ffb3"),1.02)
	var t := 0.0 if quiet else age
	for p: Vector3 in fold_mouths():
		var x := flat_aim().cross(UP)
		var k := clampf(1.0-(float(passage.ready)-age)/float(cfg.tell_s),0.0,1.0)
		Lip.lip(out,p,UP,float(cfg.step_m)*0.83,t,0.51+k*0.49)
		for side: int in [-1,1]:
			var last := p+x*side*0.72
			for i in range(1,9):
				var u := i*PI/16.0
				var tip := p+x*(side*0.73*cos(u))+UP*(sin(u)*1.72*k)
				var end := tip+x*(side*0.19)+UP*(0.084+0.051*sin(t*3.4+i))
				Ink.line(out,last,tip,0.097,STEM,0.32)
				Ink.line(out,tip,end,0.082,LEAF,0.66)
				Ink.line(out,end,last,0.039,Lip.JADE,0.67)
				last = tip
