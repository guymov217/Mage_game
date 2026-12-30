extends "res://scripts/duel/pairs/root_gate.gd"
## One lasting light from real soil. Chains preserve the order in
## which a root grew so cutting a stalk also darkens its far side.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
const Pulse := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const GOLD := Color("ffc747")
const WHITE := Color("fff4d2")
var lanes: Array[Dictionary] = []
var chains := 0
var lit := {}
var shade_marks := []
var next_check := 0.0
var last := Vector3.INF
var tip_index := 0


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[WHITE,GOLD],"light":WHITE,"n":16}


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _bud(at: Vector3,n: int,h: float,r: float) -> void:
	if not at.is_finite() or lanes.size()>=int(cfg.max_blooms):
		return
	var top := at+UP*h
	if _dark(top) or not sees(at+UP*0.072,top):
		return
	for q: Dictionary in lanes:
		if at.distance_squared_to(q.at)<0.109:
			return
	var span := Tuning.f("combo.nature_light.s")
	lanes.append({"chain":chains,"index":n,"at":at,"h":h,"r":r,"born":age,"end":age+span})
	note("bloom",at)


func _ring(at: Vector3,radius: float,n: int) -> void:
	chains += 1
	for i: int in n:
		var d := flat_aim().rotated(UP,TAU*i/n)
		var a := at+d*radius
		var b := ground(a+UP*0.14,0.57)
		if b.is_finite() and sees(at+UP*0.16,b+UP*0.16):
			_bud(b,i,0.43,float(cfg.step_radius_m))


func nova() -> void:
	var at := feet_point()
	if not at.is_finite():
		return
	_ring(at,float(cfg.ring_m)*0.76,19)
	for f: Fighter in others():
		if not valid(f) or flat_gap(f,at)>float(cfg.ring_m):
			continue
		var p := _shin(f,at)
		var d := (f.torso.global_position-at).slide(UP).normalized()
		if p!=null and sees(at+UP*0.15,p.global_position) and not warded(f,d,p.global_position,"nature"):
			_thrust(f,p,d,0.76)


func raise() -> void:
	_race(feet_point(),ev.lock_point,0.86,false)


func wall() -> void:
	super()
	chains += 1
	for i: int in posts.size():
		_bud(posts[i],i,0.74,float(cfg.post_m))


func imbue() -> void:
	super()
	chains += 1


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
	elif spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
	else:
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
	chains += 1
	var r := float(cfg.step_radius_m)
	match spec.form:
		"burst":
			_ring(at,float(cfg.burst_m)*0.68,15)
		"rune":
			_bud(at,0,0.5,float(cfg.rune_m))
		"raise":
			_bud(at,0,float(cfg.high_m),float(cfg.tower_m))
		"bolt","beam":
			var begin := maxi(0,q.road.size()-17) if spec.form=="beam" else 0
			for i in range(begin,q.road.size(),3):
				_bud(q.road[i],i,0.39+0.062*sin(i*1.7),r)
			_bud(at,q.road.size(),0.44,r)
	cue("snow_glint",at)


func _flash(f: Fighter,at: Vector3) -> void:
	if not valid(f) or not is_instance_valid(f.torso) or f.in_air() or _dark(at) or _dark(f.torso.global_position) or not sees(at,f.torso.global_position):
		return
	var id := f.get_instance_id()
	if not lit.has(id):
		Reveal.mark(self,f)
		note("revealed",id)
		Pulse.light(self,at,f.torso.global_position,f)
	lit[id] = {"f":f,"end":age+float(cfg.glow_s)}
	if controlled.has(id) or Tuning.i("combo.zone_control_hits")<1:
		return
	# The crossing consumes the tripwire for this body even if the
	# player looked away. Turning back later cannot trigger it again.
	controlled[id] = true
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	if Flash.flash(self,at,float(cfg.shine_m),float(cfg.flash_s),1.0,false,f)>0:
		splash(at,UP,14,2.73,0.073,[GOLD,WHITE],1.78)
		cue("orb_seat",at)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var dust := Hand.print_of()
	dust.colors = [Leaf.BARK[0],WHITE,GOLD]
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	var face := Garden.Sight.point(f)
	if face.is_finite():
		var d := way.slide(UP).normalized()
		_flash(f,face-d*0.77)


func _crossed(f: Fighter,q: Dictionary) -> bool:
	if not valid(f) or f.in_air():
		return false
	for p: Vector3 in Growth.feet(f):
		if absf(p.y-q.at.y)>float(cfg.cover_m) or p.distance_to(q.at)>float(q.r):
			continue
		if sees(q.at+UP*0.14,p+UP*0.14):
			return true
	return false


func _dim(id: int) -> void:
	Reveal.clear(self,lit[id].f)
	lit.erase(id)


func advance(dt: float) -> void:
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	for id: int in lit.keys():
		if not Garden.still_opposed(source,lit[id].f) or age>=float(lit[id].end):
			_dim(id)
	if age<next_check:
		return
	next_check = age+float(cfg.read_s)
	shade_marks = shade_marks.filter(func(q):return age<float(q.end))
	if spec.form=="imbue" and coat>0.0 and not source.in_air():
		var a := feet_point()
		if a.is_finite() and (not last.is_finite() or last.distance_to(a)>float(cfg.trail_m)):
			if last.is_finite() and (last.distance_to(a)>1.61 or not sees(last+UP*0.12,a+UP*0.12)):
				chains += 1
			_bud(a,tip_index,0.23,float(cfg.step_radius_m))
			tip_index += 1
			last = a
	var walkers := others()
	for q: Dictionary in lanes.duplicate():
		if age>=float(q.end):
			lanes.erase(q)
			continue
		if spec.form=="wall" and age<float(cfg.arm_s):
			continue
		var a: Vector3 = q.at+UP*0.11
		var b: Vector3 = q.at+UP*maxf(float(q.h),1.49)
		if sees(a,b):
			Pulse.light(self,a,b)
		for f: Fighter in walkers:
			if _crossed(f,q):
				_flash(f,q.at+UP*float(q.h))


func moving() -> bool:
	return not races.is_empty() or not lanes.is_empty() or not lit.is_empty()


func release_all() -> void:
	super()
	lanes.clear()
	shade_marks.clear()
	for id: int in lit.keys():
		_dim(id)


func _dark(at: Vector3) -> bool:
	for q: Dictionary in shade_marks:
		if age<float(q.end) and at.distance_to(q.at)<=q.r and sees(q.at,at):
			return true
	return false


func _prune(a: Vector3,b: Vector3,r: float,why: String) -> void:
	var ends := {}
	for q: Dictionary in lanes.duplicate():
		var start: Vector3 = q.at+UP*0.087
		var top: Vector3 = q.at+UP*float(q.h)
		var nearest := Geometry3D.get_closest_points_between_segments(a,b if b!=a else b+UP*0.004,start,top)
		if nearest[0].distance_to(nearest[1])>r+0.271 or not sees(nearest[0],nearest[1]):
			continue
		if why=="shaded":
			lanes.erase(q)
		else:
			ends[q.chain] = mini(int(ends.get(q.chain,q.index)),int(q.index))
		note(why,q.at)
	for q: Dictionary in lanes.duplicate():
		if ends.has(q.chain) and q.index>=ends[q.chain]:
			lanes.erase(q)
			posts.erase(q.at)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	_prune(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_prune(at,at+UP*0.08,r,"burnt")


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	shade_marks.append({"at":at,"r":r+0.27,"end":age+0.55})
	_prune(at,at+UP*0.08,r,"shaded")
	for id: int in lit.keys():
		var f: Fighter = lit[id].f
		if is_instance_valid(f) and is_instance_valid(f.torso) and _dark(f.torso.global_position):
			_dim(id)


func glows() -> Array:
	var out := []
	for q: Dictionary in lanes:
		out.append({"at":q.at+UP*q.h,"r":q.r,"c":WHITE,"e":0.72})
	return out


func _bloom(out: Array,q: Dictionary,t: float) -> void:
	var k := clampf((age-float(q.born))*6.9,0.29,1.0)
	var a: Vector3 = q.at+UP*0.049
	var top: Vector3 = q.at+UP*(float(q.h)*k)+flat_aim()*0.047*sin(t*3.3+q.index)
	Ink.line(out,a,top,0.097,Leaf.LEAVES[0])
	var side := flat_aim().cross(UP)
	for d: int in [-1,1]:
		var stem := a.lerp(top,0.39)
		Ink.line(out,stem,stem+side*d*0.186+UP*0.078,0.085,Leaf.LEAVES[2])
	for i in 6:
		var v := flat_aim().rotated(UP,i*TAU/6.0+q.index*1.25)
		var petal := top+v*0.201*k+UP*0.058
		Ink.line(out,top,petal,0.092,WHITE,1.06)
	out.append(VoxelShape.cube(top+UP*0.086,0.138,GOLD,1.74))


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		var ray_in: Vector3 = jet.from
		var ray_out: Vector3 = jet.to
		var ray_len := ray_in.distance_to(ray_out)
		if ray_len>0.01:
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.103),1,176)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.106,GOLD if ray_i%4 else WHITE,1.01))
				if ray_i%10==4:
					var petal_axis := ray_side.rotated(ray_axis,0.0 if quiet else 0.42*sin(age*2.8+ray_i))
					for petal_sign: int in [-1,1]:
						Ink.line(out,ray_pt,ray_pt+petal_axis*petal_sign*0.12+UP*0.048,0.073,Leaf.LEAVES[2],0.79)
	if retired:
		return
	var t := 0.0 if quiet else age
	if not trap.is_empty():
		var bud: Vector3 = trap.at+UP*0.111
		for n in 7:
			var d := flat_aim().rotated(UP,n*TAU/7.0)
			Ink.line(out,bud,bud+d*0.73+UP*0.096,0.073,Leaf.LEAVES[1])
			Ink.line(out,bud+d*0.73+UP*0.096,bud+d*0.98,0.072,WHITE,0.67)
		out.append(VoxelShape.cube(bud,0.193,GOLD,1.25))
	if coat>0.0 and is_instance_valid(source.torso):
		var a := source.torso.global_position
		for j in 6:
			var d := flat_aim().rotated(UP,j*TAU/6.0+t*0.69)
			Ink.line(out,a+d*0.42-UP*0.29,a+d*0.39+UP*0.12,0.057,Leaf.LEAVES[2])
			out.append(VoxelShape.cube(a+d*0.39+UP*0.12,0.123,GOLD,1.29))
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			var point: Vector3 = q.road[i]+UP*0.049
			Ink.line(out,q.road[i-1]+UP*0.048,point,0.104,Leaf.BARK[i%4])
			if i%3==0:
				var bud: Vector3 = point+UP*0.21+q.d.cross(UP)*(0.11 if i%2 else -0.11)
				Ink.line(out,point,bud,0.067,Leaf.LEAVES[2])
				out.append(VoxelShape.cube(bud,0.084,WHITE,1.03))
	var prior := {}
	for q: Dictionary in lanes:
		if prior.has(q.chain) and q.at.distance_to(prior[q.chain])<1.17:
			Ink.line(out,q.at+UP*0.061,prior[q.chain]+UP*0.061,0.131,Leaf.BARK[2])
		prior[q.chain] = q.at
		_bloom(out,q,t)
