extends "res://scripts/duel/pairs/pair_forms.gd"
## Only a swept segment may charge a part. The decorative arcs are separate
## geometry and never run the collision or conductor search.
const Wire := preload("res://scripts/duel/pairs/arc_path.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffdc53")
const WHITE := Color("fff9d3")
const VIOLET := Color("a580fe")
const SKY := Color("70c9ff")
var arcs := []
var posts := []
var reply := {}
var jet := {}
var next_jet := 0.0
var next_post := 0.0
var due := []
var quota := 0
var quiet := false
var exposed := false
var posted := {}


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	quota = Tuning.i("lightning.chain_links")
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,VIOLET,GOLD],"sparks":[WHITE,GOLD],"light":VIOLET,"n":11}


func eligible(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or f==source or not is_instance_valid(f.torso) or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	var id := f.get_instance_id()
	var first := not struck.has(id)
	if not first and (linked or spec.form!="beam"):
		return false
	if d.is_zero_approx():
		d = flat_aim()
	if warded(f,d,a,"lightning"):
		return false
	var j := budget*float(cfg.hit_k)*k*(1.0 if first else 0.116)
	if first and spec.subject=="illusion" and not linked:
		j = maxf(j,Tuning.f("combo.min_body_impact"))
	var h := blow(f,p,a,d,j,"lightning","burn")
	if h==null:
		return false
	h.charge_e = float(cfg.charge)*k*(1.0 if first else 0.19)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"current_link",linked)
	eats(h,float(cfg.pit_m)*sqrt(k)*(1.0 if first else 0.42))
	if not first:
		note("sustain",id)
		return true
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var look := {"kind":"plaster","colors":[WHITE,GOLD,VIOLET],"emit":0.67,"size":0.061,"fill":0.124,
		"climb_s":0.082,"burn_s":0.176,"linger_s":0.34}
	var push := float(cfg.kick_mps)*sqrt(k)*clampf(sqrt(spec.power),0.38,1.08)
	pay_off(f,way,push/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"lightning")
	if linked:
		note("linked",id)
	elif not told.has("entry"):
		note("entry",p)
		note("pressure",id)
	if not told.has("pressure"):
		note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	after_burn(f,p,linked)
	cue("fuse_spit",a)
	return true


func after_burn(_f: Fighter,_p: VoxelPart,_linked: bool) -> void: pass
func remember(_a: Vector3,_b: Vector3) -> void: pass
func reveal(_a: Vector3,_b: Vector3,_r: float) -> void: pass
func tick_images(_dt: float) -> void: pass
func lingering() -> bool: return false
func end_images() -> void: pass


func route(q: Dictionary,previous := {},target := {},exact := false) -> Dictionary:
	var a: Vector3 = q.a
	var hit := Wire.segment(self,a,q.b,previous,target,exact)
	var point: Vector3 = hit.at
	if arcs.size()<24:
		arcs.append({"a":a,"b":point,"born":age})
	if hit.kind in ["grounded","ward","wall","miss","ground"]:
		if hit.kind=="grounded":
			note("grounded",point)
		return {}
	remember(a,point)
	if is_instance_valid(hit.f):
		if int(q.get("only",0))!=0 and hit.f.get_instance_id()!=int(q.only):
			return {}
		var weight := float(q.k)
		if q.get("linked",false) and target.has("gilt") and is_instance_valid(target.gilt):
			weight *= target.gilt.gilt_gain(self,hit,target)
		if not zap(hit.f,hit.part,point,a.direction_to(point),weight,q.get("linked",false)):
			return {}
	elif hit.kind in ["pool","metal"]:
		note("relay",point)
		if q.get("linked",false) and target.has("gilt") and is_instance_valid(target.gilt):
			target.gilt.gilt_gain(self,hit,target)
		cue("fuse_spit",point)
	return hit


func fork(hit: Dictionary,skip := Vector3.INF) -> void:
	if hit.is_empty() or quota<=0 or spec.form=="imbue":
		return
	var pool := Wire.conductors(self,hit.at)
	var current := hit
	var visited := [skip,hit.at]
	while quota>0:
		var available := []
		for point: Dictionary in pool:
			if point.has("f") and (not eligible(point.f) or struck.has(point.f.get_instance_id())):
				continue
			if point.get("prop")!=null and point.prop==current.get("prop"):
				continue
			var repeat := false
			for p: Vector3 in visited:
				if p.is_finite() and p.distance_to(point.at)<0.113:
					repeat = true
			if not repeat:
				available.append(point)
		var target := Wire.nearest(self,available,current.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,current)
		if target.is_empty():
			return
		pool.erase(target)
		visited.append(target.at)
		quota -= 1
		var link := {"a":current.at,"b":target.at,"k":Tuning.f("combo.chain_link_share"),"linked":true}
		current = route(link,current,target,true)
		if current.is_empty():
			return
		note("links",Tuning.i("lightning.chain_links")-quota)


func queue(a: Vector3,b: Vector3,k: float,only := 0) -> void:
	if a.is_finite() and b.is_finite() and not a.is_equal_approx(b):
		due.append({"a":a,"b":b,"k":k,"only":only,"at":age,"born":age})


func conduct_order(q: Dictionary) -> void:
	fork(route(q))


func bolt() -> void:
	queue(ev.tip,ev.tip+ev.aim_dir*float(cfg.arc_m),1.0)


func burst() -> void:
	for i: int in [0,-1,1]:
		var dir := ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.spread_deg))*i)
		queue(ev.tip,ev.tip+dir*float(cfg.fan_m),0.83)


func beam() -> void:
	super()
	cue("charge_hum_rise",ev.tip)


func wall() -> void:
	posts = row(5,float(cfg.wall_m))
	next_post = age+float(cfg.arm_s)
	if not posts.is_empty():
		cue("orb_seat",posts[0])


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		posts.append(at)
		next_post = age+float(cfg.arm_s)
		cue("orb_seat",at)


func nova() -> void:
	var a := feet_point()+UP*0.83
	for q: Array in near(a,float(cfg.nova_m)):
		if eligible(q[0]):
			queue(a,q[2].global_position,0.87)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.09):
		set_trap(at,float(cfg.rune_m))
		cue("rune_carve",at)


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat<=0.0 or retired or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if not eligible(f) or not coat_from(f,reply):
			continue
		var part := brushes(f,a,float(cfg.reach_m))
		if is_instance_valid(part) and sees(a,part.global_position):
			queue(a,part.global_position,0.89,f.get_instance_id())
		break
	reply.clear()


func _sites() -> void:
	if age>=spec.duration_s:
		posts.clear()
	if age<next_post or posts.is_empty():
		return
	next_post = age+float(cfg.pulse_s)
	for point: Vector3 in posts:
		var a := point+UP*1.04
		for q: Array in near(a,float(cfg.raise_m if spec.form=="raise" else cfg.wall_touch_m)):
			var f: Fighter = q[0]
			if not eligible(f) or posted.has(f.get_instance_id()):
				continue
			posted[f.get_instance_id()] = true
			queue(a,q[2].global_position,0.78)
			note("post",point)
			return


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_answer()
	_sites()
	if not trap.is_empty():
		var f := sprung(true)
		if f!=null and eligible(f):
			var a: Vector3 = trap.at+UP*0.126
			var limb := brushes(f,a,float(cfg.rune_m)+0.64) if f is Creature else leg(f)
			if is_instance_valid(limb) and sees(a,limb.global_position):
				queue(a,limb.global_position,0.86)
				trap.clear()
	if held>=0.0:
		jet = stream(dt)
		if not jet.is_empty() and age>=next_jet:
			next_jet = age+float(cfg.beam_s)
			queue(jet.from,jet.to+jet.dir*0.085,0.86)
	for q: Dictionary in due.duplicate():
		if age>=float(q.at):
			due.erase(q)
			conduct_order(q)
	arcs = arcs.filter(func(q):return age-float(q.born)<float(cfg.arc_s))
	tick_images(dt)


func near_line(a: Vector3,b: Vector3,p: Vector3,r: float) -> bool:
	var point := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(p,a,b)
	return p.distance_to(point)<=r and sees(point,p)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="light":
		reveal(at,at,r)
	if school!="earth":
		return
	for q: Dictionary in due.duplicate():
		if near_line(q.a,q.b,at,r):
			due.erase(q)
			note("grounded",at)
	for foot: Vector3 in posts.duplicate():
		if near_line(foot,foot+UP*1.67,at,r):
			posts.erase(foot)
			note("grounded",at)
	if not trap.is_empty() and at.distance_to(trap.at)<r:
		trap.clear()
		note("grounded",at)
	if not jet.is_empty() and near_line(jet.from,jet.to,at,r):
		held = -1.0
		jet.clear()
		note("grounded",at)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	reveal(a,b,r)


func busy() -> bool:
	return not retired and (not due.is_empty() or not posts.is_empty() or not arcs.is_empty() or not reply.is_empty() or lingering())


func retire() -> void:
	if retired:
		return
	held = -1.0
	coat = 0.0
	due.clear()
	trap.clear()
	reply.clear()
	arcs.clear()
	posts.clear()
	end_images()
	super()


func flash(out: Array,a: Vector3,b: Vector3,tint: Color,k: float,key: int) -> void:
	var gap := a.distance_to(b)
	if gap<0.03:
		return
	var n := clampi(ceili(gap/0.325),4,24)
	var start := a
	var side := a.direction_to(b).cross(UP).normalized()
	var tick := key+(0 if quiet else floori(age*17.0))
	for j: int in n:
		var x := (j+1.0)/n
		var at := a.lerp(b,x)+(side*(rnd(j,tick)-0.5)+UP*(rnd(tick,j)-0.5))*minf(gap*0.28,0.33)*sin(PI*x)
		Ink.line(out,start,at,0.056*k,tint,1.01)
		if j%4==2:
			Ink.line(out,at,at+side*0.196+UP*0.157,0.038*k,VIOLET)
		start = at


func paint(out: Array) -> void:
	if retired:
		return
	if held>=0.0 and not jet.is_empty():
		# The pale leader stays on the held wand. Charged arcs still
		# follow their own conductive routes and timing.
		for i in 8:
			var a: Vector3 = jet.from.lerp(jet.to,i/8.0)
			var b: Vector3 = jet.from.lerp(jet.to,(i+1)/8.0)
			Ink.line(out,a,b,0.079,SKY if spec.subject=="illusion" else WHITE,1.07)
	for q: Dictionary in arcs:
		flash(out,q.a,q.b,GOLD,1.21,5)
	for p: Vector3 in posts:
		flash(out,p+UP*0.104,p+UP*1.52,GOLD,1.17,9)
	if not trap.is_empty():
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0)
			flash(out,trap.at+UP*0.091,trap.at+d*0.56+UP*0.089,GOLD,0.9,j)
	if coat>0.0 and is_instance_valid(source):
		for sign_: float in [-1.0,1.0]:
			var a := source.torso.global_position+flat_aim().cross(UP)*sign_*0.36
			flash(out,a+UP*0.33,a-UP*0.43,VIOLET,1.11,7)
