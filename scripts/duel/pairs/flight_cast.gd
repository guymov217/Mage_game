extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared ownership and contact law. The leading gust is separate from
## a bird's swept beak. A body can spend only its original cast budget.
const Bird := preload("res://scripts/duel/pairs/wind_bird.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const Anchors := preload("res://scripts/duel/pairs/wind_step.gd")
var birds := []
var quiet := false
var reply := {}
var jet := {}
var began := false
var launch_at := Vector3.ZERO
var hits := {}
var locks := {}
var clouds := []


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	launch_at = feet_point()
	super()


func release_look() -> Dictionary:
	var accent := Bird.MINT if spec.subject=="beasts" else Bird.RUST
	return {"chunks":[accent,Bird.GREY],"sparks":[Bird.WHITE],"light":accent,"n":9}


func valid(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or f==source or not f.alive or not home.can_hit(f) or DuelDodge.passing(f) or not is_instance_valid(f.torso):
		return false
	var id := f.get_instance_id()
	if (single!=0 and id!=single) or blocked.has(id) or left_for(f)<=0.09:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func hatch(at: Vector3,d: Vector3,life: float,single := 0,tiny := false) -> Bird:
	var body := Bird.new()
	if body.rise(self,at,d,life,single,tiny):
		note("birds",int(told.get("birds",0))+1)
		return body
	body.free()
	return null


func hit_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,force: float,kick: Vector3,beak := false) -> bool:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or way.is_zero_approx():
		return false
	if warded(f,way,at,spec.subject):
		return false
	var h := blow(f,p,at,way,force*(0.69 if p==f.head else 1.0),spec.subject,"cut" if beak else "blunt")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.46,1.33))*(0.72 if beak else 1.0))
	var scale := 0.18 if Anchors.anchored(self,f) or Knockback.guarded(f) else 1.0
	if locks.get(f.get_instance_id(),0.0)>age:
		scale = 0.16
	var colors := [Bird.GREY,Bird.WHITE,Bird.MINT if spec.subject=="beasts" else Bird.OCHRE]
	var look := {"kind":"plaster","colors":colors,"emit":0.62,"fill":0.114,"climb_s":0.096,"burn_s":0.17,"linger_s":0.32}
	pay_off(f,kick.normalized(),kick.length()*scale/maxf(0.1,Tuning.f("knockback.gain_hit")),look,spec.subject)
	splash(h.point,UP,12,2.68,0.079,colors,0.38)
	cue("impact_air_body",h.point)
	note("pressure",f.get_instance_id())
	if beak:
		note("beak",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func target_piece(body: Bird,f: Fighter,high: bool) -> Dictionary:
	var a := body.global_position
	var p := f.torso
	if f is Creature:
		p = brushes(f,f.torso.global_position+UP*2.8 if high else a,25.0)
	elif high and is_instance_valid(f.head) and not f.head.severed and not f.head.missing:
		p = f.head
	if not is_instance_valid(p) or p.missing or p.severed:
		return {}
	var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
	return {"f":f,"p":p,"at":at,"gap":a.distance_to(at)}


func beam() -> void:
	super()
	cue("snow_wind",ev.tip)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.24):
		set_trap(a,float(cfg.rune_m))
		cue("rune_carve",a)


func _trigger() -> void:
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in others():
		if not valid(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.227,skin_at(f,trap.at)):
			continue
		if trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return
		intercept(f,trap.at)
		trap.clear()
		note("sprung",f)
		return
	trap.erase("landing")


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or h.kind=="burn" or h.momentum()<=0.0:
		return
	reply = coat_hit(h,p.global_position if is_instance_valid(p) else source.torso.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	var at: Vector3 = reply.at
	for f: Fighter in others():
		if not valid(f) or not coat_from(f,reply):
			continue
		var p := brushes(f,at,float(cfg.coat_m))
		if p!=null and sees(at,p.global_position):
			intercept(f,at)
		break
	reply.clear()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="psychic":
		for body: Bird in birds.duplicate():
			if body.global_position.distance_to(at)<=r and body.clear(body.global_position,at):
				body.retire("scared")
	elif school=="earth":
		for f: Fighter in others():
			if valid(f) and brushes(f,at,r)!=null:
				locks[f.get_instance_id()] = age+float(cfg.brace_s)
				note("braced",f.get_instance_id())


func blast(at: Vector3,r: float) -> void:
	for c: Node in home._alive():
		if c!=self and not c.retired:
			c.gust(at,r)
	clouds.append({"at":at,"r":r,"until":age+0.26})
	note("gust",at)


func intercept(_f: Fighter,_at: Vector3) -> void: pass
func open_beam() -> void: pass
func flock(_dt: float) -> void: pass
func advance(_body: Bird,_dt: float) -> void: pass
func unload(_body: Bird) -> void: pass


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	_trigger()
	_answer()
	if held>=0.0:
		jet = stream(dt)
		if not began and not jet.is_empty():
			began = true
			open_beam()
	clouds = clouds.filter(func(q):return age<float(q.until))
	flock(dt)
	for body: Bird in birds.duplicate():
		if not is_instance_valid(body):
			birds.erase(body)
		elif age>=body.until:
			body.retire("expired")
		elif not body.dead and age>=body.ready_at:
			advance(body,dt)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for body: Bird in birds:
		if body.mode=="dive" and body.destination.is_finite() and near_flat(at,body.destination,float(cfg.beak_m)):
			return body.destination
	return Vector3.INF


func busy() -> bool:
	return not birds.is_empty() or not reply.is_empty() or not clouds.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	reply.clear()
	trap.clear()
	for body: Bird in birds.duplicate():
		if is_instance_valid(body):
			body.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for body: Bird in birds:
		body.paint(out,t)
	if not jet.is_empty() and held>=0.0:
		Line.line(out,jet.from,jet.to,0.099,Bird.MINT)
	if not trap.is_empty():
		for i in 7:
			var d := flat_aim().rotated(UP,TAU*i/7.0)
			Line.quill(out,trap.at+d*0.85+UP*0.055,d.cross(UP),d,0.71)
	if coat>0.0 and is_instance_valid(casting_arm()):
		var arm := casting_arm()
		for i in 4:
			var side := arm.global_basis.x.rotated(arm.global_basis.y.normalized(),i*PI*0.5+t*2.16)
			Line.quill(out,arm.global_position+side*0.118,arm.global_basis.y+side*0.57,side,0.31)
	for q: Dictionary in clouds:
		var u := clampf(1.0-(float(q.until)-age)/0.26,0.0,1.0)
		for i in 13:
			var axis := flat_aim().rotated(UP,TAU*i/13.0)
			var a: Vector3 = q.at+axis*float(q.r)*u
			Line.line(out,a,a-axis*0.256+UP*0.054,0.067,Bird.WHITE if i%2 else Bird.MINT,0.52)
