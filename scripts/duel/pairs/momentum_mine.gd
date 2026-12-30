extends "res://scripts/duel/pairs/hanging_lens.gd"
## The toucher supplies the direction before the thump. A nearly
## stationary rival gets only that small thump. Friends may run the
## same line without an injury. Projectiles never trigger the mine.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffef8")
const LILAC := Color("daa4ff")
var helped := {}
var trails := []
var sprint := {}


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,WHITE],"sparks":[WHITE,LILAC],"light":WHITE,"n":11}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func burst() -> void:
	var at := ev.tip
	var target := ground(ev.lock_point)
	var d := flat_aim()
	var n := d.cross(UP)
	var length_ := minf(float(cfg.train_m),at.distance_to(ev.lock_point))
	for i: int in [-1,0,1]:
		var p := at+n*i*0.27
		var b := at+d*length_+n*i*0.79
		if target.is_finite():
			b.y = target.y+float(cfg.high_m)
		if sees(at,p):
			_gate(p,b,p.direction_to(b),float(cfg.orb_m),"train",0.81)


func _open(q: Dictionary) -> void:
	if spec.form!="raise":
		super(q)
		return
	var a: Vector3 = q.at+UP*float(cfg.high_m)
	if not sees(ev.tip,a):
		return
	var goal := a
	var fastest := 0.23
	for f: Fighter in others():
		if not eligible(f) or flat_gap(f,q.at)>float(cfg.seek_m):
			continue
		var v := f.torso.linear_velocity.slide(UP)
		var where := f.torso.global_position+v*float(cfg.lead_s)
		if v.length()>fastest and sees(a,where):
			goal = a.move_toward(where,float(cfg.seek_m))
			fastest = v.length()
	var d := a.direction_to(goal)
	if d.is_zero_approx():
		d = flat_aim()
	_gate(a,goal,d,float(q.r),"slide",float(q.k))
	note("landed",q.at)


func _boost(f: Fighter,v: Vector3,ally: bool) -> bool:
	if not mobile(f) or f.holding!=null or f.state!="stand" or RuneTrap._roots.has(f.get_instance_id()):
		return false
	var speed := v.length()
	if speed<float(cfg.walk_mps):
		note("quiet_step",f.get_instance_id())
		return false
	var axis := v.normalized()
	var k := clampf(Tuning.f("combo.payload_share")*spec.power,0.0,1.0)
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var gift := minf(cap,speed*(Tuning.f("combo.momentum_mine.mult")-1.0)*k)
	if not ally:
		gift *= clampf(float(home.room.yields(f)),0.0,1.0)
		if gift<=0.05 or Tuning.i("combo.zone_control_hits")<1:
			return false
	var dv := Knockback._cap(f,axis*gift)
	if dv.length()<=0.04:
		return false
	if not ally and not RuneTrap.claim_control(f,float(cfg.boost_s)):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(dv*p.mass)
	trails.append({"f":f,"a":f.torso.global_position,"d":axis,"born":age})
	cue("hand_open",f.torso.global_position)
	note("borrowed",v)
	note("impulse",dv)
	note("boosted",f.get_instance_id())
	return true


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return false
	var v := Knockback.com_velocity(f).slide(UP)
	if not super(f,p,at,d,k,frozen):
		return false
	_boost(f,v,false)
	return true


func _touch_gate(q: Dictionary) -> void:
	if q.single==0:
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or f is Creature or not f.alive or f==source or not friend(f) or helped.has(f.get_instance_id()) or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d():
				continue
			var v := Knockback.com_velocity(f).slide(UP)
			if v.length()<float(cfg.walk_mps):
				continue
			var p := brushes(f,q.at,float(q.r))
			if not is_instance_valid(p):
				continue
			var at := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
			if not sees(q.at,at) or absf((at-q.at).dot(q.n))>float(cfg.thick_m):
				continue
			# A protected or tethered teammate cannot consume the mine
			# until an actual impulse can be applied.
			if not _boost(f,v,true):
				continue
			helped[f.get_instance_id()] = true
			_flash(at,q.n,1.0)
			note("assisted",f.get_instance_id())
			gates.erase(q)
			return
	var n := struck.size()
	super(q)
	if struck.size()!=n:
		gates.erase(q)


func _stride(dt: float) -> void:
	var dash := DuelDodge.of_fighter(source)
	if not is_instance_valid(dash):
		sprint.clear()
		return
	if coat>0.0 and dash.dashing() and sprint.is_empty():
		coat = 0.0
		sprint = {"d":dash.dash_dir,"until":float(dash.dash_until)+float(cfg.boost_s)}
		note("dash",source.get_instance_id())
	if sprint.is_empty() or dash.dashing():
		return
	var axis: Vector3 = sprint.d
	if dash.clock>=float(sprint.until) or source.state!="stand" or is_instance_valid(source.grabbed_by) or source.torso.linear_velocity.dot(axis)<0.0:
		sprint.clear()
		return
	var rate := minf(float(home.room.limits().dv_mps),float(cfg.dash_mps))
	var drive := dash._clear(axis*rate,dt).dot(axis)
	if drive<=0.06:
		sprint.clear()
		return
	var gain := clampf(drive-source.torso.linear_velocity.dot(axis),0.0,float(cfg.dash_mps2)*dt)
	for p: VoxelPart in source.parts:
		if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
			p.apply_central_impulse(axis*gain*p.mass)
	# Never add an invulnerable frame, refill a charge or steer the dash.
	note("coast",gain)


func upkeep(dt: float) -> void:
	if spec.form=="imbue":
		_stride(dt)
	super(dt)
	trails = trails.filter(func(q):return age-float(q.born)<0.42 and is_instance_valid(q.f) and is_instance_valid(q.f.torso))


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,from)
	elif school=="space":
		for q: Dictionary in gates.duplicate():
			if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
				continue
			if q.mode=="wand":
				coat = 0.0
			elif q.mode=="tow":
				held = -1.0
				jet.clear()
			gates.erase(q)
			note("swallowed",q.id)


func extra() -> bool:
	return super() or not trails.is_empty() or not sprint.is_empty()


func stop_all() -> void:
	trails.clear()
	sprint.clear()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("deb6ff"),1.02)
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in gates:
		var axis := UP if absf(q.n.y)<0.83 else Vector3.RIGHT
		var wing: Vector3 = q.n.cross(axis).normalized()
		for i in 5:
			var x: Vector3 = wing.rotated(q.n,TAU*i/5.0+t*2.28)
			var start: Vector3 = q.at+x*0.27
			Ink.line(out,start-q.n*0.21,start+q.n*0.18,0.061,LILAC,0.91)
			Ink.line(out,start+q.n*0.18,q.at+q.n*0.33,0.051,WHITE,1.14)
	for q: Dictionary in trails:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var b: Vector3 = q.f.torso.global_position
		var side: Vector3 = q.d.cross(UP)
		for i: int in [-1,0,1]:
			var a: Vector3 = q.a+side*i*0.18+UP*0.11*i
			Ink.line(out,a-q.d*0.49,b+side*0.24*i,0.053,LILAC if i else WHITE,0.99)
