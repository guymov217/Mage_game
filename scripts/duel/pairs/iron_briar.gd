extends "res://scripts/duel/pairs/root_gate.gd"
## These roots only grip the plate. The wearer always keeps their feet.
## If a cut or lightning wins the race no voxel has changed hands yet.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Loose := preload("res://scripts/duel/pairs/loose_plate.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const STEEL := Color("9fb3c8")
const GREEN := Color("8cf283")
const SAP := Color("ffe493")
var straps := []
var knots := []
var seized := {}
var roots := []
var scraps := {}
var next_sweep := 0.0
var drained := false


func release_look() -> Dictionary:
	return {"chunks":[Leaf.BARK[0],STEEL,Leaf.LEAVES[2]],"light":GREEN,"sparks":[SAP,STEEL],"n":14}


func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite() and sees(ev.tip,spot+UP*0.14):
		posts.append(spot)
		next_post = age+float(cfg.arm_s)
		_plant(spot)
		cue("root_snap",spot)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
		return
	if spec.form=="beam" and struck.has(f.get_instance_id()):
		var site := ground(f.torso.global_position)
		if site.is_finite() and sees(from,site+UP*0.28):
			_lace(f,site)
		return
	super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var a: Vector3 = q.road[-1]
	_plant(a)
	var radius := float(cfg.burst_m if q.full else cfg.tip_m)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or flat_gap(f,a)>radius:
			continue
		var p := _shin(f,a)
		if p!=null and sees(a+UP*0.15,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)


func _tell(f: Fighter,d: Vector3,speed: float) -> void:
	var look := Hand.print_of()
	look.colors = [STEEL,SAP,GREEN]
	pay_off(f,d,speed,look,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	var foot := ground(f.torso.global_position)
	if foot.is_finite() and sees(f.torso.global_position,foot+UP*0.11):
		_plant(foot)
		_lace(f,foot)


func _plant(a: Vector3) -> void:
	if drained or roots.size()>=8:
		return
	for q: Dictionary in roots:
		if a.distance_to(q.at)<0.32:
			return
	roots.append({"at":a,"born":age,"until":age+float(cfg.knot_s)})


func _bramble(a: Vector3) -> Vector3:
	var pt := a+UP*0.46
	var best := float(cfg.bush_m)
	var side := flat_aim().cross(UP)
	var tip := pt+side*1.43
	if not sees(pt,tip) or not ground(tip,1.04).is_finite():
		tip = pt
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind!="wood" or not court.is_ancestor_of(b) or b.global_position.distance_to(a)>best+2.1:
			continue
		var box := Growth.box_of(b)
		var edge := pt.clamp(box.position,box.end)
		var delta := edge-pt
		if delta.length()<best and delta.length()>0.59 and sees(pt,edge-delta.normalized()*0.37):
			tip = edge-delta.normalized()*0.37
			best = delta.length()
	return tip


func _lace(f: Fighter,a: Vector3) -> void:
	if drained or not valid(f) or f is Creature:
		return
	var id := f.get_instance_id()
	var cap := Tuning.i("combo.nature_metal.plates")
	var n := int(seized.get(id,0))
	if n>=cap:
		return
	var candidates := []
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not ClashSound.is_metal(ad.mat) or Fighter._cosmetic(ad.id) or ad.has("forge_owner") or not ad.get("anvil",{}).is_empty():
				continue
			var ci: int = ad.on.find(1)
			if ci<0 or not is_instance_valid(ad.node):
				continue
			var pt := p.to_global(ad.pts[ci])
			var gap := a.distance_to(pt)
			if gap>float(cfg.lace_m) or not sees(a+UP*0.133,pt):
				continue
			candidates.append({"ad":ad,"p":p,"f":f,"ci":ci,"lp":ad.pts[ci],"gap":gap})
	candidates.sort_custom(func(x,y):return x.gap<y.gap)
	var knot := _bramble(a)
	for gear: Dictionary in candidates:
		if not Forge.take(self,gear,true):
			continue
		var point: Vector3 = gear.p.to_global(gear.lp)
		if not sees(knot,point):
			Forge.release(self,gear)
			continue
		var time := Tuning.f("combo.nature_metal.strip_s")
		straps.append({"gear":gear,"at":point,"knot":knot,"due":age+time+0.14*n,"born":age})
		n += 1
		seized[id] = n
		note("laced",gear.p)
		if n>=cap or spec.form=="beam":
			break


func _loose(q: Dictionary,why: String) -> void:
	Forge.release(self,q.gear)
	straps.erase(q)
	if not retired:
		note("unlaced",why)


func _haul(q: Dictionary) -> void:
	var gear: Dictionary = q.gear
	if not Forge.live(self,gear) or not valid(gear.f) or not gear.ad.on[gear.ci]:
		_loose(q,"shed")
		return
	var at: Vector3 = gear.p.to_global(gear.lp)
	q.at = at
	if at.distance_to(q.knot)>float(cfg.lace_m)+float(cfg.bush_m) or not sees(q.knot,at):
		_loose(q,"cover")
		return
	if age<float(q.due):
		return
	var plate := Loose.new()
	var d := at.direction_to(q.knot)
	if not plate.drop(self,gear.f,gear.p,gear.ad,d):
		plate.free()
		_loose(q,"empty")
		return
	_loose(q,"snapped")
	plate.linear_velocity = d*float(cfg.plate_mps)
	knots.append({"body":plate,"at":q.knot,"until":age+float(cfg.knot_s),"settled":false})
	splash(at,d,10,2.26,0.051,[STEEL,SAP],0.63)
	cue("brand_clang",at)
	note("stripped",plate.get_instance_id())


func _magnet(q: Dictionary) -> void:
	if age>=float(q.until) or not is_instance_valid(q.body) or q.body.is_queued_for_deletion() or q.body.reclaimed or not q.body._installed():
		knots.erase(q)
		return
	var plate: Loose = q.body
	var delta: Vector3 = q.at-plate.global_position
	if not sees(plate.global_position,q.at):
		knots.erase(q)
		return
	plate.linear_velocity = (delta*9.51).limit_length(float(cfg.plate_mps))+UP*0.117
	plate.angular_velocity *= 0.94
	if not q.settled and delta.length()<0.34:
		q.settled = true
		note("conducting",plate.get_instance_id())


func iron_knots() -> Array:
	var points := []
	for q: Dictionary in knots:
		if q.settled and age<float(q.until) and is_instance_valid(q.body) and not q.body.is_queued_for_deletion() and not q.body.reclaimed and q.body._installed():
			points.append(q.body.global_position)
	return points


func _gather(a: Vector3) -> void:
	for b: Variant in Breakable.pieces:
		if not is_instance_valid(b) or not b is Breakable.Piece or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b) or b.freeze:
			continue
		if scraps.has(b.get_instance_id()) or b.collision_layer==0 or b.get_meta(&"kind","") not in ["iron","bronze","steel"] or Stock._busy_piece(b):
			continue
		var d: Vector3 = a-b.global_position
		if d.length()>Tuning.f("combo.disarm_max_m") or d.length()<0.13 or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b.global_position,MASK,[b.get_rid()])).is_empty():
			continue
		b.apply_central_impulse((d.normalized()*1.98+UP*0.83)*b.mass)
		scraps[b.get_instance_id()] = true
		if scraps.size()>=8:
			return


func advance(dt: float) -> void:
	super(dt)
	roots = roots.filter(func(q):return age<float(q.until))
	for q: Dictionary in straps.duplicate():
		_haul(q)
	for q: Dictionary in knots.duplicate():
		_magnet(q)
	if not drained and age>=next_sweep and spec.form in ["burst","raise"] and scraps.size()<8:
		next_sweep = age+0.14
		for q: Dictionary in roots:
			_gather(q.at+UP*0.47)
			if scraps.size()>=8:
				break
	if not drained and coat>0.0:
		for p: SolidPieces.Piece in court.solid.live():
			if p.school!="metal" or not p.in_flight() or not valid(p.caster) or p.ward_hit:
				continue
			var here: Vector3 = source.torso.global_position
			if p.pos.distance_to(here)<1.18 and p.vel.dot(here-p.pos)>0.0 and sees(p.pos,here):
				p.state = SolidPieces.GONE
				coat = 0.0
				_plant(feet_point())
				note("caught",p.id)
				note("shed")
				break


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	super(a,b,r,why)
	for q: Dictionary in straps.duplicate():
		var pair := Geometry3D.get_closest_points_between_segments(a,b,q.at,q.knot)
		if pair[0].distance_to(pair[1])<=r+0.12 and sees(pair[0],pair[1]):
			_loose(q,why)
	for q: Dictionary in knots.duplicate():
		var contact := Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if contact.distance_to(q.at)<=r+0.27 and sees(contact,q.at):
			knots.erase(q)
			note("released",why)


func spark(at: Vector3,r: float) -> void:
	for q: Dictionary in straps.duplicate():
		var near := Geometry3D.get_closest_point_to_segment(at,q.at,q.knot)
		if near.distance_to(at)<=r+0.13 and sees(at,near):
			_loose(q,"scrambled")
			drained = true
	for q: Dictionary in knots.duplicate():
		if q.at.distance_to(at)<=r+0.36 and sees(at,q.at):
			knots.erase(q)
			drained = true
	if coat>0.0 and at.distance_to(source.torso.global_position)<r+0.57:
		drained = true
	if drained:
		note("scrambled",at)


func moving() -> bool:
	return super() or not roots.is_empty() or not straps.is_empty() or not knots.is_empty()


func release_all() -> void:
	for q: Dictionary in straps.duplicate():
		_loose(q,"retired")
	knots.clear()
	roots.clear()
	super()


func _bud(out: Array,a: Vector3,k: float,t: float) -> void:
	for j in 5:
		var n := flat_aim().rotated(UP,TAU*j/5.0)
		var elbow := a+n*k*0.29+UP*k*0.07
		var tip := a+n*k*0.41+UP*k*(0.41+0.066*sin(t*4.2+j))
		Ink.line(out,a,elbow,0.104,Leaf.BARK[j%4])
		Ink.line(out,elbow,tip,0.089,GREEN,0.69)
		out.append(VoxelShape.cube(tip,0.117*k,STEEL,0.57))


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	if spec.form=="wall" and not retired:
		# Forked metal barbs grow from the live root heads.
		var across := flat_aim().cross(UP)
		for foot: Vector3 in posts:
			var fork := foot+UP*0.84+flat_aim()*0.248
			for side: float in [-1.0,1.0]:
				var thorn := across*side
				var bend := fork+thorn*0.37+UP*0.32
				var tip := bend+UP*0.48-thorn*0.13
				Ink.line(out,fork,bend,0.122,Leaf.BARK[1])
				Ink.line(out,bend,tip,0.096,STEEL,0.51)
				Ink.line(out,tip,tip-thorn*0.147-UP*0.141,0.083,GREEN,0.83)
				Ink.line(out,bend,bend+thorn*0.19+UP*0.13,0.076,STEEL,0.43)
				out.append(VoxelShape.cube(bend,0.128,SAP,0.47))
	for item: Dictionary in roots:
		_bud(out,item.at,1.12,t)
	for q: Dictionary in straps:
		var u := clampf((age-float(q.born))/(float(q.due)-float(q.born)),0.0,1.0)
		var tip: Vector3 = q.knot.lerp(q.at,u)
		_branch(out,q.knot,tip)
		for i in 4:
			var d := flat_aim().rotated(UP,PI*i*0.5+t*3.0)
			Ink.line(out,tip,tip+d*0.169+UP*0.163,0.058,GREEN,0.9)
		out.append(VoxelShape.cube(tip,0.129,STEEL,0.76))
	for q: Dictionary in knots:
		_bud(out,q.at-UP*0.41,1.24,t)
