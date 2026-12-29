extends "res://scripts/duel/pairs/wind_lane.gd"
## Only the travelling pressure front may write to a target's motion.
## The drawings that accompany it have no collision callbacks.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("91efdf")
const WHITE := Color("edfff5")
const LILAC := Color("bb9aff")
const VIOLET := Color("6950bc")
var side := Vector3.RIGHT
var quiet := false
var revealed := false
var next_wall := 0.0


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	side = flat_aim().cross(UP)
	super()


func valid_foe(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func release_look() -> Dictionary:
	return {"chunks":[MINT,WHITE,LILAC],"sparks":[WHITE,MINT],"light":MINT,"n":8}


func trace_look() -> Dictionary:
	return {"kind":"plaster","colors":[MINT,WHITE,LILAC],"emit":0.26,"fill":0.117,"size":0.066,"top":0.9,
		"climb_s":0.121,"burn_s":0.14,"linger_s":0.47}


func contact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,context := {}) -> bool:
	if not valid_foe(f) or not is_instance_valid(p) or p.fighter!=f or blocked.has(f.get_instance_id()):
		return false
	if spec.subject=="illusion" and k>0.0 and budget>0.0:
		k = minf(1.0,maxf(k,Tuning.f("combo.min_body_impact")/budget))
	return super(f,p,at,d,k,context)


func begin(f: Fighter,d: Vector3,_q: Dictionary) -> void:
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var length := float(cfg.slide_m)*clampf(sqrt(spec.power),0.37,1.18)
	Step.add(self,f,way,length,float(cfg.step_mps))
	note("driven",way)


func beam_wide() -> float:
	return float(cfg.rail_m)


func bolt() -> void:
	wind(ev.tip,ev.aim_dir,float(cfg.far_m),0.0,float(cfg.half_deg),float(cfg.spread_s))
	cue("snow_wind",ev.tip)


func burst() -> void:
	wind(ev.tip,ev.aim_dir,float(cfg.fan_m),0.0,float(cfg.fan_deg),float(cfg.spread_s))
	cue("snow_wind",ev.tip)


func wall() -> void:
	posts = row(6,float(cfg.wall_m))
	lasting = not posts.is_empty()
	if lasting:
		cue("snow_wind",posts[0])


func nova() -> void:
	var a := source.torso.global_position-UP*0.156
	wind(a,flat_aim(),float(cfg.ring_m),1.36,0.0,float(cfg.spread_s),1.0,true)
	cue("snow_wind",a)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.105):
		set_trap(at,float(cfg.rune_m))
		cue("rune_carve",at)


func raise() -> void:
	mouth = spot_ahead()
	lasting = mouth.is_finite()
	if lasting:
		cue("orb_seat",mouth)


func wake(f: Fighter) -> void:
	if not valid_foe(f) or trap.is_empty():
		return
	var a: Vector3 = trap.at+UP*0.143
	var p := brushes(f,a,float(cfg.rune_m)+0.47) if f is Creature else leg(f)
	if not is_instance_valid(p) or not sees(a,p.global_position):
		return
	if contact(f,p,p.global_position,flat_aim(),1.0):
		note("launched",f.get_instance_id())
		spring_images(a)
	trap.clear()


func spring_images(_at: Vector3) -> void: pass
func plume(_dt: float) -> void: pass
func reveal(_a: Vector3,_b: Vector3,_r: float) -> void: pass


func work(dt: float) -> void:
	if not retired and coat>0.0 and is_instance_valid(source) and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		answer = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super(dt)


func step_wind(dt: float) -> void:
	plume(dt)
	if age<float(cfg.arm_s):
		return
	if mouth.is_finite():
		var base := mouth+UP*0.87
		wind(base,flat_aim(),float(cfg.rise_m),1.28,0.0,float(cfg.spread_s),1.0,true)
		spring_images(base)
		mouth = Vector3.INF
	if posts.is_empty() or age<next_wall:
		return
	next_wall = age+float(cfg.pulse_s)
	for foot: Vector3 in posts:
		var a := foot+UP*(float(cfg.wall_h)*0.5)
		for q: Array in near(a,float(cfg.post_m)):
			var f: Fighter = q[0]
			var p: VoxelPart = q[2]
			if not valid_foe(f) or struck.has(f.get_instance_id()):
				continue
			var d := flat_aim()
			if (p.global_position-a).dot(d)<0.0:
				d = -d
			if contact(f,p,p.global_position,d,1.0):
				note("crossed",foot)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="earth" and shut_wind(at,r,true):
		note("blocked",at)
	if school=="light":
		reveal(at,at,r)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	reveal(a,b,r)


func lit(a: Vector3,b: Vector3,p: Vector3,r: float) -> bool:
	var near_ := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(p,a,b)
	return near_.distance_to(p)<=r and sees(near_,p)


func coil(out: Array,a: Vector3,d: Vector3,width: float,tint: Color) -> void:
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = side
	var y := d.cross(x)
	var last := a
	for i in 13:
		var phase := TAU*i/9.1+(0.0 if quiet else age*9.5)
		var p := a+(x*cos(phase)+y*sin(phase))*width*(0.21+i*0.065)-d*float(i)*0.043
		if i>0:
			Ink.line(out,last,p,0.059,tint if i%3 else WHITE)
		last = p


func paint(out: Array) -> void:
	if retired:
		return
	if mouth.is_finite():
		coil(out,mouth+UP*0.81,UP,0.63,MINT)
	if not trap.is_empty():
		for i in 4:
			var d := side.rotated(UP,i*1.57)
			var a: Vector3 = trap.at+d*0.49+UP*0.067
			Ink.line(out,a,a+d.cross(UP)*0.18+UP*0.14,0.067,MINT)
	if spec.subject=="illusion" and not revealed:
		return
	for foot: Vector3 in posts:
		coil(out,foot+UP*(0.76+0.37*sin(age*3.64+foot.x)),UP,0.37,MINT)
	for q: Dictionary in fronts+([steady] if not steady.is_empty() else []):
		if q.ring:
			for i in 12:
				var d := side.rotated(UP,TAU*i/12.0)
				var a: Vector3 = q.from+d*q.head
				Ink.line(out,a,a-d*0.33+d.cross(UP)*0.64,0.063,MINT)
		else:
			var a: Vector3 = q.from+q.dir*q.tail
			var b: Vector3 = q.from+q.dir*q.head
			if a.distance_to(b)>0.021:
				if not steady.is_empty() and is_same(q,steady):
					for j in 10:
						Ink.line(out,a.lerp(b,j/10.0),a.lerp(b,(j+1)/10.0),0.089,WHITE,1.03)
				else:
					Ink.line(out,a,b,0.089,WHITE)
				coil(out,b,q.dir,0.32,MINT)
