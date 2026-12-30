extends "res://scripts/duel/pairs/door_cast.gd"
## A short intake, then a burst away from the actual fixed exit.
## A runner who crosses its centre can reverse the knockback.
const ForceArt := preload("res://scripts/duel/pairs/fold_force_art.gd")
const Latch := preload("res://scripts/duel/pairs/fold_latch.gd")
var spread := 0.0
var caught := {}


func release_look() -> Dictionary:
	return {"chunks":[Lip.JADE,ForceArt.IRIS],"sparks":[ForceArt.WHITE,Lip.JADE],"light":Lip.JADE,"n":16}


func exit_vector(_at: Vector3) -> Vector3:
	var low := spec.form in ["raise","rune"]
	return -flat_aim().rotated(UP,float(cfg.angle_rad)+spread)*float(cfg.offset_m)+UP*(0.31 if low else float(cfg.height_m))


func burst() -> void:
	var to := ground(ev.lock_point)
	var start_at := feet_point()
	if not to.is_finite() or not start_at.is_finite():
		return
	var foot := ground(start_at+(to-start_at).slide(UP).limit_length(float(cfg.blast_m))+UP*0.41)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.63):
		return
	for side: float in [0.0,1.0,-1.0]:
		spread = side*TAU/3.0
		_point(foot,float(cfg.burst_m),0.67)
	spread = 0.0


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form=="wall" else float(cfg.puff_s))
	q["intake"] = false
	q["away"] = false
	q["burst_at"] = INF
	q["links"] = []
	if spec.form!="wall":
		_begin(q)


func _begin(q: Dictionary) -> void:
	if q.intake:
		return
	q.intake = true
	q.burst_at = age+float(cfg.draw_s)
	q.end = q.burst_at+float(cfg.tail_s)
	var r := Tuning.f("combo.implosion.close_radius_m")
	Latch.silence(court,self,q.exit,r)
	if Latch.native(court,q.exit,r):
		note("closed_native",q.exit)
	cue("bubble_out",q.exit)
	note("collapsed",q.exit)
	for f: Fighter in others():
		_catch(q,f)


func _face(q: Dictionary,f: Fighter,initial: bool) -> Dictionary:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()):
		return {}
	if initial and flat_gap(f,q.at)>float(q.r):
		return {}
	var exit: Vector3 = q.exit
	var p := brushes(f,exit,float(cfg.range_m)) if f is Creature else f.torso
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze or p.fighter!=f:
		return {}
	var at := skin_at(f,exit) if f is Creature else p.global_position
	var gap := at.distance_to(exit)
	if gap>float(cfg.range_m) or not sees(exit,at):
		return {}
	if Mouth.guarded(self,f,q.gate,at,"space"):
		return {}
	return {"p":p,"at":at,"away":(at-exit).slide(UP).normalized()}


func _catch(q: Dictionary,f: Fighter) -> void:
	if not is_instance_valid(f) or caught.has(f.get_instance_id()):
		return
	var skin := _face(q,f,true)
	if skin.is_empty():
		return
	caught[f.get_instance_id()] = true
	q.links.append(f)
	var way: Vector3 = -skin.away
	var share := Tuning.f("combo.payload_share")*float(q.k)
	var speed := float(cfg.push_mps)*clampf(spec.power,0.0,1.0)*share*0.3
	if not way.is_zero_approx() and control(f,float(cfg.draw_s))>0.0:
		var k := maxf(0.1,Tuning.f("knockback.gain_hit")*Knockback.school_k("arcane"))
		Knockback.push_only(f,Knockback.body_mass(f)*speed/k,way,skin.at,"arcane")
		note("pull",way*speed)


func _blast(q: Dictionary,f: Fighter) -> void:
	if not is_instance_valid(f):
		return
	var skin := _face(q,f,false)
	if skin.is_empty():
		note("escaped")
		return
	var way: Vector3 = skin.away
	if way.is_zero_approx():
		way = q.dir
	if spec.form=="raise":
		way = (way+UP*0.89).normalized()
	var scale := Tuning.f("combo.payload_share")*float(q.k)
	var h := blow(f,skin.p,skin.at,way,budget*scale,"arcane")
	if h==null:
		return
	h.set_meta(&"exit_point",q.exit)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*float(q.k)),0.63,1.08))
	var speed := float(cfg.push_mps)*clampf(spec.power,0.0,1.0)*scale
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),ForceArt.mark(),"arcane")
	note("push",way*speed)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not q.intake and read:
		for f: Fighter in others():
			if eligible(f,q.single) and flat_gap(f,q.at)<=float(q.r) and sees(q.exit,skin_at(f,q.exit)):
				_begin(q)
				break
	if not q.intake or q.away or age<float(q.burst_at):
		return
	q.away = true
	if not Mouth.clear(self,q.at,q.exit,0.29):
		note("blocked_exit",q.exit)
		return
	for f: Variant in q.links:
		if is_instance_valid(f):
			_blast(q,f)
	splash(q.exit,q.dir,18,3.11,0.073,[Lip.JADE,ForceArt.WHITE,ForceArt.IRIS])
	cue("impact_floor",q.at)


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("89b2ff"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in marks:
		ForceArt.blades(out,q.exit,q.dir,t,0.61)
	for q: Dictionary in fields:
		var u := 1.0 if not q.intake else clampf((float(q.burst_at)-age)/float(cfg.draw_s),0.0,1.0)
		var r := 0.09+0.46*u
		if q.away:
			r = 0.26+0.69*clampf((age-float(q.burst_at))/float(cfg.tail_s),0.0,1.0)
		ForceArt.blades(out,q.exit,q.dir,t,r+0.18)
		Lip.lip(out,q.exit,q.dir,r,t,0.92)
		ForceArt.orb(out,q.exit,0.094+0.098*u,t)
