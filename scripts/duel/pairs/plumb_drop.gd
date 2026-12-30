extends "res://scripts/duel/pairs/gravity_cast.gd"
## A marked landing can stamp a patch on a plate. A loose bead on
## unarmoured tissue never counts as a plate for jump or pull checks.
const LeadLease := preload("res://scripts/duel/pairs/lead_lease.gd")
var lead := LeadLease.new()
var steps := {}
var sagged := false


func start() -> void:
	court.hits.landed.connect(lead.confirm)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return LeadLease.Garden.opponent(self,f) and super(f,single)


func release_look() -> Dictionary:
	return {"chunks":[LeadLease.DARK,LeadLease.GREY,LeadLease.GOLD],"sparks":[LeadLease.GOLD,LeadLease.SHINE],"light":LeadLease.GOLD,"n":11}


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	lead.watch(self,h,f,p,before)
	return h


func lead_multiplier(f: Fighter,ground_check := false) -> float:
	var q: Dictionary = lead.worn.get(f.get_instance_id(),{})
	if not lead.live(self,q) or q.cell.is_empty() or (ground_check and (age>=float(q.drag) or not mobile(f))):
		return 1.0
	return float(cfg.gravity_k)


func _yield_wall(q: Dictionary) -> void:
	if sagged or spec.form!="wall":
		return
	var world := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(q.at+UP*0.15,q.at-UP*0.12,MASK)
	var first := world.intersect_ray(ray)
	if first.is_empty() or not first.collider is Breakable:
		return
	var b := first.collider as Breakable
	if b.broken or b.family not in ["wall","battlement"] or not is_instance_valid(b.whole_shape) or not b.whole_shape.shape is BoxShape3D:
		return
	var box := b.whole_shape
	var size: Vector3 = (box.shape as BoxShape3D).size
	if absf(box.global_basis.y.dot(UP))<0.97:
		return
	# Only a genuinely unsupported panel falls. Never remove an
	# anchored wall on the strength of a cast beside it.
	for i: int in [-1,0,1]:
		var low := box.to_global(Vector3(i*size.x*0.42,-size.y*0.5,0.0))
		var check := PhysicsRayQueryParameters3D.create(low+UP*0.051,low-UP*0.41,MASK,[b.get_rid()])
		if not world.intersect_ray(check).is_empty():
			return
	sagged = true
	b.collapse(first.position,-UP,minf(budget*Tuning.f("combo.payload_share"),float(cfg.fold_cap)))
	note("unsupported")


func opened(q: Dictionary) -> void:
	q["prints"] = []
	q["soft"] = float(q.r)*Tuning.f("combo.payload_share")
	_yield_wall(q)
	note("soft_lead",q.at)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	var layer := ground(q.at)
	if not layer.is_finite() or absf(layer.y-q.at.y)>0.13:
		finish(q)
		return
	for f: Fighter in others():
		if not eligible(f,q.single) or f.in_air() or flat_gap(f,q.at)>float(q.soft) or not mobile(f):
			continue
		var id := f.get_instance_id()
		var foot := ground(f.torso.global_position)
		if not foot.is_finite() or absf(foot.y-q.at.y)>0.16 or not sees(q.at+UP*0.17,foot+UP*0.25):
			continue
		if q.seen.has(id) and q.seen[id].distance_to(foot)<0.35:
			continue
		q.seen[id] = foot
		q.prints.append(foot)
		if q.prints.size()>6:
			q.prints.pop_front()
		# Rejected, blocked and landed primary attempts all use the
		# direct path only. The floor serves genuine late crossings.
		if struck.has(id) or blocked.has(id) or age-float(q.t)<0.17:
			continue
		var span := control(f,float(cfg.step_s))
		if span>0.0:
			steps[id] = {"f":f,"end":age+span,"field":q}
			note("dent",id)


func after(_dt: float) -> void:
	lead.step(self,false)
	for id: int in steps.keys():
		var q: Dictionary = steps[id]
		if age>=float(q.end) or not fields.has(q.field) or not eligible(q.f) or not mobile(q.f) or q.f.in_air() or flat_gap(q.f,q.field.at)>float(q.field.soft):
			steps.erase(id)
		elif q.f.slow_timer<0.03:
			q.f.slow(0.07,float(cfg.step_pace))


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	lead.undo(self,at,r)
	for q: Dictionary in marks.duplicate():
		if at.distance_to(q.at)<=r+float(q.r) and sees(at,q.at+UP*0.14):
			marks.erase(q)
			note("undone",q.at)
	for q: Dictionary in fields.duplicate():
		if at.distance_to(q.at)<=r+float(q.soft) and sees(at,q.at+UP*0.14):
			finish(q)
			note("undone",q.at)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school=="levitation" and energy>0.0:
		lead.undo(self,at,r,true)


func busy() -> bool:
	return super() or not lead.pending.is_empty() or not lead.worn.is_empty()


func retire() -> void:
	lead.clear(self)
	steps.clear()
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.086),1,288)
		var ray_scroll := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*3.36
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.106+(0.017 if ray_lit else 0.0),Color("fff9dd") if ray_lit else Color("ffe6a3"),1.37 if ray_lit else 0.96))
	if marks.is_empty():
		Chart.paint(self,out)
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)
		var top: Vector3 = q.at+UP*float(cfg.drop_m)
		var bead: Vector3 = top.lerp(q.at+UP*0.18,0.35 if q.lifted else u*u)
		LeadLease.Ink.line(out,top,bead,0.052,LeadLease.SHINE,0.75)
		for i in 16:
			var v := Vector3.RIGHT.rotated(UP,TAU*i/16.0)
			var foot: Vector3 = q.at+UP*0.039+v*float(q.r)
			LeadLease.Ink.line(out,foot,foot-v*(0.23 if i%2 else 0.37),0.083,LeadLease.GOLD if not q.lifted else Chart.GEM,1.11)
			out.append(VoxelShape.cube(bead+v*0.215,0.15,LeadLease.GREY if i%2 else LeadLease.DARK,0.38))
		out.append(VoxelShape.cube(bead,0.37,LeadLease.DARK,0.24))
		out.append(VoxelShape.cube(bead-UP*0.22,0.15,LeadLease.GOLD,0.88))
	for q: Dictionary in fields:
		var size := float(q.soft)/3.15
		for i in range(-3,4):
			for j in range(-3,4):
				if i*i+j*j>10:
					continue
				var at: Vector3 = q.at+Vector3(i*size,0.038,j*size)
				var sunk: bool = q.prints.any(func(p):return p.distance_to(at)<size*0.92)
				out.append(VoxelShape.cube(at-UP*(0.025 if sunk else 0.0),size*0.96,LeadLease.DARK if sunk else (LeadLease.GREY if (i+j)%2 else LeadLease.SHINE),0.13,1.0,0.18))
	lead.draw(self,out)
