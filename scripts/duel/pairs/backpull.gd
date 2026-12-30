extends "res://scripts/duel/pairs/force_order.gd"
## Time reverses the old hit along one straight axis. Cover remains
## physical. Undo only the speed lent by this hand, never player input.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("ad74e7")
const GOLD := Color("ffc95b")
var seals := {}
var pulling := {}
var reply := {}
var bumped := {}


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,GOLD],"light":VIOLET,"sparks":[GOLD,VIOLET],"n":15}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var id := f.get_instance_id()
	seals[id] = {"f":f,"at":at,"axis":axis,"k":k,"bound":true,"due":age+Tuning.f("combo.time.replay_s")}
	note("anchor",at)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _receipt() -> void:
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not coat_from(f,hit) or not _allowed(f):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func _free(f: Fighter) -> bool:
	if not _allowed(f) or Knockback.guarded(f) or f.state!="stand" or is_instance_valid(f.grabbed_by) or f.holding!=null:
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	return true


func _kick(f: Fighter,dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if _live(p) and not p.freeze:
			p.apply_central_impulse(dv*p.mass)


func _bump(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not _allowed(f) or not _live(p) or bumped.has(f.get_instance_id()) or warded(f,d,at,"arcane"):
		return
	var h := blow(f,p,at,d,budget*k*float(cfg.bump_k),"arcane")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.bump_m))
		bumped[f.get_instance_id()] = true
		note("bump",at)


func _replay(q: Dictionary) -> void:
	var share := Tuning.f("combo.payload_share")*float(q.k)
	var speed := minf(Tuning.f("combo.max_push"),float(cfg.drag_mps)*share)*clampf(spec.power,0.67,1.0)
	cue("hand_close",q.at)
	if not q.bound:
		note("forward",q.at)
		for f: Fighter in others():
			if not _free(f) or (spec.form=="imbue" and f!=q.f):
				continue
			var p := brushes(f,q.at,float(cfg.spot_m))
			if _live(p) and sees(q.at,p.global_position) and not warded(f,q.axis,p.global_position,"arcane"):
				_bump(f,p,p.global_position,q.axis,share)
				_kick(f,q.axis*speed*clampf(home.room.yields(f),0.0,1.0))
				break
		return
	if not is_instance_valid(q.f) or not _free(q.f):
		return
	var f: Fighter = q.f
	var delta: Vector3 = (q.at-f.torso.global_position).slide(UP)
	if delta.length()<0.19 or delta.length()>float(cfg.link_m):
		return
	var axis := delta.normalized()
	if warded(f,-axis,f.torso.global_position,"arcane"):
		return
	speed *= clampf(home.room.yields(f),0.0,1.0)
	speed = minf(speed,float(home.room.limits().dv_mps))
	_kick(f,axis*speed)
	pulling[f.get_instance_id()] = {"f":f,"axis":axis,"at":q.at,"end":age+float(cfg.drag_s),"lent":speed,"k":share}
	note("yanked",axis*speed)


func _stop(id: int,brake: bool) -> void:
	var q: Dictionary = pulling[id]
	pulling.erase(id)
	if brake and is_instance_valid(q.f) and _free(q.f):
		var paid := clampf(q.f.torso.linear_velocity.dot(q.axis),0.0,float(q.lent))
		_kick(q.f,-q.axis*paid)


func _slide(id: int,dt: float) -> void:
	var q: Dictionary = pulling[id]
	if not is_instance_valid(q.f) or not _free(q.f):
		_stop(id,false)
		return
	var f: Fighter = q.f
	var approach: float = (q.at-f.torso.global_position).dot(q.axis)
	var rate := maxf(0.0,f.torso.linear_velocity.dot(q.axis))
	if approach<=0.12+rate*dt or age>=float(q.end):
		_stop(id,approach<=0.12+rate*dt)
		note("finished",id)
		return
	for p: VoxelPart in f.parts:
		if not _live(p) or not p.contact_monitor or p.freeze:
			continue
		for collider: Node3D in p.get_colliding_bodies():
			if collider is VoxelPart:
				var peer := collider as VoxelPart
				if not _live(peer) or peer.fighter==f or not _allowed(peer.fighter) or (peer.global_position-p.global_position).dot(q.axis)<=0.0:
					continue
				_bump(peer.fighter,peer,peer.global_position,q.axis,q.k)
			elif collider is CollisionObject3D and collider.collision_layer&MASK:
				var edge: Vector3 = p.global_position+q.axis*(p.half_ext.length()+0.16)
				var contact := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position,edge,MASK))
				if contact.is_empty() or contact.collider!=collider or contact.normal.dot(q.axis)> -0.47:
					continue
				var prop := SolidPieces.breakable_of(collider)
				if is_instance_valid(prop) and not prop.broken:
					prop.struck(contact.position,minf(float(q.k)*budget*0.27,10.0),q.axis)
			else:
				continue
			_bump(f,p,p.global_position,-q.axis,q.k)
			_stop(id,true)
			note("stopped",id)
			return


func advance(dt: float) -> void:
	_receipt()
	for id: int in pulling.keys():
		_slide(id,dt)
	for id: int in seals.keys():
		var q: Dictionary = seals[id]
		if age>=float(q.due):
			seals.erase(id)
			_replay(q)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	for id: int in seals.keys():
		var q: Dictionary = seals[id]
		if q.at.distance_to(at)>r+0.56 or not sees(q.at,at):
			continue
		if school=="space":
			q.bound = false
			note("unbound",id)
		elif school=="chaos":
			seals.erase(id)
			note("scrambled",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="chaos":
		cancel_at(at,r,school)
	super(school,at,r,energy,from)


func active() -> bool:
	return not seals.is_empty() or not pulling.is_empty() or not reply.is_empty()


func clear_objects() -> void:
	reply.clear()
	seals.clear()
	pulling.clear()


func picture(out: Array,t: float) -> void:
	for q: Dictionary in seals.values():
		var u := 1.0-clampf((float(q.due)-age)/Tuning.f("combo.time.replay_s"),0.0,1.0)
		for i in 3:
			var side: Vector3 = q.axis.cross(UP).rotated(q.axis,t+i*TAU/3.0)
			var tip: Vector3 = q.at+side*(0.44-0.24*u)
			var head: Vector3 = tip+q.axis*(0.25 if q.bound else -0.25)
			Ink.line(out,head,tip-side*0.12,0.063,VIOLET,0.84)
			Ink.line(out,head,tip+side*0.12,0.063,GOLD,1.14)
	for q: Dictionary in pulling.values():
		if is_instance_valid(q.f) and sees(q.at,q.f.torso.global_position):
			Ink.line(out,q.at,q.f.torso.global_position,0.057,GOLD,1.17)
