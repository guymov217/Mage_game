extends "res://scripts/duel/pairs/flight_cast.gd"
## All five wells share one travelling, breakable hull. They change the
## velocity of live matter. They never retarget a beam or alter allegiance.
const VIOLET := Color("9161ed")
const CORE := Color("291e51")
const HALO := Color("ddaaff")
const GLASS := Color("a3efff")
const HELD := &"ord_star_grit"
const ORBIT := &"ord_stargrains"
var claims := {}
var grain_event: HitEvent
var scraps := []
var next_scan := 0.0
var choice := 0


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f.untouchable:
		return false
	return Arrival.other_side(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func _trial_section(h: HitEvent,f: Fighter) -> VoxelPart:
	var stamp: Dictionary = h.get_meta(&"forge_arrival",{})
	if trial_id<=0 or stamp.get("trial")!=trial_id or stamp.get("target")!=f.get_instance_id() or int(stamp.get("status",0))<=0:
		return null
	var limb := stamp.get("receiver") as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing or not Arrival.other_side(self,f):
		return null
	return limb


func start() -> void:
	court.hits.landed.connect(_paid)
	super()


func release_look() -> Dictionary:
	return {"chunks":[CORE,VIOLET],"sparks":[HALO,GLASS],"light":VIOLET,"n":11}


func _send(a: Vector3,d: Vector3,life: float,f: Fighter = null,mode := "seek") -> Bird:
	if not a.is_finite() or not sees(ev.tip,a):
		return null
	var body := hatch(a,d,life,f.get_instance_id() if f!=null else 0,spec.form in ["burst","nova"])
	if body==null:
		return null
	var hull := body.get_child(0) as CollisionShape3D
	(hull.shape as SphereShape3D).radius = 0.112
	body.mode = mode
	body.route = {"host":f,"phase":choice*2.34,"born":age,"at":a,"budget":1 if body.small else 2,"turn":1.0}
	choice += 1
	return body


func bolt() -> void:
	_send(ev.tip+ev.aim_dir*0.28,ev.aim_dir,Tuning.f("combo.beasts.bite_time"))


func burst() -> void:
	for s: float in [-1.0,1.0]:
		var way := flat_aim().rotated(UP,s*0.54)
		_send(ev.tip+way*0.63,way,float(cfg.pet_s)*0.63)


func nova() -> void:
	for f: Fighter in others():
		if not valid(f) or flat_gap(f,launch_at)>float(cfg.ring_m):
			continue
		var d := ev.tip.direction_to(skin_at(f,ev.tip))
		var body := _send(ev.tip+d*0.56,d,float(cfg.pet_s)*0.57,f)
		if body!=null and birds.size()>=Tuning.i("duel.max_summons"):
			break


func open_beam() -> void:
	_send(jet.from+jet.dir*0.33,jet.dir,float(cfg.pet_s))


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite():
		var side := flat_aim().cross(UP)
		var body := _send(at+UP*0.91,side,float(cfg.pet_s),null,"wall")
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func raise() -> void:
	var body := _send(ev.tip+flat_aim().cross(UP)*0.58,flat_aim(),INF,source,"shield")
	if body!=null:
		note("shield",body.get_instance_id())


func imbue() -> void:
	super()
	var body := _send(ev.tip+flat_aim().cross(UP)*0.39,flat_aim(),spec.duration_s,source,"hand")
	if body==null:
		coat = 0.0
		return
	body.route.turn = -1.0 if ev.hand==0 else 1.0
	note("guide",body.get_instance_id())


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="imbue":
		for body: Bird in birds:
			if body.mode=="hand":
				body.mode = "seek"
				body.route.host = f
				body.prey = f.get_instance_id()
				body.until = age+1.58
				return
	else:
		_send(at+UP*0.81,flat_aim(),float(cfg.pet_s),f)


func _pick(body: Bird) -> Dictionary:
	var best := float(cfg.seek_m)
	var choice_ := {}
	for f: Fighter in others():
		if not valid(f,body.prey) or f.has_meta(ORBIT) or claims.has(f.get_instance_id()):
			continue
		var q := target_piece(body,f,false)
		if q.is_empty() or not body.clear(body.global_position,q.at):
			continue
		var gap := float(q.gap)
		if spec.form=="burst":
			var offset := ((q.at as Vector3)-ev.tip).slide(UP)
			if offset.length()>float(cfg.fan_m) or offset.normalized().dot(body.axis)<0.34:
				continue
		if body.mode=="wall":
			var local := ((q.at as Vector3)-body.origin).slide(UP)
			if absf(local.dot(body.axis))>float(cfg.half_m)+0.5 or absf(local.dot(flat_aim()))>1.33:
				continue
		if held>=0.0 and not jet.is_empty():
			gap = (q.at as Vector3).distance_to(jet.to)+gap*0.12
		if gap<best:
			choice_ = q
			best = gap
	return choice_


func _pay(body: Bird,q: Dictionary) -> void:
	var f: Fighter = q.f
	var d := body.global_position.direction_to(q.at)
	if d.is_zero_approx():
		d = body.face
	grain_event = null
	var momentum := float(cfg.fly_mps)*float(cfg.beast_kg)
	if not hit_body(f,q.p,q.at,d,minf(momentum*0.17,budget*float(cfg.bite_k)),d*minf(Tuning.f("combo.max_push"),momentum*0.016),true):
		body.retire("repelled")
		return
	body.mode = "waiting"
	body.route.host = f
	body.route.p = q.p
	body.route.until = age+0.31
	body.route.h = grain_event
	grain_event = null
	body.route.paid = false
	claims[f.get_instance_id()] = body
	note("bite",q.p)


func strike(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and kind=="cut":
		h.set_meta(&"ord_grain_bite",get_instance_id())
		grain_event = h
		if f is Creature and trial_id>0:
			h.set_meta(&"gauge_body",true)
			Arrival.ticket(self,h,f,p)
	return h


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature or h.get_meta(&"ord_grain_bite",0)!=get_instance_id():
		return
	var body: Bird = claims.get(f.get_instance_id())
	if is_instance_valid(body) and body.mode=="waiting" and body.route.p==p:
		body.route.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0


func _settle(body: Bird) -> void:
	var q := body.route
	if not is_instance_valid(q.host) or not valid(q.host) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.host or age>float(q.until) or q.host.has_meta(ORBIT):
		body.retire("slipped")
		return
	if q.host is Creature:
		if q.h==null:
			return
		var limb := _trial_section(q.h,q.host)
		if limb==null:
			return
		q.p = limb
		q.paid = true
	if q.paid:
		body.mode = "orbit"
		body.until = minf(body.until,age+float(cfg.turn_s)*(0.59 if spec.form=="nova" else 1.0))
		q.born = age
		q.host.set_meta(ORBIT,body.get_instance_id())
		note("orbit",q.host.get_instance_id())


func _grain(a: Vector3,phase: float,i: int,rad: float) -> Vector3:
	var theta := phase+TAU*i/Tuning.i("combo.stargrains.count")
	return a+(Vector3.RIGHT*cos(theta)+Vector3.FORWARD*sin(theta)+UP*0.39*sin(theta*2.0+phase*0.31))*rad


func _bend(body: Bird,a: Vector3,dt: float) -> void:
	var f: Fighter = body.route.host
	var limit := Tuning.f("combo.stargrains.bend_m")
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state!=SolidPieces.FLY or p.form!="bolt" or p.ward_hit or p.hit_age>=0.0 or not is_instance_valid(p.caster) or p.has_meta(&"catcher_hold") or p.vel.length_squared()<0.8:
			continue
		if body.mode=="shield":
			if p.caster==source or friend(p.caster) or (p.caster is Creature and int(p.caster.memory.get("summoner",-1))==source.slot) or p.vel.dot(a-p.pos)<=0.0:
				continue
		elif p.caster!=f:
			continue
		var gap := p.pos.distance_to(a)
		if gap>=limit or not body.clear(p.pos,a):
			continue
		var dir := p.vel.normalized()
		var pull := Vector3.ZERO
		for i: int in Tuning.i("combo.stargrains.count"):
			var offset := _grain(a,float(body.route.phase),i,float(cfg.orbit_m))-p.pos
			pull += offset/(0.26+offset.length_squared())
		var side := dir.cross(UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		var axis := pull.slide(dir)
		var k := 2.0 if p.school=="metal" or p.has_meta(&"homing") else 1.0
		var cap := float(cfg.max_rad)*k
		if body.mode=="shield":
			axis = -axis
			cap = float(cfg.max_rad)*0.39
		elif body.mode=="hand":
			axis = side*float(body.route.turn)
			cap *= 0.67
		if axis.length()<0.05:
			axis = side*cos(float(body.route.phase))
		# A persistent guard must not keep every past shot. Two
		# overlapping guards must not add their deflections together.
		var key := &"ord_grain_guard" if body.mode=="shield" else &"ord_grain_arc"
		var used := float(p.get_meta(key,0.0))
		var room := cap-used
		if room<=0.0001 or axis.is_zero_approx():
			continue
		var turn := minf(room,float(cfg.bend_s)*k*dt*clampf(1.0-gap/limit,0.31,1.0))
		p.vel = p.vel.rotated(dir.cross(axis).normalized(),turn)
		p.set_meta(key,used+turn)
		note("bent",p.id)


func _lift(body: Bird,a: Vector3) -> void:
	if age<next_scan or int(body.route.budget)<=0:
		return
	next_scan = age+float(cfg.scan_s)
	var best := float(cfg.chip_m)
	var chosen: SolidPieces.Piece
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state!=SolidPieces.REST or p.energy or p.heat>0.0 or p.fade_s>0.0 or p.mass_kg<=0.0 or p.mass_kg>1.47 or p.has_meta(HELD) or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe") or p.has_meta(&"ord_scavenged") or p.has_meta(&"ord_grain_spent"):
			continue
		var gap := p.pos.distance_to(a)
		if gap<best and body.clear(p.pos+UP*0.09,a):
			chosen = p
			best = gap
	if chosen==null:
		return
	chosen.set_meta(HELD,body.get_instance_id())
	chosen.hits = maxi(chosen.hits,1)
	chosen.state = SolidPieces.LOOSE
	chosen.vel = UP*1.62
	body.route.budget -= 1
	scraps.append({"body":body,"id":body.get_instance_id(),"p":chosen,"end":age+0.87,"start":chosen.pos})
	note("lifting",chosen.id)


func _let_go(q: Dictionary) -> void:
	scraps.erase(q)
	var p: SolidPieces.Piece = q.p
	if p.get_meta(HELD,0)==q.id:
		p.remove_meta(HELD)
		p.set_meta(&"ord_grain_spent",true)


func _pull(q: Dictionary) -> void:
	var p: SolidPieces.Piece = q.p
	if not is_instance_valid(q.body) or q.body.dead or age>=float(q.end) or p.get_meta(HELD,0)!=q.id or p.state!=SolidPieces.LOOSE or p not in court.solid.pieces or p.has_meta(&"water_globe") or p.has_meta(&"catcher_hold") or p.has_meta(&"ord_scavenged"):
		_let_go(q)
		return
	var body: Bird = q.body
	var f: Fighter = body.route.host
	if not is_instance_valid(f) or not valid(f) or f.get_meta(ORBIT,0)!=q.id:
		_let_go(q)
		return
	var limb := brushes(f,p.pos,float(cfg.chip_m)+0.32)
	if not is_instance_valid(limb) or limb.missing or limb.severed or limb.fighter!=f:
		_let_go(q)
		return
	var dst := limb.to_global(limb.to_local(p.pos).clamp(-limb.half_ext,limb.half_ext))
	if not body.clear(p.pos+UP*0.034,dst):
		_let_go(q)
		return
	var d := p.pos.direction_to(dst)
	if d.is_zero_approx():
		d = body.face
	var gap := dst.distance_to(p.pos)
	if gap>maxf(0.116,p.radius+0.068):
		p.vel = d*float(cfg.chip_mps)+UP*minf(1.9,gap*0.73)
		return
	_let_go(q)
	if p.pos.distance_to(q.start)<0.138:
		return
	var strength := minf(budget*float(cfg.chip_k),p.mass_kg*float(cfg.chip_mps))
	p.vel = -d*0.88+UP*0.64
	if hit_body(f,limb,dst,d,strength,d*minf(0.68,strength*0.27)):
		note("knocked",p.id)


func _slide(body: Bird,f: Fighter,dt: float) -> void:
	if f.in_air() or Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or (f is Creature and (f.boss or f.reactor().guarded())):
		return
	var a := f.torso.global_position
	var ray := PhysicsRayQueryParameters3D.create(a,a-UP*3.1,MASK,[body.get_rid()])
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y<0.69:
		return
	var low := Vector3.DOWN.slide(floor_hit.normal).slide(UP)
	if low.length()<0.065:
		if not f.has_meta(IceFloor.ON):
			return
		low = f.torso.linear_velocity.slide(UP)
	if low.length()>0.062:
		carry(f,low.normalized()*1.46,float(cfg.fall_mps2),dt)


func _orbit(body: Bird,dt: float) -> void:
	var q := body.route
	if not is_instance_valid(q.host) or not q.host.alive or not is_instance_valid(q.host.torso):
		body.retire("lost")
		return
	var host: Fighter = q.host
	var a := host.torso.global_position+UP*0.133
	var radius := float(cfg.orbit_m)
	if body.mode=="hand":
		var hand := casting_arm()
		if coat<=0.0 or not is_instance_valid(hand):
			body.retire("lost")
			return
		a = hand.global_position
		radius *= 0.46
	elif body.mode=="orbit" and (host.get_meta(ORBIT,-1)!=body.get_instance_id() or not home.can_hit(host) or (not host is Creature and friend(host))):
		body.retire("lost")
		return
	q.at = a
	q.phase = float(q.phase)+dt*float(q.turn)*4.17
	var goal := _grain(a,q.phase,0,radius)
	var gap := body.global_position.distance_to(goal)
	if gap>3.17 or not body.clear(body.global_position,a) or not body.fly(goal,float(cfg.fly_mps),dt):
		body.retire("scraped")
		return
	_bend(body,a,dt)
	if body.mode=="orbit":
		_lift(body,a)
		_slide(body,host,dt)


func advance(body: Bird,dt: float) -> void:
	if body.mode=="waiting":
		_settle(body)
		return
	if body.mode in ["orbit","hand","shield"]:
		_orbit(body,dt)
		return
	var q := _pick(body)
	if q.is_empty():
		if body.mode=="wall":
			var next := body.origin+body.axis*float(cfg.half_m)*sin((age-float(body.route.born))*3.74)
			body.fly(next,float(cfg.fly_mps),dt)
		elif body.prey!=0:
			body.retire("lost")
		elif not body.fly(body.global_position+body.heading,float(cfg.fly_mps)*0.48,dt):
			body.retire("grounded")
		return
	if q.gap<=float(cfg.beak_m):
		_pay(body,q)
	elif not body.fly(q.at,float(cfg.fly_mps),dt):
		body.retire("grounded")


func flock(_dt: float) -> void:
	for q: Dictionary in scraps.duplicate():
		_pull(q)


func unload(body: Bird) -> void:
	var q := body.route
	if is_instance_valid(q.get("host")):
		var f: Fighter = q.host
		if f.get_meta(ORBIT,0)==body.get_instance_id():
			f.remove_meta(ORBIT)
		if claims.get(f.get_instance_id())==body:
			claims.erase(f.get_instance_id())
	for row: Dictionary in scraps.duplicate():
		if row.id==body.get_instance_id():
			_let_go(row)
	if body.mode=="hand":
		coat = 0.0


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["psychic","arcane","levitation","telekinesis"]:
		return
	for body: Bird in birds.duplicate():
		if not is_instance_valid(body):
			continue
		var center: Vector3 = body.route.at if body.mode in ["orbit","hand","shield"] else body.global_position
		if minf(body.global_position.distance_to(at),center.distance_to(at))>r+0.39 or not body.clear(center,at):
			continue
		if school=="telekinesis":
			body.fly(center+flat_aim()*0.44,6.0,0.09)
		body.retire("unbound")
		note("broken",school)
	if not trap.is_empty() and at.distance_to(trap.at)<=r+0.77:
		trap.clear()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		Line.line(out,jet.from,jet.to,0.052,VIOLET,1.04)
	if not trap.is_empty():
		var top: Vector3 = trap.at+UP*0.84
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0)
			var foot: Vector3 = trap.at+d*0.57+UP*0.041
			Line.line(out,foot,foot-d*0.31+UP*0.22,0.082,VIOLET)
			Line.line(out,foot-d*0.31+UP*0.22,top,0.031,HALO,0.74)
		out.append(VoxelShape.cube(top,0.163,CORE,0.23))
	for body: Bird in birds:
		var active := body.mode in ["orbit","hand","shield"]
		var a: Vector3 = body.route.at if active else body.global_position
		var rad := float(cfg.orbit_m)*(0.46 if body.mode=="hand" else 1.0) if active else 0.19
		var phase := float(body.route.phase) if active else t*7.1
		for i: int in Tuning.i("combo.stargrains.count"):
			var b := _grain(a,phase,i,rad)
			if active and i==0:
				b = body.global_position
			var dir := (b-a).normalized()
			var side := dir.cross(UP).normalized()
			var prev := b
			for j in range(1,4):
				var tail := _grain(a,phase-j*0.131,i,rad)
				Line.line(out,prev,tail,0.061-j*0.011,VIOLET,0.94-j*0.18)
				prev = tail
			out.append(VoxelShape.cube(b,0.151 if i==0 else 0.108,CORE,0.17))
			for s: float in [-1.0,1.0]:
				var e := b+UP*s*0.086
				Line.line(out,e,b+side*0.091,0.032,HALO,1.04)
				Line.line(out,e,b-side*0.091,0.029,GLASS,0.89)
	for q: Dictionary in scraps:
		if is_instance_valid(q.body):
			Line.line(out,q.p.pos,q.body.global_position,0.025,GLASS,0.71)
