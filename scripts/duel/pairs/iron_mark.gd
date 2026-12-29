extends "res://scripts/duel/pairs/mass_front.gd"
## A silent plate mark never creates a magnet catcher. It changes
## only a real flying iron velocity, not speed, launch credit, a
## lodged nail, a wand or the live hand. No field lines on the target.
const IronWear := preload("res://scripts/duel/pairs/iron_shadow.gd")
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const INK := Color("191629")
const STEEL := Color("748299")
const COLD := Color("b7c9dc")
const PLUM := Color("523755")
var trace := {"bright":false,"haze":false}
var weights := {}
var towers := []
var scanned := -1.0
var live_shots := []
var scrambled := false


func release_look() -> Dictionary:
	return {"chunks":[INK,PLUM,STEEL],"sparks":[],"n":7,"light":Color.BLACK}


func _send(d: Vector3,k: float) -> void:
	var p := throw_body("shadow",budget*k,_arrive,_picture.bind(trace),ev.tip,d,float(cfg.speed_mps))
	if p!=null:
		Wisp.launch(self,p)
		p.radius = float(cfg.radius_m)
		p.clash_r = p.radius+0.015
		p.g_after = 0.0
		note("launched",p.id)


func _size(_p: SolidPieces.Piece) -> void:
	pass


func _picture(t: float,_v: float,q: Dictionary) -> Array:
	var out := []
	if not q.haze and not q.bright:
		return out
	var phase := 0.0 if quiet else t*4.1
	for i in 16:
		var d := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/16+phase)
		var a := d*0.099+Vector3.BACK*sin(i*0.4)*0.055
		out.append(VoxelShape.cube(a,0.057,COLD if q.bright else INK,0.0))
		if i%3==0:
			out.append(VoxelShape.cube(a+d*0.049+Vector3.BACK*0.079,0.035,STEEL,0.0))
	return out


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"shadow"):
		return false
	var h := blow(f,p,at,d,budget*clampf(k,0.21,1.0)*float(cfg.impact),"shadow")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.59,1.0))
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var push := maxf(Tuning.f("shadow.impact_floor"),float(cfg.push_mps)*sqrt(k))
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	_watch_section(h, f, p, cells, {"at":h.point, "flat":dir, "k":k, "push":push})
	return true


func _mass_contact(f: Fighter, p: VoxelPart, face: Vector3, flat: Vector3, _k: float, push: float) -> void:
	var look := {"kind":"plaster","colors":[INK,PLUM,STEEL],"fill":0.079,"size":0.059,
		"emit":0.0,"climb_s":0.119,"burn_s":0.091,"linger_s":0.16}
	pay_off_at(f,flat,push/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"shadow",p,face)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	else:
		_attach(f,face)


func _attach(f: Fighter,at: Vector3) -> void:
	var q := IronWear.plate(f,at)
	if q.is_empty():
		note("no_iron",f.get_instance_id())
		return
	q.end = age+float(cfg.mark_s)*clampf(Tuning.f("combo.payload_share")*spec.power,0.56,1.0)
	q.own = f==source
	weights[q.id] = q
	note("magnetised",q.id)
	cue("brand_clang",q.p.global_position)


func imbue() -> void:
	set_coat(_shed)
	_attach(source,source.torso.global_position)


func setup_site(q: Dictionary) -> void:
	if spec.form=="raise" and not scrambled:
		towers.append(q)


func closed(q: Dictionary) -> void:
	towers.erase(q)


func _bend(p: SolidPieces.Piece,dt: float) -> void:
	if not IronWear.iron(p) or p.vel.length_squared()<0.012 or p.get_meta(&"ord_iron_frame",-1)==Engine.get_physics_frames():
		return
	var limit := minf(Tuning.f("combo.iron_mark.reach_m"),Tuning.f("metal.home_range"))
	var best := limit
	var target := Vector3.INF
	var own_shot := false
	var hit_id := -1
	for q: Dictionary in weights.values():
		if q.own and (p.caster==source or (is_instance_valid(p.caster) and not p.caster is Creature and friend(p.caster))):
			continue
		var a: Vector3 = q.p.global_position
		var gap := a.distance_to(p.pos)
		if gap>=best or gap<0.06 or not sees(p.pos,a):
			continue
		target = a
		best = gap
		own_shot = p.caster==q.f
		hit_id = q.id
	for q: Dictionary in towers:
		var a: Vector3 = q.at+UP*1.13
		var gap := a.distance_to(p.pos)
		if p.caster!=source and gap<best and gap>0.051 and sees(p.pos,a):
			target = a
			best = gap
			own_shot = false
			hit_id = 0
	if not target.is_finite():
		return
	var d := p.pos.direction_to(target)
	var n := p.vel.cross(d)
	if n.length_squared()<0.000001:
		return
	var angle := minf(p.vel.angle_to(d),float(cfg.pull_rad_s)*dt*clampf(1.2-best/limit,0.32,1.0))
	if angle<=0.00001:
		return
	p.vel = p.vel.rotated(n.normalized(),angle)
	p.set_meta(&"ord_iron_frame",Engine.get_physics_frames())
	if not told.has("curved"):
		note("curved",p.id)
		note("drawn_to",hit_id)
	if own_shot and not told.has("own_iron"):
		note("own_iron",p.id)


func upkeep(dt: float) -> void:
	Wisp.travel(self,trace)
	for q: Dictionary in weights.values():
		if age>=float(q.end) or not IronWear.live(q) or (q.own and coat<=0.0):
			weights.erase(q.id)
			note("released",q.id)
	if weights.is_empty() and towers.is_empty():
		live_shots.clear()
		return
	if age>=scanned:
		scanned = age+float(cfg.scan_s)
		live_shots.clear()
		for p: SolidPieces.Piece in court.solid.live():
			if IronWear.iron(p):
				live_shots.append(p)
	for p: SolidPieces.Piece in live_shots:
		_bend(p,dt)


func felt(school: String,at: Vector3,r: float,_energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="light":
		Wisp.bend(self,trace,at,r,from)
	elif school=="lightning":
		for q: Dictionary in weights.values():
			if touches(q,at,r):
				weights.erase(q.id)
				note("scrambled",q.id)
		for q: Dictionary in towers.duplicate():
			if q.at.distance_to(at)<=r+float(q.r):
				scrambled = true
				finish(q)
				note("scrambled",0)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Wisp.bend(self,trace,Geometry3D.get_closest_point_to_segment(p.pos,a,b),width,a)


func extra() -> bool:
	return not weights.is_empty()


func stop_all() -> void:
	weights.clear()
	towers.clear()
	live_shots.clear()


func glows() -> Array:
	return []


func paint(out: Array) -> void:
	var d := flat_aim()
	var x := d.cross(UP)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		if spec.form=="imbue":
			continue
		var high := 1.43 if spec.form in ["wall","raise"] else 0.16
		for i in 17:
			var u := float(i)/16.0
			var a: Vector3 = q.at+UP*(0.058+high*u)
			if spec.form=="raise":
				var v := x*cos(u*TAU)+d*sin(u*TAU)
				out.append(VoxelShape.cube(a+v*0.15,0.126,STEEL if i%3 else INK,0.0))
				out.append(VoxelShape.cube(a,0.18,INK,0.0))
			else:
				var turn := TAU*u+(0.0 if quiet else age)*0.38
				var reach := minf(float(q.r),0.83)
				out.append(VoxelShape.cube(a+(d*sin(turn)+x*cos(turn))*reach,0.146,INK if i%3 else PLUM,0.0))
				out.append(VoxelShape.cube(a+x*(u-0.5)*0.97,0.075,STEEL if i%6 else COLD,0.0))
	if not jet.is_empty():
		for i in 29:
			out.append(VoxelShape.cube(jet.from.lerp(jet.to,(i+1.0)/30.0),0.052,INK if i%3 else STEEL,0.0))
