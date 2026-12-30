extends "res://scripts/duel/pairs/force_order.gd"
## A paid force hit lends one body a straight glide. Cancel gravity
## per attached part only during that glide. Never freeze input, remove
## contacts, or turn a nearby surface into a collision by proximity.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fff9fe")
const LILAC := Color("bd9dff")
var waiting := {}
var rides := {}
var reply := {}
var bumped := {}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source:
		super(p,hit,k)


func _free(f: Fighter) -> bool:
	if not _allowed(f) or f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.holding!=null:
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	if RuneTrap._roots.has(f.get_instance_id()):
		return false
	for n: Node in get_tree().get_nodes_in_group(&"pair_grips"):
		if n.get("f")==f and not n.get("done"):
			return false
	return true


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or _touched.has(f.get_instance_id()):
		return false
	var id := f.get_instance_id()
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	if spec.form=="wall" and f.torso.linear_velocity.slide(UP).length()>0.68:
		axis = -f.torso.linear_velocity.slide(UP).normalized()
	elif spec.form=="rune":
		axis = UP
	waiting[id] = {"f":f,"p":p,"axis":axis,"born":age,"k":k}
	if not super(f,p,at,d,k):
		waiting.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func deliver(f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if not waiting.has(id) or waiting[id].p!=p or not _live(p) or p.fighter!=f:
		return
	var q: Dictionary = waiting[id]
	waiting.erase(id)
	if not _free(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.08 or not RuneTrap.claim_control(f,span):
		return
	var a := Knockback.com(f)
	var pace := minf(float(home.room.limits().dv_mps),float(cfg.glide_mps)*clampf(sqrt(float(q.k)*spec.power),0.58,1.0))
	q.merge({"last":a,"origin":a,"end":age+span,"m":0.0,"pace":pace,"peak":0.0,"track":[a],"read":age})
	rides[id] = q
	cue("snow_wind",a)
	note("drift",id)
	if spec.form=="imbue" and is_instance_valid(source) and source.alive and not Knockback.guarded(source):
		var retreat: Vector3 = -q.axis
		if sees(source.torso.global_position,source.torso.global_position+retreat*0.83):
			var dv := Knockback._cap(source,retreat*float(cfg.escape_mps))
			for limb: VoxelPart in source.parts:
				if _live(limb) and not limb.freeze:
					limb.apply_central_impulse(dv*limb.mass)
			note("escape",source.get_instance_id())


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _return_hit() -> void:
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,hit):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func sustain(f: Fighter,dt: float) -> void:
	var id := f.get_instance_id()
	if rides.has(id):
		var q: Dictionary = rides[id]
		q.pace = minf(minf(float(cfg.cap_mps),float(home.room.limits().dv_mps)),float(q.pace)+dt*float(cfg.beam_mps2))
		note("driven",id)


func _bump(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float) -> void:
	if not _allowed(f) or bumped.has(f.get_instance_id()) or not _live(p) or p.fighter!=f or warded(f,d,at,"arcane"):
		return
	var h := blow(f,p,at,d,j,"arcane")
	if h!=null:
		bumped[f.get_instance_id()] = true
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.bump_m))
		note("slam",p)


func _contacting(q: Dictionary,axis: Vector3,speed: float) -> bool:
	var f: Fighter = q.f
	if speed<float(cfg.min_mps):
		return false
	var j := minf(budget*float(cfg.slam_k),Knockback.body_mass(f)*speed*0.128)
	for p: VoxelPart in f.parts:
		if not _live(p) or not p.contact_monitor or p.freeze:
			continue
		for collider: Node3D in p.get_colliding_bodies():
			var pt: Vector3
			if collider is VoxelPart:
				var peer := collider as VoxelPart
				if not _live(peer) or peer.fighter==f or not is_instance_valid(peer.fighter) or (peer.global_position-p.global_position).dot(axis)<=0.0:
					continue
				if not _allowed(peer.fighter):
					return true
				pt = p.to_global(p.to_local(peer.global_position).clamp(-p.half_ext,p.half_ext))
				if not sees(pt,peer.global_position):
					return true
				_bump(peer.fighter,peer,pt,axis,j*0.71)
			elif collider is CollisionObject3D and collider.collision_layer&MASK:
				var edge := p.global_position+axis*(p.half_ext.length()+0.13)
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position,edge,MASK))
				if hit.is_empty() or hit.collider!=collider or hit.normal.dot(axis)> -0.49:
					continue
				pt = hit.position
				var prop := SolidPieces.breakable_of(collider)
				if is_instance_valid(prop) and not prop.broken:
					prop.struck(pt,minf(j,8.4),axis)
			else:
				continue
			_bump(f,p,pt,-axis,j)
			cue("impact_stone",pt)
			splash(pt,-axis,11,1.91,0.056,[WHITE,LILAC],0.9)
			return true
	return false


func _drift(id: int,dt: float) -> void:
	var q: Dictionary = rides[id]
	if not is_instance_valid(q.f) or not _free(q.f):
		rides.erase(id)
		note("released",id)
		return
	var f: Fighter = q.f
	var at := Knockback.com(f)
	var v := Knockback.com_velocity(f)
	var axis: Vector3 = q.axis
	if _contacting(q,axis,float(q.peak)):
		rides.erase(id)
		note("stopped",id)
		return
	q.m += at.distance_to(q.last)
	q.last = at
	var left := Tuning.f("levitation.max_drift_m")-float(q.m)
	var floor_ := ground(at,5.0)
	if left<=0.03 or age>=float(q.end) or not floor_.is_finite() or at.y-floor_.y>float(cfg.top_m):
		rides.erase(id)
		note("settled",id)
		return
	var factor := clampf(float(home.room.yields(f)),0.0,1.0)
	var pace := minf(float(q.pace)*factor,left*10.0)
	var along := v.dot(axis)
	# No sideways correction. A teammate's real impulse can change
	# the flight. Only support against gravity and the paid axis persist.
	var change := axis*(pace-along)
	if axis!=UP:
		change.y = clampf((q.origin.y+0.11-at.y)*7.0,-1.1,1.1)-v.y
	var dv := change.limit_length(float(cfg.accel_mps2)*dt*factor)
	q.peak = maxf(maxf(0.0,float(q.peak)-8.0*dt),along)
	if not f is Creature:
		f.jump_t = maxf(f.jump_t,dt*2.1)
	for p: VoxelPart in f.parts:
		if _live(p) and not p.freeze:
			var offset := UP*f.gravity*p.gravity_scale*dt*factor
			p.apply_central_impulse((dv+offset)*p.mass)
	if age>=float(q.read):
		q.track.append(at)
		q.read = age+0.057
		told["travel"] = q.m


func advance(dt: float) -> void:
	_return_hit()
	for id: int in waiting.keys():
		if age-float(waiting[id].born)>0.24:
			waiting.erase(id)
	for id: int in rides.keys():
		_drift(id,dt)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	for table: Dictionary in [rides,waiting]:
		for id: int in table.keys():
			var f: Fighter = table[id].f
			if is_instance_valid(f) and is_instance_valid(f.torso) and is_instance_valid(brushes(f,at,r+0.38)) and sees(at,f.torso.global_position):
				table.erase(id)
				note("dropped" if school=="gravity" else "swallowed",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="gravity":
		cancel_at(at,r,school)
	else:
		super(school,at,r,energy,from)


func active() -> bool:
	return not rides.is_empty() or not waiting.is_empty() or not reply.is_empty()


func clear_objects() -> void:
	rides.clear()
	waiting.clear()
	reply.clear()


func picture(out: Array,_t: float) -> void:
	for q: Dictionary in rides.values():
		var x: Vector3 = q.axis.cross(UP).normalized()
		if x.is_zero_approx():
			x = flat_aim().cross(UP)
		var points: Array = q.track
		for j in range(1,points.size()):
			for side: int in [-1,0,1]:
				var a: Vector3 = points[j-1]+x*side*0.28
				var b: Vector3 = points[j]+x*side*0.28
				Ink.line(out,a,b,0.048,LILAC if side else WHITE,0.92)
		for i in 3:
			var tip: Vector3 = q.last+q.axis*(0.19-i*0.137)
			Ink.line(out,tip-x*0.26,tip+q.axis*0.13,0.052,WHITE,0.81)
			Ink.line(out,tip+x*0.26,tip+q.axis*0.13,0.052,LILAC,0.91)
