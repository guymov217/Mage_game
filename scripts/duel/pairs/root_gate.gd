extends "res://scripts/duel/pairs/chord_hand.gd"
## Nature owns the visible path over real floor. Only when the line
## has reached that spot does the hand lift and swing the torn wood.
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
var races := []
var swings := []
var clubs := 0
var repeat_at := INF
var fragments := 0


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[Hand.HOT,Leaf.LEAVES[3]],"light":Hand.LILAC,"n":17}


func bolt() -> void:
	_race(feet_point(),ev.lock_point,1.0,false)


func burst() -> void:
	_race(feet_point(),ev.lock_point,0.86,true)


func nova() -> void:
	var a := feet_point()
	for i in 5:
		var d := flat_aim().rotated(UP,TAU*i/5.0)
		_race(a,a+d*float(cfg.ring_m),0.76,false)


func raise() -> void:
	repeat_at = age+float(cfg.arm_s)
	cue("orb_seat",feet_point())


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var a := ground(from+UP*0.14,3.65)
	if not a.is_finite():
		return
	var restricted := f.get_instance_id() if spec.form=="imbue" else 0
	_race(a,p.global_position,k,false,restricted)


func _race(a: Vector3,goal: Vector3,k: float,full: bool,restrict := 0) -> void:
	if not a.is_finite() or not goal.is_finite() or races.size()>=7:
		return
	var flat := (goal-a).slide(UP).limit_length(float(cfg.beam_m))
	var d := flat.normalized() if flat.length()>0.04 else flat_aim()
	var path := PackedVector3Array([a])
	races.append({"road":path,"aim":a+flat,"d":d,"run":0.0,"k":k,"full":full,"restrict":restrict})
	cue("root_snap",a)


func _ground_step(a: Vector3,b: Vector3) -> Vector3:
	var rise := UP*float(cfg.max_rise_m)
	var space := get_world_3d().direct_space_state
	var cut := PhysicsRayQueryParameters3D.create(a+rise*0.45,b+rise*0.45,MASK)
	cut.hit_from_inside = true
	var under := PhysicsRayQueryParameters3D.create(b+rise,b-rise,MASK)
	under.hit_from_inside = true
	var soil := space.intersect_ray(under)
	if not space.intersect_ray(cut).is_empty() or soil.is_empty() or (soil.normal as Vector3).y<0.71:
		return Vector3.INF
	return soil.position


func _shin(f: Fighter,foot: Vector3) -> VoxelPart:
	if not valid(f) or (not f is Creature and f.in_air()):
		return null
	var p := brushes(f,foot+UP*float(cfg.shin_m),1.12) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return null
	var height := p.global_position.y-foot.y
	if height < -0.12 or height>float(cfg.low_m)+p.half_ext.y:
		return null
	return p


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
			note("blocked",a)
			races.erase(q)
			return
		q.road.append(b)
		for f: Fighter in others():
			if int(q.restrict)!=0 and f.get_instance_id()!=int(q.restrict):
				continue
			var p := _shin(f,b)
			if p==null or (p.global_position-b).slide(UP).length()>0.32+p.half_ext.x:
				continue
			if not sees(b+UP*0.17,p.global_position):
				continue
			if not warded(f,q.d,p.global_position,"nature"):
				_thrust(f,p,q.d,q.k)
			if spec.form!="beam":
				_lift(q)
				return


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	var id := f.get_instance_id()
	if struck.has(id):
		return
	var way := (d+UP*0.41).normalized()
	var h := blow(f,p,p.global_position,way,budget*0.32*k,"nature","blunt")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*k)
	note("thorn",p)
	_tell(f,way,float(cfg.lift_mps)*k)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	pay_off(f,way,speed,Hand.print_of(),"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var actual := float(q.road.size()-1)*float(cfg.step_m)
	var length := clampf(actual+0.24,0.59,float(cfg.reach_arc_m))
	if spec.form in ["wall","rune"]:
		length = maxf(length,float(cfg.post_m))
	var a: Vector3 = q.road[-1]+UP*float(cfg.shin_m)
	var behind := minf(length*0.48,actual*0.65)
	var pivot: Vector3 = a-q.d*behind
	if q.full:
		pivot = a
	var extent := TAU if q.full else deg_to_rad(Tuning.f("combo.nature_tk.sweep_deg"))
	var first := 0.0 if q.full else -extent*0.5
	var initial: Vector3 = q.d.rotated(UP,first)
	swings.append({"at":pivot,"end":pivot+initial*length,"len":length,"d":q.d,"first":first,"extent":extent,
		"k":q.k,"restrict":q.restrict,"born":age,"last":first,"touched":{}})
	note("ripped",pivot)
	cue("hand_close",pivot)
	splash(pivot,UP,9,1.31,0.073,Leaf.BARK)


func _sweep(q: Dictionary,dt: float) -> void:
	var u := clampf((age+dt-float(q.born))/float(cfg.swing_s),0.0,1.0)
	var angle := float(q.first)+float(q.extent)*smoothstep(0.0,1.0,u)
	var steps := maxi(1,ceili(absf(angle-float(q.last))*float(q.len)/0.16))
	for i: int in steps:
		var d: Vector3 = q.d.rotated(UP,lerpf(q.last,angle,float(i+1)/steps))
		var tip: Vector3 = q.at+d*q.len
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q.at,tip,MASK))
		if not hit.is_empty():
			tip = hit.position
		q.end = tip
		if tip.distance_squared_to(q.at)<0.01:
			continue
		for f: Fighter in others():
			var id := f.get_instance_id()
			if q.touched.has(id) or (q.restrict!=0 and q.restrict!=id):
				continue
			var p := _shin(f,q.at-UP*float(cfg.shin_m))
			if p==null:
				continue
			var closest := Geometry3D.get_closest_point_to_segment(p.global_position,q.at,tip)
			if closest.distance_to(p.global_position)>float(cfg.graze_m)+p.half_ext.length() or not sees(q.at,p.global_position):
				continue
			q.touched[id] = true
			if not warded(f,q.d,p.global_position,"nature"):
				_trip(f,p,q.d,q.k)
	q.last = angle
	if u>=1.0:
		swings.erase(q)
		_chip(q.end,UP.cross(q.d))


func _trip(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	var id := f.get_instance_id()
	var first := not struck.has(id)
	# Always across the travel line. A short root never pulls a shin
	# back along that line, even on a full sweep behind the pivot.
	var side := UP.cross(d).normalized()
	var h := blow(f,p,p.global_position,side,budget*0.41*k,"nature","blunt")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*k)
	var cut := blow(f,p,p.global_position,side,budget*0.11*k,"nature","cut")
	if cut!=null:
		cut.set_meta(&"bone_safe",true)
		eats(cut,float(cfg.split_m)*k)
		note("scratched",p)
	if first:
		_tell(f,side,0.0)
	if controlled.has(id):
		return
	controlled[id] = true
	var span := float(cfg.trip_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.0 or Knockback.guarded(f) or RuneTrap._roots.has(id) or not RuneTrap.claim_control(f,span):
		return
	var dv := minf(float(cfg.side_mps)*k,float(home.room.limits().dv_mps))*clampf(home.room.yields(f),0.0,1.0)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(side*part.mass*dv)
	if f is Creature:
		f.stagger = maxf(f.stagger,span)
	elif f.state=="stand":
		f.fall(span)
	note("sideways",side)
	note("tripped",id)


func _chip(at: Vector3,d: Vector3) -> void:
	if fragments>=int(cfg.club_n) or not Debris.room():
		return
	fragments += 1
	var p := Breakable.Piece.new()
	p.mass = float(cfg.chip_kg)
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
	p.linear_damp = 0.63
	p.angular_damp = 2.1
	var box := BoxShape3D.new()
	box.size = Vector3(0.126,0.12,0.59)
	var shape := CollisionShape3D.new()
	shape.shape = box
	p.add_child(shape)
	if DisplayServer.get_name()!="headless":
		var art := VoxelShape.new()
		p.add_child(art)
		var out := []
		_branch(out,Vector3.FORWARD*0.28,Vector3.BACK*0.28)
		art.set_cubes(out)
	p.set_meta(&"kind","wood")
	p.set_meta(&"litres",1.8)
	p.set_meta(&"torn_root",cast_id)
	court.add_child(p)
	p.global_position = at
	p.linear_velocity = UP*1.15+d*1.47
	p.angular_velocity = d.cross(UP)*3.94
	p.add_to_group(&"ammo")
	Debris.count(p)
	note("debris",p)


func advance(dt: float) -> void:
	if age>=repeat_at and clubs<int(cfg.club_n) and age<spec.duration_s:
		var a := feet_point()
		_race(a,a+flat_aim().rotated(UP,TAU*clubs/int(cfg.club_n))*1.18,0.65,true)
		clubs += 1
		repeat_at = age+float(cfg.repeat_s)
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	for q: Dictionary in swings.duplicate():
		_sweep(q,dt)


func moving() -> bool:
	return not races.is_empty() or not swings.is_empty() or (repeat_at<INF and age<spec.duration_s and clubs<int(cfg.club_n))


func release_all() -> void:
	races.clear()
	swings.clear()
	repeat_at = INF


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for q: Dictionary in races.duplicate():
		for j in range(1,q.road.size()):
			var closest := Geometry3D.get_closest_points_between_segments(a,b,q.road[j-1]+UP*0.057,q.road[j]+UP*0.057)
			if closest[0].distance_to(closest[1])<=r+0.078:
				races.erase(q)
				note(why,closest[1])
				break
	for q: Dictionary in swings.duplicate():
		var closest := Geometry3D.get_closest_points_between_segments(a,b,q.at,q.end)
		if closest[0].distance_to(closest[1])<=r+0.092:
			swings.erase(q)
			note(why,closest[1])


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_sever(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	_sever(at,at+UP*0.057,r,"burnt")
	for foot: Vector3 in posts.duplicate():
		if foot.distance_to(at)<=r+0.45:
			posts.erase(foot)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.35:
		trap.clear()


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in swings.duplicate():
		if q.at.distance_to(at)<=r+0.29:
			swings.erase(q)
			note("dropped",at)
			_chip(q.at,UP.cross(q.d))


func _branch(out: Array,a: Vector3,b: Vector3) -> void:
	var d := a.direction_to(b)
	var side := d.cross(UP)
	Ink.line(out,a,b,0.119,Leaf.BARK[0])
	Ink.line(out,a+UP*0.044,b+UP*0.044,0.075,Leaf.BARK[2])
	for j in 6:
		var p := a.lerp(b,0.11+j*0.152)
		var tooth := p+side*(0.154 if j%2 else -0.154)+UP*0.089
		Ink.line(out,p,tooth,0.052,Leaf.LEAVES[1])
		out.append(VoxelShape.cube(tooth,0.046,Leaf.LEAVES[3],0.75))


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for foot: Vector3 in posts:
		_branch(out,foot+UP*0.084,foot+UP*0.93+flat_aim()*0.29)
	if not trap.is_empty():
		for j in 4:
			var a: Vector3 = trap.at+UP*0.079
			_branch(out,a,a+flat_aim().rotated(UP,j*1.571)*0.68)
	for q: Dictionary in races:
		for j in range(1,q.road.size()):
			var p: Vector3 = q.road[j]+UP*0.055
			Ink.line(out,q.road[j-1]+UP*0.055,p,0.093,Leaf.BARK[j%4])
			if j%3==0:
				Ink.line(out,p,p+UP*0.13+q.d.cross(UP)*(0.12 if j%2 else -0.12),0.065,Leaf.LEAVES[j%4])
		out.append(VoxelShape.cube(q.road[-1]+UP*0.119,0.147,Leaf.LEAVES[2],0.83))
	for q: Dictionary in swings:
		_branch(out,q.at,q.end)
		Hand.palm(out,q.at+UP*0.13,q.d,0.33,1.05)
