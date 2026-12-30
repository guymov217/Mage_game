extends "res://scripts/duel/pairs/may_floor.gd"
## Impacts are heard only by living hollow stems in sight. The impact
## queues a response after the hit drain and cannot trigger itself.
const Straw := Color("edd77f")
const Cyan := Color("64e9e5")
var stage := {}
var reply_at := -1.0
var next_drum := 0.0
var hits_left := 0
var staggered := {}
var pulse := -1.0
var sender_id := 0


func start() -> void:
	hits_left = int(cfg.beats)
	court.hits.landed.connect(_hear)
	court.solid.contacted.connect(_matter)
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[Cyan,Straw],"light":Cyan,"n":11}


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	pay_off(f,way,speed,{"kind":"plaster","colors":[Straw,Cyan],"size":0.048,"emit":0.46,"fill":0.19,"top":0.63,"climb_s":0.17,"burn_s":0.15,"linger_s":0.38},"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		sender_id = f.get_instance_id()
		note("returned",sender_id)
	_stagger(f,float(cfg.first_s))


func _stagger(f: Fighter,span: float) -> void:
	var id := f.get_instance_id()
	if int(staggered.get(id,0))>=Tuning.i("combo.zone_control_hits") or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	span *= clampf(home.room.dazes(f),0.0,1.0)
	if span>=0.045 and RuneTrap.claim_control(f,span):
		staggered[id] = int(staggered.get(id,0))+1
		f.stagger = maxf(f.stagger,span)
		note("dazed",id)


func _plant(a: Vector3,d: Vector3) -> void:
	if planted or retired or not Bloom.soil(self,a):
		return
	planted = true
	var stems := []
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var line := spec.form in ["beam","wall"]
	if spec.form=="wall":
		axis = axis.cross(UP)
	for i in 7:
		# The five racing thorns must thread the seven physical Nova stems.
		# Half of their alignment interval clears every 0.111 m square post.
		var radial := axis.rotated(UP,i*TAU/7.0+(PI/35.0 if spec.form=="nova" else 0.0))
		var offset := axis*(i-3)*0.46 if line else radial*float(cfg.drum_m)
		if offset.is_zero_approx():
			continue
		var foot := _ground_step(a,a+offset)
		if not foot.is_finite():
			continue
		var h := 0.83+(i%3)*0.193+(0.61 if spec.form=="raise" else 0.0)
		var box := BoxShape3D.new()
		box.size = Vector3(0.111,h,0.111)
		var center := UP*h*0.5
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = box
		check.transform = Transform3D(Basis.IDENTITY,foot+center+UP*0.052)
		check.collision_mask = MASK|VoxelPart.LAYER_BODY
		if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
			continue
		var reed := Breakable.make(court,"ac_low_wall","wood",foot,0.0,box,center,[],{},false,0.086)
		reed.has_chunk_model = false
		reed.set_meta(&"awake_wall",true)
		reed.hit.connect(_hit_reed)
		stems.append({"at":foot,"h":h,"wood":reed})
	if stems.is_empty():
		return
	stage = {"a":a,"r":float(cfg.drum_m)+0.24,"end":age+Tuning.f("combo.nature_sound.s"),"stems":stems}
	next_drum = age+float(cfg.rest_s)
	note("hollow",a)
	cue("splinter_hum",a)


func _living(q: Dictionary) -> bool:
	return is_instance_valid(q.wood) and not q.wood.broken and q.wood.is_inside_tree() and not q.wood.is_queued_for_deletion()


func _inside(pt: Vector3,stem: Breakable = null) -> bool:
	if stage.is_empty():
		return false
	var base: Vector3 = stage.a
	if absf(pt.y-base.y)>=2.24 or (pt-base).slide(UP).length()>float(stage.r):
		return false
	var origin := base+UP*0.22
	if not is_instance_valid(stem):
		return sees(origin,pt)
	var ray := PhysicsRayQueryParameters3D.create(origin,pt,MASK,[stem.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _listen(at: Vector3,j: float,stem: Breakable = null) -> void:
	if retired or age<next_drum or reply_at>=0.0 or hits_left<=0 or j<float(cfg.min_j) or not _inside(at,stem):
		return
	reply_at = age+float(cfg.delay_s)
	note("heard",at)


func _hear(h: HitEvent,_f: Fighter,_p: VoxelPart,result: Dictionary) -> void:
	if h.get_meta(&"pair","")=="nature+sound" or h.has_meta(&"reed_boom") or result.is_empty() or result.get("blocked",false):
		return
	_listen(h.point,h.momentum())


func _hit_reed(b: Breakable,at: Vector3,j: float,_d: Vector3) -> void:
	_listen(at,j,b)


func _matter(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("ward",false) or (p.cast==cast_id and p.caster==source):
		return
	var impact := float(hit.get("J",0.0))
	if impact<=0.0 and hit.get("floor",false) and hit.get("collider") is StaticBody3D:
		# Static floors take no body impulse in SolidPieces. Listen only to the
		# incoming component normal to that real first contact.
		var normal: Vector3 = hit.normal
		var incoming: Vector3 = hit.dir
		impact = p.mass_kg*float(hit.speed)*maxf(0.0,-incoming.dot(normal))
	_listen(hit.at+Vector3.UP*0.031,impact)


func _boom() -> void:
	reply_at = -1.0
	next_drum = age+float(cfg.rest_s)
	hits_left -= 1
	pulse = age
	var center: Vector3 = stage.a
	cue("splinter_burst",center)
	note("booms",int(told.get("booms",0))+1)
	for f: Fighter in others():
		if not valid(f) or not _inside(f.torso.global_position) or (sender_id!=0 and f.get_instance_id()!=sender_id):
			continue
		var p := brushes(f,center+UP*0.69,float(stage.r)+0.5)
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var d := center.direction_to(p.global_position)
		if warded(f,d,p.global_position,"sound"):
			continue
		var h := blow(f,p,p.global_position,d,budget*Tuning.f("combo.nature_sound.boom_mult"),"sound")
		if h!=null:
			h.set_meta(&"reed_boom",true)
			h.set_meta(&"bone_safe",true)
			eats(h,float(cfg.boom_m))
			_stagger(f,float(cfg.after_s))
			note("rang",f.get_instance_id())


func _quiet(why: String) -> void:
	if stage.is_empty():
		return
	for q: Dictionary in stage.stems:
		if _living(q):
			q.wood.away()
	stage.clear()
	reply_at = -1.0
	note(why)


func advance(dt: float) -> void:
	super(dt)
	if stage.is_empty():
		return
	for q: Dictionary in stage.stems.duplicate():
		if not _living(q):
			stage.stems.erase(q)
	if age>=float(stage.end) or stage.stems.is_empty() or (hits_left<=0 and age-pulse>0.33):
		_quiet("spent")
	elif reply_at>=0.0 and age>=reply_at:
		_boom()


func moving() -> bool:
	return super() or not stage.is_empty()


func release_all() -> void:
	_quiet("released")
	super()


func _silence(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if stage.is_empty():
		return
	for q: Dictionary in stage.stems:
		if not _living(q):
			continue
		var near := Geometry3D.get_closest_points_between_segments(a,b,q.at,q.at+UP*float(q.h))
		var ray := PhysicsRayQueryParameters3D.create(near[0],near[1],MASK,[q.wood.get_rid()])
		if near[0].distance_to(near[1])<=r+0.12 and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_quiet(why)
			return


func gust(at: Vector3,r: float) -> void:
	if _inside(at):
		_quiet("scattered")
	else:
		_silence(at,at+UP*0.06,r,"scattered")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	_silence(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_silence(at,at+UP*0.05,r,"burnt")


func paint(out: Array) -> void:
	super(out)
	if retired or stage.is_empty():
		return
	var ring := clampf((age-pulse)/0.33,0.0,1.0)
	for q: Dictionary in stage.stems:
		if not _living(q):
			continue
		var base: Vector3 = q.at
		var top := base+UP*float(q.h)
		for i in 9:
			var u := i/9.0
			var a := base.lerp(top,u)
			out.append(VoxelShape.cube(a,0.135,Straw if i%3 else Leaf.LEAVES[1],0.12))
		for i in 6:
			var d := flat_aim().rotated(UP,i*TAU/6.0)
			var tip := top+d*0.075
			out.append(VoxelShape.cube(tip,0.061,Straw,0.31))
			if ring<1.0 or reply_at>=0.0:
				Ink.line(out,tip,tip+d*(0.18+ring*0.21)+UP*0.19,0.04,Cyan,0.88)
