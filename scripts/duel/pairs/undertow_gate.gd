extends "res://scripts/duel/pairs/door_cast.gd"
## Declare a lane just beyond cover, never a target. The opening tests
## its original route again. Only loose rubble is allowed to hit twice.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const DEEP := Color("271648")
const VIOLET := Color("ac71ff")
const JADE := Color("43f5dc")
var opening := Vector3.INF
var pulls := {}
var freed := {}
var rocks := {}
var chipped := {}
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[DEEP,VIOLET],"sparks":[JADE,Lip.SALT],"light":JADE,"n":11}


func _sight(to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(ev.tip,to,MASK|VoxelPart.LAYER_BODY)
	var ignore: Array[RID] = []
	for part: VoxelPart in source.parts:
		if is_instance_valid(part):
			ignore.append(part.get_rid())
	ray.exclude = ignore
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _side(foot: Vector3,cover: bool) -> Vector3:
	var lateral := flat_aim().cross(UP)
	for s: float in [1.0,-1.0]:
		var axis := lateral*s
		if cover:
			axis = (axis-flat_aim()*0.14).normalized()
		var exit := foot+axis*float(cfg.side_m)+UP*(1.95 if spec.form=="raise" else 1.05)
		if Mouth.clear(self,foot,exit,0.31) and (not cover or sees(ev.tip,exit)):
			return exit
	return Vector3.INF


func _behind(aim: Vector3,r: float,k: float) -> void:
	if not aim.is_finite():
		return
	var ray := _sight(aim)
	if ray.is_empty() or ray.collider is VoxelPart:
		if not ray.is_empty() and (ray.position as Vector3).distance_to(aim)>0.87:
			note("body_cover")
			return
		var floor_at := ground(aim+UP*0.18)
		if floor_at.is_finite():
			_point(floor_at,r,k)
		return
	var point: Vector3 = ray.position
	if (ray.normal as Vector3).y>0.61:
		_point(point,r,k)
		return
	# Probe only the far side of the obstacle the ray actually reached.
	# A second wall or a closed alley provides no perpendicular mouth.
	var direction := (point-ev.tip).slide(UP).normalized()
	for gap: float in [1.04,1.38,1.72,2.06,2.4]:
		var foot := ground(point+direction*gap+UP*0.29)
		if not foot.is_finite() or absf(foot.y-feet_point().y)>0.49:
			continue
		var exit := _side(foot,true)
		if not exit.is_finite():
			continue
		opening = exit
		_point(foot,r,k)
		opening = Vector3.INF
		note("cover",point)
		return
	note("blocked_exit",point)


func bolt() -> void:
	_behind(ev.lock_point+flat_aim()*0.12,float(cfg.bolt_m),1.0)


func wall() -> void:
	var a := ev.lock_point
	var side := flat_aim().cross(UP)
	for i: int in int(cfg.wall_n):
		var offset := (float(i)-1.0)*float(cfg.half_m)
		_behind(a+side*offset+flat_aim()*0.12,float(cfg.wall_m),0.81)


func raise() -> void:
	_behind(ev.lock_point+flat_aim()*0.12,float(cfg.raise_m),0.93)


func burst() -> void:
	for turn: float in [0.0,0.77,-0.77]:
		var a := feet_point()+flat_aim().rotated(UP,turn)*float(cfg.blast_m)+UP*0.94
		_behind(a,float(cfg.burst_m),0.72)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or _sampled:
		return
	_sampled = true
	var a: Vector3 = jet.to if not jet.hit.is_empty() else ev.lock_point
	_behind(a+flat_aim()*0.13,float(cfg.bolt_m),0.88)
	for i: int in [1,2]:
		var p := ground(a-flat_aim()*1.17*i)
		if p.is_finite() and sees(ev.tip,p+UP*0.63):
			_point(p,float(cfg.bolt_m),0.69,0.12*i)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if not at.is_finite() or retired:
		return
	if not opening.is_finite():
		opening = _side(at,false)
	if opening.is_finite():
		super(at,r,k,wait,single)
	else:
		note("blocked_exit",at)
	opening = Vector3.INF


func exit_vector(at: Vector3) -> Vector3:
	return opening-at


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func unfold(q: Dictionary) -> void:
	q.end = age+float(cfg.span_s)
	q["tows"] = []
	q["stones"] = []
	note("well",q.exit)
	cue("chunk_rise",q.exit)
	_snare(q)
	_collect(q)


func _snare(q: Dictionary) -> void:
	var a: Vector3 = q.exit
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f,q.single) or struck.has(id) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := brushes(f,a,float(q.r)+float(cfg.side_m)+1.3)
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze:
			continue
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		if not sees(a,at) or not sees(a,f.torso.global_position) or absf(at.y-q.at.y)>2.61:
			continue
		if Mouth.guarded(self,f,q.gate,at,"space"):
			continue
		var way := a.direction_to(at)
		if way.is_zero_approx():
			way = q.dir
		var h := blow(f,p,at,way,budget*float(cfg.hit_k)*float(q.k),"space")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*sqrt(clampf(float(q.k)*spec.power,0.49,1.15)))
		var look := {"kind":"plaster","colors":[DEEP,VIOLET,JADE],"emit":0.83,"fill":0.13,"climb_s":0.13,"burn_s":0.26,"linger_s":0.43}
		pay_off(f,-way,float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"space")
		note("pressure",id)
		note("opening_hit",p)
		if spec.form=="imbue":
			note("returned",id)
		if freed.has(id):
			continue
		var span := control(f,minf(float(cfg.drag_s),float(q.end)-age))
		if span<=0.0:
			continue
		pulls[id] = {"f":f,"end":age+span}
		q.tows.append(id)
		note("caught",id)


func _draw_in(q: Dictionary,dt: float) -> void:
	for id: int in q.tows:
		if not pulls.has(id):
			continue
		var tow: Dictionary = pulls[id]
		if age>=float(tow.end) or not is_instance_valid(tow.f) or not eligible(tow.f,q.single) or not mobile(tow.f):
			pulls.erase(id)
			continue
		var f: Fighter = tow.f
		var p := f.torso
		var gap: Vector3 = q.exit-p.global_position
		if gap.length()<0.38 or gap.length()>float(q.r)+float(cfg.side_m)+0.95 or not sees(q.exit,p.global_position):
			pulls.erase(id)
			note("escaped",id)
			continue
		if spec.form!="raise":
			gap.y = clampf(gap.y,-0.24,0.39)
		var axis := gap.normalized()
		var strength := float(cfg.pull_mps2)*spec.power*float(q.k)*Tuning.f("combo.payload_share")
		var speed := minf(float(cfg.top_mps),gap.length()*3.11)
		var amount := minf(maxf(0.0,speed-p.linear_velocity.dot(axis)),strength*dt)
		if amount>0.0 and not p.freeze:
			p.apply_central_impulse(axis*p.mass*amount*clampf(float(home.room.yields(f)),0.0,1.0))
			told["pull_dir"] = axis


func _collect(q: Dictionary) -> void:
	if rocks.size()>=int(cfg.chunk_n):
		return
	for node: Node in get_tree().get_nodes_in_group(&"ammo"):
		if rocks.size()>=int(cfg.chunk_n):
			break
		if not Cargo.available(self,node):
			continue
		var b := node as Breakable.Piece
		var id := b.get_instance_id()
		if rocks.has(id) or b.mass>float(cfg.chunk_kg) or b.global_position.distance_to(q.at)>float(q.r)+1.21:
			continue
		if not Cargo.clear(self,b.global_position,q.exit,b):
			continue
		var stone := Cargo.adopt(self,b)
		if stone.is_empty():
			continue
		rocks[id] = true
		q.stones.append(stone)
		note("rubble",id)


func _stones(q: Dictionary,dt: float) -> void:
	for item: Dictionary in q.stones.duplicate():
		if not Cargo.live(self,item):
			q.stones.erase(item)
			continue
		var a: Vector3 = item.where
		var next := a.move_toward(q.exit,float(cfg.stone_mps)*dt)
		if a.distance_to(q.exit)<0.18 or not Cargo.move(self,item,next):
			Cargo.drop(self,item,Vector3.DOWN*0.41)
			q.stones.erase(item)
			continue
		var way := a.direction_to(next)
		for f: Fighter in others():
			var id := f.get_instance_id()
			if not eligible(f,q.single) or chipped.has(id) or not struck.has(id):
				continue
			var p := brushes(f,next,0.174)
			if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f or not sees(a,p.global_position):
				continue
			var at := p.to_global(p.to_local(next).clamp(-p.half_ext,p.half_ext))
			if warded(f,way,at,"gravity"):
				break
			var force := minf(budget*float(cfg.chip_k),float(item.mass)*float(cfg.stone_mps))
			var h := blow(f,p,at,way,force,"gravity","blunt")
			if h!=null:
				h.set_meta(&"bone_safe",true)
				h.set_meta(&"school_trial",true)
				chipped[id] = true
				note("debris_hit",p)
				cue("rock_knock",at)
			Cargo.drop(self,item,-way*0.38+UP*0.24)
			q.stones.erase(item)
			break


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	if read:
		_snare(q)
	_draw_in(q,dt)
	_stones(q,dt)


func closed(q: Dictionary) -> void:
	for id: int in q.tows:
		pulls.erase(id)
	for item: Dictionary in q.stones:
		Cargo.drop(self,item,Vector3.DOWN*0.36)
	q.stones.clear()


func felt(school: String,at: Vector3,r: float,_energy: float,_from_at: Vector3) -> void:
	if retired or school!="levitation":
		return
	for f: Fighter in others():
		if brushes(f,at,r)==null:
			continue
		var id := f.get_instance_id()
		freed[id] = true
		pulls.erase(id)
		note("released",id)


func near_door(q: Dictionary,at: Vector3,r: float) -> bool:
	return at.distance_to(q.exit)<=r+0.53


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		var count := clampi(ceili((jet.from as Vector3).distance_to(jet.to)/0.084),2,209)
		for i: int in count:
			var u := (i+0.5)/count
			var crest := fposmod(u*4.0+2.4*t,1.0)<0.26
			out.append(VoxelShape.cube(jet.from.lerp(jet.to,u),0.091,JADE if crest else Color("ccb3ff"),1.13))
	for q: Dictionary in fields:
		var a: Vector3 = q.exit
		var axis: Vector3 = q.dir
		var side := axis.cross(UP).normalized()
		Lip.lip(out,a,axis,0.73,t,1.0,true)
		for j in 23:
			var u := fposmod(j*0.618+t*0.79,1.0)
			var phi := TAU*(u*1.47+0.5*j)
			var swirl := side*cos(phi)+UP*sin(phi)
			var at := a+swirl*(0.09+0.53*u)+axis*(0.07+u*0.43)
			out.append(VoxelShape.cube(at,0.079+0.051*u,VIOLET if j%3 else JADE,0.78))
		out.append(VoxelShape.cube(a,0.381,DEEP,0.0))
		for i in 16:
			var u := fposmod(float(i)/16.0+t*0.83,1.0)
			var floor_at: Vector3 = q.at+side*(sin(i*9.71)*float(q.r))+UP*0.16
			var mote := floor_at.lerp(a,u)+UP*0.26*sin(u*PI)
			out.append(VoxelShape.cube(mote,0.051+0.058*rnd(i,4),VIOLET if i%3 else Lip.SALT,0.67))
		for id: int in q.tows:
			if not pulls.has(id) or not is_instance_valid(pulls[id].f):
				continue
			var f: Fighter = pulls[id].f
			for i in 8:
				var u := fposmod(i/8.0+t*1.63,1.0)
				out.append(VoxelShape.cube(f.torso.global_position.lerp(a,u),0.069,JADE,0.94))
