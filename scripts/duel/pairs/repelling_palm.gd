extends "res://scripts/duel/pairs/force_order.gd"
## Repel nearby iron by a limited material impulse. A protected ally
## keeps their original pace. No magnetic force exists on bare cloth.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbff")
var reply := {}
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Plate := preload("res://scripts/duel/pairs/plate_arc.gd")
const STEEL := Color("9fb3c8")
var poles := {}
var angles := {}
var sparks := []
var aligned := true


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f) or spec.form in ["bolt","beam","burst","nova"]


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


func release_look() -> Dictionary:
	return {"chunks":[WHITE,STEEL],"light":WHITE,"sparks":[Art.LILAC,STEEL],"n":12}


func _bind(f: Fighter,ally: bool) -> bool:
	var p := Plate.plate(f)
	if not aligned or p==null:
		return false
	var id := f.get_instance_id()
	poles[id] = {"id":id,"f":f,"p":p,"ally":ally,"end":age+float(cfg.pole_s),
		"anchor":age,"next":age,"drive":float(cfg.total_mps),"start":age}
	note("guarded" if ally else "aligned",id)
	cue("brand_clang",p.global_position)
	return true


func help(f: Fighter) -> bool:
	return friend(f) and _bind(f,true)


func clothe() -> void:
	_bind(source,true)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	if not friend(f):
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	return true


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if _allowed(f) and not friend(f):
		_bind(f,false)


func sustain(f: Fighter,dt: float) -> void:
	var q: Dictionary = poles.get(f.get_instance_id(),{})
	if not q.is_empty():
		q.end = minf(float(q.start)+float(cfg.pole_s)*1.3,float(q.end)+dt)


func _push_off(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if q.ally or float(q.drive)<=0.0 or f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or RuneTrap._roots.has(q.id):
		return
	var a: Vector3 = q.p.global_position
	if age>=float(q.anchor):
		q.anchor = age+float(cfg.scan_s)
		var sites_ := []
		for actor: Fighter in Growth.bodies():
			if actor==f or not is_instance_valid(actor) or not actor.alive or not actor.is_inside_tree() or actor.get_world_3d()!=get_world_3d() or DuelDodge.passing(actor):
				continue
			var iron := Plate.plate(actor)
			if iron!=null:
				sites_.append({"at":iron.global_position})
		for prop: Breakable in Breakable.all:
			if is_instance_valid(prop) and prop.is_inside_tree() and prop.get_world_3d()==get_world_3d() and not prop.broken and prop.kind in Iron.METAL:
				sites_.append({"at":Growth.box_of(prop).get_center(),"prop":prop})
		q["point"] = Iron.nearest(self,a,sites_,Tuning.f("metal.home_range"))
	var b: Vector3 = q.get("point",Vector3.INF)
	if not b.is_finite() or not sees(a,b):
		return
	var n := (a-b).slide(UP).normalized()
	var strength := clampf(1.0-a.distance_to(b)/Tuning.f("metal.home_range"),0.0,1.0)
	var up := minf(float(q.drive),dt*float(cfg.gain_mps2)*strength)
	var gain := clampf(float(cfg.drive_mps)-f.torso.linear_velocity.dot(n),0.0,up)
	if gain<=0.0 or n.is_zero_approx():
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			p.apply_central_impulse(n*gain*p.mass)
	q.drive -= gain
	note("repelled",n*gain)


func _deflect(p: SolidPieces.Piece,origin: Vector3,shield_holder: Fighter,dt: float) -> bool:
	if p.state!=SolidPieces.FLY or p.vel.length_squared()<0.05 or p.caster==shield_holder or p.has_meta(&"catcher_hold"):
		return false
	if shield_holder!=null and is_instance_valid(p.caster):
		var slot := int(p.caster.memory.get("summoner",-1)) if p.caster is Creature else p.caster.slot
		if slot>=0 and (slot==shield_holder.slot or SpellHits.teammate(slot,shield_holder)):
			return false
	var v := p.vel.normalized()
	var rel := origin-p.pos
	if rel.length()>Tuning.f("metal.home_range") or rel.dot(v)<=0.0 or not sees(origin,p.pos):
		return false
	var gap := rel.slide(v)
	if gap.length()>float(cfg.pass_m)+p.radius:
		return false
	var side := -gap.normalized()
	if side.is_zero_approx():
		side = v.cross(UP).normalized()
	var axis := v.cross(side)
	var room := deg_to_rad(float(cfg.turn_deg))-float(angles.get(p.id,0.0))
	if room<=0.0001 or axis.is_zero_approx():
		return false
	var turn := minf(room,dt*deg_to_rad(float(cfg.turn_deg_s)))
	if not angles.has(p.id):
		sparks.append({"a":origin,"b":p.pos,"born":age})
		cue("brand_clang",p.pos)
	angles[p.id] = float(angles.get(p.id,0.0))+turn
	p.vel = p.vel.rotated(axis.normalized(),turn)
	note("deflected",p.id)
	return true


func _active_pole(q: Dictionary) -> bool:
	if not aligned or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or Plate.plate(q.f)!=q.p:
		return false
	if q.f==source:
		return coat>0.0
	return q.ally==friend(q.f) and _allowed(q.f)


func advance(dt: float) -> void:
	_return_hit()
	sparks = sparks.filter(func(x):return age-float(x.born)<0.22)
	for q: Dictionary in poles.values():
		if not _active_pole(q):
			poles.erase(q.id)
		else:
			_push_off(q,dt)
	if not aligned or (poles.is_empty() and sites.is_empty()):
		return
	for p: SolidPieces.Piece in court.solid.live():
		if p.school!="metal" and not p.mat.begins_with("metal"):
			continue
		var moved := false
		for q: Dictionary in poles.values():
			if _deflect(p,q.p.global_position,q.f,dt):
				moved = true
				break
		if moved or p.caster==source:
			continue
		for site: Dictionary in sites:
			if age>=float(site.ready) and _deflect(p,site.at+UP*0.93,source,dt):
				break


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	for q: Dictionary in poles.values():
		if _live(q.p) and at.distance_to(q.p.global_position)<r+0.41 and sees(at,q.p.global_position):
			poles.erase(q.id)
			note("discharged",q.id)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	cancel_at(at,r,"lightning")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=p.radius+r and sees(at,p.pos):
			aligned = false
	for q: Dictionary in sites.duplicate():
		var mid: Vector3 = q.at+UP*0.93
		if mid.distance_to(at)<r+0.48 and sees(at,mid):
			sites.erase(q)
			note("discharged",mid)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	super(school,at,r,power,from_)
	if school=="lightning":
		spark(at,r)


func clear_objects() -> void:
	poles.clear()
	angles.clear()
	sparks.clear()
	reply.clear()


func active() -> bool:
	return not reply.is_empty() or not poles.is_empty() or not sparks.is_empty()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		# Paired iron wedges push outward from each charging hand.
		var pole_axis := flat_aim().cross(UP)
		for post: Dictionary in sites:
			var pole_mid: Vector3 = post.at+UP*1.06
			for sign_: int in [-1,1]:
				var pole_dir := pole_axis*float(sign_)
				var jaw_at := pole_mid+pole_dir*(0.58+0.083*sin(t*5.73))
				for tilt: int in [-1,1]:
					var lip_at := pole_mid+pole_dir*0.19+UP*(0.51*tilt)
					Ink.line(out,jaw_at,lip_at,0.15,STEEL,0.78)
					Ink.line(out,lip_at,lip_at+pole_dir*0.23,0.107,WHITE,0.97)
				out.append(VoxelShape.cube(jaw_at,0.216,WHITE,1.01))
	for q: Dictionary in poles.values():
		if not _live(q.p):
			continue
		var a: Vector3 = q.p.global_position
		for i in 4:
			var n := Vector3.RIGHT.rotated(UP,TAU*i/4.0+t*2.85)
			var b := a+n*0.44
			for j: int in [-1,1]:
				Ink.line(out,b,b-n*0.14+UP*0.16*j,0.071,STEEL,0.93)
				Ink.line(out,b+n*0.12,b+UP*0.14*j,0.054,WHITE,1.24)
	for q: Dictionary in sparks:
		var b: Vector3 = q.a.lerp(q.b,0.46)+UP*0.26
		Ink.line(out,q.a,b,0.049,STEEL,0.78)
		Ink.line(out,b,q.b,0.058,WHITE,1.14)
