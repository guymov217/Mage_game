extends "res://scripts/duel/pairs/plate_arc.gd"
## An electric hit owns one short lift. The body follows visible grounded
## iron by impulses. Losing sight or removing iron leaves only the lift.
const Air := preload("res://scripts/duel/pairs/sky_lift.gd")
var drifters := []


func release_look() -> Dictionary:
	return {"chunks":[GOLD,VIOLET],"sparks":[WHITE,GOLD],"light":GOLD,"n":12}


func _free(f: Fighter) -> bool:
	if not eligible(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) or RuneTrap._roots.has(f.get_instance_id()):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func after_burn(f: Fighter,_p: VoxelPart,linked: bool) -> void:
	if not _free(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	var share := Tuning.f("combo.chain_link_share" if linked else "combo.payload_share")
	var span := Tuning.f("levitation.hang_s")*share*clampf(home.room.dazes(f),0.0,1.0)
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if span<0.12 or not RuneTrap.claim_control(f,span):
		return
	drifters.append({"f":f,"y":f.torso.global_position.y,"next":age,"end":age+span,"at":Vector3.INF,
		"prop":null,"plate":null,"rod":false,"jolted":false,"scale":clampf(home.room.yields(f),0.0,1.0)})
	note("floating",f.get_instance_id())


func _pin(q: Dictionary,pt: Vector3) -> void:
	var best := Tuning.f("combo.lt_lev.seek_m")
	q.at = Vector3.INF
	q.prop = null
	q.plate = null
	q.rod = false
	if spec.form=="raise" and not posts.is_empty():
		var rod: Vector3 = posts[0]+UP*1.05
		if pt.distance_to(rod)<best and sees(pt,rod):
			q.at = rod
			q.rod = true
			best = pt.distance_to(rod)
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or b.kind not in Iron.METAL or b.get_world_3d()!=get_world_3d():
			continue
		var at := Iron.nearest(self,pt,[{"prop":b,"at":Growth.box_of(b).get_center()}],best)
		if at.is_finite() and at.distance_to(pt)<best:
			q.at = at
			q.prop = b
			q.rod = false
			best = pt.distance_to(at)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==q.f or f is Creature or not f.alive or not f.on_ground or DuelDodge.passing(f) or not f.is_inside_tree() or f.get_world_3d()!=get_world_3d():
			continue
		var part := plate(f)
		if is_instance_valid(part) and part.global_position.distance_to(pt)<best and sees(pt,part.global_position):
			q.at = part.global_position
			q.plate = part
			q.prop = null
			q.rod = false
			best = pt.distance_to(q.at)
	q.next = age+float(cfg.scan_s)


func _valid(q: Dictionary,a: Vector3) -> bool:
	if q.rod:
		if posts.is_empty():
			return false
	elif is_instance_valid(q.plate):
		var p: VoxelPart = q.plate
		if not is_instance_valid(p.fighter) or not p.fighter.alive or not p.fighter.on_ground or DuelDodge.passing(p.fighter) or plate(p.fighter)!=p or not p.is_inside_tree() or p.get_world_3d()!=get_world_3d():
			return false
		q.at = p.global_position
	elif is_instance_valid(q.prop):
		if q.prop.broken or not q.prop.is_inside_tree() or q.prop.get_world_3d()!=get_world_3d() or q.prop.kind not in Iron.METAL:
			return false
		q.at = Iron.nearest(self,a,[{"prop":q.prop,"at":Growth.box_of(q.prop).get_center()}],Tuning.f("combo.lt_lev.seek_m"))
	else:
		return false
	if not q.at.is_finite() or a.distance_to(q.at)>Tuning.f("combo.lt_lev.seek_m") or not sees(a,q.at):
		return false
	if Wire.GroundArc.stop(court,a,q.at).is_finite():
		q.jolted = true
		q.end = age
		note("grounded",q.at)
		return false
	return true


func _connect(q: Dictionary,p: VoxelPart,a: Vector3) -> void:
	var f: Fighter = q.f
	var d: Vector3 = q.at.direction_to(a)
	if d.is_zero_approx():
		d = flat_aim()
	q.jolted = true
	if warded(f,d,a,"lightning"):
		return
	var share := Tuning.f("combo.chain_link_share")
	var h := blow(f,p,a,d,budget*float(cfg.hit_k)*share,"lightning","burn")
	if h==null:
		return
	h.charge_e = float(cfg.charge)*share
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(share))
	var kick := Knockback._cap(f,d.slide(UP)*float(cfg.snap_mps)*float(q.scale))
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.freeze and not limb.missing and not limb.severed:
			limb.apply_central_impulse(kick*limb.mass)
	note("jolt",p.part_name)
	cue("fuse_spit",a)
	splash(a,UP,13,3.3,0.064,[GOLD,VIOLET])


func tick_images(dt: float) -> void:
	for q: Dictionary in drifters.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _free(q.f):
			drifters.erase(q)
			continue
		var f: Fighter = q.f
		var a := f.torso.global_position
		var top := minf(float(cfg.lift_m),Tuning.f("levitation.max_drift_m"))
		var rise := clampf((float(q.y)+top-a.y)*4.0,0.0,1.86)
		if not sees(a,a+UP*1.16):
			rise = 0.0
		Air._drive(f,rise*float(q.scale),dt,true)
		if q.jolted:
			continue
		if age>=float(q.next):
			_pin(q,a)
		if not _valid(q,a):
			q.at = Vector3.INF
			continue
		var axis: Vector3 = (q.at-a).slide(UP).normalized()
		var wanted := Tuning.f("combo.lt_lev.drift_mps")*float(q.scale)
		var gain := clampf(wanted-f.torso.linear_velocity.dot(axis),0.0,dt*float(cfg.pull_mps2))
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
				p.apply_central_impulse(axis*p.mass*gain)
		note("iron",q.at)
		var nearest := brushes(f,q.at,float(cfg.touch_m))
		if is_instance_valid(nearest):
			var pt := nearest.to_global(nearest.to_local(q.at).clamp(-nearest.half_ext,nearest.half_ext))
			if sees(pt,q.at):
				_connect(q,nearest,pt)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	super(school,at,r,energy,from_)
	if school not in ["earth","gravity"]:
		return
	for q: Dictionary in drifters.duplicate():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var p: Vector3 = q.f.torso.global_position
		if p.distance_to(at)<r+0.31 and sees(at,p):
			drifters.erase(q)
			note("released",school)


func lingering() -> bool:
	return not drifters.is_empty()


func end_images() -> void:
	drifters.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in drifters:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position
		for i in 4:
			var spin := 0.0 if quiet else age*4.41
			var n := Vector3.RIGHT.rotated(UP,spin+TAU*i/4.0)
			var b := a+n*0.39
			Ink.line(out,b-UP*0.55,b+UP*0.24,0.043,VIOLET,0.91)
			Ink.line(out,b+UP*0.24,b+UP*0.37-n*0.104,0.051,GOLD,1.24)
		if q.at.is_finite() and not q.jolted:
			flash(out,a,q.at,GOLD,1.26,3)
	if spec.form=="raise":
		for post: Vector3 in posts:
			Ink.line(out,post,post+UP*1.74,0.101,SKY,0.78)
			for j: int in [-1,1]:
				Ink.line(out,post+UP*1.46,post+UP*1.84+flat_aim().cross(UP)*0.18*j,0.059,GOLD,1.18)
