extends "res://scripts/duel/pairs/pair_forms.gd"
## A split is a finite line on actual support, not a radial attack.
## The scar layer remembers earlier fractures of this round. Crossing
## a surviving split extends the branch once. Bare rock carries none.
const SeamStone := preload("res://scripts/duel/pairs/crater_stone.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const ROOT := Color("763d2d")
const LEAF := Color("bed565")
const BARK := Color("c28242")
const DARK := Color("2b1724")
const PALE := Color("cdb49c")
const FAULTS := &"root_cracks"
var rocks := []
var tracks := []
var old_marks := []
var bindings := []
var caught := {}
var initiating_blow := {}
var uprooted := {}
var stamps := []
var terrain := {}
var jet := {}
var planted := false

var next_scan := 0.0
var release_at := 0.0



func start() -> void:
	lasting = true
	old_marks = home.scar.get_meta(FAULTS,[]).duplicate()
	release_at = spec.duration_s
	super()


func release_look() -> Dictionary:
	return {"chunks":[DARK,BARK,PALE],"sparks":[LEAF],"light":BARK,"n":12}


func busy() -> bool:
	return not tracks.is_empty() or not bindings.is_empty() or not uprooted.is_empty() or not stamps.is_empty() or not rocks.is_empty()


func _soil(at: Vector3,span := 0.34) -> Dictionary:
	if not at.is_finite():
		return {}
	var probe := PhysicsRayQueryParameters3D.create(at+UP*span,at-UP*span,VoxelPart.LAYER_WORLD)
	probe.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if hit.is_empty() or hit.normal.y<0.72 or hit.collider is FloorLayer:
		return {}
	var b := hit.collider as Breakable
	if b!=null and (b.broken or b.kind in ["wood","straw","paper"] or b.family!="tile"):
		return {}
	if b==null and hit.collider is StaticBody3D:
		var label := String(hit.collider.name).to_lower()
		if "wood" in label or "bridge" in label or hit.collider.has_meta(&"bedrock"):
			return {}
	return hit


func _old(at: Vector3,d: Vector3) -> bool:
	for mark: Dictionary in old_marks:
		var near_ := Geometry3D.get_closest_point_to_segment(at,mark.a,mark.b)
		if near_.distance_to(at)<=float(cfg.old_m) and absf(d.dot(mark.d))<0.97:
			return true
	return false


func _remember(a: Vector3,b: Vector3) -> void:
	if a.distance_to(b)<0.12:
		return
	var stack: Array = home.scar.get_meta(FAULTS,[])
	stack.append({"a":a,"b":b,"d":a.direction_to(b)})
	while stack.size()>int(cfg.memory_n):
		stack.pop_front()
	home.scar.set_meta(FAULTS,stack)


func _trace(at: Vector3,d: Vector3,reach: float) -> void:
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx() or not at.is_finite():
		return
	var foot := _soil(at)
	if foot.is_empty():
		note("bare",at)
		return
	var points: Array[Vector3] = [foot.position]
	var stride := float(cfg.stride_m)
	var side := axis.cross(UP)
	var bonus := false
	var distance := stride
	var limit := reach
	while distance<=limit+0.001:
		var knot := at+axis*distance+side*(sin(distance*6.0+tracks.size())*0.056)
		var soil := _soil(knot)
		if soil.is_empty():
			break
		var p: Vector3 = soil.position
		var prev: Vector3 = points[-1]
		if absf(prev.y-p.y)>float(cfg.step_m) or not sees(prev+UP*0.15,p+UP*0.15):
			break
		points.append(p)
		if not bonus and _old(p,axis):
			bonus = true
			limit += float(cfg.extra_m)
			note("followed",p)
		distance += stride
	if points.size()<2:
		return
	var path := {"pts":points,"at":0,"d":axis,"start":age,"until":age+float(cfg.live_s),"lost":false}
	tracks.append(path)
	_remember(points.front(),points.back())
	note("crack",points.back())


func _reach() -> float:
	return Tuning.f("combo.crack_roots.reach_m")


func _chip(at: Vector3,paid := false) -> void:
	if not at.is_finite():
		return
	home.scar.mark(at,0.32,"soil")
	var soil := _soil(at)
	var b := soil.get("collider") as Breakable
	if b==null or terrain.has(b.get_instance_id()) or not is_instance_valid(HitQueue.current):
		return
	terrain[b.get_instance_id()] = true
	if not paid:
		var j := minf(float(cfg.tile_cap),budget*float(cfg.tile_k))
		if j>=Breakable.J_MIN:
			HitQueue.current.push_prop(b,at,j,Vector3.DOWN)


func _star(at: Vector3,n: int,reach: float,paid := false) -> void:
	if not at.is_finite():
		return
	_chip(at,paid)
	for i: int in n:
		_trace(at,flat_aim().rotated(UP,TAU*i/n),reach)
	if not tracks.is_empty():
		cue("root_creep",at)


func bolt() -> void:
	var p := throw_body("earth",budget,_hit,_rock)
	if p!=null:
		p.hits = p.bounces+1
		p.can_sever = false


func _rock(t: float,_speed: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO,0.22,PALE,0.19)]
	for i in 12:
		var d := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/12.0)
		var at := d*0.13+Vector3.BACK*(0.062*sin(i*2.4+t*5.0))
		out.append(VoxelShape.cube(at,0.081,ROOT if i%3 else LEAF,0.49))
	return out


func _hit(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.body:
		var f: Fighter = hit.fighter
		if not _eligible(f) or warded(f,hit.dir,hit.at,"earth"):
			return
		_knock(f,hit.part,hit.at,flat_aim())
	var at := ground(hit.at-hit.dir*0.13)
	_star(at,int(cfg.spokes),_reach(),not hit.body)
	splash(hit.at,hit.normal,13,2.31,0.082,[PALE,ROOT,BARK],0.52)


func burst() -> void:
	_star(feet_point(),int(cfg.spokes)+2,float(cfg.burst_m))


func nova() -> void:
	_star(feet_point(),int(cfg.spokes)+4,spec.radius_m)


func beam() -> void:
	super()
	cue("vine_out",ev.tip)


func _held_line() -> void:
	var at := ground(jet.to-jet.dir*0.15)
	if at.is_finite() and sees(jet.from,at+UP*0.22):
		_star(at,5,_reach())
		planted = true


func wall() -> void:
	for foot: Vector3 in row(5,spec.radius_m):
		if not sees(ev.tip,foot+UP*0.42):
			continue
		_trace(foot,flat_aim(),_reach())
		SeamStone.deposit(self,foot-flat_aim()*0.38,Vector3(0.58,0.65,0.39),7.6,Vector3.ZERO)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.36):
		_star(at,int(cfg.spokes),_reach())
		SeamStone.deposit(self,at,Vector3(0.64,1.73,0.63),11.5,Vector3.ZERO,true)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,spec.radius_m)


func _spring(_f: Fighter,at: Vector3) -> void:
	_star(at,int(cfg.spokes),_reach())


func imbue() -> void:
	set_coat(_answer)


func _answer(h: HitEvent,p: VoxelPart) -> void:
	if retired or not is_instance_valid(p):
		return
	coat = 0.0
	initiating_blow = coat_hit(h,p.global_position)
	var d := -h.velocity.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	_trace(feet_point(),d,float(cfg.coat_m))
	splash(p.global_position,UP,8,1.45,0.069,[BARK,LEAF,PALE],0.39)
	note("shed",p)


func _eligible(f: Fighter) -> bool:
	# The return travels on real ground, but a bystander straddling
	# that line did not cause the mantle to answer.
	if spec.form=="imbue" and (initiating_blow.is_empty() or not coat_from(f,initiating_blow)):
		return false
	if f==source or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _knock(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var h := blow(f,p,at,(d+UP*0.19).normalized(),budget,"earth")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",budget<float(cfg.bone_J))
	pay_off(f,d,float(cfg.recoil_mps),{"kind":"plaster","colors":[BARK,LEAF,PALE],"fill":0.28,"size":0.072,
		"sheen":0.65,"top":0.53,"climb_s":0.18,"burn_s":0.41,"linger_s":0.64},"earth")
	note("rock_hit",p)


func _catch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if warded(f,d,p.global_position,"earth"):
		return
	if not struck.has(f.get_instance_id()):
		_knock(f,p,p.global_position,d)
	if not struck.has(f.get_instance_id()):
		return
	caught[f.get_instance_id()] = true
	var span := float(cfg.bind_s)*0.8*Tuning.f("combo.payload_share")*float(home.room.dazes(f))
	if f is Creature:
		if Knockback.guarded(f) or home.room.yields(f)<=0.0 or not RuneTrap.claim_control(f,span):
			return
		uprooted[f.get_instance_id()] = {"f":f,"at":at,"until":age+span}
		note("snag",f)
		return
	var g := hold(f,at,span,{"colors":[ROOT,BARK,LEAF],"strands":2,"width_m":0.048,"turns":1.54})
	if g!=null:
		bindings.append(g)
		note("ankles",g)
		cue("root_grab",at)


func _root_clear(a: Vector3,b: Vector3) -> bool:
	return sees(a,b)


func _scan(q: Dictionary,from: Vector3,to: Vector3) -> void:
	for f: Fighter in others():
		if caught.has(f.get_instance_id()) or not _eligible(f) or f.in_air():
			continue
		var foot := f.torso.global_position
		var close := Geometry3D.get_closest_point_to_segment(Vector3(foot.x,from.y,foot.z),from,to)
		if flat_gap(f,close)>float(cfg.catch_m):
			continue
		var p := brushes(f,close+UP*0.31,float(cfg.catch_m)+0.23) if f is Creature else leg(f)
		if not is_instance_valid(p) or p.global_position.y>close.y+1.09 or not _root_clear(close+UP*0.23,p.global_position):
			continue
		_catch(f,p,close,q.d)


func _reached(_q: Dictionary,_p: Vector3) -> void:
	pass


func _advance(scan: bool) -> void:
	for q: Dictionary in tracks.duplicate():
		if age>=float(q.until) or q.lost:
			tracks.erase(q)
			continue
		var points: Array = q.pts
		var to := mini(points.size()-1,floori((age-float(q.start))*float(cfg.speed_mps)/float(cfg.stride_m)))
		while q.at<to:
			var from: Vector3 = points[q.at]
			var p: Vector3 = points[q.at+1]
			if _soil(p).is_empty() or not _root_clear(from+UP*0.18,p+UP*0.18):
				q.lost = true
				note("blocked",p)
				break
			q.at += 1
			_reached(q,p)
		if scan and not q.lost and q.at>0:
			_scan(q,points[0],points[q.at])


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		retire()
		return
	jet = stream(dt)
	if not jet.is_empty() and not planted:
		_held_line()
	var f := sprung()
	if f!=null and _eligible(f) and sees(trap.at+UP*0.14,f.torso.global_position):
		_spring(f,trap.at)
		trap.clear()
		note("sprung",f)
	var scan := age>=next_scan
	if scan:
		next_scan = age+float(cfg.check_s)
	_advance(scan)
	for id: int in uprooted.keys():
		var q: Dictionary = uprooted[id]
		if not is_instance_valid(q.f) or not q.f.alive or age>=q.until or not is_instance_valid(q.f.torso):
			uprooted.erase(id)
			continue
		var p: VoxelPart = q.f.torso
		var dv: Vector3 = (p.global_position-q.at).slide(UP)*3.2+p.linear_velocity.slide(UP)
		p.apply_central_impulse(-dv.limit_length(dt*float(cfg.grip_mps2))*p.mass)
	bindings = bindings.filter(func(g):return is_instance_valid(g) and not g.done)
	stamps = stamps.filter(func(a):return age<float(a.until))
	if age>=release_at and not rocks.is_empty():
		_fall_cover()


func _fall_cover() -> void:
	for body: Breakable.Piece in rocks:
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			body.freeze = false
			body.set_physics_process(true)
	rocks.clear()


func free_life_bond(f: Fighter) -> bool:
	if uprooted.erase(f.get_instance_id()):
		return true
	for g: Variant in bindings:
		if is_instance_valid(g) and g.f==f and not g.done:
			g.release("rescued")
			return true
	return false


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in tracks:
		if q.lost or q.at==0:
			continue
		var p := Geometry3D.get_closest_point_to_segment(at,q.pts[0],q.pts[q.at])
		if p.distance_to(at)<=r+0.12 and sees(at,p+UP*0.075):
			q.lost = true
			note("burnt",p)
	for g: Variant in bindings:
		if is_instance_valid(g) and not g.done and g.anchor.distance_to(at)<r+0.3:
			g.burn()
			note("burnt",at)
	for id: int in uprooted.keys():
		if at.distance_to(uprooted[id].at)<r+0.36:
			uprooted.erase(id)
	if not trap.is_empty() and at.distance_to(trap.at)<r+0.15:
		trap.clear()


func gust(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<r+p.radius and not p.has_meta(&"crack_gust"):
			p.set_meta(&"crack_gust",true)
			p.vel = p.vel.rotated(UP,0.52 if p.vel.cross(p.pos-at).y>=0.0 else -0.52)
			note("deflected",p.pos)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in tracks:
		if q.at==0 or q.lost:
			continue
		var p := Geometry3D.get_closest_point_to_segment(at,q.pts[0],q.pts[q.at])
		if at.distance_to(p)<float(cfg.catch_m):
			return p
	return Vector3.INF


func retire() -> void:
	if retired:
		return
	super()
	_fall_cover()
	for g: Variant in bindings:
		if is_instance_valid(g) and not g.done:
			g.release("retired")
	tracks.clear()
	bindings.clear()
	uprooted.clear()
	stamps.clear()
	jet.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var start_: Vector3 = jet.from
		var end_: Vector3 = jet.to
		var links := maxi(1,ceili(start_.distance_to(end_)/0.074))
		for j: int in links:
			out.append(VoxelShape.cube(start_.lerp(end_,(j+0.5)/links),0.087,LEAF if j%5==0 else PALE,1.14))
	for q: Dictionary in tracks:
		if q.lost:
			continue
		for i in range(1,int(q.at)+1):
			var a: Vector3 = q.pts[i-1]+UP*0.038
			var b: Vector3 = q.pts[i]+UP*0.038
			var side: Vector3 = q.d.cross(UP)*(1.0 if i%2 else -1.0)
			Ink.line(out,a,b,0.089,DARK,0.18)
			Ink.line(out,a+UP*0.039,b+UP*0.046,0.057,BARK if i%3 else ROOT,0.41)
			if i%3==1:
				Ink.line(out,b,b+side*0.19+UP*0.13,0.042,LEAF,0.83)
				Ink.line(out,b,b-side*0.14+UP*0.074,0.046,ROOT,0.26)
		if q.at>0:
			out.append(VoxelShape.cube(q.pts[q.at]+UP*0.082,0.123,LEAF,0.93))
	if not trap.is_empty():
		for j in 7:
			var d := flat_aim().rotated(UP,j*TAU/7.0)
			Ink.line(out,trap.at+UP*0.051,trap.at+d*0.51+UP*0.051,0.046,LEAF,0.73)
	if coat>0.0 and is_instance_valid(source):
		for p: VoxelPart in RuneTrap.shins_of(source):
			for i in 5:
				var v := Vector3.RIGHT.rotated(UP,i*TAU/5.0)
				out.append(VoxelShape.cube(p.global_position+v*0.136,0.095,BARK if i%2 else LEAF,0.39))
