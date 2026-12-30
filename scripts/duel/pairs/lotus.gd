extends "res://scripts/duel/pairs/root_gate.gd"
## Reading the petals tells the victim which way the flower will
## bump them. Turning away before the bloom opens cancels the warning.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const PINK := Color("ff609f")
const WHITE := Color("fff6d2")
const RUBY := Color("bd376a")
var stand: Garden
var watching := {}
var hat := {}
var lane_side := Vector3.ZERO
var signed_mark := Vector3.ZERO


func start() -> void:
	stand = Garden.new(self)
	var aim := Garden.direction(self,source).slide(UP)
	lane_side = (flat_aim() if aim.is_zero_approx() else aim).cross(UP).normalized()
	signed_mark = ev.lock_point if ev.lock_point.is_finite() else ev.tip
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[WHITE,PINK],"light":PINK,"n":15}


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _toward(centre: Vector3) -> Vector3:
	return -lane_side if (signed_mark-centre).dot(lane_side)<-float(cfg.tilt_m) else lane_side


func _flower(a: Vector3,h: float,way: Vector3) -> void:
	if stand.planted>=int(cfg.max_blooms) or not a.is_finite():
		return
	var s := stand.plant(a,h)
	if s.is_empty():
		return
	s.until = age+Tuning.f("combo.lotus.s")
	s["side"] = way
	note("flower",s.at)
	note("petal",way)
	cue("snow_glint",a+UP*h)


func _place(f: Fighter) -> void:
	var eye := Garden.Sight.point(f)
	if not eye.is_finite():
		return
	var d := (source.torso.global_position-eye).slide(UP).normalized()
	if d.is_zero_approx():
		d = -flat_aim()
	var side := _toward(f.torso.global_position)
	var p := eye+d*minf(float(cfg.front_m),flat_gap(f,source.torso.global_position)*0.57)
	var foot := ground(p,4.1)
	if not foot.is_finite() or not sees(eye,p) or not sees(foot+UP*0.12,p):
		return
	var h := clampf(p.y-foot.y,0.49,2.72)
	if spec.form=="raise":
		h += 0.23
	_flower(foot,h,side)
	if spec.form=="burst":
		for off: int in [-1,1]:
			var other := ground(foot+lane_side*off*1.09+UP*0.15)
			if other.is_finite() and sees(foot+UP*0.12,other+UP*0.12):
				_flower(other,h,side)


func imbue() -> void:
	super()
	if stand.reserve():
		hat = {"side":lane_side,"n":-1,"rise":1.0,"body":null,"until":age+Tuning.f("combo.lotus.s")}


func wall() -> void:
	super()
	# Leave the root's floor exit clear of its own solid stem. Check the
	# short planting step against real ground and the same obstacles.
	var inset := flat_aim() * float(cfg.width_m) * 2.0
	for p: Vector3 in posts:
		var bed := _ground_step(p,p-inset)
		if bed.is_finite() and sees(ev.tip,p+UP*0.53) and sees(ev.tip,bed+UP*0.53):
			_flower(bed,float(cfg.eye_m),lane_side)


func raise() -> void:
	_race(feet_point(),ev.lock_point,0.81,true)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	if spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
		return
	super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or flat_gap(f,at)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,at)
		if p!=null and sees(at+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)
	if spec.form=="beam":
		for i in range(7,q.road.size()-11,12):
			_flower(q.road[i],float(cfg.eye_m),_toward(at))
	elif spec.form in ["nova","raise"] and stand.planted<int(cfg.max_blooms):
		_flower(at,float(cfg.eye_m)+(0.31 if spec.form=="raise" else 0.0),_toward(at))


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var dust := Hand.print_of()
	dust.colors = [Leaf.BARK[0],WHITE,PINK]
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	else:
		_place(f)


func _centre(s: Dictionary) -> Vector3:
	if s.n==-1:
		return Garden.Sight.point(source)+UP*0.31
	return s.at+UP*float(s.tall)*float(s.rise)


func _seen(f: Fighter,s: Dictionary) -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_clear_mind"):
		return false
	var eye := Garden.Sight.point(f)
	var a := _centre(s)
	if not eye.is_finite() or not a.is_finite() or float(s.rise)<0.89:
		return false
	var delta := a-eye
	var d := Garden.direction(self,f)
	var distance := delta.dot(d)
	if distance<0.29 or distance>float(cfg.beam_m):
		return false
	if (delta-d*distance).length()>float(cfg.bloom_m):
		return false
	return stand.visible(s,eye,a)


func _push(f: Fighter,s: Dictionary) -> void:
	var id := f.get_instance_id()
	if controlled.has(id) or Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or f.holding!=null:
		return
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	var d: Vector3 = s.side
	var dv := minf(float(cfg.side_mps),float(home.room.limits().dv_mps))*clampf(float(home.room.yields(f)),0.0,1.0)
	var span := Tuning.f("psychic.confusion_s")*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	controlled[id] = true
	if dv<=0.01 or span<0.07 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(d*p.mass*dv)
	if f is Creature:
		var body := (f as Creature).reactor()
		body.reel_t = maxf(body.reel_t,0.11*span)
	splash(_centre(s),d,13,2.53,0.078,[PINK,WHITE,Leaf.LEAVES[3]],0.69)
	note("sidestep",id)
	note("side",d)
	cue("root_snap",_centre(s))


func _read(dt: float) -> void:
	var seen := {}
	var blooms: Array = stand.trees.duplicate()
	if not hat.is_empty():
		blooms.append(hat)
	for f: Fighter in others():
		if not valid(f) or controlled.has(f.get_instance_id()):
			continue
		var id := f.get_instance_id()
		for s: Dictionary in blooms:
			if not _seen(f,s):
				continue
			var q: Dictionary = watching.get(id,{})
			seen[id] = true
			if q.get("index",-2)!=s.n:
				q = {"index":s.n,"elapsed":0.0,"f":f,"s":s}
				watching[id] = q
				note("warn",id)
				cue("snow_glint",_centre(s))
			q.elapsed += dt
			if float(q.elapsed)>=float(cfg.focus_s):
				watching.erase(id)
				_push(f,s)
			break
	for id: int in watching.keys():
		if not seen.has(id):
			watching.erase(id)
			note("averted",id)


func advance(dt: float) -> void:
	super(dt)
	if not stand.trees.is_empty():
		stand.step(dt)
	if not hat.is_empty() and (coat<=0.0 or age>=float(hat.until) or not stand.reserve()):
		hat.clear()
		if is_instance_valid(stand.cover):
			stand.cover.finish_now()
	if spec.form=="wall" and (not is_instance_valid(stand.cover) or stand.cover.done):
		posts.clear()
	if not stand.trees.is_empty() or not hat.is_empty() or not watching.is_empty():
		_read(dt)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	super(a,b,r,why)
	stand.sever(a,b,r,why)
	if stand.trees.is_empty() and hat.is_empty() and is_instance_valid(stand.cover):
		stand.cover.finish_now()
	if not hat.is_empty():
		var pos := _centre(hat)
		var p := a if a==b else Geometry3D.get_closest_point_to_segment(pos,a,b)
		if pos.distance_to(p)<=float(cfg.bloom_m)+r and sees(pos,p):
			coat = 0.0
			note(why,pos)


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if retired or school!="light":
		return
	for f: Fighter in others():
		var eye := Garden.Sight.point(f)
		if eye.is_finite() and eye.distance_to(at)<=r+0.32 and sees(at,eye):
			controlled[f.get_instance_id()] = true
			watching.erase(f.get_instance_id())
			note("cleared",f.get_instance_id())
	for s: Dictionary in stand.trees.duplicate():
		if at.distance_to(_centre(s))<=r+float(cfg.bloom_m) and stand.visible(s,at,_centre(s)):
			stand._fell(s,"cleared")


func moving() -> bool:
	return super() or not stand.trees.is_empty() or not hat.is_empty()


func release_all() -> void:
	watching.clear()
	hat.clear()
	if stand!=null:
		if is_inside_tree() and is_instance_valid(home) and home.live():
			stand.clear()
		else:
			stand.dispose()
	super()


func _sapling(out: Array,a: Vector3,t: float,u: float) -> void:
	var tip := a+UP*u+flat_aim()*(0.072*sin(3.6*t+a.x))
	Ink.line(out,a,tip,0.136,Leaf.BARK[1])
	for i in 5:
		var d := flat_aim().rotated(UP,TAU*i/5.0)
		var twig := tip+d*0.28+UP*0.17
		Ink.line(out,a.lerp(tip,0.54),twig,0.089,Leaf.LEAVES[1])
		Ink.line(out,twig,twig+d*0.084+UP*0.21,0.108,Leaf.LEAVES[2],0.73)
		out.append(VoxelShape.cube(twig,0.098,PINK,0.91))


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment: int in range(10):
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.069,Color("ffadc2"),0.97)
	if retired:
		return
	var t := 0.0 if quiet else age
	for foot: Vector3 in posts:
		_sapling(out,foot,t,0.75)
	if not trap.is_empty():
		_sapling(out,trap.at,t,0.12)
	if not jet.is_empty():
		var a: Vector3 = jet.from
		for i in 34:
			var u := fposmod(i/34.0+t*1.25,1.0)
			out.append(VoxelShape.cube(a.lerp(jet.to,u),0.072,Leaf.LEAVES[2] if i%3 else PINK,1.09))
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			var point: Vector3 = q.road[i]+UP*0.049
			Ink.line(out,q.road[i-1]+UP*0.048,point,0.104,Leaf.BARK[i%4])
			if i%3==0:
				var bud: Vector3 = point+UP*0.21+q.d.cross(UP)*(0.11 if i%2 else -0.11)
				Ink.line(out,point,bud,0.067,Leaf.LEAVES[2])
				out.append(VoxelShape.cube(bud,0.084,PINK,1.03))
	var blooms: Array = stand.trees.duplicate()
	if not hat.is_empty():
		blooms.append(hat)
	for s: Dictionary in blooms:
		var a := _centre(s)
		if not a.is_finite():
			continue
		var pulse := 0.0
		for q: Dictionary in watching.values():
			if q.index==s.n:
				pulse = maxf(pulse,float(q.elapsed)/float(cfg.focus_s))
		var x: Vector3 = s.side
		var u := float(s.rise)
		if s.n!=-1:
			Ink.line(out,s.at,a,0.123,Leaf.LEAVES[0])
			for i in 3:
				var leaf: Vector3 = s.at.lerp(a,0.23+0.18*i)
				var d := x.rotated(UP,2.39*i)
				Ink.line(out,leaf,leaf+(d*0.34+UP*0.12)*u,0.114,Leaf.LEAVES[i])
		var n := flat_aim()
		for i in 10:
			var d := x.rotated(n,TAU*i/10.0+t*0.44)
			var tip := a+d*(0.32+0.12*pulse)*u
			var mid := a.lerp(tip,0.62)+n*0.081*u
			Ink.line(out,a,mid,0.137,PINK,0.52)
			Ink.line(out,mid,tip,0.13,WHITE,0.59)
		out.append(VoxelShape.cube(a,0.18*u,RUBY,0.87))
		var spear := a+x*(0.66+0.21*pulse)*u
		Ink.line(out,a,spear,0.086,WHITE,1.06)
		for j: int in [-1,1]:
			Ink.line(out,spear,spear-x*0.24*u+UP*j*0.137*u,0.095,PINK,1.31)
