extends "res://scripts/duel/pairs/force_order.gd"
## One force impact. A separate, shootable animal can spend the
## remaining momentum only where its chain actually reaches.
const Pet := preload("res://scripts/duel/pairs/sized_hunter.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbed")
const BLUE := Color("93e8ff")
const PLUM := Color("513476")
const AMBER := Color("ffc752")
var pets := []
var leash := 0.0
var gate := {}
var reply := {}
var tied := false
var tip := Vector3.INF
var fixed := false
var quiet := false


func start() -> void:
	leash = Tuning.f("combo.arcane_beasts.leash_m")
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[PLUM,WHITE],"sparks":[BLUE,WHITE,AMBER],"light":WHITE,"n":12}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not super(f):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if super(f,p,at,d,k):
		note("pressure",f.get_instance_id())
		gate[f.get_instance_id()] = age+float(cfg.tell_s)
		return true
	return false


func _orb(t: float,_speed: float) -> Array:
	var out := []
	for i in 4:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD,i*PI/4.0+(0.0 if quiet else t*3.27))
		for j in 15:
			var a := j*TAU/15.0
			var b := (side*sin(a)+Vector3.FORWARD*cos(a))*0.199
			out.append(VoxelShape.cube(b,0.082,BLUE if (j+i)%5 else WHITE,0.93))
		Ink.line(out,side*0.17,side*0.31+Vector3.BACK*0.38,0.053,WHITE,1.16)
	out.append(VoxelShape.cube(Vector3.ZERO,0.223,WHITE,1.21))
	return out


func _send(d: Vector3,k: float) -> void:
	var p := throw_body(spec.subject,budget*k,_contact.bind(k),_orb,ev.tip,d,float(cfg.bolt_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.mass_kg = 0.3*k
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"
		p.set_meta(&"violet_share",k)


func _floor_at(a: Vector3) -> Vector3:
	if not a.is_finite():
		return Vector3.INF
	var skip: Array[RID] = []
	for pet: Pet in pets:
		if is_instance_valid(pet):
			skip.append(pet.get_rid())
	var ray_ := PhysicsRayQueryParameters3D.create(a+UP*0.17,a-UP*4.19,MASK,skip)
	var h := get_world_3d().direct_space_state.intersect_ray(ray_)
	return h.position if not h.is_empty() and h.normal.y>=0.7 else Vector3.INF


func _chain(at: Vector3,d: Vector3,tiny := false) -> Pet:
	var a := _floor_at(at)
	if not a.is_finite() or retired:
		return null
	var pet := Pet.new()
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if not pet.unfold(self,a,dir,float(cfg.pet_s) if not tiny else spec.duration_s+1.25,0,tiny,float(cfg.hp)):
		pet.free()
		return null
	if not pet.fit(0.72 if tiny else 1.0):
		pet.retire("blocked_floor")
		return null
	pet.origin = a
	pet.waiting = tiny
	splash(a+UP*0.29,UP,15,2.83,0.069,[BLUE,WHITE,PLUM],1.06)
	cue("orb_seat",a)
	note("anchor",a)
	tied = true
	return pet


func stopped(hit: Dictionary) -> void:
	if spec.form=="bolt":
		_chain(hit.at-hit.dir*0.12,hit.dir)


func burst() -> void:
	var aim := ev.aim_dir.normalized()
	var reach := float(cfg.fan_m)
	var edge := ev.tip+aim*reach
	var stop := SpellPhysics.beam_contact(ev.tip,edge,source)
	if not stop.is_empty() and ev.tip.distance_to(stop.at)<reach:
		edge = stop.at
	for f: Fighter in others():
		if not _allowed(f):
			continue
		var p := brushes(f,ev.tip,reach)
		if not _live(p):
			continue
		var at := p.to_global(p.to_local(ev.tip).clamp(-p.half_ext,p.half_ext))
		var d := ev.tip.direction_to(at)
		if d.dot(aim)>0.72 and sees(ev.tip,at):
			_touch(f,p,at,d,0.71)
	if blocked.is_empty():
		_chain(edge-aim*0.12,aim)


func line(_dt: float) -> void:
	if not blocked.is_empty():
		return
	var a := _floor_at(ray.to-ray.dir*0.12)
	if a.is_finite():
		tip = a
		if not tied:
			_chain(a,ray.dir)


func stations(at: Vector3) -> void:
	_chain(at,flat_aim())


func under(_f: Fighter,at: Vector3) -> void:
	_chain(at,flat_aim())


func clothe() -> void:
	var at := feet_point()
	var pet := _chain(at-flat_aim()*0.52,flat_aim(),true)
	if pet==null:
		coat = 0.0
	else:
		pet.origin = at


func answer(h: HitEvent,p: VoxelPart) -> void:
	if h.kind=="burn" or h.momentum()<=0.0:
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var g: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(g,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,reply) or flat_gap(f,feet_point())>leash:
			continue
		for pet: Pet in pets:
			pet.waiting = false
			pet.prey = f.get_instance_id()
			pet.until = age+1.18
			pet.ready_at = age
		break
	reply.clear()


func _posts() -> void:
	if fixed or sites.is_empty() or age<float(sites[0].ready):
		return
	fixed = true
	if spec.form=="raise":
		_chain(sites[0].at,flat_aim())
	elif spec.form=="wall":
		_chain(sites.front().at,flat_aim())
		if sites.size()>1:
			_chain(sites.back().at,flat_aim())


func _mark(pet: Pet) -> Dictionary:
	var jaw := pet.global_position+pet.hull.position
	var nearest := 2.0*leash
	var pick := {}
	for f: Fighter in others():
		if not _allowed(f) or left_for(f)<0.15 or (pet.prey!=0 and pet.prey!=f.get_instance_id()):
			continue
		if flat_gap(f,pet.origin)>leash or age<float(gate.get(f.get_instance_id(),0.0)):
			continue
		var p := brushes(f,jaw,nearest)
		if not _live(p) or p.fighter!=f:
			continue
		var b := p.to_global(p.to_local(jaw).clamp(-p.half_ext,p.half_ext))
		var gap := jaw.distance_to(b)
		if gap>nearest or (b-pet.origin).slide(UP).length()>leash or not pet.clear_line(jaw,b):
			continue
		nearest = gap
		pick = {"f":f,"p":p,"at":b,"gap":gap}
	return pick


func _bite(pet: Pet,q: Dictionary) -> void:
	var jaw := pet.global_position+pet.hull.position
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var d := jaw.direction_to(q.at)
	if d.is_zero_approx():
		d = pet.face
	if warded(f,d,q.at,"beasts"):
		pet.retire("repelled")
		return
	var momentum := float(cfg.step_mps)*pet.mass_kg
	var power := Tuning.f("combo.payload_share")*clampf(spec.power,0.54,1.25)
	var j := minf(budget*float(cfg.bite_k)*power,momentum*0.21)
	var h := blow(f,p,q.at,d,j,"arcane","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(power))
	var push := d.slide(UP).normalized()
	var speed := clampf(momentum*0.016,0.71,float(cfg.shove_mps))/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,pet.face if push.is_zero_approx() else push,speed,Art.pay(false),"beasts")
	pet.snap = age
	pet.strikes += 1
	pet.ready_at = age+float(cfg.rest_s)
	gate[f.get_instance_id()] = pet.ready_at
	note("pressure",f.get_instance_id())
	note("bite",p)
	note("radius",flat_gap(f,pet.origin))
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
		pet.retire("spent")
	cue("vine_snap",q.at)


func _patrol(pet: Pet,dt: float) -> void:
	if age>=pet.until or (pet.waiting and coat<=0.0):
		pet.retire("expired")
		return
	if spec.form in ["nova","imbue"]:
		var foot := _floor_at(source.torso.global_position)
		if foot.is_finite():
			pet.origin = foot
	elif spec.form=="beam" and held>=0.0 and tip.is_finite():
		pet.origin = pet.origin.move_toward(tip,float(cfg.step_mps)*dt*0.88)
	var post := pet.origin+UP*0.33
	if pet.global_position.distance_to(pet.origin)>leash or not pet.clear_line(post,pet.global_position+pet.hull.position):
		pet.retire("snapped")
		return
	if age<pet.ready_at:
		return
	var q := {} if pet.waiting else _mark(pet)
	if not q.is_empty() and q.gap<=float(cfg.bite_m):
		_bite(pet,q)
		return
	var goal := pet.origin-flat_aim()*0.58 if pet.waiting else pet.origin
	if not q.is_empty():
		goal = q.at
	var prev := pet.global_position
	pet.walk(goal,dt,float(cfg.step_mps))
	if pet.global_position.distance_to(pet.origin)>leash or not pet.clear_line(post,pet.global_position+pet.hull.position):
		pet.global_position = prev


func advance(dt: float) -> void:
	if not home.live():
		retire()
		return
	_posts()
	_answer()
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			_patrol(pet,dt)
		else:
			pets.erase(pet)
	if pets.is_empty() and tied:
		coat = 0.0


func active() -> bool:
	return not pets.is_empty() or not reply.is_empty()


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	for pet: Pet in pets.duplicate():
		var a := pet.origin+UP*0.18
		var b := pet.global_position+pet.hull.position
		if Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<r+0.32 or (pet.waiting and at.distance_to(source.torso.global_position)<r+0.22):
			pet.retire("unbound")
			if spec.form=="imbue":
				coat = 0.0


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="psychic" and not retired:
		for pet: Pet in pets.duplicate():
			if (pet.global_position+pet.hull.position).distance_to(at)<r+0.22:
				pet.retire("scared")
				if spec.form=="imbue":
					coat = 0.0


func clear_objects() -> void:
	reply.clear()
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			pet.retire()


func hazard(at: Vector3) -> Vector3:
	for pet: Pet in pets:
		if not pet.waiting and near_flat(pet.origin,at,leash):
			return pet.origin
	return super(at)


func _chain_art(out: Array,pet: Pet,t: float) -> void:
	var peg := pet.origin+UP*0.078
	for i in 48:
		var d := Vector3.RIGHT.rotated(UP,i*TAU/48.0)
		var at := peg+d*leash
		if i%4==0:
			for s: float in [-1.0,1.0]:
				Ink.line(out,at,at-d*0.28+d.cross(UP)*s*0.111,0.059,BLUE)
		else:
			out.append(VoxelShape.cube(at,0.076,WHITE,0.84))
	var pin := peg+UP*(0.92 if spec.form=="raise" else 0.16)
	Ink.line(out,peg,pin,0.112,PLUM)
	out.append(VoxelShape.cube(pin,0.173,WHITE,1.19))
	var k := pet.amount
	var d := pet.face
	var x := d.cross(UP)
	var a := pet.global_position+pet.hull.position
	var collar := a+(UP*0.093+d*0.099)*k
	Ink.line(out,pin,collar,0.047,WHITE,1.26)
	for i in 6:
		var along := fposmod(i*0.167+t*0.72,1.0)
		out.append(VoxelShape.cube(pin.lerp(collar,along)+UP*0.027,0.077,BLUE,1.18))
	var step := 0.0 if quiet else pet.path*7.1
	var snap := clampf(1.0-(age-pet.snap)/0.247,0.0,1.0)
	Ink.line(out,a-d*0.247*k,collar,0.232*k,PLUM)
	Ink.line(out,collar-x*0.17*k,collar+x*0.18*k,0.129*k,WHITE,1.17)
	Ink.line(out,a-d*0.21*k,a+(-d*0.44+UP*(0.27+sin(t*7.28)*0.082))*k,0.091*k,BLUE)
	for s: float in [-1.0,1.0]:
		var eye := collar+(x*s*0.092+d*0.172+UP*0.073)*k
		Ink.line(out,eye,eye+(x*s*0.096+UP*0.197-d*0.085)*k,0.099*k,PLUM)
		out.append(VoxelShape.cube(eye,0.131*k,BLUE,0.0))
		out.append(VoxelShape.cube(eye+d*0.074*k,0.058*k,AMBER,1.24))
		var tooth := collar+(d*0.337+x*s*0.077)*k
		Ink.line(out,eye,tooth,0.111*k,PLUM)
		Ink.line(out,tooth,tooth-UP*(0.106+snap*0.097)*k,0.061*k,WHITE)
		for j: float in [-1.0,1.0]:
			var hip := a+(x*s*0.116+d*j*0.148)*k
			var toe := hip+(d*0.087*sin(step)*j*s-UP*(0.261+0.036*cos(step)*j*s))*k
			Ink.line(out,hip,toe,0.087*k,BLUE)
			out.append(VoxelShape.cube(toe,0.103*k,WHITE,0.0))


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not ray.is_empty():
		Ink.line(out,ray.from,ray.to,0.079,WHITE,1.14)
	for q: Dictionary in prints:
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/7.0+t)
			var at: Vector3 = q.at+d*0.17
			Ink.line(out,at,at+d*(age-float(q.t))*1.32+UP*0.19,0.053,BLUE)
	if not trap.is_empty():
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/6.0)
			var a: Vector3 = trap.at+d*0.39
			Ink.line(out,a,a-d*0.216+UP*0.13,0.062,WHITE)
			Ink.line(out,a,a+d.cross(UP)*0.193,0.059,BLUE)
	for site: Dictionary in sites:
		var a: Vector3 = site.at
		var b := a+UP*(1.44 if spec.form=="wall" else 0.77)
		Ink.line(out,a,b,0.081,PLUM)
		out.append(VoxelShape.cube(b,0.137,WHITE,1.08))
		if spec.form=="wall":
			var d := flat_aim().cross(UP)*0.31
			Ink.line(out,a+UP*0.74-d,b+d,0.067,BLUE,0.72)
			Ink.line(out,a+UP*0.74+d,b-d,0.067,WHITE,0.72)
	for pet: Pet in pets:
		if is_instance_valid(pet) and not pet.dead:
			_chain_art(out,pet,t)
