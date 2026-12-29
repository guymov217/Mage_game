extends "res://scripts/duel/pairs/living_scale.gd"
## Time then Size. The clock stays in the court when the victim moves.
## Walking past its edge leaves the size lease, never the slow.
const Clock := preload("res://scripts/duel/pairs/hem_clock.gd")
const HONEY := [Color("98603a"),Color("f3ac32"),Color("ffeb9c"),Color("ff8138")]
var hour := Clock.new()
var shells := []
var crossings := {}
var line_at := 0.0
var timed_out := false


func palette() -> Array:
	return HONEY


func start() -> void:
	hour.bind(self)
	super()


func _send(d: Vector3,k: float) -> void:
	var p := throw_body("time",budget*k,_arrive,_picture.bind({"k":step_k()}),ev.tip,d,float(cfg.speed_mps))
	if p != null:
		p.g = 0.0
		p.g_after = 0.0
		p.hits = p.bounces+1
		p.can_sever = false
		note("launched",p.id)


func _shell(a: Vector3,b: Vector3,r: float) -> void:
	if timed_out or not a.is_finite() or not b.is_finite() or shells.size()>=9:
		return
	for q: Dictionary in shells:
		if (q.a as Vector3).distance_to(a)<0.38:
			return
	shells.append({"a":a,"b":b,"r":r,"born":age,"end":age+float(cfg.clock_s)*Tuning.f("combo.payload_share")})
	note("amber",a)


func _fit(f: Fighter,p: VoxelPart) -> void:
	if timed_out or f.has_meta(Clock.GRIP) or not is_instance_valid(f.torso):
		return
	var a := f.torso.global_position-UP*(0.22 if not f is Creature else 0.08)
	var span := float(cfg.step_s)*Tuning.f("combo.payload_share")
	var q := BodyStep.begin(self,f,p,step_k(),span)
	if q.is_empty():
		return
	changes[q.id] = q
	_shell(a,a,float(cfg.hem_m))
	note("snap",q.k)
	cue("orb_seat",a)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"time"):
		return false
	var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
	var h := blow(f,p,at,d,budget*frac*float(cfg.impact),"time")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(frac))
	h.set_meta(&"measured_cast", get_instance_id())
	_watch_section(h, f, p, cells, {"at":h.point, "d":d, "frac":frac})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section != null and not q.f.untouchable and BodyStep.hostile(self, q.f):
			_amber_contact(q.f, section, q.at, q.d, q.frac)


func _amber_contact(f: Fighter, p: VoxelPart, face: Vector3, d: Vector3, frac: float) -> void:
	_fit(f,p)
	_refresh(0.0)
	var flat := d.slide(UP).normalized()
	var spring := float(cfg.push_mps)*sqrt(frac)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off_at(f,flat if not flat.is_zero_approx() else flat_aim(),spring,
		{"kind":"plaster","colors":HONEY,"fill":0.12,"size":0.045,"emit":0.89,"top":1.0},"time",p,face)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func on_surface(hit: Dictionary,_k: float) -> void:
	var a: Vector3 = hit.at+hit.normal*0.22
	var foot := ground(a)
	if foot.is_finite() and sees(a,foot+UP*0.19):
		_point(foot,float(cfg.hem_m),0.63)


func setup_site(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.71
	var r := float(cfg.hem_m)
	if spec.form=="raise":
		_shell(a,a+UP*1.6,r)
	elif spec.form=="nova":
		_fit(source,source.torso)
	else:
		_shell(a,a,r)


func imbue() -> void:
	super()
	_fit(source,source.torso)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or age<line_at:
		return
	line_at = age+0.19
	var d: Vector3 = jet.to-jet.from
	var a: Vector3 = jet.from+d.normalized()*minf(0.57,d.length())
	_shell(a,jet.to,float(cfg.hem_m)*0.74)


func _restore(id: int) -> void:
	var q: Dictionary = crossings[id]
	var p: SolidPieces.Piece = q.p
	if p.get_meta(&"ord_hour_growth",0)==get_instance_id():
		p.remove_meta(&"ord_hour_growth")
		if is_equal_approx(p.draw_s,float(q.draw)*float(q.factor)):
			p.draw_s = q.draw
			SolidPieces.fit(p)
		if is_equal_approx(p.radius,float(q.grown)):
			p.radius = q.r
			p.clash_r = q.clash
			p.size_m = q.extent
	crossings.erase(id)
	note("normal_shot",id)


func _wall(dt: float) -> void:
	for id: int in crossings.keys():
		var p: SolidPieces.Piece = crossings[id].p
		if not p.in_flight() or hour.rate(p.pos,true)>=1.0:
			_restore(id)
	if shells.is_empty() or not is_instance_valid(court.solid):
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if not p.in_flight() or p.has_meta(&"ord_hour_growth") or p.has_meta(&"waxing_lens") or p.energy:
			continue
		if hour.path_rate(p.pos,p.pos+p.vel*dt,true)>=1.0:
			continue
		var k := lerpf(1.0,step_k(),Tuning.f("combo.payload_share"))
		crossings[p.id] = {"p":p,"r":p.radius,"clash":p.clash_r,"extent":p.size_m,"grown":p.radius*k,"draw":p.draw_s,"factor":k}
		p.set_meta(&"ord_hour_growth",get_instance_id())
		p.radius *= k
		p.clash_r *= k
		p.size_m *= k
		p.draw_s *= k
		SolidPieces.fit(p)
		note("shot",p.id)


func _refresh(dt: float) -> void:
	hour.clear()
	for q: Dictionary in shells.duplicate():
		if age>=float(q.end):
			shells.erase(q)
			continue
		var k := float(cfg.wall_rate if spec.form=="wall" else cfg.rate)
		hour.add(q.a,q.b,q.r,k,float(q.end)-age)
	hour.step(dt)
	if spec.form=="wall":
		_wall(dt)


func upkeep(dt: float) -> void:
	_refresh(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="chaos":
		return
	disperse(at,r)
	for q: Dictionary in shells.duplicate():
		var near: Vector3 = q.a if q.a==q.b else Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
		if at.distance_to(near)<=r+float(q.r) and sees(at,near):
			shells.erase(q)
			note("popped")
	_refresh(0.0)


func stop_all() -> void:
	timed_out = true
	shells.clear()
	for id: int in crossings.keys():
		_restore(id)
	if is_instance_valid(hour):
		hour.clear()


func extra() -> bool:
	return not shells.is_empty()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in shells:
		var travel: Vector3 = q.b-q.a
		var axis := travel.normalized() if not travel.is_zero_approx() else UP
		var side := axis.cross(Vector3.RIGHT if absf(axis.x)<0.8 else Vector3.BACK).normalized()
		for i in 41:
			var u := i/40.0
			var a: Vector3 = q.a+travel*u
			var arc := side.rotated(axis,u*TAU*2.0+t)
			var span := 0.0 if travel.length()>0.45 else (u*2.0-1.0)
			var delta := arc*sqrt(maxf(0.0,1.0-span*span))+axis*span
			var p := a + delta*float(q.r)
			out.append(VoxelShape.cube(p,0.089 if i%4 else 0.126,HONEY[1+i%2],0.58,0.76))
			if i%5==0:
				out.append(VoxelShape.cube(p-delta*0.14,0.054,HONEY[3],0.89))
	for row_: Dictionary in changes.values():
		for part: Array in row_.parts:
			if is_instance_valid(part[0]) and float(hour.rates.get(part[0].get_instance_id(),1.0))<1.0:
				out.append(VoxelShape.cube(part[0].global_position+UP*0.084,0.14,HONEY[3],0.39,0.51))
