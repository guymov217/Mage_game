extends "res://scripts/duel/pairs/flight_cast.gd"
## A receipt comes from the fighter's real bleed loop. Two insects share
## the SAME refundable price. A dry hit or an empty flight earns nothing.
const Wing := preload("res://scripts/duel/pairs/drinking_wing.gd")
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const WINE := Color("891038")
const INK := Color("351532")
const SALMON := Color("ff735d")
const SILVER := Color("ffdfbb")
var ledger: Node
var opening := {}
var visited := {}
var last_hp := 0.0
var actual_cost := 0.0
var restored := 0.0


func start() -> void:
	ledger = Ledger.ensure(home)
	last_hp = source.blood
	court.hits.landed.connect(_confirmed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[WINE,INK],"sparks":[SALMON],"light":SALMON,"n":10}


func _release(at: Vector3,life: float,single := 0) -> Wing:
	if not at.is_finite() or not sees(ev.tip,at):
		return null
	var bug := Wing.new()
	if not bug.rise(self,at,flat_aim(),life,single,true):
		bug.free()
		return null
	bug.mode = "seek"
	bug.route = {"until":age+float(cfg.open_s),"next":age,"focus":null}
	return bug


func bolt() -> void:
	_release(ev.tip+flat_aim()*0.28,Tuning.f("combo.beasts.bite_time"))


func burst() -> void:
	_release(ev.tip+flat_aim()*0.29,float(cfg.near_s))


func open_beam() -> void:
	var f: Fighter = jet.hit.get("fighter") as Fighter
	_release(jet.from+jet.dir*0.32,float(cfg.flight_s),f.get_instance_id() if valid(f) else 0)


func raise() -> void:
	_release(launch_at+UP*1.41+flat_aim().cross(UP)*0.71,INF)


func _flow(f: Fighter) -> float:
	var flow := 0.0
	for p: VoxelPart in Suture.wounds(f):
		flow += p.bleed+p.artery
	return flow


func nova() -> void:
	var unwell := []
	for f: Fighter in others():
		if valid(f) and flat_gap(f,launch_at)<=float(cfg.ring_m):
			unwell.append({"f":f,"flow":_flow(f)})
	unwell.sort_custom(func(a,b):return a.flow>b.flow)
	for i: int in mini(2,unwell.size()):
		var f: Fighter = unwell[i].f
		_release(launch_at+UP*1.32+flat_aim().cross(UP)*(i*2-1)*0.68,float(cfg.near_s),f.get_instance_id())


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite() or not sees(at+UP*0.11,at+UP*1.16):
		return
	var bug := _release(at+UP*1.16,float(cfg.flight_s))
	if bug!=null:
		bug.ready_at = age+float(cfg.arm_s)


func rune() -> void:
	super()
	if trap.is_empty():
		return
	var bug := _release(trap.at+UP*1.72,spec.duration_s)
	if bug==null:
		trap.clear()
	else:
		bug.mode = "perch"


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="rune":
		if not birds.is_empty() and is_instance_valid(birds[0]):
			var bug: Wing = birds[0]
			bug.mode = "seek"
			bug.prey = f.get_instance_id()
			bug.until = age+float(cfg.near_s)
		return
	_release(at+UP*0.31,float(cfg.near_s),f.get_instance_id())


func _fresh(f: Fighter,body: Wing) -> VoxelPart:
	var selected: VoxelPart
	var rank := -1
	for p: VoxelPart in Suture.wounds(f,body.global_position):
		if p.bleed+p.artery<=0.0 or p.has_meta(Wing.FINGER) or p.has_meta(&"chilblain_hold") or SpellHits.cauterized(p) or not body.clear(body.global_position,p.global_position):
			continue
		var stamp: Dictionary = p.get_meta(&"wind_cut",{})
		var order := int(stamp.get("rank",0))
		if order>rank:
			rank = order
			selected = p
	return selected


func _pick(body: Wing) -> Dictionary:
	var best := {}
	var radius := float(cfg.burst_m if spec.form=="burst" else cfg.seek_m)
	var a := body.global_position
	for f: Fighter in others():
		if not valid(f,body.prey) or visited.has(f.get_instance_id()):
			continue
		if spec.form=="wall" and f.torso.global_position.distance_to(body.origin)>float(cfg.wall_m):
			continue
		var p := _fresh(f,body)
		if spec.form=="raise" and p==null and age<body.route.until:
			continue
		if spec.form=="imbue" and not f is Creature:
			for arm: Dictionary in f.arm.values():
				var fore: VoxelPart = arm.fore
				if is_instance_valid(fore) and not fore.missing and not fore.severed and (p==null or a.distance_to(fore.global_position)<a.distance_to(p.global_position)):
					p = fore
		if p==null:
			p = brushes(f,a,radius)
		if p==null or p.fighter!=f or p.missing or p.severed:
			continue
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := a.distance_to(at)
		if gap>radius or not body.clear(a,at):
			continue
		radius = gap
		best = {"f":f,"p":p,"at":at,"gap":gap}
	return best


func _prick(body: Wing,q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var d := body.global_position.direction_to(q.at)
	if d.is_zero_approx():
		d = body.face
	if warded(f,d,q.at,"beasts"):
		body.retire("repelled")
		return
	var impulse := float(cfg.mass_kg)*float(cfg.flight_mps)
	var h := blow(f,p,q.at,d,minf(impulse,budget*float(cfg.bite_k)),"beasts","cut")
	if h==null:
		body.retire("spent")
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"drinker",body.get_instance_id())
	h.set_meta(&"depth_k",float(cfg.depth))
	SpellHits.set_edge(h,d.cross(UP).normalized()*0.083)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.35,1.36)))
	var flat := d.slide(UP).normalized()
	var look := Line.pay(false)
	look.colors = [WINE,SALMON,SILVER]
	pay_off(f,body.face if flat.is_zero_approx() else flat,float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	visited[f.get_instance_id()] = true
	body.mode = "receipt"
	body.prey = f.get_instance_id()
	opening[body.get_instance_id()] = {"f":f,"p":p,"at":p.to_local(q.at),"end":age+0.17}
	note("bite",p)
	note("pressure",body.prey)
	if spec.form=="imbue":
		note("returned",body.prey)
	splash(q.at,UP,8,2.18,0.054,[WINE,SALMON],0.33)
	cue("impact_air_body",q.at)


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := int(h.get_meta(&"drinker",0))
	if retired or not opening.has(id):
		return
	var q: Dictionary = opening[id]
	opening.erase(id)
	if q.f!=f or q.p!=p or not is_instance_valid(p) or not Wing.Flow.tissue(res,p) or SpellHits.cauterized(p):
		return
	for body: Wing in birds:
		if body.get_instance_id()!=id or body.dead:
			continue
		if p.bleed+p.artery<=0.0:
			p.bleed = minf(Tuning.f("blades.wound_bleed_cap"),float(cfg.prick)*Tuning.f("combo.payload_share"))
		body.attach(f,p,p.to_global(q.at))
		return


func _settle(body: Wing) -> void:
	var amount := maxf(0.0,minf(body.stored,minf(actual_cost-restored,100.0-source.blood)))
	if amount>0.0:
		source.blood += amount
		restored += amount
		last_hp = source.blood
		note("refunded",restored)
		cue("orb_seat",body.global_position)
	body.stored = 0.0
	body.retire("landed")


func advance(pet: Bird,dt: float) -> void:
	var body := pet as Wing
	if body.mode=="perch":
		return
	if body.mode=="receipt":
		var q: Dictionary = opening.get(body.get_instance_id(),{})
		if q.is_empty() or age>q.end:
			body.retire("dry")
		return
	if body.mode=="drink":
		if not body.feeding() or not valid(body.victim,body.prey):
			body.retire("closed")
			return
		var spot := body.vein.to_global(body.local_point)
		if spot.distance_to(body.global_position)>0.94 or not body.clear(body.global_position,spot):
			body.retire("shaken")
			return
		body.global_position = spot-body.face*0.173+UP*0.093
		if age>=body.finish or body.stored>=Tuning.f("combo.mosquito.store"):
			body.detach()
			if body.stored<=0.0:
				body.retire("dry")
				return
			body.mode = "home"
			# An insect that has already bitten cannot attack again.
			# Give the visible return its own finite travel time.
			body.until = age+float(cfg.seek_m)/float(cfg.return_mps)+0.28
			note("carrying",body.stored)
		return
	if body.mode=="home":
		var destination := source.torso.global_position+UP*0.21
		if not body.clear(body.global_position,destination):
			body.retire("blocked")
		elif body.global_position.distance_to(destination)<=0.49:
			_settle(body)
		else:
			body.fly(destination,float(cfg.return_mps),dt)
		return
	var q := _pick(body)
	if q.is_empty():
		return
	if q.gap<=float(cfg.beak_m):
		_prick(body,q)
	else:
		body.fly(q.at,float(cfg.flight_mps),dt)


func flock(dt: float) -> void:
	if spec.form=="rune" and birds.is_empty():
		trap.clear()
	var arm := casting_arm()
	if is_instance_valid(arm) and ev.wound_bleed>0.0:
		ev.sync_cut(arm)
		var own := minf(ev.wound_bleed,ev.open_cut)
		var actual := maxf(0.0,last_hp-source.blood)
		actual_cost += minf(actual,source.blood_lost(own,dt))
		actual_cost = minf(actual_cost,ev.blood_debt)
	last_hp = source.blood


func unload(pet: Bird) -> void:
	var body := pet as Wing
	opening.erase(body.get_instance_id())
	body.detach()
	if body.stored>0.0:
		note("spilled",body.stored)
		if not retired and body.is_inside_tree():
			splash(body.global_position,UP,13,2.78,0.081,[WINE,SALMON],0.36)
		body.stored = 0.0


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="psychic":
		super(school,at,r,energy,from)
	elif school=="life" and not retired:
		for body: Wing in birds.duplicate():
			if body.feeding() and body.vein.global_position.distance_to(at)<=r+0.19:
				Suture.close(body.vein)
				body.retire("healed")


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Returning droplets follow the silver feeding line.
		for band: int in 10:
			var a0: Vector3 = jet.from.lerp(jet.to,band/10.0)
			var a1: Vector3 = jet.from.lerp(jet.to,(band+1)/10.0)
			Line.line(out,a0,a1,0.078,SILVER,1.18)
			out.append(VoxelShape.cube(a1.lerp(a0,fposmod(t*2.4,1.0)),0.119,SALMON,0.96))
	for bug: Wing in birds:
		var a := bug.global_position
		var d := bug.face
		var side := d.cross(UP)
		var k := clampf(bug.stored/Tuning.f("combo.mosquito.store"),0.0,1.0)
		var swell := 0.117+0.23*sqrt(k)
		out.append(VoxelShape.cube(a-d*0.136,swell,WINE,0.21))
		out.append(VoxelShape.cube(a-d*0.17+UP*swell*0.218,swell*0.68,SALMON,0.48))
		out.append(VoxelShape.cube(a,0.127,INK,0.0))
		var tip := bug.vein.to_global(bug.local_point) if bug.feeding() else a+d*0.32-UP*0.126
		Line.line(out,a,tip,0.034,SILVER)
		for s: float in [-1.0,1.0]:
			var wing := side*s*0.281+UP*(0.117+sin(t*28.0)*0.113)-d*0.098
			Line.line(out,a,a+wing,0.059,SILVER,0.59)
			Line.line(out,a+wing,a-d*0.11,0.042,SALMON,0.47)
			for i in range(-1,2):
				var knee := a+d*i*0.093+side*s*0.128
				Line.line(out,a,knee,0.029,INK)
				Line.line(out,knee,knee-UP*0.134+side*s*0.052,0.026,INK)
		if bug.mode=="home":
			for i: int in bug.trail.size():
				out.append(VoxelShape.cube(bug.trail[i]-UP*(i*0.04),0.079-i*0.007,WINE,0.34))
		if bug.mode=="perch" or spec.form=="wall":
			Line.line(out,bug.origin-side*0.61-UP*0.22,bug.origin+side*0.61-UP*0.22,0.092,WINE)
	if not trap.is_empty():
		for i in 7:
			var d := flat_aim().rotated(UP,i*TAU/7.0)
			Line.quill(out,trap.at+d*0.52+UP*0.087,d,UP,0.49)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for i in 3:
			var a := source.torso.global_position+UP*(0.16+i*0.083)+source.torso.global_basis.x*0.292
			out.append(VoxelShape.cube(a,0.071,SALMON,0.56))
