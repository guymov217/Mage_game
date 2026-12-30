extends "res://scripts/duel/pairs/fire_front.gd"
## The reflected pressure has a position, a finite speed and a new
## direction. It cannot correct its course to follow the first victim.
const GOLD := Color("ffc362")
var echoes := []
var paid := {}
var surfaces := {}
var last_cue := -1.0


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[SKY,MINT],"light":MINT,"sparks":[GOLD,HOT],"n":12}


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass


func _probe(at: Vector3,axis: Vector3,k: float) -> bool:
	if echoes.size()>=int(cfg.echo_n):
		return false
	var r := Tuning.f("combo.wall_return.range_m")
	var query := PhysicsRayQueryParameters3D.create(at,at+axis*r,VoxelPart.LAYER_WORLD)
	query.hit_from_inside = true
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	if wall.is_empty():
		return false
	var normal: Vector3 = wall.normal
	var gap := at.distance_to(wall.position)
	if gap<float(cfg.near_m) or absf(normal.y)>0.52 or normal.dot(-axis)<0.53:
		return false
	var p: Vector3 = wall.position-axis*0.08
	if not sees(at,p):
		return false
	var key := p.snapped(Vector3.ONE*0.53)
	if surfaces.has(key):
		return true
	surfaces[key] = true
	echoes.append({"wall":wall.rid,"from":p,"at":p,"axis":-axis,"k":k,"ready":age+Tuning.f("combo.time_replay_s"),
		"run":gap+float(cfg.overrun_m),"flying":false,"travel":0.0})
	note("listening",p)
	return true


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	var a := p.global_position
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx() or spec.form in ["wall","raise","rune"]:
		axis = flat_aim()
	var found := _probe(a,axis,k)
	if spec.form in ["burst","nova"]:
		for i: int in [-1,1]:
			if _probe(a,axis.rotated(UP,i*0.77),k*0.71):
				found = true
	if not found:
		note("open",a)
	return true


func _present(q: Dictionary) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(q.from,q.from-q.axis*0.23,VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.rid==q.wall


func _return_hit(q: Dictionary,start: float) -> void:
	var d: Vector3 = q.axis
	for f: Fighter in others():
		if not eligible(f) or paid.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var p := brushes(f,q.at,float(cfg.lane_m)) if f is Creature else f.torso
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var v: Vector3 = p.global_position-q.from
		var gap := v.dot(d)
		if gap<maxf(float(cfg.room_m),start-0.16) or gap>float(q.travel)+0.19 or v.slide(d).length()>float(cfg.lane_m):
			continue
		var pt := p.to_global(p.to_local(q.from).clamp(-p.half_ext,p.half_ext))
		if not sees(q.from,pt):
			continue
		paid[f.get_instance_id()] = true
		if warded(f,d,pt,"sound"):
			continue
		var k := Tuning.f("combo.payload_share")*float(q.k)
		var h := blow(f,p,pt,d,budget*float(cfg.return_k)*k,"sound")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(k))
		var drive := float(cfg.return_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit"))
		var mark := {"kind":"plaster","colors":[GOLD,SKY,HOT],"fill":0.17,"emit":0.61,"climb_s":0.14,"burn_s":0.18,"linger_s":0.37}
		pay_off(f,d,drive,mark,"sound")
		note("reversed",f.get_instance_id())
		note("opposite",d)
		splash(pt,d+UP*0.41,11,2.15,0.078,[GOLD,MINT,SKY],0.91)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for q: Dictionary in echoes.duplicate():
		if age<float(q.ready):
			continue
		if not q.flying:
			if not _present(q):
				echoes.erase(q)
				note("lost_wall",q.from)
				continue
			q.flying = true
			note("departed",q.from)
			if age-last_cue>0.19:
				last_cue = age
				cue("splinter_hum",q.from)
		var a: Vector3 = q.at
		var old := float(q.travel)
		q.travel = minf(float(q.run),old+dt*float(cfg.back_mps))
		q.at = q.from+q.axis*float(q.travel)
		if not sees(a,q.at):
			echoes.erase(q)
			note("screened",a)
			continue
		_return_hit(q,old)
		if float(q.travel)>=float(q.run):
			echoes.erase(q)


func _hush(at: Vector3,r: float) -> void:
	for q: Dictionary in echoes.duplicate():
		if q.at.distance_to(at)<=r+float(cfg.lane_m) and sees(q.at,at):
			echoes.erase(q)
			note("scrambled",q.at)


func felt(school: String,at: Vector3,r: float,_power: float,_from: Vector3) -> void:
	if school=="chaos":
		_hush(at,r)


func gust(at: Vector3,r: float) -> void:
	super(at,r)
	_hush(at,r)


func active() -> bool:
	return super() or not echoes.is_empty()


func retire() -> void:
	echoes.clear()
	super()


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in echoes:
		var d: Vector3 = q.axis
		var side := d.cross(UP)
		var a: Vector3 = q.at
		if not q.flying:
			var u := clampf(1.0-(float(q.ready)-age)/Tuning.f("combo.time_replay_s"),0.0,1.0)
			for j in 12:
				var radial := UP.rotated(d,j*TAU/12.0)
				Ink.line(out,a+radial*0.36,a+radial*(0.492 if j%3==0 else 0.432),0.071,GOLD if j/12.0<u else MINT,1.03)
			Ink.line(out,a,a+UP.rotated(d,TAU*u)*0.31,0.073,GOLD,1.14)
		for i in 11:
			var x := float(i-5)/5.0
			var pos := a+side*x*0.83+d*(0.04+0.161*(1.0-x*x))
			Ink.line(out,pos,pos+UP*(0.12+0.093*sin(i+t*5.7)),0.078,GOLD,1.03)
			if q.flying:
				out.append(VoxelShape.cube(pos-d*0.187,0.069,MINT,0.83))
