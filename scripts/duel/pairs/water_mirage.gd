extends "res://scripts/duel/pairs/sluice.gd"
## One wet path is shared by both orders. Everything else is paint.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Glass := preload("res://scripts/duel/pairs/looking_glass_art.gd")
const LILAC := Color("b596f6")
const WHITE := Color("e4feff")
const BLUE := Color("338fd3")
const DEEP := Color("15538f")
var side := Vector3.RIGHT
var quiet := false
var jet := {}
var next_jet := 0.0
var trails := []
var skid := {}
var seed_at := Vector3.INF
var cleared := false
var painted := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	lasting = true
	side = flat_aim().cross(UP)
	super()


func release_look() -> Dictionary:
	return {"chunks":[DEEP,BLUE,LILAC],"sparks":[WHITE,LILAC],"light":BLUE,"n":12}


func viable(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func _wash(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> bool:
	if not viable(f) or not is_instance_valid(p) or p.fighter!=f or blocked.has(f.get_instance_id()):
		return false
	if spec.form!="beam" and struck.has(f.get_instance_id()):
		return false
	var k := float(cfg.beam_k if spec.form=="beam" else cfg.hit_k)
	if spec.subject=="illusion" and budget>0.0:
		k = minf(1.0,maxf(k,Tuning.f("combo.min_body_impact")/budget))
	if not hit_water(f,p,at,d,k,float(cfg.recoil_mps)):
		return false
	note("washed",p)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func _spawn(at: Vector3,r: float) -> Dictionary:
	if not at.is_finite() or retired:
		return {}
	var foot := ground(at+UP*0.083)
	if not foot.is_finite() or not sees(at+UP*0.086,foot+UP*0.105):
		return {}
	for p: Dictionary in ponds:
		if foot.distance_to(p.at)<r*0.81:
			return {}
	var n := ponds.size()
	deposit(foot,r,float(cfg.pool_s))
	if n==ponds.size():
		return {}
	if not seed_at.is_finite():
		seed_at = foot
	return ponds.back()


func place(at: Vector3) -> void:
	if not painted:
		painted = not _spawn(at,float(cfg.pool_m)).is_empty()


func launch(_from: Vector3,_to: Vector3) -> void: pass
func update_images(_dt: float) -> void: pass
func show_light(_a: Vector3,_b: Vector3,_r: float) -> void: pass


func bolt() -> void:
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.hit_k))
	var p := throw_body(spec.subject,minf(budget,j),_arrive,Glass.flight,ev.tip,ev.aim_dir,float(cfg.strike_mps))
	if p==null:
		return
	p.g = 0.0
	p.hits = p.bounces+1
	p.can_sever = false
	launch(ev.tip,ev.lock_point)
	cue("rain_blown",ev.tip)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and not _wash(f,hit.part,hit.at,hit.dir):
		return
	place(hit.at-hit.dir*0.105)
	splash(hit.at,UP,14,2.17,0.07,FOAM,0.24)


func _line(a: Vector3,b: Vector3) -> void:
	trails.append({"a":a,"b":b,"start":age})


func burst() -> void:
	launch(ev.tip,ev.lock_point)
	var reach := float(cfg.fan_m)
	for q: Array in near(ev.tip,reach):
		var p: VoxelPart = q[2]
		var d := ev.tip.direction_to(p.global_position)
		if flat_aim().angle_to(d.slide(UP))<=deg_to_rad(float(cfg.fan_deg)) and _wash(q[0],p,p.global_position,d):
			_line(ev.tip,p.global_position)
			place(p.global_position)
	if not painted:
		var hit := SpellPhysics.beam_contact(ev.tip,ev.tip+ev.aim_dir*reach,source)
		var point: Vector3 = hit.get("at",ev.tip+ev.aim_dir*reach)
		_line(ev.tip,point)
		if not hit.get("ward",false):
			place(point-ev.aim_dir*0.164)


func beam() -> void:
	super()
	launch(ev.tip,ev.lock_point)
	cue("charge_hum_rise",ev.tip)


func _jet_step(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age<next_jet:
		return
	next_jet = age+float(cfg.beat_s)
	if jet.hit.get("ward",false):
		var defender: Fighter = jet.hit.get("fighter")
		if viable(defender):
			warded(defender,jet.dir,jet.to,spec.subject)
		return
	if is_instance_valid(jet.hit.get("fighter")):
		if not _wash(jet.hit.fighter,jet.hit.part,jet.to,jet.dir):
			return
	if painted:
		return
	var n := mini(int(cfg.lane_sites),maxi(1,ceili((jet.from as Vector3).distance_to(jet.to)/1.11)))
	for i: int in n:
		var at: Vector3 = jet.to.lerp(jet.from,(i+0.12)/n)
		place(at)
	painted = not ponds.is_empty()


func wall() -> void:
	var a := spot_ahead()
	if not a.is_finite():
		return
	launch(ev.tip,a)
	for foot: Vector3 in row(5,float(cfg.wall_m)):
		if sees(a+UP*0.15,foot+UP*0.15) and sees(foot+UP*0.13,foot+UP*1.94):
			posts.append(foot)
	place(a)


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		launch(ev.tip,a)
		posts.append(a)
		place(a)


func nova() -> void:
	var a := feet_point()+UP*0.64
	launch(ev.tip,a)
	for q: Array in near(a,float(cfg.nova_m)):
		var p: VoxelPart = q[2]
		if _wash(q[0],p,p.global_position,a.direction_to(p.global_position)):
			_line(a,p.global_position)
	for q: Vector3 in ring(9,float(cfg.nova_m)*0.65):
		_line(a,q+UP*0.08)
	place(a+flat_aim()*float(cfg.pool_m))


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.072):
		set_trap(a,float(cfg.rune_m))
		launch(ev.tip,a)
		place(a)
		cue("rune_carve",a)


func _watch() -> void:
	if trap.is_empty() or age<trap.arm:
		return
	for f: Fighter in others():
		if not viable(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r):
			continue
		var at: Vector3 = trap.at+UP*0.13
		var p := leg(f) if not f is Creature else brushes(f,at,float(trap.r)+0.54)
		if not is_instance_valid(p) or not sees(at,p.global_position):
			continue
		if trap.get("step",0)!=f.get_instance_id():
			trap["step"] = f.get_instance_id()
			return
		if _wash(f,p,p.global_position,(p.global_position-at).normalized()):
			_line(at,p.global_position)
			note("sprung",f)
			place(at)
		trap.clear()
		return
	trap.erase("step")


func _slip() -> void:
	if is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	else:
		super()


func sleeve(f: Fighter,p: VoxelPart,from: Vector3) -> void:
	if _wash(f,p,p.global_position,from.direction_to(p.global_position)):
		_line(from,p.global_position)
		place(feet_point())


func _water_step(dt: float) -> void:
	if ponds.is_empty():
		return
	for f: Fighter in others():
		if not viable(f) or f.in_air() or not is_instance_valid(f.torso) or Knockback.guarded(f):
			continue
		var at := f.torso.global_position
		at.y = f.ground_level
		var patch := {}
		for q: Dictionary in ponds:
			if home.water_floor._covers(at,q.at,q.r):
				patch = q
				break
		if patch.is_empty():
			continue
		var id := f.get_instance_id()
		var v := f.torso.linear_velocity.slide(UP)
		if not skid.has(id):
			if v.length()<1.05:
				continue
			skid[id] = {"v":(v*1.14).limit_length(float(cfg.slip_mps)),"until":age+float(cfg.slip_s)}
		var slide: Dictionary = skid[id]
		if age<slide.until and carry(f,slide.v,float(cfg.slip_mps2),dt):
			if not slide.has("seen"):
				slide["seen"] = true
				note("skid",id)


func advance(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	_jet_step(dt)
	_watch()
	if age>=float(cfg.arm_s):
		for foot: Vector3 in posts:
			var at := foot+UP*1.08
			for q: Array in near(at,float(cfg.tower_m if spec.form=="raise" else cfg.post_m)):
				var p: VoxelPart = q[2]
				if _wash(q[0],p,p.global_position,at.direction_to(p.global_position)):
					_line(at,p.global_position)
	_water_step(dt)
	trails = trails.filter(func(q):return age-float(q.start)<0.29)
	update_images(dt)


func cold(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and not p.has_meta(&"ice_turn") and sees(at,p.pos):
			p.set_meta(&"ice_turn",true)
			p.vel = p.vel.rotated(UP,float(cfg.deflect_rad))
			note("deflected",p.pos)
	for pond: Dictionary in ponds:
		if pond.get("chill",0.0)>0.0 and (pond.at as Vector3).distance_to(at)<=r+float(pond.r):
			note("frozen",pond.at)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		show_light(at,at,r)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	show_light(a,b,r)


func lit(a: Vector3,b: Vector3,point: Vector3,r: float) -> bool:
	var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(point,a,b)
	return q.distance_to(point)<=r and sees(q,point)


func running() -> bool:
	return not trails.is_empty()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for p: Dictionary in ponds:
		if near_flat(at,p.at,p.r):
			return p.at
	return Vector3.INF


func ribbon(out: Array,a: Vector3,b: Vector3,tint: Color) -> void:
	if a.distance_to(b)<0.04:
		return
	var v := (b-a).normalized()
	var right := v.cross(UP)
	if right.is_zero_approx():
		right = side
	Ink.line(out,a,b,0.118,tint)
	var last := a
	for j in 12:
		var t := (j+1.0)/12.0
		var phase := t*12.66+(0.0 if quiet else age*12.3)
		var p := a.lerp(b,t)+(right*cos(phase)+UP*sin(phase))*0.087
		Ink.line(out,last,p,0.044,WHITE)
		last = p


func paint(out: Array) -> void:
	if retired:
		return
	if not jet.is_empty():
		ribbon(out,jet.from,jet.to,BLUE)
		for k: int in 8:
			var a0: Vector3 = jet.from.lerp(jet.to,k/8.0)
			var a1: Vector3 = jet.from.lerp(jet.to,(k+1)/8.0)
			Ink.line(out,a0,a1,0.088,Color("91eafb"),1.07)
	for line: Dictionary in trails:
		ribbon(out,line.a,line.b,BLUE)
	for foot: Vector3 in posts:
		for i in 3:
			var d := side.rotated(UP,i*TAU/3.0)
			ribbon(out,foot+d*0.18+UP*0.096,foot+UP*1.94-d*0.15,BLUE)
	if not trap.is_empty():
		for i in 6:
			var d := side.rotated(UP,i*TAU/6.0)
			var a: Vector3 = trap.at+d*0.53+UP*0.046
			Ink.line(out,a,a-d*0.26+d.cross(UP)*0.13,0.061,WHITE)
	if coat>0.0 and is_instance_valid(source):
		for i in 12:
			var x := flat_aim().rotated(UP,TAU*i/12.0)
			var a := source.torso.global_position+x*0.49+UP*(0.33*sin(i+age*3.0))
			Ink.line(out,a,a-UP*0.158,0.071,BLUE)
