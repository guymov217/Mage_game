extends "res://scripts/duel/pairs/marrow_cast.gd"
## Necromancy then Alchemy. The spear and the walker's palm affect
## one small patch each. A loose thing keeps its id when it turns.
const Casing := preload("res://scripts/duel/pairs/bone_casing.gd")
var chalk := Casing.new()
var settling := []
var grabbed := 0


func start() -> void:
	chalk.bind(self)
	rig_role = 3
	tint = Casing.MARROW
	super()


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Fingers.BONE,Casing.MARROW],"light":Fingers.IVORY,"sparks":[Casing.GREEN],"n":13}


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	Anatomy.bone(out,Vector3.FORWARD*0.68,Vector3.BACK*0.56,0.127)
	for i in 6:
		var v := UP.rotated(Vector3.FORWARD,i*TAU/6.0+(0.0 if quiet else t*2.1))
		var joint := v*0.18+Vector3.FORWARD*0.17
		Anatomy.bone(out,joint,Vector3.FORWARD*0.64,0.083,Fingers.BONE)
		Anatomy.bone(out,joint,joint+Vector3.BACK*0.31+v*0.043,0.077,Casing.MARROW)
	return out


func _mark(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var contact := Casing.Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
	settling.append({"f":f,"p":p,"lp":p.to_local(at),"plate":contact,"due":age+0.04})


func _watch_section(h: HitEvent,f: Fighter,p: VoxelPart,cells: int,data: Dictionary) -> void:
	h.set_meta(&"chalk_owner",get_instance_id())
	super(h,f,p,cells,data)


func rider(f: Fighter,p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	if spec.form=="imbue" and f.get_instance_id()==grabbed and chalk.wand(f,face,true):
		return
	_mark(f,p,face)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var who: Fighter = null
		if source.grabbed_by is Wizard:
			who = source.grabbed_by.f
		elif source.grabbed_by is Fighter:
			who = source.grabbed_by
		if _live_foe(who):
			grabbed = who.get_instance_id()
			_reply = coat_grab(who,source.torso.global_position)
			coat = 0.0
			note("shed")
	super()


func _settle(q: Dictionary) -> void:
	var f: Fighter = q.f if is_instance_valid(q.f) else null
	var p: VoxelPart = q.p if is_instance_valid(q.p) else null
	if not _live_foe(f) or p==null or p.severed or p.missing or p.fighter!=f:
		return
	var at := p.to_global(q.lp)
	var original: Dictionary = q.plate
	if not original.is_empty():
		if not Casing.Forge.attached(original):
			return
		if not original.ad.on[original.ci]:
			var other := Casing.Forge.pick(f,p,at,float(cfg.plate_m)*f.S,false)
			if other.is_empty() or not is_same(original.ad,other.ad):
				return
			original = other
	chalk.dress(f,p,at,false,original)


func on_surface(hit: Dictionary,_k: float) -> void:
	var prop := SolidPieces.breakable_of(hit.get("collider"))
	if is_instance_valid(prop):
		chalk.panel(prop,hit.at,hit.dir,false)


func setup_site(q: Dictionary) -> void:
	if spec.form!="nova":
		return
	var a: Vector3 = q.at+UP*0.21
	for p: SolidPieces.Piece in court.solid.live():
		if p.pos.distance_to(a)<=float(q.r) and sees(a,p.pos+UP*0.044):
			chalk.convert(p,false)


func update_site(q: Dictionary,_dt: float) -> void:
	if spec.form!="wall":
		return
	var mid: Vector3 = q.at+UP*0.97
	for p: SolidPieces.Piece in court.solid.live():
		if p.state!=SolidPieces.FLY or p.energy:
			continue
		var at := p.pos if p.prev==p.pos else Geometry3D.get_closest_point_to_segment(mid,p.prev,p.pos)
		var rel := at-mid
		if absf(rel.y)>1.08+p.radius or absf(rel.dot(flat_aim()))>0.171+p.radius:
			continue
		if absf(rel.dot(flat_aim().cross(UP)))<=0.59+p.radius and sees(mid,at):
			chalk.convert(p,true)


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand or Fingers.buried(self,body.global_position):
		if age>=body.release_at or not body.used_hand:
			body.retire()
		return
	var target := choose(body)
	if target==null:
		return
	var pt := collar(body,target)
	if not pt.is_finite() or not body.pursue(pt,dt,float(cfg.step_mps),float(cfg.claw_m)):
		return
	if rake(body,target,pt):
		body.used_hand = true
		body.release_at = age+0.42
		_mark(target,body.grip_part,pt)
	else:
		body.retire()


func _after_guard(_dt: float) -> void:
	chalk.tick()
	for q: Dictionary in settling.duplicate():
		if age>=float(q.due):
			settling.erase(q)
			_settle(q)


func extra() -> bool:
	return not settling.is_empty() or chalk.active() or super()


func _leave() -> void:
	settling.clear()
	chalk.clear()


func _cancel(at: Vector3,r: float,action: String) -> void:
	for q: Dictionary in settling.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp))<=r+0.28:
			settling.erase(q)
			note(action,at)
	chalk.touch(at,r,action)


func unmake(at: Vector3,r: float) -> void:
	if not retired:
		_cancel(at,r,"undone")
		disperse(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if not retired and school=="life":
		_cancel(at,r,"life")


func bone_blow(at: Vector3,r: float,energy: float) -> void:
	if not retired and energy>=float(cfg.fracture_J):
		chalk.touch(at,r,"blunt")


func _site_art(out: Array,at: Vector3,r: float,t: float,primed: bool) -> void:
	var d := flat_aim()
	var side := d.cross(UP)
	var tall := spec.form in ["raise","wall"] and not primed
	var width := 0.46 if spec.form=="wall" else minf(1.47,r*0.68)
	for i in 7:
		var h := 0.18 if primed else (1.71 if tall else 0.54)
		var a := at+side*(i-3)*width/3.0+UP*0.07
		var b := a+UP*h*(0.84+0.073*cos(t*1.44+i))+d*0.21
		Anatomy.bone(out,a,b,0.097)
		for s: float in [-1.0,1.0]:
			var rib := a.lerp(b,0.56)
			Anatomy.bone(out,rib,rib+side*s*0.137+UP*0.29*h,0.068,Fingers.BONE)
		out.append(VoxelShape.cube(b,0.096,Casing.MARROW,0.37))


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	for hand: Vector3 in hands:
		for n in 4:
			var pt := hand+body.face.cross(UP)*(n-1.5)*0.067
			Anatomy.bone(out,pt,pt+body.face*0.18,0.076,Casing.MARROW)
			out.append(VoxelShape.cube(pt+body.face*0.19,0.081,Fingers.IVORY,0.51))


func _extras(out: Array) -> void:
	chalk.paint(out)
