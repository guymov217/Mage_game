extends "res://scripts/duel/pairs/gravity_cast.gd"
## Speed varies continuously. The slow side of a crossing projectile
## turns inward. A body never gets that transverse impulse.
const Lens := preload("res://scripts/duel/pairs/graded_hour.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("fdbe51")
const NIGHT := Color("553477")
const STAR := Color("fff1b0")
const GROUP := &"graded_ember_clocks"
var clockwork := Lens.new()
var sender := 0


func start() -> void:
	clockwork.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[NIGHT,GOLD],"light":GOLD,"sparks":[NIGHT,STAR],"n":12}


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if spec.form=="imbue" and single!=0:
		sender = single
	super(at,r,k,wait,single)


func clock_target(f: Fighter) -> bool:
	if not is_instance_valid(f) or not eligible(f,sender) or not mobile(f) or not f.alive or f.holding!=null:
		return false
	return not f.in_air() or f.torso.global_position.y-f.ground_level<float(cfg.escape_m)


func clock_grade(z: Dictionary,where: Vector3) -> float:
	var u := clampf(where.distance_squared_to(z.a)/float(z.r2),0.0,1.0)
	return lerpf(float(z.k),1.0,smoothstep(0.0,1.0,sqrt(u)))


func ember_scale(node: Node,where: Vector3) -> float:
	if retired or not court.is_ancestor_of(node):
		return 1.0
	var value := 1.0
	for z: Dictionary in clockwork.zones:
		var k := clock_grade(z,where)
		if k<value and sees(z.a,where):
			value = k
	return value


func opened(q: Dictionary) -> void:
	q.radius = Tuning.f("combo.dilation.radius")*(0.74 if spec.form in ["burst","wall","nova"] else 1.0)
	q.end = age+Tuning.f("combo.dilation.duration_s")
	q["core"] = q.at+UP*0.93
	if not is_in_group(GROUP):
		add_to_group(GROUP)
	note("lens",q.core)


func _bend(p: SolidPieces.Piece,dt: float) -> void:
	if not p.in_flight() or p.vel.length_squared()<1.0:
		return
	var k := 1.0
	var mid := Vector3.ZERO
	for z: Dictionary in clockwork.zones:
		var scale := clock_grade(z,p.pos)
		if scale<k and sees(z.a,p.pos):
			k = scale
			mid = z.a
	if k>=1.0:
		return
	var tangent := p.vel.normalized()
	var inward := (mid-p.pos).slide(tangent)
	if inward.length_squared()<0.0036:
		return
	var turn := tangent.cross(inward).normalized()
	var theta := minf(0.065,float(cfg.turn_rad_s)*(1.0-k)*dt)
	p.vel = p.vel.rotated(turn,theta)
	p.basis = p.basis.rotated(turn,theta)
	if not told.has("bent"):
		note("bent",p.id)


func _sync(dt: float) -> void:
	clockwork.clear()
	for q: Dictionary in fields:
		clockwork.add(q.core,q.core,float(q.radius),Tuning.f("combo.dilation.core_scale"),float(q.end)-age)
	clockwork.step(dt)
	if fields.is_empty() and is_in_group(GROUP):
		remove_from_group(GROUP)


func after(dt: float) -> void:
	_sync(dt)
	if fields.is_empty():
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		_bend(p,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="chaos":
		return
	for q: Dictionary in fields.duplicate():
		if q.core.distance_to(at)<=r+float(q.radius) and sees(q.core,at):
			finish(q)
			note("popped",at)
	_sync(0.0)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in fields:
		if near_flat(q.at,at,float(q.radius)):
			return q.at
	return super(at)


func retire() -> void:
	super()
	if is_instance_valid(clockwork):
		clockwork.clear()
	if is_in_group(GROUP):
		remove_from_group(GROUP)


func details(out: Array) -> void:
	const ThreadInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var head: Vector3 = jet.from
		var point: Vector3 = jet.to
		for strip in 9:
			ThreadInk.line(out,head.lerp(point,strip/9.0),head.lerp(point,(strip+1)/9.0),0.071,Color("dcbaff"),1.04)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in fields:
		var a: Vector3 = q.core
		for i in 3:
			var axis := flat_aim().rotated(UP,t*0.52+i*TAU/3.0)
			Ink.line(out,a+axis*0.19,a+UP*0.28,0.117,NIGHT)
			Ink.line(out,a+axis*0.19,a-UP*0.28,0.117,GOLD,0.73)
		for i in 9:
			var offset := TAU*i/9.0
			for j in 6:
				var u := (j+1.0)/6.0
				var radial := flat_aim().rotated(UP,offset+t*(0.19+u*0.67)+0.6*u)
				var point: Vector3 = a+radial*float(q.radius)*u*u+UP*(0.49*sin(offset*2.0+t*0.7)-0.31)*u
				out.append(VoxelShape.cube(point,0.067+0.035*u,STAR if j==5 else GOLD,0.92))
				if j==5:
					Ink.line(out,point,point+radial.cross(UP)*0.25,0.055,NIGHT,0.29)
