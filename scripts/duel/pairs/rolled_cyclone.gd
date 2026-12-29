extends "res://scripts/duel/pairs/mass_front.gd"
## Internal Cyclone card. Doubles are outside the pair table. This
## actor takes the same one-cast budget and never calls the caster again.
const MINT := Color("82d4bc")
const RIM := Color("ddfffc")
var twisters := []


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("air",budget*part,_arrive,_spiral_look,ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.kind = "blunt"
	p.can_sever = false
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO


func _spiral_look(t: float,_speed: float) -> Array:
	var out := []
	for i in 8:
		var d := UP.rotated(Vector3.FORWARD,TAU*i/8.0+(0.0 if quiet else t*4.39))
		out.append(VoxelShape.cube(d*0.102,0.135,MINT if i%3 else RIM,0.69))
		out.append(VoxelShape.cube(d*0.091+Vector3.BACK*0.15,0.08,RIM,0.81))
	return out


func _size(_p: SolidPieces.Piece) -> void: pass


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func rider(f: Fighter,_p: VoxelPart,face: Vector3,d: Vector3,_k: float) -> void:
	var span := float(cfg.spin_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.09 or not mobile(f) or not RuneTrap.claim_control(f,span):
		return
	var side := d.cross(UP)
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	twisters.append({"f":f,"start":age,"span":span,"d":d,"side":side,"at":face})
	note("caught",f.get_instance_id())


func _twist(f: Fighter,dir: Vector3,speed: float) -> void:
	var mass := minf(Knockback.body_mass(f),Knockback.body_mass(source))
	var k := clampf(home.room.yields(f),0.0,1.0)
	var dv := minf(speed,float(home.room.limits().dv_mps))
	Knockback.push_only(f,dv*k*mass/maxf(0.2,Knockback.school_k("air")),dir.normalized(),f.torso.global_position,"air")


func step(dt: float) -> void:
	super(dt)
	if retired or not is_instance_valid(source) or not source.alive:
		twisters.clear()
		return
	for q: Dictionary in twisters.duplicate():
		var f: Fighter = q.f
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f) or not sees(q.at,f.torso.global_position):
			twisters.erase(q)
			continue
		var u := (age-float(q.start))/float(q.span)
		if u>=1.0:
			_twist(f,q.d,float(cfg.out_mps))
			note("flung",f.get_instance_id())
			twisters.erase(q)
			continue
		var orbit: Vector3 = q.side*cos(TAU*u)+q.d*sin(TAU*u)
		_twist(f,orbit+UP*(1.34-u),dt*float(cfg.lift_mps2))


func over() -> bool:
	return twisters.is_empty() and super()


func retire() -> void:
	twisters.clear()
	super()


func _funnel(out: Array,pt: Vector3,r: float,k: float) -> void:
	var t := 0.0 if quiet else age
	for j in 2:
		var prev := pt
		for i in 18:
			var u := i/17.0
			var d := flat_aim().rotated(UP,TAU*(u*1.36+j*0.5)+t*5.21)
			var at := pt+d*r*(0.13+u*0.5)+UP*k*u
			Emblem.Ink.line(out,prev,at,0.048+u*0.028,MINT if j else RIM)
			if i%4==3:
				out.append(VoxelShape.cube(at+d*0.117,0.121,Color("bb8c56"),0.62))
			prev = at


func paint(out: Array) -> void:
	if not jet.is_empty():
		Emblem.Ink.line(out,jet.from,jet.to,0.175,MINT)
	for q: Dictionary in twisters:
		if is_instance_valid(q.f):
			var at: Vector3 = q.f.torso.global_position-UP*0.88
			_funnel(out,at,1.02,1.94)
			Emblem.Ink.line(out,at+UP,at+UP+q.d*0.83,0.085,RIM)
	var places := marks+fields
	if not trap.is_empty():
		places.append(trap)
	for q: Dictionary in places:
		_funnel(out,q.at,float(q.r),1.87 if spec.form in ["wall","raise"] else 0.46)
	if coat>0.0 and is_instance_valid(source):
		_funnel(out,source.torso.global_position-UP*0.61,0.85,1.19)
