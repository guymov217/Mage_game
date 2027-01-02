extends "res://scripts/duel/pairs/plate_arc.gd"
## Dead straight. A thread runs the way first, leg by leg, off iron and wet floor and polished stone (bank_lines.gd); a fifth of a second
## later the whole figure burns at once, and whoever stands in any leg of it takes the same. From a wet body it still goes on to the
## next one: same budget fraction on every actual conductor. Skipped bodies, open ground and broken links cannot relay a second hit.
const Bank := preload("res://scripts/duel/pairs/bank_lines.gd")
var levelled := true
var figures := []                      # {way, q, born, at, fired, node}
var joints := []                       # [a, b] of the fence's zigzag
var tips := []


func eligible(f: Fighter) -> bool:
	if not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return true


func others() -> Array:
	var bodies := super()
	if spec.form!="rune":
		return bodies
	# Elect the first hostile foot before recording or settling a step.
	return bodies.filter(func(f):return eligible(f))


func release_look() -> Dictionary:
	return {"chunks":[WHITE,GOLD],"sparks":[VIOLET,WHITE],"light":WHITE,"n":15}


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if not eligible(f):
		return false
	var first := not struck.has(f.get_instance_id())
	var unit := minf(1.0,Tuning.f("combo.payload_share")*Tuning.f("spell.arcane_payload_power"))
	var gain := unit if levelled else (minf(k,Tuning.f("combo.chain_link_share")) if linked else minf(k,Tuning.f("combo.payload_share")))
	if not super(f,p,a,d,gain,linked):
		return false
	if first:
		tips.append({"p":p,"born":age,"link":linked,"k":gain})
		note("jump" if linked else "first",gain)
		if linked:
			cue("brand_clang",a)
	return true


func _answer() -> void:
	super()
	# A coat can reach another actual grabber. Ordinary bystanders
	# cannot be charged just for standing close to the initial reply.
	if spec.form!="imbue" or due.is_empty() or not is_instance_valid(source):
		return
	var target := int(due[0].get("only",0))
	for actor: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if not actor is Grip or actor.done or actor.f!=source or not is_instance_valid(actor.pair):
			continue
		var f: Fighter = actor.pair.source
		if not eligible(f) or f.get_instance_id()==target:
			continue
		var at := source.torso.global_position
		var p := brushes(f,at,float(cfg.reach_m))
		if is_instance_valid(p) and sees(at,p.global_position) and quota>0:
			queue(at,p.global_position,Tuning.f("combo.payload_share"),f.get_instance_id())
			quota -= 1


func _collapse(at: Vector3,r: float) -> bool:
	for q: Dictionary in due:
		if near_line(q.a,q.b,at,r):
			return true
	for e: Dictionary in figures:
		for leg: Dictionary in e.way:
			if not e.fired and near_line(leg.a,leg.b,at,r):
				return true
	for point: Vector3 in posts:
		if near_line(point,point+UP*1.58,at,r):
			return true
	if not trap.is_empty() and near_line(trap.at,trap.at+UP*0.33,at,r):
		return true
	if not jet.is_empty() and near_line(jet.from,jet.to,at,r):
		return true
	return coat>0.0 and is_instance_valid(source) and near_line(ev.tip,source.torso.global_position,at,r)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	if school=="space" and not retired and levelled and _collapse(at,r):
		levelled = false
		note("broken_share",at)
		cue("hand_open",at)
	if school=="earth":
		for e: Dictionary in figures.duplicate():
			for leg: Dictionary in e.way:
				if not e.fired and near_line(leg.a,leg.b,at,r):
					figures.erase(e)
					if is_instance_valid(e.get("node")):
						e.node.queue_free()
					note("grounded",at)
					break
	super(school,at,r,power,from_)


## The legs are fixed now. What stands in them is asked when they burn.
func conduct_order(q: Dictionary) -> void:
	if figures.size() >= 12:
		return
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	if spec.form in ["bolt","beam","burst"]:
		var pool := []
		for site: Dictionary in Wire.conductors(self,a):
			if site.has("f") and eligible(site.f):
				pool.append(site)
		var target := Wire.nearest(self,pool,a,a.distance_to(b),a.direction_to(b))
		if not target.is_empty():
			b = target.at
			note("bent",b)
	var legs: int = {"burst":2,"nova":2,"wall":1,"rune":2,"imbue":2}.get(spec.form,int(cfg.legs))
	var far: float = {"nova":float(cfg.ray_m),"wall":a.distance_to(b)+0.3,"burst":float(cfg.fan_m)*2.0,"rune":float(cfg.fan_m),"imbue":float(cfg.fan_m)}.get(spec.form,float(cfg.way_m))
	if spec.form=="raise":
		far = maxf(a.distance_to(b)+0.4,float(cfg.raise_m)+1.0)
	var way := Bank.route(self,a,a.direction_to(b),legs,far)
	if way.is_empty():
		return
	var lead := float(cfg.lead_s) if spec.form!="beam" or figures.is_empty() else float(cfg.beat_lead_s)
	if spec.form=="rune":
		lead = float(cfg.beat_lead_s)*0.5                    # (the sign on the floor was his warning)
	figures.append({"way":way,"q":q,"born":age,"at":age+lead,"fired":false})
	note("figure",way.size())
	if way.size()>1:
		note("banked",way.size()-1)
	cue("snow_glint",a)


func _burn(e: Dictionary) -> void:
	e.fired = true
	if spec.form=="rune":                                       # (it comes up under a foot that is moving: at the shin where it is now)
		for f: Fighter in others():
			var limb := leg(f) if not f is Creature else brushes(f,e.q.a,float(cfg.rune_m)+0.64)
			if eligible(f) and is_instance_valid(limb) and flat_gap(f,e.q.a)<=float(cfg.rune_m)+0.4:
				var way := Bank.route(self,e.q.a,(e.q.a as Vector3).direction_to(limb.global_position),2,float(cfg.fan_m))
				if not way.is_empty():
					e.way = way
				break
	var k := float(e.q.k)
	var count := 0
	for leg: Dictionary in e.way:
		var a: Vector3 = leg.a
		var b: Vector3 = leg.b
		var dir := a.direction_to(b)
		var last := {}
		for i in 4:                                                  # (it goes through whom it burns)
			var hit := route({"a":a,"b":b+dir*0.02,"k":k,"only":e.q.get("only",0)},last)
			if hit.is_empty() or not is_instance_valid(hit.f):
				if not hit.is_empty() and hit.kind=="pool":
					fork(hit)
				break
			count += 1
			fork(hit,a)
			last = hit
			a = (hit.at as Vector3)+dir*0.05
			if a.distance_to(b)<0.1 or (a-(leg.a as Vector3)).dot(dir)>(leg.a as Vector3).distance_to(b):
				break
		if told.has("grounded") and arcs.size()>0 and (told.grounded is Vector3) and near_line(leg.a,leg.b,told.grounded,0.4):
			e.way = [{"a":leg.a,"b":told.grounded,"n":Vector3.ZERO,"turns":false}]
			break
		if leg.turns:
			cue("brand_clang",leg.b)
			splash(leg.b,leg.n,8,3.4,0.036,[WHITE,GOLD],2.2)
			if not levelled:
				k *= 0.5
	cue("fuse_spit",e.way[0].a)
	cue("prism_ray",e.way[0].b)
	note("burned_at",age)
	if count>0:
		note("in_figure",count)


func _sites() -> void:
	if not posts.is_empty() and age>=(float(cfg.rod_s) if spec.form=="raise" else float(cfg.fence_s)):
		posts.clear()
	super()


## The rod: any lightning that comes to it goes on, at its full strength, to the nearest foe of whoever set it up.
func spark(at: Vector3,r: float) -> void:
	if retired or spec.form!="raise" or posts.is_empty() or age<float(cfg.arm_s):
		return
	var top: Vector3 = posts[0]+UP*1.5
	if not near_line(posts[0],top,at,r+0.25) or told.has("caught"):
		return
	var best := {}
	var gap := float(cfg.way_m)
	for f: Fighter in others():
		if eligible(f) and top.distance_to(f.torso.global_position)<gap and sees(top,f.torso.global_position):
			gap = top.distance_to(f.torso.global_position)
			best = {"f":f}
	if not best.is_empty():
		note("caught",at)
		posted[best.f.get_instance_id()] = true
		queue(top,best.f.torso.global_position,1.0)


func nova() -> void:
	var a := feet_point()+UP*0.83
	var ways := []
	for q: Array in near(a,float(cfg.nova_m)):
		if eligible(q[0]) and ways.size()<6:
			ways.append(a.direction_to(q[2].global_position))
	for i in 6:
		var d := flat_aim().rotated(UP,TAU*i/6.0)
		if ways.size()<6 and ways.all(func(w: Vector3): return w.angle_to(d)>0.42):
			ways.append(d)
	for w: Vector3 in ways:
		queue(a,a+w*float(cfg.ray_m),0.87)


func burst() -> void:
	for i: int in [0,-1,1]:
		var dir := ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.spread_deg))*i)
		queue(ev.tip,ev.tip+dir*float(cfg.fan_m),0.83)


func work(dt: float) -> void:
	if held>float(cfg.hold_s):
		held = -1.0
	super(dt)
	if retired:
		return
	for e: Dictionary in figures.duplicate():
		if not e.fired and age>=float(e.at):
			_burn(e)
		if age>=float(e.at)+float(cfg.hang_s):
			figures.erase(e)
			if is_instance_valid(e.get("node")):
				e.node.queue_free()


func tick_images(_dt: float) -> void:
	tips = tips.filter(func(q):return age-float(q.born)<float(cfg.fork_s) and is_instance_valid(q.p))


func lingering() -> bool:
	return not tips.is_empty() or not figures.is_empty()


func end_images() -> void:
	tips.clear()
	for e: Dictionary in figures:
		if is_instance_valid(e.get("node")):
			e.node.queue_free()
	figures.clear()


## A straight bar of light, still for as long as it is there.
func _rod(out: Array,a: Vector3,b: Vector3,w: float,tint: Color,k: float) -> void:
	var n := clampi(ceili(a.distance_to(b)/(w*0.95)),1,150)
	for i in n+1:
		out.append(VoxelShape.cube(a.lerp(b,float(i)/n),w,tint,k,0.0))


func paint(out: Array) -> void:
	if retired:
		return
	for e: Dictionary in figures:
		if not e.has("node"):
			e["node"] = Bank.new()
			(e.node as Node3D).top_level = true
			add_child(e.node)
			(e.node as Node3D).global_transform = Transform3D.IDENTITY
		var lead := clampf((age-float(e.born))/maxf(0.01,float(e.at)-float(e.born)-0.04),0.0,1.0)
		var burn := 0.0
		if e.fired:
			var u := (age-float(e.at))/float(cfg.hang_s)
			burn = 1.0 if u<0.62 else maxf(0.0,1.0-(u-0.62)/0.38)
		e.node.draw(e.way,lead,burn,GOLD if levelled else VIOLET)
	for q: Dictionary in arcs:                                        # (the hop from one wet body to the next)
		if q.a.distance_to(q.b)>0.05 and figures.all(func(e): return not e.way.any(func(l): return near_line(l.a,l.b,q.b,0.2) and near_line(l.a,l.b,q.a,0.2))):
			_rod(out,q.a,q.b,0.05,WHITE,2.2)
	var live := 1.0-fposmod(age,0.5)
	for i in posts.size():
		var p: Vector3 = posts[i]
		var up := minf(1.0,age/float(cfg.arm_s))
		_rod(out,p,p+UP*1.6*up,0.06,Color("cfd6e4"),0.25)
		out.append(VoxelShape.cube(p+UP*1.66*up,0.15,GOLD,1.6))
		out.append(VoxelShape.cube(p+UP*0.05,0.24,Color("4b4f66"),0.05))
		if spec.form=="raise":
			for k in 4:
				var d := Vector3.RIGHT.rotated(UP,TAU*k/4.0+PI/4.0)
				_rod(out,p+UP*1.66*up,p+UP*1.66*up+d*(0.18+0.08*live),0.04,WHITE,1.8)
		elif i>0 and up>=1.0:                                         # the fence: straight zigzags from post to post
			var o: Vector3 = posts[i-1]
			for k in 4:
				var a := o.lerp(p,k*0.25)+UP*(0.25 if k%2==0 else 1.45)
				var b := o.lerp(p,(k+1)*0.25)+UP*(1.45 if k%2==0 else 0.25)
				_rod(out,a,b,0.034,WHITE if (k+i)%2 else GOLD,1.5+0.5*live)
	if not trap.is_empty():
		var a: Vector3 = trap.at+UP*0.04
		for k in 4:
			var d := flat_aim().rotated(UP,TAU*k/4.0)
			_rod(out,a+d*0.12,a+d*float(cfg.rune_m)*0.62,0.035,WHITE,1.5)
			_rod(out,a+d*float(cfg.rune_m)*0.62,a+d.rotated(UP,TAU/4.0)*float(cfg.rune_m)*0.62,0.026,GOLD,1.2)
	if coat>0.0 and is_instance_valid(source):
		var mid := source.torso.global_position
		var side := flat_aim().cross(UP)
		for k: float in [-1.0,1.0]:
			_rod(out,mid+side*k*0.36+UP*0.33,mid+side*k*0.12-UP*0.43,0.026,WHITE,1.5)
			_rod(out,mid+side*k*0.12-UP*0.43,mid+side*k*0.4-UP*0.75,0.026,GOLD,1.3)
	for q: Dictionary in tips:                                         # four points where it goes into him
		if not is_instance_valid(q.p) or q.p.missing or q.p.severed:
			continue
		var at: Vector3 = q.p.global_position
		var fade := 1.0-(age-float(q.born))/float(cfg.fork_s)
		var side := flat_aim().cross(UP)
		for d: Vector3 in [side,-side,UP,-UP]:
			_rod(out,at+d*0.16,at+d*(0.2+0.42*fade),0.05,WHITE,2.2*fade)


func glows() -> Array:
	var out := []
	for e: Dictionary in figures:
		if e.fired and age-float(e.at)<float(cfg.hang_s):
			for leg: Dictionary in e.way:
				if out.size()<3:
					out.append({"at":(leg.b as Vector3)+(leg.n as Vector3)*0.2,"c":WHITE,"e":2.0,"r":3.4})
	return out
