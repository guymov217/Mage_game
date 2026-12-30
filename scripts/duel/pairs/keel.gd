extends "res://scripts/duel/pairs/false_iron.gd"
## A real lodged slug becomes the keel. The lift does not move the camera,
## a glance cannot pivot a body, and the landing needs ground under steel.
const Air := preload("res://scripts/duel/pairs/sky_lift.gd")
const LILAC := Color("e6d8ff")
var grounded := false


func release_look() -> Dictionary:
	return {"chunks":[STEEL,LILAC],"light":LILAC,"sparks":[LILAC,STEEL],"n":12}


func _weight(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := p.get_instance_id()
	if changes.has(id) or (piece!=null and piece.caster!=source):
		if piece!=null and piece.caster==source:
			court.solid._fall_out(piece,true)
		return
	var span := 0.0
	if not grounded and not RuneTrap._roots.has(f.get_instance_id()):
		span = control(f,Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share"))
	var at := court.solid.world_xform(piece).origin if piece!=null else cell.at() as Vector3
	var kg := Tuning.f("metal.lodge_mass") if mobile(f) else 0.0
	if piece!=null:
		piece.out_at = INF
	p.mass += kg
	changes[id] = {"id":id,"p":p,"f":f,"piece":piece,"cell":cell,"at":at,"weight":kg,
		"base":f.torso.global_position.y,"high":at.y,"off":age+span,"end":age+Tuning.f("metal.lodge_s"),
		"pivot":span>0.0,"fell":false,"entered":age}
	note("keel",p.part_name)
	cue("brand_clang",at)


func shrink_back(q: Dictionary) -> void:
	if not changes.has(q.id):
		return
	changes.erase(q.id)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.cell!=null:
		q.cell.gone = true
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and q.piece.caster==source and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
		court.solid._fall_out(q.piece,true)
	note("released",q.id)


func _swing(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var t := f.torso
	var lever: Vector3 = q.at-t.global_position
	var rise := minf(Tuning.f("levitation.max_drift_m"),float(cfg.rise_m))
	var target := clampf((float(q.base)+rise-t.global_position.y)*4.2,0.0,1.79)
	if not sees(t.global_position,t.global_position+UP*1.21):
		target = 0.0
	var k := clampf(home.room.yields(f),0.0,1.0)
	Air._drive(f,target*k,dt,true)
	var down := float(q.weight)*f.gravity*dt*k
	p.apply_central_impulse(-UP*down)
	# A pulling boot naturally hangs straight. A shoulder or helmet
	# gives a long lever. Free turns and active steering still resist it.
	var moment := lever.cross(-UP)
	if moment.length()<0.08 and lever.y>0.19:
		moment = flat_aim().cross(-UP)*0.21
	var axis := moment.normalized()
	var angular := t.angular_velocity.dot(axis)
	var strength := float(cfg.torque)*down*minf(0.63,moment.length())
	if angular<float(cfg.spin_rad_s) and not t.freeze and not axis.is_zero_approx():
		t.apply_torque_impulse(axis*strength)
		note("moment",axis*strength)
	q.high = maxf(q.high,q.at.y)
	note("pivot",p.part_name)


func _landing(q: Dictionary) -> void:
	if q.fell or float(q.high)-float(q.at.y)<float(cfg.drop_m) or q.p.linear_velocity.y>0.37:
		return
	var at: Vector3 = q.at
	var foot := ground(at,0.35)
	if not foot.is_finite() or at.y-foot.y>float(cfg.proud_m) or at.y<foot.y-0.031:
		return
	q.fell = true
	var k := clampf((float(q.high)-at.y)/float(cfg.rise_m),0.0,1.0)
	var h := blow(q.f,q.p,at,UP,budget*k*float(cfg.landing_k),"metal")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(k)*0.56)
		note("landed_steel",q.p.part_name)
		splash(foot,UP,12,2.78,0.066,[LILAC,STEEL])
		cue("brand_clang",foot)


func on_size(q: Dictionary,dt: float) -> void:
	if not _attached(q) or (q.piece!=null and (q.piece.caster!=source or q.piece.owner_id!=get_instance_id() or q.piece not in court.solid.pieces)):
		shrink_back(q)
		return
	q.at = court.solid.world_xform(q.piece).origin if q.piece!=null else q.cell.at()
	if not q.pivot:
		return
	if not eligible(q.f) or not mobile(q.f) or RuneTrap._roots.has(q.f.get_instance_id()) or q.p.freeze:
		q.pivot = false
		return
	if age<float(q.off):
		_swing(q,dt)
	else:
		_landing(q)


func upkeep(dt: float) -> void:
	super(dt)
	if coat>0.0 and not grounded and source.in_air() and source.state=="stand" and not is_instance_valid(source.grabbed_by):
		Air.brake(self,dt)
		var torso := source.torso
		var axis := torso.global_basis.y.cross(UP)
		if axis.length()>0.025 and torso.angular_velocity.dot(axis.normalized())<float(cfg.spin_rad_s):
			torso.apply_torque_impulse(axis*dt*float(cfg.righting))


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if retired or school!="gravity":
		return
	if coat>0.0 and _near(at,at,source.torso.global_position,r+0.38):
		grounded = true
	for q: Dictionary in changes.values():
		if _near(at,at,q.at,r+0.32):
			q.pivot = false
			note("weighed",q.id)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age*4.4
	for q: Dictionary in changes.values():
		if not q.pivot or not _attached(q) or not is_instance_valid(q.f.torso):
			continue
		var stem: Vector3 = q.f.torso.global_position
		Ink.line(out,stem,q.at,0.055,STEEL,0.84)
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP,t+i*TAU/3.0)
			var a: Vector3 = q.at+d*0.19+UP*0.19
			Ink.line(out,a,a-UP*0.22,0.049,LILAC,1.31)
			Ink.line(out,a-UP*0.22,q.at-UP*0.14,0.052,STEEL,0.97)
