extends "res://scripts/duel/pairs/root_gate.gd"
## The thorn hits low. The splint picks the knee or wand elbow nearest
## the actual aim point. Its friend-side plate stays on a real wound.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const KNOT := &"ord_bark_joint"
const PLATE := &"ord_bark_patch"
const CREAM := Color("fff1b6")
const JADE := Color("77eb9a")
var stand: Garden
var splints := {}
var patched := {}
var served := {}
var thorn_receipts := {}
var next_tree := 0.0
var aim_spot := Vector3.INF
var mist := []


func start() -> void:
	stand = Garden.new(self)
	aim_spot = ev.lock_point
	court.hits.landed.connect(_knock)
	super()


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[CREAM,JADE],"light":JADE,"n":15}


func _attached(p: VoxelPart,f: Fighter) -> bool:
	return is_instance_valid(p) and is_instance_valid(f) and f.alive and p.fighter==f and not p.severed and not p.missing


func _position_of(p: VoxelPart) -> Vector3:
	return p.to_global(p.ca) if is_instance_valid(p.parent_part) else p.global_position


func _fore(f: Fighter) -> VoxelPart:
	if f is Creature:
		return null
	for side: String in ["R","L"]:
		if is_instance_valid(f.weapons.get(side)) and f.arm.has(side):
			var fore: VoxelPart = f.arm[side].fore
			if _attached(fore,f):
				return fore
	return null


func _stiffen(f: Fighter,shin: VoxelPart) -> void:
	if controlled.has(f.get_instance_id()) or f.has_meta(KNOT) or not valid(f) or not _attached(shin,f):
		return
	if Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state in ["down","rising"] or (f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0)):
		return
	var aim := aim_spot if spec.form in ["bolt","beam","burst"] else shin.global_position
	if spec.form=="bolt":
		var distance := (f.torso.global_position-ev.tip).dot(ev.aim_dir)
		aim = ev.tip+ev.aim_dir*maxf(0.0,distance)
	if not aim.is_finite() or flat_gap(f,aim)>float(cfg.aim_m):
		aim = shin.global_position
	var joint := shin
	var elbow := _fore(f)
	if not f is Creature:
		for p: VoxelPart in RuneTrap.shins_of(f):
			if _attached(p,f) and _position_of(p).distance_to(aim)<_position_of(joint).distance_to(aim):
				joint = p
		if elbow!=null and _position_of(elbow).distance_to(aim)<_position_of(joint).distance_to(aim):
			joint = elbow
	var span := minf(Tuning.f("combo.nature_life.stiff_s"),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.09 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	controlled[id] = true
	f.set_meta(KNOT,self)
	splints[id] = {"p":joint,"f":f,"arm":joint==elbow,"end":age+span,"born":age}
	note("elbow" if joint==elbow else "knee",joint)
	cue("root_creep",_position_of(joint))


func _active(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and _attached(q.p,q.f) and q.f.has_meta(KNOT) and q.f.get_meta(KNOT)==self and Garden.opponent(self,q.f)


func stride_rate(f: Fighter) -> float:
	var q: Dictionary = splints.get(f.get_instance_id(),{})
	if q.is_empty() or q.arm or not _active(q):
		return 1.0
	# One leg remains completely free.
	return lerpf(1.0,Tuning.f("combo.nature_life.stiff_mult"),0.71)


func quill_rate(f: Fighter,hand: int) -> float:
	var q: Dictionary = splints.get(f.get_instance_id(),{})
	if q.is_empty() or not q.arm or not _active(q):
		return 1.0
	var side: String = CastBody.side_of(hand)
	if not f.arm.has(side) or f.arm[side].fore!=q.p or not is_instance_valid(f.weapons.get(side)):
		return 1.0
	return Tuning.f("combo.nature_life.stiff_mult")


func _free_joint(id: int,why: String) -> void:
	var q: Dictionary = splints[id]
	splints.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(KNOT) and q.f.get_meta(KNOT)==self:
		q.f.remove_meta(KNOT)
	note(why,id)


func _knock(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if result.is_empty() or result.get("blocked",false) or result.get("deflected",false) or result.get("clot",false) or result.get("cocoon",false):
		return
	if retired or not is_instance_valid(f) or thorn_receipts.has(h.get_instance_id()) or h.kind!="blunt" or h.momentum()<float(cfg.knock_j):
		return
	var id := f.get_instance_id()
	if not splints.has(id) or splints[id].p!=p:
		return
	_free_joint(id,"cracked")
	if is_instance_valid(p):
		cue("root_snap",p.global_position)
		splash(p.global_position,UP,8,1.72,0.052,Leaf.BARK)


func _guard(f: Fighter,count := 1) -> void:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return
	if not Suture.friendly(self,f) or served.has(f.get_instance_id()):
		return
	var cuts := Suture.wounds(f)
	if cuts.is_empty():
		return
	served[f.get_instance_id()] = true
	for i: int in mini(count,cuts.size()):
		var p: VoxelPart = cuts[i]
		if p.has_meta(PLATE):
			continue
		var wound: Dictionary = p.get_meta(&"wind_cut",{})
		var at: Vector3 = wound.get("lp",Vector3.BACK*p.half_ext.z)
		var side: Vector3 = wound.get("normal",Vector3.BACK)
		if not Suture.close(p):
			continue
		p.set_meta(PLATE,self)
		patched[p.get_instance_id()] = {"f":f,"p":p,"born":age,"end":age+float(cfg.patch_s),"lp":at,"side":side}
		note("sealed",p)
		cue("root_creep",p.to_global(at))


func _live_patch(q: Dictionary) -> bool:
	return not retired and age<float(q.end) and _attached(q.p,q.f) and q.p.has_meta(PLATE) and q.p.get_meta(PLATE)==self and Suture.friendly(self,q.f)


func _peel(id: int,why: String) -> void:
	var q: Dictionary = patched[id]
	patched.erase(id)
	if is_instance_valid(q.p) and q.p.has_meta(PLATE) and q.p.get_meta(PLATE)==self:
		q.p.remove_meta(PLATE)
	note(why,id)


func catches_edge(p: VoxelPart,lp: Vector3,J: float) -> bool:
	var q: Dictionary = patched.get(p.get_instance_id(),{})
	if q.is_empty() or J<=0.0 or not _live_patch(q) or lp.distance_to(q.lp)>float(cfg.patch_m):
		return false
	var held_edge := J<=Tuning.f("combo.nature_life.bark_hp")
	_peel(p.get_instance_id(),"turned" if held_edge else "pierced")
	cue("root_snap",p.to_global(lp))
	return held_edge


func imbue() -> void:
	super()
	_guard(source,int(cfg.patch_limit))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.42):
		posts.append(at)
		next_post = age+float(cfg.arm_s)
		cue("root_creep",at)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	if spec.form=="beam" and not jet.is_empty():
		aim_spot = jet.to
	super(f,p,from,k)


func _sites() -> void:
	if not trap.is_empty():
		super()
	if age>=spec.duration_s:
		posts.clear()
	if age<next_post or posts.is_empty():
		return
	next_post = age+float(cfg.read_s)
	for foot: Vector3 in posts:
		var s := stand.plant(foot,float(cfg.height_m)*(1.33 if spec.form=="raise" else 1.0))
		if s.is_empty():
			# A body occupying a post can be hit before it grows.
			_sap(foot,{})
		else:
			note("post",foot)
	posts.clear()


func _sap(a: Vector3,s: Dictionary) -> void:
	var radius := float(cfg.post_m if spec.form=="wall" else cfg.tower_m)
	var eye := a+UP*0.65
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or flat_gap(f,a)>radius:
			continue
		var at := f.torso.global_position
		if not (sees(eye,at) if s.is_empty() else stand.visible(s,eye,at)):
			continue
		if Suture.friendly(self,f):
			_guard(f)
			continue
		var p := _shin(f,a)
		if is_instance_valid(p) and not struck.has(f.get_instance_id()) and not warded(f,flat_aim(),p.global_position,"nature"):
			_thrust(f,p,flat_aim(),0.83)


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if not valid(f) or struck.has(f.get_instance_id()) or not _attached(p,f):
		return
	var way := (d+UP*0.49).normalized()
	var h := blow(f,p,p.global_position,way,budget*0.32*k,"nature","blunt")
	if h==null:
		return
	thorn_receipts[h.get_instance_id()] = true
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*k)
	note("thorn",p)
	var dust := Hand.print_of()
	dust.colors = [Leaf.BARK[3],JADE,CREAM]
	pay_off(f,way,float(cfg.lift_mps)*k/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	_stiffen(f,p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _run(q: Dictionary,dt: float) -> void:
	q.run += dt*float(cfg.race_mps)
	while float(q.run)>=float(cfg.step_m):
		q.run -= float(cfg.step_m)
		var a: Vector3 = q.road[-1]
		var delta: Vector3 = (q.aim-a).slide(UP)
		if delta.length()<0.04:
			_lift(q)
			return
		var b := _ground_step(a,a+delta.limit_length(float(cfg.step_m)))
		if not b.is_finite():
			races.erase(q)
			note("blocked",a)
			return
		q.road.append(b)
		if not q.full and _at_tip(q,b,float(cfg.beam_gap_m),true) and spec.form!="beam":
			races.erase(q)
			return


func _at_tip(q: Dictionary,a: Vector3,r: float,first: bool) -> bool:
	var met := false
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or flat_gap(f,a)>r:
			continue
		var id := f.get_instance_id()
		if int(q.restrict)!=0 and id!=int(q.restrict):
			continue
		if f==source and (first or spec.form not in ["nova","burst"]):
			continue
		var visible := sees(a+UP*0.12,f.torso.global_position)
		if Suture.friendly(self,f):
			if not visible or f.in_air():
				continue
			_guard(f)
		else:
			var p := _shin(f,a)
			if not is_instance_valid(p) or struck.has(id) or not sees(a+UP*0.12,p.global_position):
				continue
			if not warded(f,q.d,p.global_position,"nature"):
				_thrust(f,p,q.d,q.k)
		met = true
		if first and spec.form!="beam":
			return true
	return met


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var a: Vector3 = q.road[-1]
	var one := spec.form in ["bolt","rune","imbue"]
	_at_tip(q,a,float(cfg.burst_m if q.full else cfg.tip_m),one)
	mist.append({"at":a,"born":age})
	cue("root_snap",a)


func _turn_joint(q: Dictionary,dt: float) -> void:
	# Resist only this hinge's relative spin. Never set position,
	# freeze any part, change the body's gravity or erase its drift.
	var p: VoxelPart = q.p
	var parent := p.parent_part
	if p.freeze or not _attached(parent,q.f):
		return
	var relative := p.angular_velocity-parent.angular_velocity
	var step := 1.0-pow(Tuning.f("combo.nature_life.stiff_mult"),dt*32.0)
	p.angular_velocity -= relative.limit_length(12.0)*step


func advance(dt: float) -> void:
	stand.step(dt)
	if age>=next_tree:
		next_tree = age+float(cfg.read_s)
		for s: Dictionary in stand.trees:
			if s.rise>0.24:
				_sap(s.at,s)
	if spec.form=="beam" and held>=0.0 and not jet.is_empty() and age>=next_ray and not jet.hit.get("ward",false):
		aim_spot = jet.to
		next_ray = age+float(cfg.pulse_s)
		_race(feet_point(),jet.to,0.77,false)
	super(dt)
	for id: int in splints.keys():
		var q: Dictionary = splints[id]
		if _active(q):
			_turn_joint(q,dt)
		else:
			_free_joint(id,"loose")
	for id: int in patched.keys():
		if not _live_patch(patched[id]):
			_peel(id,"shed_patch")
	mist = mist.filter(func(q):return age-float(q.born)<0.39)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if retired:
		return
	stand.sever(a,b,r,why)
	for q: Dictionary in races.duplicate():
		for j in range(1,q.road.size()):
			var closest := Geometry3D.get_closest_points_between_segments(a,b,q.road[j-1]+UP*0.057,q.road[j]+UP*0.057)
			if closest[0].distance_to(closest[1])<=r+0.078 and sees(closest[0],closest[1]):
				races.erase(q)
				note(why,closest[1])
				break


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	super(at,r)
	for id: int in splints.keys():
		var q: Dictionary = splints[id]
		if not _active(q):
			continue
		var point := _position_of(q.p)
		if point.distance_to(at)<=r+float(cfg.patch_m) and sees(at,point):
			_free_joint(id,"burnt")
			splash(point,UP,7,1.55,0.049,Leaf.BARK)
	for id: int in patched.keys():
		var q: Dictionary = patched[id]
		if not _live_patch(q):
			continue
		var point: Vector3 = q.p.to_global(q.lp)
		if point.distance_to(at)<=r+float(cfg.patch_m) and sees(at,point):
			_peel(id,"burnt")
			splash(point,UP,7,1.55,0.049,Leaf.BARK)


func moving() -> bool:
	return super() or not splints.is_empty() or not patched.is_empty() or not stand.trees.is_empty() or not mist.is_empty()


func release_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_knock):
		court.hits.landed.disconnect(_knock)
	for id: int in splints.keys():
		_free_joint(id,"loose")
	for id: int in patched.keys():
		_peel(id,"shed_patch")
	if stand!=null:
		if is_inside_tree() and is_instance_valid(home) and home.live():
			stand.clear()
		else:
			stand.dispose()
	mist.clear()
	super()


func _leaves(out: Array,a: Vector3,h: float,t: float) -> void:
	for j in 5:
		var d := flat_aim().rotated(UP,TAU*j/5.0)
		var tip := a+d*(0.32+0.06*sin(3.9*t+j))+UP*h
		Ink.line(out,a,tip,0.072,Leaf.BARK[j%4])
		Ink.line(out,tip,tip-d*0.042+UP*0.18,0.11,JADE,0.91)
		out.append(VoxelShape.cube(tip+UP*0.19,0.065,CREAM,1.22))


func paint(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,JADE if segment%4==1 else CREAM,1.09)
	if retired:
		return
	var t := 0.0 if quiet else age
	for foot: Vector3 in posts:
		_leaves(out,foot,0.24,t)
	if not trap.is_empty():
		_leaves(out,trap.at,0.12,t)
	for s: Dictionary in stand.trees:
		var a: Vector3 = s.at
		var u := float(s.tall)*float(s.rise)
		var top := a+UP*u
		Ink.line(out,a,top,float(s.width),Leaf.BARK[1])
		for j in 4:
			var d := flat_aim().rotated(UP,j*1.63)
			var joint := a.lerp(top,0.24+0.16*j)
			Ink.line(out,joint,joint+d*0.23+UP*0.29,0.085,Leaf.BARK[2])
			Ink.line(out,joint+d*0.23+UP*0.29,joint+d*0.35+UP*0.39,0.108,JADE,0.73)
		_leaves(out,top,0.23,t)
	if not jet.is_empty():
		var a: Vector3 = jet.from
		for i in 28:
			var p := a.lerp(jet.to,fposmod(i/28.0+t*1.42,1.0))
			out.append(VoxelShape.cube(p,0.081,JADE if i%3 else CREAM,0.99))
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			var tip: Vector3 = q.road[i]+UP*0.05
			Ink.line(out,q.road[i-1]+UP*0.05,tip,0.086,Leaf.LEAVES[i%4],0.49)
			if i%3==0:
				var d: Vector3 = q.d.cross(UP)*(0.091 if i%2 else -0.091)
				Ink.line(out,tip,tip+UP*0.094+d,0.088,Leaf.BARK[i%4])
				out.append(VoxelShape.cube(tip+UP*0.12+d,0.061,CREAM,0.91))
	for q: Dictionary in mist:
		_leaves(out,q.at,sin(PI*clampf((age-float(q.born))/0.39,0.0,1.0))*0.76,t)
	for q: Dictionary in splints.values():
		if not is_instance_valid(q.p):
			continue
		var a := _position_of(q.p)
		var up: Vector3 = q.p.global_basis.y.normalized()
		var side: Vector3 = q.p.global_basis.x.normalized()
		var tall := 0.27 if spec.form!="beam" else 0.43
		var u := clampf((age-float(q.born))*5.71,0.12,1.0)
		for j in 7:
			var d := side.rotated(up,TAU*j/7.0)
			var b := a+d*(0.153 if not q.arm else 0.119)
			Ink.line(out,b-up*tall*u,b+up*tall*u,0.105,Leaf.BARK[j%4])
			Ink.line(out,b+d*0.043,b+d*0.043+up*tall*u,0.032,CREAM,0.68)
			if j%2==0:
				Ink.line(out,b,b+d*0.17+up*0.17,0.078,JADE,0.96)
	for q: Dictionary in patched.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.lp)
		var normal: Vector3 = (q.p.global_basis*q.side).normalized()
		if normal.is_zero_approx():
			normal = UP
		var axis := normal.cross(Vector3.RIGHT if absf(normal.y)>0.86 else UP).normalized()
		var up := normal.cross(axis)
		for i in range(-2,3):
			var b := a+up*i*0.064+normal*(0.059-0.01*absi(i))
			var d := axis*float(cfg.leaf_m)*(1.0-0.12*absi(i))
			Ink.line(out,b-d,b+d,0.087,Leaf.BARK[absi(i)%4])
			Ink.line(out,b-d+normal*0.041,b+d+normal*0.041,0.027,JADE,0.96)
		for d: Vector3 in [axis,up]:
			Ink.line(out,a+normal*0.094-d*0.079,a+normal*0.094+d*0.079,0.036,CREAM,1.15)
