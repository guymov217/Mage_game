extends "res://scripts/duel/pairs/buried_iron.gd"
## A steel slug first dents or lodges. The announced destination is
## a real, visible iron face with room for the entire travelling rig.
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Weld := preload("res://scripts/duel/pairs/weld_joint.gd")
var transfers := {}
var attempted := {}
var reserved := []


func start() -> void:
	accents = Lip.JADE
	outer = DEEP
	super()


func _face(prop: Breakable,origin: Vector3) -> Dictionary:
	if not is_instance_valid(prop) or prop.is_queued_for_deletion() or not prop.is_inside_tree() or not court.is_ancestor_of(prop) or prop.broken or not prop.kind in Iron.METAL or prop.get_world_3d()!=get_world_3d():
		return {}
	var box := Growth.box_of(prop)
	if box.get_volume()<float(cfg.iron_m3) or box.size.y<0.74:
		return {}
	var target := origin.clamp(box.position,box.end).lerp(box.get_center(),0.16)
	var ray := PhysicsRayQueryParameters3D.create(origin,target,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or SolidPieces.breakable_of(hit.collider)!=prop or absf(hit.normal.y)>0.32:
		return {}
	var at: Vector3 = hit.position+hit.normal*0.037
	if at.distance_to(origin)>Tuning.f("space.max_range"):
		return {}
	return {"prop":prop,"face":at,"normal":hit.normal,"volume":box.get_volume()}


func _find_exit(f: Fighter,base: Vector3) -> Dictionary:
	var choices := []
	for prop: Breakable in Breakable.all:
		if spec.form=="burst" and prop in reserved:
			continue
		var q := _face(prop,f.torso.global_position)
		if not q.is_empty():
			choices.append(q)
	choices.sort_custom(func(a,b):return float(a.volume)>float(b.volume))
	for q: Dictionary in choices:
		for gap: float in [0.64,0.94,1.23,1.53,1.79]:
			var p: Vector3 = Vector3(q.face.x,base.y,q.face.z)+q.normal.slide(UP).normalized()*gap
			var to := Path._floor(self,p)
			if not to.is_finite() or absf(to.y-base.y)>0.18 or base.distance_to(to)>Tuning.f("space.max_range"):
				continue
			if not Path.clear(self,f,base,to,float(cfg.rise_m)) or not sees(to+UP*0.91,q.face):
				continue
			reserved.append(q.prop)
			q["to"] = to
			return q
	return {}


func rider(f: Fighter,p: VoxelPart,face: Vector3,d: Vector3,k: float) -> void:
	super(f,p,face,d,k)
	var id := f.get_instance_id()
	if attempted.has(id) or not Trip.allowed(self,f):
		return
	attempted[id] = true
	var base := ground(f.torso.global_position)
	if not base.is_finite():
		return
	var q := _find_exit(f,base)
	if q.is_empty():
		note("no_iron",id)
		return
	q.merge({"id":id,"f":f,"base":base,"due":age+float(cfg.tell_s),"passed":false,"tile":{},"met":false})
	transfers[id] = q
	note("anchor",q.prop)
	note("mouth",q.to)
	cue("charge_hum_rise",q.to)


func _valid(q: Dictionary) -> bool:
	if not is_instance_valid(q.prop) or not is_instance_valid(q.f) or not eligible(q.f) or not mobile(q.f) or DuelDodge.passing(q.f) or not is_instance_valid(q.f.torso):
		return false
	var face := _face(q.prop,q.to+UP*0.97)
	return not face.is_empty() and (face.face-q.face).slide(UP).length()<0.31 and face.normal.dot(q.normal)>0.91


func _send_body(q: Dictionary) -> bool:
	var f: Fighter = q.f
	var base := ground(f.torso.global_position)
	if not base.is_finite() or flat_gap(f,q.base)>float(cfg.mouth_m) or absf(base.y-q.to.y)>0.18:
		return false
	if not Trip.allowed(self,f) or not sees(f.torso.global_position,q.face) or not Path.clear(self,f,base,q.to,float(cfg.rise_m)):
		return false
	if Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,float(cfg.run_s)+float(cfg.hold_s)):
		return false
	var hit := {"f":f,"base":base,"to":q.to,"rise":float(cfg.rise_m),"bone":{}}
	Path.move(self,hit)
	q.passed = true
	q["end"] = age+float(cfg.run_s)
	q["speed"] = minf(float(home.room.limits().dv_mps),float(cfg.exit_mps)*clampf(spec.power,0.65,1.1))
	q["way"] = -q.normal.slide(UP).normalized()
	q["fast"] = 0.0
	# A brief horizontal impulse lets the solver make the actual contact.
	# The gate never writes a wound merely because the rig was moved.
	var dv := Knockback._cap(f,q.way*q.speed-f.torso.linear_velocity.slide(UP))
	for limb: RigidBody3D in Path.limbs(f):
		limb.apply_central_impulse(dv*limb.mass)
	q["tile"] = Weld.worn(f,q.face,2.07*f.S)
	note("pass",f.get_instance_id())
	cue("bubble_out",q.to+UP)
	return true


func _meet(q: Dictionary) -> Dictionary:
	var f: Fighter = q.f
	var best := {}
	var gap := float(cfg.contact_m)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze:
			continue
		var local := p.to_local(p.global_position+q.way*0.68)
		var at := p.to_global(local.clamp(-p.half_ext,p.half_ext))
		var ray := PhysicsRayQueryParameters3D.create(p.global_position,at+q.way*gap,MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or SolidPieces.breakable_of(hit.collider)!=q.prop or hit.normal.dot(q.normal)<0.81:
			continue
		var dist := at.distance_to(hit.position)
		if dist<=gap:
			best = {"p":p,"at":at}
			gap = dist
	return best


func _attached_iron(q: Dictionary) -> bool:
	if not Weld.intact(q.tile) or q.tile.p.fighter!=q.f or q.tile.ad.mat not in Iron.METAL or q.tile.ad.has("forge_owner"):
		return false
	for ad: Dictionary in q.tile.p.get_meta(&"armor",[]):
		if is_same(ad,q.tile.ad):
			return is_instance_valid(ad.node) and not ad.node.is_queued_for_deletion()
	return false


func _toward(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if age>=float(q.end) or not sees(f.torso.global_position,q.face):
		transfers.erase(q.id)
		return
	if q.met:
		if not _attached_iron(q) or Weld.point(q.tile).distance_to(q.face)>float(cfg.pull_m):
			transfers.erase(q.id)
			return
		var p: VoxelPart = q.tile.p
		var dv: Vector3 = (q.face-Weld.point(q.tile)).limit_length(0.29)*4.3-p.linear_velocity
		p.apply_central_impulse(dv.limit_length(float(cfg.magnet_mps2)*dt)*p.mass)
		return
	q.fast = maxf(float(q.fast),f.torso.linear_velocity.dot(q.way))
	var hit := _meet(q)
	if hit.is_empty():
		carry(f,q.way*float(q.speed),float(cfg.draw_mps2),dt)
		return
	q.met = true
	if float(q.fast)>=float(cfg.min_mps):
		var transfer := Knockback.body_mass(f)*float(q.fast)*0.15
		var h := blow(f,hit.p,hit.at,-q.way,minf(budget*float(cfg.crash_k),transfer),"metal")
		if h!=null:
			h.set_meta(&"school_trial",true)
			h.set_meta(&"bone_safe",true)
			eats(h,float(cfg.pit_m)*0.67)
			note("crash",hit.p)
	cue("brand_clang",hit.at)
	splash(hit.at,-q.way,14,2.73,0.06,[accents,STEEL])
	if _attached_iron(q):
		q.end = age+float(cfg.hold_s)
		note("stuck",q.tile.p)
	else:
		transfers.erase(q.id)


func upkeep(dt: float) -> void:
	super(dt)
	for q: Dictionary in transfers.values():
		if not _valid(q):
			transfers.erase(q.id)
			note("lost_iron",q.id)
		elif q.passed:
			_toward(q,dt)
		elif age>=float(q.due) and not _send_body(q):
			transfers.erase(q.id)
			note("escaped",q.id)


func fold_mouths() -> Array:
	var out := []
	for q: Dictionary in transfers.values():
		out.append(q.base+UP*0.13)
		out.append(q.to+UP*0.67)
		out.append(q.face)
	return out


func _break_route(at: Vector3,r: float) -> void:
	for q: Dictionary in transfers.values():
		for p: Vector3 in [q.base+UP*0.13,q.to+UP*0.67,q.face]:
			if at.distance_to(p)<=r+0.57 and sees(at,p):
				transfers.erase(q.id)
				note("sealed",q.id)
				break


func spark(at: Vector3,r: float) -> void:
	_break_route(at,r)
	super(at,r)


func arcane(at: Vector3,r: float) -> void:
	_break_route(at,r)


func extra() -> bool:
	return super() or not transfers.is_empty()


func stop_all() -> void:
	transfers.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("c7fbef"),1.02)
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in transfers.values():
		if not q.passed:
			Lip.lip(out,q.base+UP*0.073,UP,0.57,t,0.98)
		Lip.lip(out,q.to+UP*0.93,-q.normal,0.52,t,0.97)
		if q.met and _attached_iron(q):
			Ink.line(out,Weld.point(q.tile),q.face,0.095,Lip.JADE,1.07)
		var side: Vector3 = q.normal.cross(UP).normalized()
		for i in range(-2,3):
			var at: Vector3 = q.face+side*i*0.15
			var end: Vector3 = q.to+UP*0.92+side*i*0.21
			var mid := at.lerp(end,0.5)+UP*(0.14+0.076*i+sin(t*3.2)*0.044)
			Ink.line(out,at,mid,0.044,STEEL,0.78)
			Ink.line(out,mid,end,0.044,Lip.JADE,0.92)
