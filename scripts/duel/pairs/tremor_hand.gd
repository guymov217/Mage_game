extends "res://scripts/duel/pairs/chord_hand.gd"
## One pressure arrival can lease only one real limb. The oscillation
## applies equal and opposite impulses, never a whole-body pull.
const ARM := &"ord_resounding_grip"
const SHIN := &"ord_buckled_shin"
var grips := {}
var fronts := []
var marks := []


func bolt() -> void:
	_front(float(cfg.beam_m),false)


func burst() -> void:
	_front(float(cfg.fan_m),true)


func _front(length: float,fan: bool) -> void:
	fronts.append({"a":ev.tip,"at":ev.tip,"dir":ev.aim_dir,"max":length,"head":0.0,"fan":fan,"r":cfg.front_m,"read":0.0})
	cue("rain_blown",ev.tip)


func nova() -> void:
	var a := feet_point()+UP*0.92
	for q: Array in near(a,float(cfg.ring_m)):
		offer(q[0],a,q[2].global_position,0.83)


func _arm(f: Fighter) -> String:
	for hand: Caster in home.room.hands():
		if is_instance_valid(hand) and is_instance_valid(hand.wizard) and hand.wizard.f==f:
			return hand.wizard.wand_side()
	return ""


func limb(f: Fighter,point: Vector3,low: bool) -> VoxelPart:
	if f is Creature or low:
		return super(f,point,low)
	var best := INF
	var picked: VoxelPart
	var side := _arm(f)
	for sd: String in ["L","R"]:
		if not f.arm.has(sd) or not f.hand_works(sd):
			continue
		var p: VoxelPart = f.arm[sd].fore
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var distance := p.global_position.distance_to(point)
		if sd==side and spec.form in ["nova","raise","beam"]:
			return p
		if distance<best:
			picked = p
			best = distance
	if spec.form in ["bolt","burst"]:
		for p: VoxelPart in RuneTrap.shins_of(f):
			if is_instance_valid(p) and not p.missing and not p.severed and p.global_position.distance_to(point)<best:
				best = p.global_position.distance_to(point)
				picked = p
	return picked


func _bend(a: Vector3,point: Vector3,d: Vector3) -> Vector3:
	if sees(a,point):
		return a
	for s: int in [-1,1]:
		var turn := a.lerp(point,0.56)+d.cross(UP).normalized()*float(cfg.bend_m)*s
		if sees(a,turn) and sees(turn,point):
			return turn
	return Vector3.INF


func _sweep(q: Dictionary,dt: float) -> void:
	var previous: Vector3 = q.at
	q.head = minf(float(q.max),float(q.head)+float(cfg.speed_mps)*dt)
	q.at = q.a+q.dir*q.head
	if q.fan:
		q.r = float(cfg.front_m)+float(q.head)*tan(deg_to_rad(float(cfg.fan_deg)))
	for f: Fighter in others():
		if not valid(f) or requested.has(f.get_instance_id()):
			continue
		var p := brushes(f,q.at,float(q.r))
		if not is_instance_valid(p):
			continue
		var turn := _bend(q.a,p.global_position,q.dir)
		if turn.is_finite() and offer(f,turn,p.global_position,1.0 if turn==q.a else 0.5) and turn!=q.a:
			note("bent",turn)
	if age>=q.read:
		q.read = age+0.079
		fragile.strike(self,q.at,float(q.r),false)
	if q.head>=q.max or not sees(previous,q.at):
		fronts.erase(q)


func _tag(f: Fighter,p: VoxelPart) -> StringName:
	if not f is Creature and p in RuneTrap.shins_of(f):
		return SHIN
	return ARM


func _shake(f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	var tag := _tag(f,p)
	var span := Tuning.f("combo.shake.s")*clampf(home.room.dazes(f),0.0,1.0)
	if controlled.has(id) or span<=0.0 or Knockback.guarded(f) or f.has_meta(tag) or not RuneTrap.claim_control(f,span):
		return
	controlled[id] = true
	f.set_meta(tag,self)
	var side := ""
	if not f is Creature:
		for sd: String in ["L","R"]:
			if f.arm.has(sd) and f.arm[sd].fore==p:
				side = sd
	var axis := flat_aim().cross(UP)
	grips[id] = {"f":f,"p":p,"axis":axis,"tag":tag,"side":side,"born":age,"until":age+span,"phase":0.0}
	if tag==SHIN:
		f.stagger = maxf(f.stagger,minf(0.24,span))
		note("buckled",p)
	if spec.form=="imbue" and f.holding is Dictionary and f.holding.get("target") is Dictionary and f.holding.target.get("f")==source and f.holding.has("joint") and f.holding.has("limb") and f.holding.has("extra"):
		Social.new(court).let_go(f)
		note("released",id)
	note("grip",p)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	var first := not struck.has(f.get_instance_id())
	var h := blow(f,p,p.global_position,d,budget*float(cfg.hit_k)*k*(1.0 if first else 0.19),"sound")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*sqrt(k)*(1.0 if first else 0.48))
	var speed := float(cfg.kick_mps)*sqrt(k)*(1.0 if first else 0.29)
	pay_off(f,d,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Hand.print_of(),"sound")
	marks.append({"at":h.point,"born":age})
	if first:
		_shake(f,p)
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	cue("impact_air_body",h.point)


func _alive(q: Dictionary) -> bool:
	if retired or age>=float(q.until) or not is_instance_valid(q.f) or not is_instance_valid(q.p):
		return false
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	return f.alive and p.fighter==f and not p.severed and not p.missing and is_instance_valid(f.torso) and f.has_meta(q.tag) and f.get_meta(q.tag)==self


func sample_offset(f: Fighter,hand: int,t: float,height: float) -> Vector2:
	var q: Dictionary = grips.get(f.get_instance_id(),{})
	if q.is_empty() or not _alive(q) or q.side=="" or CastBody.side_of(hand)!=q.side or _arm(f)!=q.side:
		return Vector2.ZERO
	var phase := TAU*float(cfg.frequency)*t
	var amplitude := Tuning.f("combo.shake.amp")*height*clampf(spec.power,0.4,1.0)
	return Vector2(sin(phase),cos(phase*1.51)*0.76).limit_length(1.0)*amplitude


func _let_go(id: int) -> void:
	var q: Dictionary = grips[id]
	if is_instance_valid(q.f) and q.f.has_meta(q.tag) and q.f.get_meta(q.tag)==self:
		q.f.remove_meta(q.tag)
	grips.erase(id)


func _oscillate(q: Dictionary,dt: float) -> void:
	var p: VoxelPart = q.p
	var torso: VoxelPart = q.f.torso
	q.phase = TAU*float(cfg.frequency)*(age-float(q.born))
	if p.freeze or torso.freeze or p==torso:
		return
	var axis: Vector3 = q.axis
	var speed := minf(float(cfg.peak_mps),TAU*float(cfg.frequency)*float(cfg.travel_m))
	var desired := speed*cos(float(q.phase))
	var now := (p.linear_velocity-torso.linear_velocity).dot(axis)
	var reduced := p.mass*torso.mass/maxf(0.01,p.mass+torso.mass)
	var impulse := axis*clampf(desired-now,-speed,speed)*reduced*minf(1.0,dt*86.0)
	p.apply_central_impulse(impulse)
	torso.apply_central_impulse(-impulse)


func advance(dt: float) -> void:
	for q: Dictionary in fronts.duplicate():
		_sweep(q,dt)
	for id: int in grips.keys():
		var q: Dictionary = grips[id]
		if not _alive(q) or (spec.form=="beam" and held<0.0):
			_let_go(id)
		else:
			_oscillate(q,dt)
	marks = marks.filter(func(q):return age-float(q.born)<0.23)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in fronts.duplicate():
		if at.distance_to(q.at)<=float(q.r)+r:
			fronts.erase(q)
			note("scattered",at)
	if not jet.is_empty() and at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<=r+0.32:
		held = -1.0
		jet.clear()
		note("scattered",at)


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for id: int in grips.keys():
		var q: Dictionary = grips[id]
		if not _alive(q) or q.p.global_position.distance_to(at)<=r+0.23:
			_let_go(id)
			note("loose",id)


func moving() -> bool:
	return not grips.is_empty() or not fronts.is_empty() or not marks.is_empty()


func release_all() -> void:
	for id: int in grips.keys():
		_let_go(id)
	fronts.clear()
	marks.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in fronts:
		var side: Vector3 = q.dir.cross(UP).normalized()
		for j in 3:
			var last: Vector3 = q.at-side*q.r
			for i in 13:
				var u := (i+1.0)/6.5-1.0
				var a: Vector3 = q.at+side*q.r*u+q.dir*((1.0-u*u)*0.41-j*0.16)+UP*j*0.095
				Ink.line(out,last,a,0.072,CYAN if j%2 else BLUE)
				last = a
	for q: Dictionary in grips.values():
		if _alive(q):
			var pos: Vector3 = q.p.global_position
			var pulse := 0.0 if quiet else sin(float(q.phase))*0.081
			Hand.palm(out,pos+q.axis*pulse,flat_aim(),0.33,1.14)
			for s: int in [-1,1]:
				var a: Vector3 = pos+s*q.axis*(0.131+pulse)
				Ink.line(out,a-UP*0.114,a+UP*0.114,0.062,CYAN)
