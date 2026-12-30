extends "res://scripts/duel/pairs/force_order.gd"
## The shove is the billable hit. The well later steers the displaced
## body toward a fixed point in space. A sideways step changes the vector.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fff9ef")
const PURPLE := Color("9950de")
const HOLD := &"ord_snap_well"
var reply := {}
var wells := {}
var centre := Vector3.INF


func release_look() -> Dictionary:
	return {"chunks":[PURPLE,WHITE],"sparks":[WHITE,PURPLE],"light":WHITE,"n":12}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var other: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if other is Fighter:
			reply = coat_grab(other,source.torso.global_position)
			coat = 0.0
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


func nova() -> void:
	centre = source.torso.global_position
	super()


func burst() -> void:
	centre = ev.tip.move_toward(ev.lock_point,minf(float(cfg.beam_m),ev.tip.distance_to(ev.lock_point)))
	super()


func _anchor(at: Vector3) -> Vector3:
	if spec.form in ["nova","burst"] and centre.is_finite() and sees(at,centre):
		return centre
	if spec.form=="imbue":
		return source.torso.global_position
	var best := INF
	var tip := at
	for site: Dictionary in sites:
		var pt: Vector3 = site.at+UP*0.74
		var gap := pt.distance_to(at)
		if gap<best and sees(at,pt):
			tip = pt
			best = gap
	return tip


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _live(p) or _touched.has(f.get_instance_id()):
		return false
	var id := f.get_instance_id()
	var loc := _anchor(at)
	wells[id] = {"f":f,"at":loc,"id":id,"end":age+0.21,"paid":false,"pull":false,
		"ready":age+Tuning.f("combo.arcane_gravity.delay_s"),"beam":spec.form=="beam","k":k,"given":0.0}
	if not super(f,p,at,d,k):
		wells.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func under(f: Fighter,at: Vector3) -> void:
	if wells.has(f.get_instance_id()):
		wells[f.get_instance_id()].at = at+UP*0.46


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if not _allowed(f) or not wells.has(f.get_instance_id()):
		return
	var q: Dictionary = wells[f.get_instance_id()]
	if q.paid:
		return
	q.paid = true
	note("well",q.at)


func _free(f: Fighter) -> bool:
	if not _allowed(f) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.holding!=null or f.state!="stand" or f.torso.freeze or f.has_meta(&"floor_door_cast") or RuneTrap.has_status(f,"rooted"):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func sustain(f: Fighter,dt: float) -> void:
	if not wells.has(f.get_instance_id()) or not _free(f):
		return
	var q: Dictionary = wells[f.get_instance_id()]
	if not q.paid or not q.beam:
		return
	var axis: Vector3 = ray.dir.slide(UP).normalized()
	var gain := minf(float(cfg.beam_mps2)*dt,float(cfg.beam_cap)-float(q.given))
	if gain>0.0 and not axis.is_zero_approx():
		_impulse(f,axis*gain)
		q.given += gain


func _impulse(f: Fighter,v: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and p.fighter==f and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(v*p.mass)


func _release(q: Dictionary,why: String) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(HOLD) and q.f.get_meta(HOLD)==self:
		q.f.remove_meta(HOLD)
	wells.erase(q.id)
	note(why,q.id)


func _travel(q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.f) or not _allowed(q.f) or (not q.paid and age>=float(q.end)):
		_release(q,"missed")
		return
	if not q.paid:
		return
	var f: Fighter = q.f
	if q.beam:
		if held>=0.0:
			return
		q.beam = false
		q.ready = age+Tuning.f("combo.arcane_gravity.delay_s")
	var mid := f.torso.global_position
	var delta: Vector3 = (q.at-mid).slide(UP)
	var radius := float(cfg.well_m)
	if spec.form=="nova":
		radius = float(cfg.nova_m)+0.78
	if delta.length()>radius or absf(mid.y-q.at.y)>float(cfg.rise_m) or not sees(mid,q.at):
		_release(q,"escaped")
		return
	if age<float(q.ready):
		return
	if not _free(f):
		_release(q,"braced")
		return
	var stop := float(cfg.stop_m) if spec.form not in ["nova","imbue"] else 0.87
	if delta.length()<=stop:
		_release(q,"centred")
		return
	var direction := delta.normalized()
	var flank := direction.cross(UP)*float(cfg.width_m)
	for side: int in [-1,1]:
		var start_ := mid+flank*side
		if not sees(mid,start_) or not sees(start_,q.at+flank*side):
			_release(q,"braced")
			return
	if not q.pull:
		var span := float(cfg.pull_s)*clampf(home.room.dazes(f),0.0,1.0)
		if f.has_meta(HOLD) or Tuning.i("combo.zone_control_hits")<1 or span<0.06 or not RuneTrap.claim_control(f,span):
			_release(q,"braced")
			return
		q.end = age+span
		q.pull = true
		f.set_meta(HOLD,self)
		cue("hand_close",q.at)
	if age>=float(q.end) or not f.has_meta(HOLD) or f.get_meta(HOLD)!=self:
		_release(q,"spent")
		return
	var wanted := minf(float(cfg.pull_mps),(delta.length()-stop)*8.0)
	var closing := f.torso.linear_velocity.dot(direction)
	var power := Tuning.f("combo.payload_share")*clampf(sqrt(float(q.k)*spec.power),0.47,1.0)
	var dv := minf(maxf(0.0,wanted-closing),float(cfg.pull_mps2) * f.plumb_response()*power*dt)
	if dv>0.0:
		_impulse(f,direction*dv)
		note("snap",direction)


func advance(dt: float) -> void:
	_return_hit()
	for q: Dictionary in wells.values():
		_travel(q,dt)


func cancel_at(at: Vector3,r: float,school: String) -> void:
	if school=="space" and is_instance_valid(source) and source.torso.global_position.distance_to(at)<=r+0.63:
		coat = 0.0
		reply.clear()
	for q: Dictionary in wells.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var body: Vector3 = q.f.torso.global_position
		if (q.at.distance_to(at)<=r+0.36 and sees(at,q.at)) or (body.distance_to(at)<=r+0.58 and sees(at,body)):
			_release(q,"released")


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if not retired and school=="levitation":
		cancel_at(at,r,school)
	super(school,at,r,energy,origin)


func clear_objects() -> void:
	reply.clear()
	for q: Dictionary in wells.values():
		_release(q,"released")


func active() -> bool:
	return not reply.is_empty() or not wells.is_empty()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		var rim_axis: Vector3 = flat_aim().cross(UP).normalized()
		for post: Dictionary in sites:
			var fall := clampf(age/maxf(0.01,float(post.ready)),0.0,1.0)
			var rim: Vector3 = post.at+UP*(2.08-0.41*fall)
			for side_id: int in [-1,1]:
				var lip := rim+rim_axis*side_id*0.424
				var throat := rim+rim_axis*side_id*0.14-UP*0.29
				Ink.line(out,lip,throat,0.11,PURPLE,1.14)
				Ink.line(out,throat,rim-UP*0.62,0.068,WHITE,1.11)
				var bead := lip.lerp(throat,fposmod(t*1.6,1.0))
				out.append(VoxelShape.cube(bead,0.131,WHITE,1.13))
			Ink.line(out,rim-rim_axis*0.43,rim+rim_axis*0.43,0.091,WHITE,0.87)
	for q: Dictionary in wells.values():
		if not q.paid or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var prev: Vector3 = q.at
		for i in 18:
			var d := Vector3.RIGHT.rotated(UP,i*0.72+t*4.2)
			var tip: Vector3 = q.at+d*(0.047+i*0.028)+UP*(0.26-i*0.025)
			Ink.line(out,prev,tip,0.069,PURPLE if i%4 else WHITE,1.13)
			prev = tip
		var mid: Vector3 = q.f.torso.global_position
		for i in 5:
			var u := (i+fmod(t*5.0,1.0))/5.0
			var point := mid.lerp(q.at,u if q.pull else 1.0-u)
			Ink.line(out,point,point.move_toward(q.at if q.pull else mid,0.16),0.061,PURPLE if q.pull else WHITE,1.07)
