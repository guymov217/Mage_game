extends "res://scripts/duel/pairs/hanging_lens.gd"
## One entrance across all gates. The exit is fixed before the first
## swing and never follows the caster or the rival.
const Trip := preload("res://scripts/duel/pairs/ring_shuttle.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const TEAL := Color("55ffe2")
const LILAC := Color("e6d8ff")
var origin := Vector3.INF
var approach := Vector3.FORWARD
var ticket := {}
var spent := false
var closed_ring := false


func start() -> void:
	origin = ground(source.torso.global_position)
	approach = flat_aim()
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	note("sender",origin)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,TEAL],"sparks":[TEAL,LILAC],"light":TEAL,"n":14}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if spent or not super(f,p,at,d,k,frozen):
		return false
	spent = true
	if not closed_ring and origin.is_finite():
		ticket = {"f":f,"point":at,"born":age}
	return true


# If the caster's hands still occupy the lip, check the entire swept
# volume against other bodies and solid cover before trying one more step.
# Final occupancy below always includes the caster and both held weapons.
func _open_lip(f: Fighter,here: Vector3,lip: Vector3) -> Vector3:
	if not lip.is_finite() or not Trip.Exit._stand(self,origin) or not Trip.Exit._stand(self,lip):
		return Vector3.INF
	var extra := 0.72
	var target := Trip.Exit._floor(self,lip+approach*extra)
	if not Trip.passable(self,f,here,target,0.0) or absf(target.y-origin.y)>0.16:
		return Vector3.INF
	var half := Vector3(0.39,1.92,0.39)
	for body: RigidBody3D in Trip.Exit.limbs(f):
		var size: Vector3 = body.half_ext if body is VoxelPart else Vector3.ONE*0.12
		var basis_ := body.global_basis
		var extent := basis_.x.abs()*size.x+basis_.y.abs()*size.y+basis_.z.abs()*size.z
		var offset := (body.global_position-f.torso.global_position).abs()
		offset.y = body.global_position.y-here.y
		half = half.max(offset+extent)
	var skip: Array[RID] = []
	for item: RigidBody3D in Trip.Exit.limbs(source):
		skip.append(item.get_rid())
	var shape := BoxShape3D.new()
	shape.size = (target-origin).abs()+Vector3(2.0*half.x+0.08,half.y+0.07,2.0*half.z+0.08)
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = shape
	probe.transform = Transform3D(Basis.IDENTITY,origin.lerp(target,0.5)+UP*(half.y*0.5+0.118))
	probe.collision_mask = Trip.Exit.SOLID
	probe.exclude = skip
	if not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
		return Vector3.INF
	return target


func _passenger(q: Dictionary) -> void:
	if closed_ring or not is_instance_valid(q.f) or not Trip.eligible(self,q.f):
		return
	var f: Fighter = q.f
	var here := ground(f.torso.global_position)
	if not here.is_finite() or here.distance_to(origin)<0.92 or f.torso.global_position.distance_to(q.point)>2.38:
		return
	var to := origin
	# A caster still standing in the centre leaves only the front lip.
	# Solid cover at the centre invalidates the whole receipt.
	if not Trip.passable(self,f,here,to,0.0):
		if flat_gap(source,origin)>0.85 or not sees(origin+UP*0.09,origin+UP*1.67):
			note("obstructed",origin)
			return
		to = Trip.Exit._floor(self,origin+approach*float(cfg.exit_m))
		if not Trip.passable(self,f,here,to,0.0):
			to = _open_lip(f,here,to)
		if not Trip.passable(self,f,here,to,0.0) or not sees(origin+UP*0.78,to+UP*0.78):
			note("obstructed",origin)
			return
	if Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,float(cfg.lease_s)):
		note("immune",origin)
		return
	var by := to-here
	var before := f.torso.linear_velocity
	var face := f.torso.global_basis
	var at := f.torso.global_position
	Trip.move(f,by)
	splash(at,UP,11,1.84,0.064,[LILAC,TEAL],1.04)
	splash(at+by,UP,11,2.13,0.069,[TEAL,LILAC],1.05)
	note("exit",to)
	note("carried",f.get_instance_id())
	note("kept_motion",f.torso.linear_velocity.is_equal_approx(before) and f.torso.global_basis.is_equal_approx(face))
	cue("bubble_out",to)


func _lane(dt: float) -> void:
	if spent:
		# Only the live channel remains after the single paid transfer.
		# stream checks the real held input, release, duration and caster.
		jet = stream(dt)
	else:
		super(dt)


func upkeep(dt: float) -> void:
	super(dt)
	if spent:
		gates.clear()
		coat = 0.0
	if not ticket.is_empty() and age>float(ticket.born):
		_passenger(ticket)
		ticket.clear()


func arcane(at: Vector3,r: float) -> void:
	if origin.is_finite() and origin.distance_to(at)<=r+1.18:
		closed_ring = true
	for q: Dictionary in gates:
		if q.at.distance_to(at)<=r+float(q.r):
			closed_ring = true
	if closed_ring:
		ticket.clear()
		note("sealed",at)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,from)


func extra() -> bool:
	return super() or not ticket.is_empty()


func stop_all() -> void:
	ticket.clear()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("8ffdfb"),1.02)
	super(out)
	if closed_ring or not origin.is_finite() or spent and ticket.is_empty():
		return
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	Lip.lip(out,origin+UP*0.074,UP,float(cfg.exit_m),t,0.83)
	for q: Dictionary in gates:
		if q.mode=="fall":
			continue
		Lip.lip(out,q.at,q.n,0.316,t,0.91)
		for j in 7:
			var d := approach.rotated(UP,t*2.27+TAU*j/7.0)
			out.append(VoxelShape.cube(q.at+d*0.365+UP*0.071*sin(t*3.19+j),0.097,LILAC,1.11))
