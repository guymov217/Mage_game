extends "res://scripts/duel/pairs/door_cast.gd"
## A legal Space aperture feeds a socket in the closest real surface.
## The socket, selected limb and later release all refer to that face.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var roots := []
var tethers := {}
var proposed := {}


func _face(at: Vector3) -> Dictionary:
	var best := float(cfg.root_m)
	var found := {}
	var world := get_world_3d().direct_space_state
	for y: float in [0.97,0.43]:
		var a := at+UP*y
		for i in 12:
			var d := flat_aim().rotated(UP,TAU*i/12.0)
			var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(a,a+d*best,MASK))
			if hit.is_empty() or absf(hit.normal.y)>0.28 or not hit.collider is StaticBody3D:
				continue
			var point: Vector3 = hit.position
			var normal: Vector3 = hit.normal
			best = a.distance_to(point)
			found = {"body":hit.collider,"point":point,"out":normal,"tip":point+normal*0.067}
	return found


func _attached(socket: Dictionary) -> bool:
	if socket.is_empty():
		return false
	if socket.has("stem"):
		return roots.has(socket.stem) and Hedge.living(self,socket.stem)
	if not is_instance_valid(socket.body) or socket.body.is_queued_for_deletion() or not socket.body.is_inside_tree():
		return false
	var a: Vector3 = socket.tip
	var b: Vector3 = socket.point-socket.out*0.095
	var test := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	return not test.is_empty() and test.collider==socket.body and test.position.distance_to(socket.point)<0.045


func exit_vector(at: Vector3) -> Vector3:
	proposed = _face(at)
	var outward: Vector3 = flat_aim() if proposed.is_empty() else proposed.out
	var side := outward.cross(UP).normalized()
	for d: Vector3 in [side,-side,outward,-outward]:
		var v := d.slide(UP).normalized()*float(cfg.approach_m)+UP*(0.32 if proposed.is_empty() else float(cfg.side_h))
		if Mouth.clear(self,at,at+v,0.31) and (proposed.is_empty() or sees(at+v,proposed.tip)):
			return v
	return UP*float(cfg.drop_m)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var count := marks.size()
	super(at,r,k,wait,single)
	if marks.size()==count:
		return
	var q: Dictionary = marks.back()
	q["socket"] = proposed
	q["binds"] = not proposed.is_empty()
	note("socket" if q.binds else "open_floor",q.at)


func _limb(f: Fighter,q: Dictionary) -> VoxelPart:
	if q.binds:
		if not _attached(q.socket) or flat_gap(f,q.socket.point)>float(cfg.reach_bind_m):
			return null
		return brushes(f,q.socket.tip,float(cfg.root_m))
	return brushes(f,q.at+UP*0.47,float(q.r)+0.68) if f is Creature else leg(f)


func _strike_gate(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f,q.single) or struck.has(id) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := _limb(f,q)
		if not is_instance_valid(p) or p.fighter!=f or p.severed or p.freeze or p.missing:
			continue
		var root: Vector3 = q.socket.tip if q.binds else q.exit
		var a := p.to_global(p.to_local(root).clamp(-p.half_ext,p.half_ext))
		if not sees(q.exit,a) or not sees(root,a) or Mouth.guarded(self,f,q.gate,a,"space"):
			continue
		var d: Vector3 = q.exit.direction_to(a)
		var h := blow(f,p,a,d,budget*float(cfg.hit_k)*float(q.k),"nature")
		if h==null:
			continue
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*sqrt(float(q.k)))
		var push := d if not q.binds else f.torso.global_position.direction_to(root)
		pay_off(f,push,float(cfg.push_mps)*sqrt(float(q.k)),Lip.mark(false),"nature")
		note("pressure",id)
		note("limb",p)
		q["end_at"] = a
		if spec.form=="imbue":
			note("returned",id)
		cue("root_snap",a)
		if not q.binds or not mobile(f) or Tuning.i("combo.zone_control_hits")<1:
			continue
		var span := float(cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
		if span<=0.06:
			continue
		var knot := hold(f,root,span,{"limbs":[p],"colors":[Hedge.BARK,Hedge.LEAF,Hedge.GOLD],"slow":0.0,"width_m":0.058,"turns":2.27})
		if knot==null:
			continue
		tethers[id] = {"f":f,"part":p,"socket":q.socket,"knot":knot,"exit":q.exit}
		note("pinned",id)


func unfold(q: Dictionary) -> void:
	if q.binds and not _attached(q.socket):
		note("lost",q.at)
		return
	if spec.form in ["wall","raise"]:
		q.end = age+float(cfg.hedge_s)
		var count := roots.size()
		Hedge.add(self,q.at,0.44,2.51 if spec.form=="raise" else 1.54,age,float(cfg.grow_s),q.end)
		if roots.size()>count:
			q["stem"] = roots.back()
		if not q.binds and roots.size()>count:
			q.socket = {"point":q.at+UP*0.41,"tip":q.at+UP*0.48,"stem":roots.back(),"out":flat_aim()}
			q.binds = true
	_strike_gate(q)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read and spec.form in ["wall","raise"]:
		_strike_gate(q)


func closed(q: Dictionary) -> void:
	if q.has("stem"):
		roots.erase(q.stem)


func _untie(id: int,why: String) -> void:
	var q: Dictionary = tethers[id]
	tethers.erase(id)
	if is_instance_valid(q.knot) and not q.knot.done:
		q.knot.release(why)
	note(why,id)


func after(_dt: float) -> void:
	roots = roots.filter(func(q):return Hedge.living(self,q))
	if roots.is_empty():
		Hedge.detach(self)
	for id: int in tethers.keys():
		var q: Dictionary = tethers[id]
		if not _attached(q.socket) or not is_instance_valid(q.knot) or q.knot.done or not is_instance_valid(q.f) or not eligible(q.f):
			_untie(id,"loose")
		elif not is_instance_valid(q.part) or q.part.severed or q.part.missing or q.part.fighter!=q.f or not sees(q.socket.tip,q.part.global_position):
			_untie(id,"loose")


func flame(at: Vector3,r: float) -> void:
	Hedge.sever(self,at,at+UP*0.13,r,"burnt")
	for id: int in tethers.keys():
		var q: Dictionary = tethers[id]
		var tip: Vector3 = q.socket.tip
		var end_at: Vector3 = q.part.global_position if is_instance_valid(q.part) else tip
		var a := Geometry3D.get_closest_point_to_segment(at,tip,end_at)
		if a.distance_to(at)<=r+0.21 and sees(at,a):
			_untie(id,"burnt")
	for q: Dictionary in fields.duplicate():
		if q.binds and q.socket.tip.distance_to(at)<=r+0.27 and sees(at,q.socket.tip):
			finish(q)


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for id: int in tethers.keys():
		if tethers[id].exit.distance_to(at)<=r+0.62 and sees(at,tethers[id].exit):
			_untie(id,"sealed")


func fold_mouths() -> Array:
	var mouths := []
	for q: Dictionary in tethers.values():
		mouths.append(q.exit)
	return mouths


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	return Hedge.stop(self,p,cut)


func busy() -> bool:
	return super() or not tethers.is_empty() or not roots.is_empty()


func retire() -> void:
	for id: int in tethers.keys():
		_untie(id,"spent")
	Hedge.detach(self)
	roots.clear()
	super()


func _vine(out: Array,a: Vector3,b: Vector3,t: float) -> void:
	var side := a.direction_to(b).cross(UP).normalized()
	var last := a
	for j in range(1,13):
		var u := j/12.0
		var pt := a.lerp(b,u)+(side*sin(u*16.0+t*2.4)+UP*cos(u*11.0+t))*sin(PI*u)*0.12
		Ink.line(out,last,pt,0.057,Hedge.BARK if j%3 else Hedge.JADE)
		if j%2:
			Ink.line(out,pt,pt+UP*0.11+side*(0.093 if j%4==1 else -0.093),0.053,Hedge.LEAF,0.75)
		last = pt


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("e1ff73"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	Hedge.draw(self,out,t)
	for q: Dictionary in fields+marks:
		if q.binds:
			Lip.lip(out,q.socket.tip,q.socket.out,0.27,t,0.91)
			_vine(out,q.exit,q.socket.tip,t)
		elif q.has("end_at"):
			_vine(out,q.exit,q.end_at,t)
	for q: Dictionary in tethers.values():
		if is_instance_valid(q.part):
			_vine(out,q.socket.tip,q.part.global_position,t)
