extends "res://scripts/duel/pairs/transmute_cast.gd"
## A paid bead gives a real fitting one small moving well. The turn
## budget belongs to a projectile across all wells, not to each ring.
const LeadLease := preload("res://scripts/duel/pairs/lead_lease.gd")
const CURVE := &"ord_lead_curve"
var lead := LeadLease.new()
var sparks := []
var scrap_due := 0.0


func start() -> void:
	court.hits.landed.connect(lead.confirm)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return LeadLease.Garden.opponent(self,f) and super(f,single)


func release_look() -> Dictionary:
	return {"chunks":[LeadLease.DARK,LeadLease.GREY,Etch.GOLD],"sparks":[Etch.WHITE,LeadLease.GOLD],"light":LeadLease.SHINE,"n":12}


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,LeadLease.GREY)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func imbue() -> void:
	super()
	# The volunteering guard wears this charm. A stranger's gear
	# cannot be used to redirect shots onto that stranger.
	if coat>0.0 and lead.buckle(self):
		note("guard",source.slot)


func present(q: Dictionary) -> void:
	if spec.form=="nova":
		if lead.buckle(self):
			note("guard",source.slot)
		return
	if spec.form not in ["wall","raise"]:
		return
	var foot: Vector3 = ground(q.at)
	if not foot.is_finite() or absf(foot.y-q.at.y)>0.12:
		finish(q)
		return
	var tip := foot+UP*(1.63 if spec.form=="raise" else 1.04)
	if not sees(foot+UP*0.09,tip):
		finish(q)
		return
	q["post"] = tip
	note("post",tip)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if spec.form!="nova":
		lead.watch(self,h,f,p,before)
	return h


func _centres() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Dictionary in lead.worn.values():
		if lead.live(self,q) and not q.get("lifted",false):
			out.append(lead.centre(q))
	for q: Dictionary in fields:
		if q.has("post") and age<float(q.end):
			out.append(q.post)
	return out


func _nearest(pos: Vector3,v: Vector3,centres: Array[Vector3],ignore := RID()) -> Vector3:
	var best := Tuning.f("combo.plumb.well_m")
	var goal := Vector3.INF
	for point: Vector3 in centres:
		var off := point-pos
		var d := off.length()
		if d>=best or d<0.082 or (v!=Vector3.ZERO and off.dot(v)<=0.0):
			continue
		if ignore.is_valid():
			var ray := PhysicsRayQueryParameters3D.create(pos,point,MASK,[ignore])
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
		elif not sees(pos,point):
			continue
		best = d
		goal = point
	return goal


func _bend(p: SolidPieces.Piece,centres: Array[Vector3],dt: float) -> bool:
	if p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or p in thrown or p.has_meta(&"bead_turned") or p.vel.length()<0.12:
		return false
	var used_rad := float(p.get_meta(CURVE,0.0))
	var cap := float(cfg.total_rad)-used_rad
	if cap<=0.00001:
		return false
	var goal := _nearest(p.pos,p.vel,centres)
	if not goal.is_finite():
		return false
	var desired := p.pos.direction_to(goal)
	var speed := p.vel.length()
	var front := p.vel.normalized()
	var axis := front.cross(desired)
	if axis.length_squared()<0.00001:
		return false
	var turn := minf(cap,minf(front.angle_to(desired),float(cfg.turn_rad_s)*dt*Tuning.f("combo.payload_share")*clampf(spec.power,0.25,1.0)))
	if turn<=0.0:
		return false
	p.vel = front.rotated(axis.normalized(),turn)*speed
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.set_meta(CURVE,used_rad+turn)
	if sparks.size()<11 and age>=float(p.get_meta(&"ord_plumb_next",-1.0)):
		sparks.append({"at":p.pos,"to":goal,"born":age})
		p.set_meta(&"ord_plumb_next",age+0.12)
	if not told.has("curved"):
		note("curved",p.id)
	return true


func _roll(centres: Array[Vector3]) -> void:
	var count := 0
	for p: SolidPieces.Piece in court.solid.pieces:
		if count>=6:
			break
		if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.ward_hit or p in thrown or p.fade_s>0.0 or p.heat>0.0 or p.energy or p.has_meta(&"catcher_hold"):
			continue
		var dest := _nearest(p.pos,Vector3.ZERO,centres)
		if not dest.is_finite():
			continue
		var delta := (dest-p.pos).slide(UP)
		if delta.length()<0.23:
			continue
		p.hits = maxi(p.hits,1)
		p.ground = false
		p.state = SolidPieces.LOOSE
		p.vel = p.vel.move_toward((delta*2.6).limit_length(float(cfg.roll_mps)),0.58)
		count += 1
		if not told.has("scrap"):
			note("scrap",p.id)
	for node: Node in get_tree().get_nodes_in_group(&"ammo"):
		if count>=9:
			break
		var b := node as Breakable.Piece
		const StockCheck := preload("res://scripts/duel/pairs/prop_stock.gd")
		if b==null or b.freeze or not b.visible or not court.is_ancestor_of(b) or b.has_meta(&"hour_debris") or b.has_meta(&"ord_scavenged") or b.has_meta(&"ord_tk_held") or StockCheck._busy_piece(b):
			continue
		var dest := _nearest(b.global_position,Vector3.ZERO,centres,b.get_rid())
		if not dest.is_finite():
			continue
		var delta := (dest-b.global_position).slide(UP)
		var dv := (delta*2.4).limit_length(float(cfg.roll_mps))-b.linear_velocity.slide(UP)
		b.apply_central_impulse(dv.limit_length(0.54)*b.mass)
		count += 1


func travel(dt: float) -> void:
	lead.step(self,true)
	for q: Dictionary in fields.duplicate():
		if q.has("post"):
			var foot := ground(q.at)
			if not foot.is_finite() or absf(foot.y-q.at.y)>0.14 or not sees(foot+UP*0.08,q.post):
				finish(q)
	while not sparks.is_empty() and age-float(sparks.front().born)>0.18:
		sparks.pop_front()
	var centres := _centres()
	if centres.is_empty():
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		_bend(p,centres,dt)
	if age>=scrap_due:
		scrap_due = age+0.10
		_roll(centres)


func felt(school: String,at: Vector3,r: float,energy: float,_from: Vector3) -> void:
	if retired or school!="levitation" or energy<=0.0:
		return
	for q: Dictionary in lead.worn.values():
		if not lead.live(self,q):
			continue
		var pos := lead.centre(q)
		if pos.distance_to(at)<r+0.23 and sees(at,pos):
			q["lifted"] = true
			note("quiet",pos)
	for q: Dictionary in fields.duplicate():
		if q.has("post") and at.distance_to(q.post)<=r+0.25 and sees(q.post,at):
			finish(q)
			note("quiet",q.post)


func counter(at: Vector3,r: float) -> void:
	lead.undo(self,at,r)


func extra() -> bool:
	return not lead.pending.is_empty() or not lead.worn.is_empty() or not sparks.is_empty()


func clear_all() -> void:
	lead.clear(self)
	sparks.clear()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_start: Vector3 = jet.from
		var ray_end: Vector3 = jet.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.067),1,288)
		var ray_scroll := 0.0 if quiet else age*3.6
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(-ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.087+(0.017 if ray_lit else 0.0),LeadLease.GOLD if ray_lit else Color("80ebf8"),1.37 if ray_lit else 0.96))
	if spec.form=="wall":
		var wire := flat_aim().cross(UP)
		for well: Dictionary in marks+fields:
			var axle: Vector3 = well.at+UP*0.94
			for edge_i in 13:
				var turn := TAU*edge_i/13.0
				var flank := wire*cos(turn)*0.46+UP*sin(turn)*0.87
				var tooth := axle+flank
				out.append(VoxelShape.cube(tooth,0.146,LeadLease.GREY if edge_i%2 else LeadLease.SHINE,0.47))
				Etch.line(out,tooth,axle+flank*0.55,0.071,LeadLease.GOLD,0.87)
	lead.draw(self,out)
	var t := 0.0 if quiet else age
	for at: Vector3 in _centres():
		for i in 3:
			var d := flat_aim().rotated(UP,TAU*i/3.0+2.9*t)
			var tail := at+d*0.49+UP*0.07
			for j in 5:
				d = d.rotated(UP,0.26)
				var tip := at+d*(0.42-0.059*j)+UP*(0.09-0.036*j)
				Etch.line(out,tail,tip,0.042,LeadLease.GREY if j<3 else LeadLease.GOLD,0.56+0.1*j)
				tail = tip
	for q: Dictionary in fields:
		if q.has("post"):
			Etch.line(out,q.at,q.post,0.13,LeadLease.DARK,0.09)
			out.append(VoxelShape.cube(q.post,0.32,LeadLease.GREY,0.18))
	for s: Dictionary in sparks:
		var point: Vector3 = s.at.lerp(s.to,0.16 if quiet else (age-float(s.born))*2.78)
		out.append(VoxelShape.cube(point,0.064,LeadLease.GOLD,1.0))
