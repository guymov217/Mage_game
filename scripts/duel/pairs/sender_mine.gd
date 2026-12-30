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


func upkeep(dt: float) -> void:
	super(dt)
	if spent:
		gates.clear()
		held = -1.0
		jet.clear()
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
