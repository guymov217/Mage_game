extends "res://scripts/duel/pairs/spectral_current.gd"
## The first stroke leaves a warning at its actual contact point.
## The clock has no target to track. A different body, even the owner,
## can take the return. A linked burn never schedules another clock.
const Rod := preload("res://scripts/duel/pairs/ground_arc.gd")
const SUN := Color("ffab2d")
var marks := []
var second := {}
var links_left := 0


func start() -> void:
	links_left = Tuning.i("lightning.chain_links")
	super()


func release_look() -> Dictionary:
	return {"chunks":[SUN,GOLD],"sparks":[GOLD,WHITE],"light":GOLD,"n":14}


func _protected_summon(f: Fighter) -> bool:
	if not f is Creature:
		return false
	var slot := int(f.memory.get("summoner",-1))
	if slot<0:
		return false
	if slot==source.slot:
		return true
	var caller: Caster = home.room.hand(slot)
	return is_instance_valid(caller) and is_instance_valid(caller.wizard) and is_instance_valid(caller.wizard.f) and caller.wizard.f.slot==slot and friend(caller.wizard.f)


func eligible(f: Fighter) -> bool:
	return super(f) and not _protected_summon(f)


func _return_share(f: Fighter) -> float:
	if not home.can_hit(f) or DuelDodge.passing(f) or _protected_summon(f):
		return 0.0
	# Occupying the marked spot can burn even the owner. Friendly
	# damage is applied once to the actual wound by SpellHits.
	return SpellHits.damage_scale(source.slot,f)


func conduct_order(q: Dictionary) -> void:
	var target := {}
	if spec.form in ["bolt","beam","burst"]:
		var pool := []
		for site: Dictionary in Wire.conductors(self,q.a):
			if not site.has("f") or eligible(site.f):
				pool.append(site)
		var a: Vector3 = q.a
		target = Wire.nearest(self,pool,a,a.distance_to(q.b),a.direction_to(q.b))
		if not target.is_empty():
			q.b = target.at
			note("bent",q.b)
	var hit := route(q,{},target)
	if hit.is_empty():
		return
	if hit.f==null and hit.kind in ["pool","metal"]:
		_mark(hit.at,q.k)
	fork(hit)


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if struck.has(f.get_instance_id()) and spec.form=="beam":
		# Reserve the second strike's share even during an uninterrupted Beam.
		if linked or not eligible(f) or warded(f,d,a,"lightning"):
			return false
		if left_for(f)<=budget*(float(cfg.return_k)+0.073):
			return false
	if not super(f,p,a,d,k,linked):
		return false
	if not linked:
		_mark(a,k)
	return true


func _mark(at: Vector3,k: float) -> void:
	if marks.size()>=int(cfg.max_marks):
		return
	var foot := ground(at)
	if not foot.is_finite() or not sees(at,foot+UP*0.12):
		return
	for q: Dictionary in marks:
		if foot.distance_to(q.at)<float(cfg.mark_m):
			return
	marks.append({"at":foot,"point":at,"k":k,"born":age,"due":age+Tuning.f("combo.time.replay_s")})
	note("warning",foot)
	cue("orb_seat",foot)


func _burn(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	var share := _return_share(f)
	if share<=0.0 or second.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	if p.has_meta(&"ord_rubber_carom") or warded(f,d,a,"lightning"):
		return false
	var id := f.get_instance_id()
	var h := blow(f,p,a,d,budget*float(cfg.return_k)*k,"lightning","burn")
	if h==null:
		return false
	second[id] = true
	h.charge_e = float(cfg.charge)*k*Tuning.f("combo.payload_share")
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"current_link",linked)
	h.set_meta(&"second_strike",true)
	eats(h,float(cfg.pit_m)*sqrt(k*Tuning.f("combo.payload_share")))
	var away := d.slide(UP).normalized()
	if away.is_zero_approx():
		away = -flat_aim() if f==source else flat_aim()
	var push := float(cfg.kick_mps)*sqrt(k)*Tuning.f("combo.payload_share")*clampf(sqrt(spec.power),0.38,1.0)
	pay_off(f,away,push*share/maxf(0.1,Tuning.f("knockback.gain_hit")),{"kind":"plaster","colors":[SUN,GOLD,WHITE],
		"fill":0.116,"emit":0.89,"size":0.052,"climb_s":0.16,"burn_s":0.13,"linger_s":0.25},"lightning")
	note("return_link" if linked else "second_hit",id)
	cue("fuse_spit",a)
	return true


func _chain(start: Dictionary) -> void:
	var previous := start
	var pool := Wire.conductors(self,start.at)
	var visited := []
	while links_left>0:
		var options := []
		for row: Dictionary in pool:
			if row.has("f") and (not is_instance_valid(row.f) or row.f==previous.get("f") or second.has(row.f.get_instance_id()) or not eligible(row.f)):
				continue
			if row.get("prop")!=null and row.prop==previous.get("prop"):
				continue
			if not visited.any(func(a: Vector3):return a.distance_to(row.at)<0.143):
				options.append(row)
		var target := Wire.nearest(self,options,previous.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,previous)
		if target.is_empty():
			return
		var a: Vector3 = previous.at
		var hit := Wire.segment(self,a,target.at,previous,target,true)
		arcs.append({"a":a,"b":hit.at,"born":age})
		if hit.kind not in ["wet","body","metal","pool"]:
			return
		visited.append(a)
		pool.erase(target)
		links_left -= 1
		if is_instance_valid(hit.f):
			if not _burn(hit.f,hit.part,hit.at,a.direction_to(hit.at),Tuning.f("combo.chain_link_share"),true):
				return
		previous = hit


func _again(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.14
	var top: Vector3 = q.point+UP*0.57
	if not sees(a,top) or Rod.stop(court,top,a).is_finite():
		note("grounded",a)
		return
	arcs.append({"a":top,"b":a,"born":age})
	cue("fuse_spit",a)
	note("replay",q.at)
	var options := []
	for f: Fighter in Growth.bodies():
		if _return_share(f)<=0.0 or second.has(f.get_instance_id()):
			continue
		var gap := flat_gap(f,a)
		if gap>float(cfg.mark_m) or not is_instance_valid(f.torso):
			continue
		var p := brushes(f,a+UP*0.68,float(cfg.mark_m)+0.28)
		if not is_instance_valid(p) or not sees(a,p.global_position):
			continue
		options.append({"f":f,"part":p,"at":p.global_position,"gap":gap})
	options.sort_custom(func(x,y):return x.gap<y.gap)
	if options.is_empty():
		if home.soaked(q.at):
			_chain({"at":a,"kind":"pool"})
		return
	var hit: Dictionary = options[0]
	var d := top.direction_to(hit.at)
	if d.is_zero_approx():
		d = -UP
	if Rod.stop(court,top,hit.at).is_finite() or not sees(top,hit.at):
		note("grounded",hit.at)
		return
	if _burn(hit.f,hit.part,hit.at,d,float(q.k),false):
		arcs.append({"a":top,"b":hit.at,"born":age})
		_chain(hit)


func tick_images(_dt: float) -> void:
	for q: Dictionary in marks.duplicate():
		if age>=float(q.due):
			marks.erase(q)
			_again(q)


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	if school not in ["chaos","earth"]:
		return
	for q: Dictionary in marks.duplicate():
		if near_line(q.at+UP*0.093,q.point+UP*0.23,at,r+0.27):
			marks.erase(q)
			note("scrambled" if school=="chaos" else "grounded",at)


func lingering() -> bool:
	return not marks.is_empty()


func end_images() -> void:
	marks.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in marks:
		var a: Vector3 = q.at+UP*0.071
		var u := 0.44 if quiet else clampf((age-float(q.born))/Tuning.f("combo.time.replay_s"),0.0,1.0)
		for n in 12:
			var d := flat_aim().rotated(UP,n*TAU/12.0)
			var h := 0.11+0.43*u if n%3==0 else 0.097
			var p := a+d*float(cfg.mark_m)*0.79
			Ink.line(out,p,p+UP*h-d*0.09,0.072,WHITE if n/12.0<=u else SUN,1.19)
			Ink.line(out,p,p+d.cross(UP)*0.17-d*0.27,0.057,GOLD,0.83)
		var hand := flat_aim().rotated(UP,u*TAU)
		Ink.line(out,a,a+hand*float(cfg.mark_m),0.092,SUN,1.24)
		flash(out,a+UP*(1.76-u),a+UP*(1.21-u),WHITE,1.17,9)
