extends "res://scripts/duel/pairs/land_cast.gd"
## The animal draws breath at a fixed location. Leaving, raising a
## shield, or finishing a stroke before the ring opens is a real escape.
const Cry := preload("res://scripts/duel/pairs/cry_fold.gd")
var voice := Cry.new()
var answered := {}
var warnings := []
var rings := []
var windup := 0.0
var interval := 0.0
var radius := 0.0


func start() -> void:
	windup = Tuning.f("combo.howler.windup_s")
	interval = Tuning.f("combo.howler.interval_s")
	radius = Tuning.f("combo.howler.radius_m")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Cry.RED,Cry.GOLD],"sparks":[Cry.SKY,Cry.MINT],"light":Cry.SKY,"n":11}


func created(body: Runner) -> void:
	body.route = {"next":age,"wind":-1.0,"lost":false,"at":Vector3.INF}
	body.mode = "track"


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or not is_instance_valid(f.torso) or not f.alive or f==source or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	var key := f.get_instance_id()
	if (single!=0 and key!=single) or blocked.has(key) or left_for(f)<=0.08:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func burst() -> void:
	for s: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,s*float(cfg.burst_rad))
		send(start_at+d*1.08,d,float(cfg.close_s),true)


func wall() -> void:
	for p: Vector3 in row(2,float(cfg.half_m)):
		var body := send(p-flat_aim()*0.58,flat_aim(),float(cfg.run_s))
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func nova() -> void:
	_warn(start_at+UP*1.01,{})


func _warn(at: Vector3,only: Dictionary) -> void:
	var reach := float(cfg.ring_m) if spec.form=="nova" else radius
	warnings.append({"at":at,"origin":age,"only":only,"r":reach})
	cue("prism_ray",at)
	note("warning",age)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if can_bite(f) and coat_from(f,reply) and flat_gap(f,reply.at)<=float(cfg.coat_m):
			_warn(source.torso.global_position,reply.duplicate())
			break
	reply.clear()


func _break_stroke(f: Fighter,at: Vector3) -> void:
	if f is Creature or Knockback.guarded(f) or answered.has(f.get_instance_id()):
		return
	var pen: Caster = home.room.hand(f.slot)
	if not is_instance_valid(pen) or not is_instance_valid(pen.wizard) or pen.wizard.f!=f:
		return
	var ci := pen.input
	if not is_instance_valid(ci) or not ci.drawing or ci.stroke==null or ci.stroke.size()<2 or ci.charged():
		return
	if not RuneTrap.claim_control(f,0.041):
		note("immune",f.get_instance_id())
		return
	var broken := ci.stroke
	ci.cancel("held")
	answered[f.get_instance_id()] = true
	note("spoiled",f.get_instance_id())
	note("lost_points",broken.size())
	var arm := pen.wizard.tip()
	splash(arm,at.direction_to(arm),20,2.61,0.066,[Cry.PALE,Cry.SKY,Cry.MINT],1.15)
	cue("brand_clang",arm)


func _sound_hit(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	var key := f.get_instance_id()
	if spent.has(key):
		return
	var h := blow(f,p,at,d,budget*float(cfg.sound_k),"sound","blunt")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.42,1.34)))
	var look := {"kind":"plaster","colors":[Cry.SKY,Cry.MINT,Cry.PALE],"emit":0.67,"fill":0.131,"climb_s":0.11,"burn_s":0.126,"linger_s":0.44}
	pay_off(f,d,float(cfg.shove_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"sound")
	spent[key] = true
	note("pressure",key)
	if spec.form=="imbue":
		note("returned",key)


func _howl(at: Vector3,r: float,body: Runner,only: Dictionary) -> void:
	voice.brittle(self,at,r,body)
	rings.append({"at":at,"t":age,"r":r})
	note("howl",age)
	note("calls",int(told.get("calls",0))+1)
	cue("snow_wind",at)
	for f: Fighter in others():
		if not can_bite(f) or (not only.is_empty() and not coat_from(f,only)):
			continue
		var p := brushes(f,at,r) if f is Creature else f.torso
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var edge := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
		if edge.distance_to(at)>r:
			continue
		var free := body.clear_line(at,edge) if is_instance_valid(body) else sees(at,edge)
		if not free:
			continue
		var d := (edge-at).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		if warded(f,d,edge,"sound"):
			continue
		_break_stroke(f,at)
		_sound_hit(f,p,edge,d)


func _breath(body: Runner) -> void:
	body.mode = "breath"
	body.route.wind = age
	body.route.next = age+interval
	body.route.at = body.global_position+UP*0.818+body.face*0.333
	body.route.lost = false
	note("warning",age)
	cue("prism_ray",body.route.at)


func _snap(body: Runner) -> void:
	var q := body.target(float(cfg.bite_m),false)
	if not q.is_empty() and not spent.has(q.f.get_instance_id()):
		var force := minf(budget*float(cfg.bite_k),float(cfg.mass_kg)*float(cfg.pace_mps)*0.18)
		if impact(body,q,force,float(cfg.push_mps)):
			body.snap = age
			note("chomp",q.f.get_instance_id())
	if body.dead:
		return
	if not body.route.lost:
		_howl(body.route.at,radius,body,{})
	body.mode = "recover"
	body.count += 1
	if spec.form=="bolt" or body.small:
		body.until = minf(body.until,age+0.274)


func _walk(body: Runner,d: Vector3,dt: float) -> void:
	var step := d*dt*float(cfg.pace_mps)
	var at := body.floor_at(body.global_position+step)
	if not at.is_finite() or absf(at.y-body.global_position.y)>0.153:
		return
	body.move_and_collide(at-body.global_position)
	body.trace(0.18)


func advance(fold: Fold,dt: float) -> void:
	var body := fold as Runner
	if not body.exposed:
		return
	if body.mode=="breath":
		if age>=float(body.route.wind)+windup:
			_snap(body)
		return
	if age<float(body.route.next):
		return
	body.mode = "track"
	var q := body.target(float(cfg.seek_m),false)
	if q.is_empty():
		return
	var f: Fighter = q.f
	var d: Vector3 = (q.at-body.global_position).slide(UP).normalized()
	if d.is_zero_approx():
		d = body.face
	var pin := spec.form in ["raise","wall","rune"]
	if spec.form=="beam" and not jet.is_empty() and held>=0.0:
		var point := (jet.to as Vector3)-body.global_position
		if point.slide(UP).length()>0.79:
			d = point.slide(UP).normalized()
	body.face = d
	if spec.form=="bolt" and q.gap<1.52 and warded(f,d,q.at,"beasts"):
		body.retire("repelled")
		return
	if q.gap<=(radius-0.17 if pin else float(cfg.bite_m)*0.84):
		_breath(body)
		return
	if not pin:
		_walk(body,d,dt)


func before_step(_dt: float) -> void:
	for q: Dictionary in warnings.duplicate():
		if age>=float(q.origin)+windup:
			warnings.erase(q)
			_howl(q.at,q.r,null,q.only)
	rings = rings.filter(func(q):return age-float(q.t)<0.29)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	var lost := false
	for q: Dictionary in warnings.duplicate():
		if at.distance_to(q.at)<=r:
			warnings.erase(q)
			lost = true
	for body: Runner in pets:
		if body.mode=="breath" and at.distance_to(body.route.at)<=r and body.clear_line(at,body.route.at):
			body.route.lost = true
			body.route.next = maxf(float(body.route.next),age+float(cfg.wind_s))
			lost = true
	if lost:
		note("silenced",age)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in warnings:
		if at.distance_to(q.at)<=float(q.r):
			return q.at
	for body: Runner in pets:
		if body.mode=="breath" and not body.route.lost and at.distance_to(body.route.at)<radius:
			return body.route.at
	return super(at)


func busy() -> bool:
	return super() or not warnings.is_empty() or not rings.is_empty()


func retire() -> void:
	warnings.clear()
	rings.clear()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		Cry.throat(out,source.torso.global_position+UP*0.45+flat_aim()*0.26,flat_aim(),0.34)
	for q: Dictionary in warnings:
		Cry.throat(out,q.at,flat_aim(),clampf((age-float(q.origin))/windup,0.0,1.0))
	for q: Dictionary in rings:
		Cry.ripple(out,q.at,q.r,clampf((age-float(q.t))/0.29,0.0,1.0))
	for body: Runner in pets:
		if not body.exposed:
			if trap.is_empty():
				continue
			for i in 6:
				var d := flat_aim().rotated(UP,i*TAU/6.0)
				var a: Vector3 = trap.at+d*0.68+UP*0.049
				Ink.line(out,a,a-d*0.212+UP*(0.18 if i%2 else 0.095),0.097,Cry.GOLD)
			continue
		var u := clampf((age-float(body.route.wind))/windup,0.0,1.0) if body.mode=="breath" else 0.0
		Cry.hound(out,body.global_position,body.face,t,u,body.mode=="track")
		if body.mode=="breath" and not body.route.lost:
			Cry.arcs(out,body.route.at+UP*0.18,body.face,0.28+0.21*u)
	if spec.form=="beam" and held>=0.0 and not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.083,Cry.MINT,1.06)
