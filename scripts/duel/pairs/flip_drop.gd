extends "res://scripts/duel/pairs/gravity_cast.gd"
## The only spell hit comes from the warned shoulder press. The landing
## belongs to the ragdoll and Combat's ordinary contact solver.
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("522085")
const LILAC := Color("e6d8ff")
const SILK := Color("feffea")
var proof := Proof.new()
var site := {}
var rolls := {}
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(proof.confirm)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,LILAC],"sparks":[SILK,LILAC],"light":VIOLET,"n":14}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _open(q: Dictionary) -> void:
	site = q
	super(q)
	site = {}


func low(f: Fighter) -> bool:
	if f is Creature or not is_instance_valid(f.torso):
		return false
	var mid := f.torso.global_position
	var floor_ := ground(mid,2.1*f.S)
	return f.kneeling or (floor_.is_finite() and mid.y-floor_.y<f.torso_y*float(cfg.crouch_k))


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not site.is_empty():
		h.set_meta(&"bone_safe",true)
		proof.record(self,h,f,p,before,{"gate":site,"low":low(f)})
	return h


func _legs(f: Fighter) -> Array:
	var list := []
	for p: VoxelPart in RuneTrap.shins_of(f):
		if not p.missing and not p.freeze and p.fighter==f and not p.stone:
			list.append(p)
	return list


func _roll(f: Fighter,_p: VoxelPart,contact: Dictionary) -> void:
	var q: Dictionary = contact.gate
	if not eligible(f,q.single) or not mobile(f) or not is_instance_valid(f.torso) or f.torso.freeze or not sees(q.at+UP*0.17,f.torso.global_position) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return
	if not f is Creature and f.state!="stand":
		return
	var short: bool = contact.low or q.frozen or q.get("pinned",false)
	var span := control(f,float(cfg.low_s if short else cfg.roll_s))
	if span<=0.0:
		return
	var pull := sqrt(Tuning.f("combo.payload_share")*spec.power*float(q.k))*clampf(home.room.yields(f),0.0,1.0)
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	if f is Creature:
		# A beast can have a single load-bearing body and no human shins.
		f.stagger = maxf(f.stagger,span)
		if not short:
			var slip := (-flat_aim()+UP*0.67).normalized()*minf(cap,float(cfg.reverse_mps)*pull)
			if sees(f.torso.global_position,f.torso.global_position+slip*0.21):
				f.torso.apply_central_impulse(slip*f.torso.mass)
				note("beast_tipped",f.get_instance_id())
		return
	f.fall(span)
	if f.state!="down":
		return
	note("pressed",f.get_instance_id())
	if short or _legs(f).is_empty():
		note("low" if contact.low else "feet_down",f.get_instance_id())
		return
	var id := f.get_instance_id()
	rolls[id] = {"f":f,"id":id,"gate":q,"start":age,"end":age+span,"power":pull,
		"axis":UP.cross(flat_aim()),"angle":0.0,"spin":0.0,"cap":cap,"spent":0.0}
	note("flip",id)
	cue("bubble_out",f.torso.global_position)


func _turn(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if not is_instance_valid(f) or not eligible(f) or not is_instance_valid(f.torso) or f.torso.freeze or f.state!="down" or is_instance_valid(f.grabbed_by) or f.holding!=null or RuneTrap.has_status(f,"rooted") or q.gate.get("pinned",false) or age>=float(q.end):
		rolls.erase(q.id)
		return
	var a := f.torso.global_position
	var floor_ := ground(a,2.35*f.S)
	if not floor_.is_finite() or not sees(q.gate.at+UP*0.11,a) or not sees(a,a+flat_aim()*0.43):
		rolls.erase(q.id)
		note("clear",q.id)
		return
	var axis: Vector3 = q.axis
	var speed := f.torso.angular_velocity.dot(axis)
	q.angle = maxf(0.0,float(q.angle)+speed*dt)
	q.spin = maxf(absf(speed),float(q.spin))
	told["turn_rad"] = maxf(float(told.get("turn_rad",0.0)),float(q.angle))
	if age-float(q.start)>0.13 and a.y-floor_.y<0.36*f.S:
		rolls.erase(q.id)
		note("land",q.id)
		cue("impact_floor",floor_)
		splash(floor_+UP*0.16,UP,11,2.04,0.058,[LILAC,VIOLET,SILK],0.47)
		return
	if age-float(q.start)>float(cfg.drive_s) or float(q.angle)>=PI*0.86:
		return
	var legs := _legs(f)
	if legs.is_empty():
		rolls.erase(q.id)
		return
	var step := minf(float(q.cap)-float(q.spent),dt*Tuning.f("combo.flip.torque")*float(q.power))
	if step<=0.0 or speed>=float(cfg.spin_rad_s):
		return
	var gain := Vector3.ZERO
	for p: VoxelPart in legs:
		var offset := p.global_position-a
		var kick := (axis.cross(offset).normalized()+UP*0.82).normalized()*step
		if not sees(p.global_position,p.global_position+kick.normalized()*0.28):
			rolls.erase(q.id)
			note("clear",q.id)
			return
		gain += kick*p.mass
	# Apply the couple only when both paths are open.
	for p: VoxelPart in legs:
		var offset := p.global_position-a
		var kick := (axis.cross(offset).normalized()+UP*0.82).normalized()*step
		p.apply_central_impulse(p.mass*kick)
	f.torso.apply_central_impulse(-gain)
	# The legs swing up as weight returns to the shoulders. Torque
	# saturates with the spent lever and the current angular speed.
	var wrist := clampf((float(cfg.spin_rad_s)-speed)*0.19,0.0,1.0)
	f.torso.apply_torque_impulse(axis*step*f.torso.mass*float(cfg.hip_m)*wrist)
	q.spent += step
	told["lever"] = float(q.spent)


func after(dt: float) -> void:
	proof.step(self,_roll)
	for q: Dictionary in rolls.values():
		_turn(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school!="gravity":
		super(school,at,r,energy,origin)
		return
	for q: Dictionary in marks+fields:
		if (q.at-at).slide(UP).length()<=float(q.r)+r and absf(q.at.y-at.y)<float(cfg.drop_m) and sees(q.at+UP*0.11,at):
			q["pinned"] = true
			note("pinned",q.at)


func busy() -> bool:
	return super() or not proof.pending.is_empty() or not rolls.is_empty()


func retire() -> void:
	rolls.clear()
	proof.pending.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)
	super()


func details(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*6.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fff2cd") if facet_lit else Color("ac86ff"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# A folding hinge frames each real descent, with no secondary landing.
	if spec.form=="wall":
		for heel_gate: Dictionary in marks+fields:
			if heel_gate.lifted:
				continue
			var heel_span := flat_aim().cross(UP)
			var heel_at: Vector3 = heel_gate.at+UP*0.114
			var heel_progress := clampf((age-float(heel_gate.born))/maxf(0.08,float(heel_gate.due)-float(heel_gate.born)),0.0,1.0)
			var heel_depth := 0.99 if quiet else 1.47-heel_progress*0.52
			for heel_side: int in [-1,1]:
				var heel_pivot := heel_at+heel_span*heel_side*0.419
				var heel_tip := heel_at+UP*heel_depth+heel_span*heel_side*0.143
				Ink.line(out,heel_pivot,heel_tip,0.111,VIOLET,0.48)
				Ink.line(out,heel_tip,heel_tip+UP*0.09+heel_span*heel_side*0.3,0.118,LILAC,1.06)
				out.append(VoxelShape.cube(heel_pivot,0.169,SILK,1.14))
	var t := 0.0 if quiet else age
	var side := flat_aim().cross(UP)
	for q: Dictionary in marks+fields:
		var a: Vector3 = q.at
		var u := clampf((age-float(q.born))/maxf(0.08,float(q.due)-float(q.born)),0.0,1.0)
		for j: int in [-1,1]:
			var boot := a+side*0.23*j+UP*0.097
			var end := boot+flat_aim()*0.39
			Ink.line(out,boot,end,0.128,VIOLET,0.42)
			if not q.get("pinned",false):
				Ink.line(out,end,end+(flat_aim()+UP)*0.19,0.081,LILAC,1.16)
				for i in 7:
					var phase := fposmod(t*2.02+i/7.0,1.0)
					var point := boot+side*j*0.18+UP*phase*0.66
					out.append(VoxelShape.cube(point,0.08-0.035*phase,LILAC,1.19))
			for i in 11:
				var pt := a+side.rotated(UP,(i-5)*0.16)*float(q.r)*j+UP*0.093
				out.append(VoxelShape.cube(pt,0.103,LILAC if i%3 else SILK,0.94))
		if q in marks and not q.lifted:
			var crown := a+UP*lerpf(float(cfg.drop_m),1.48,u*u)
			Ink.line(out,crown-side*0.45,crown+side*0.45,0.17,VIOLET,0.67)
			for j: int in [-1,1]:
				var point := crown+side*0.42*j
				Ink.line(out,point,point-UP*0.31,0.093,LILAC,1.43)
	for q: Dictionary in rolls.values():
		if not is_instance_valid(q.f):
			continue
		for p: VoxelPart in _legs(q.f):
			var a := p.global_position
			var v := p.linear_velocity.limit_length(2.7)
			Ink.line(out,a,a-v*0.17,0.088,LILAC,1.4)
