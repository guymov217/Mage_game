extends "res://scripts/duel/pairs/hanging_lens.gd"
## The coil stores no missile. A real inbound mass can cross the finite
## plate once and leave under its own name, speed and remaining lifetime.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const CHROME := Color("d0e6f9")
const BLUE := Color("394674")
const PALE := Color("f4dfff")
const BANKED := &"ord_coil_banked"
var proof := Proof.new()
var plate := {}
var changed := {}
var prop_read := 0.0


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func release_look() -> Dictionary:
	return {"chunks":[BLUE,CHROME],"sparks":[PALE,CHROME],"light":PALE,"n":11}


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func burst() -> void:
	for i: int in [0,-1,1]:
		var axis := ev.aim_dir.rotated(UP,i*float(cfg.bank_rad))
		var target := ev.tip+axis*(float(cfg.train_m)-absf(i)*1.35)
		_gate(ev.tip,target,axis,float(cfg.orb_m),"train",0.77)


func _lane(dt: float) -> void:
	plate = {}
	super(dt)
	plate = {}


func _touch_gate(q: Dictionary) -> void:
	plate = q
	super(q)
	plate = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var velocity := f.torso.linear_velocity
	var h := super(f,p,at,d,j,school,kind,heat)
	var q: Dictionary = plate if not plate.is_empty() else (gates.front() if not gates.is_empty() else {})
	if h!=null and not q.is_empty():
		if q.mode in ["train","wheel","slide"]:
			_park(q)
		var site := {"q":q,"v":velocity,"at":at}
		if spec.form=="beam" and q.mode=="tow":
			q.at = at-d*0.36
			# The held hand can move the disc before tissue confirms this impact.
			site["tow_at"] = q.at
			site["tow_axis"] = q.n
		proof.record(self,h,f,p,before,site)
	return h


func _ring(q: Dictionary,a: Vector3) -> void:
	q["ping"] = age
	_flash(a,q.n,1.0)


func _bump(f: Fighter,_p: VoxelPart,site: Dictionary) -> void:
	var q: Dictionary = site.q
	if q not in gates or q.mode=="fall" or not eligible(f,q.single) or not mobile(f) or RuneTrap.has_status(f,"rooted") or f.holding!=null or not is_instance_valid(f.torso) or f.torso.freeze:
		return
	var face: Vector3 = q.at
	var axis: Vector3 = q.n
	if site.has("tow_at"):
		if q.mode!="tow" or not is_same(q,gates.front()) or age>=float(q.end) or q.get("spent",false):
			return
		face = site.tow_at
		axis = site.tow_axis
	var a := f.torso.global_position
	if a.distance_to(face)>float(q.r)+1.13 or not sees(face,a):
		return
	if (a-face).dot(axis)<0.0 and absf(axis.y)<0.7:
		axis = -axis
	var closing := maxf(0.0,-axis.dot(site.v))
	var speed := maxf(closing*Tuning.f("combo.spring_disc.restitution"),float(cfg.kick_mps)*sqrt(spec.power*Tuning.f("combo.payload_share")))
	var cap := minf(float(home.room.limits().dv_mps),Tuning.f("combo.max_push"))
	var kick := clampf(speed-f.torso.linear_velocity.dot(axis),0.0,cap)*clampf(home.room.yields(f),0.0,1.0)
	if kick<0.08 or not sees(a,a+axis*0.36) or control(f,float(cfg.contact_s))<=0.0:
		return
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and part.fighter==f and not part.freeze and not part.severed and not part.missing:
			part.apply_central_impulse(axis*kick*part.mass)
	_ring(q,site.at)
	note("body_bank",axis*kick)


func _plane(q: Dictionary,a: Vector3,travel: Vector3,r: float) -> Dictionary:
	if q.mode not in ["park","tow","wand"] or q.single!=0 or q.get("spent",false):
		return {}
	var n: Vector3 = q.n
	var path := travel.dot(n)
	if absf(path)<0.00001:
		return {}
	var u := (n.dot(q.at-a)-signf(path)*r)/path
	if u<0.0 or u>1.0:
		return {}
	var b := a+travel*u
	var radius := minf(Tuning.f("combo.spring_disc.size_m"),float(q.r))
	if (b-q.at).slide(n).length()>radius+r:
		return {}
	return {"curtain":self,"fraction":u,"at":b,"gate":q,"n":n}


func _solid(p: SolidPieces.Piece) -> bool:
	return not retired and p.state==SolidPieces.FLY and not p.energy and not p.ward_hit and not p.has_meta(&"catcher_hold") and not p.has_meta(BANKED) and not p.has_meta(&"spring_return") and p.school not in ["light","air","sound"] and p.mass_kg>0.0 and not p.vel.is_zero_approx()


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if not _solid(p):
		return {}
	var best := {}
	for q: Dictionary in gates:
		var cut := _plane(q,p.pos,motion,p.radius)
		if cut.is_empty() or float(cut.fraction)>=float(best.get("fraction",2.0)) or not sees(q.at,cut.at):
			continue
		if q.mode=="wand" and is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster):
			continue
		best = cut
	return best


func _rebound(q: Dictionary,a: Vector3) -> void:
	if q.mode=="wand":
		q["spent"] = true
		coat = 0.0
		gates.erase(q)
	_ring(q,a)
	note("ping",a)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	var q: Dictionary = cut.gate
	if not _solid(p) or q not in gates or q.mode=="fall" or not sees(q.at,cut.at):
		return false
	if q.mode=="wand" and is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster):
		return false
	p.set_meta(BANKED,cast_id)
	p.set_meta(&"spring_return",cast_id)
	p.pos = cut.at
	p.vel = p.vel.bounce(cut.n)*minf(1.0,Tuning.f("combo.spring_disc.restitution"))
	p.basis = SolidPieces.basis_fwd(p.vel)
	_rebound(q,p.pos)
	note("banked",p.id)
	return true


func _props(dt: float) -> void:
	for p: Variant in Breakable.pieces:
		if not is_instance_valid(p) or not p is Breakable.Piece or p.is_queued_for_deletion() or p.freeze or p.sleeping or not court.is_ancestor_of(p) or p.collision_layer==0 or p.has_meta(&"cover") or p.has_meta(&"volley") or changed.has(p.get_instance_id()):
			continue
		if preload("res://scripts/duel/pairs/prop_stock.gd")._busy_piece(p) or p.has_meta(&"ord_tk_held") or p.has_meta(&"ord_fuse") or p.has_meta(&"raised_by"):
			continue
		var a: Vector3 = p.global_position
		var velocity: Vector3 = p.linear_velocity
		if velocity.length()<0.66:
			continue
		for q: Dictionary in gates:
			var cut := _plane(q,a,velocity*dt,0.075)
			if cut.is_empty() or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q.at,a,MASK,[p.get_rid()])).is_empty():
				continue
			p.apply_central_impulse((velocity.bounce(q.n)-velocity)*p.mass)
			changed[p.get_instance_id()] = true
			_rebound(q,cut.at)
			note("prop_bank",p.get_instance_id())
			break


func upkeep(dt: float) -> void:
	super(dt)
	proof.step(self,_bump)
	if age>=prop_read and not gates.is_empty():
		prop_read = age+float(cfg.prop_s)
		_props(maxf(dt,float(cfg.prop_s)))


func unmake(at: Vector3,r: float) -> void:
	for q: Dictionary in gates.duplicate():
		if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
			continue
		if q.mode=="wand":
			coat = 0.0
		elif q.mode=="tow":
			held = -1.0
			jet.clear()
		gates.erase(q)
		note("unwound",q.id)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="alchemy":
		unmake(at,r)
	elif school=="gravity":
		for q: Dictionary in gates:
			if q.mode=="fall" or q.at.distance_to(at)>float(q.r)+r or not sees(at,q.at):
				continue
			if q.mode=="wand":
				coat = 0.0
			elif q.mode=="tow":
				held = -1.0
				jet.clear()
			var floor_ := ground(q.at,13.0)
			q.goal = floor_+UP*0.06 if floor_.is_finite() else q.at-UP*2.0
			q.mode = "fall"
			q.end = age+1.2
			note("dropped",q.id)


func stop_all() -> void:
	proof.pending.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)
	changed.clear()
	super()


func glows() -> Array:
	var points := super()
	for g: Dictionary in points:
		g.c = PALE
	return points


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*6.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("f2fbff") if facet_lit else Color("82ccf3"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# Structural mounting feet during windup, then a short, real rebound fan.
	if spec.form=="wall":
		for wheel_mark: Dictionary in marks:
			var wheel_base: Vector3 = wheel_mark.at+UP*0.064
			for wheel_end: int in [-1,1]:
				var wheel_at := wheel_base+flat_aim().cross(UP)*wheel_end*0.389
				Ink.line(out,wheel_at,wheel_base+UP*0.461,0.124,BLUE,0.49)
				out.append(VoxelShape.cube(wheel_at,0.159,CHROME,0.88))
	for bell: Dictionary in flashes:
		var bell_dt := clampf((age-float(bell.born))/0.21,0.0,1.0)
		if bell_dt>=1.0:
			continue
		var bell_face: Vector3 = bell.n
		var bell_x := bell_face.cross(UP if absf(bell_face.y)<0.97 else Vector3.FORWARD).normalized()
		for bell_ix: int in 9:
			var bell_d := bell_x.rotated(bell_face,TAU*bell_ix/9.0)
			var bell_at: Vector3 = bell.at+bell_d*(0.21 if quiet else lerpf(0.079,0.59,bell_dt))
			Ink.line(out,bell_at,bell_at+bell_face*0.084+bell_d*(0.19-0.135*bell_dt),0.073,CHROME if bell_ix%2 else PALE,1.25)
	if not trap.is_empty() or not marks.is_empty():
		Prism.paint(self,out)
	if not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.075,CHROME,1.06)
	for q: Dictionary in gates:
		var n: Vector3 = q.n
		var a: Vector3 = q.at
		var x := n.cross(UP if absf(n.y)<0.92 else Vector3.RIGHT).normalized()
		var k := clampf((age-float(q.get("ping",-2.0)))/0.29,0.0,1.0)
		var pulse := 0.0 if quiet else sin(k*3.0*PI)*(1.0-k)
		var active: bool = q.mode in ["park","wand","tow"]
		var r := minf(Tuning.f("combo.spring_disc.size_m"),float(q.r)) if active else 0.29
		for i in 28:
			var d := x.rotated(n,TAU*i/28.0)
			Prism._v(out,a+d*r,0.104,PALE if i%4 else CHROME)
			if i%7==0:
				Ink.line(out,a+d*r,a+d*r+n*0.19,0.077,BLUE,0.49)
		for i in 43:
			var u := i/42.0
			var d := x.rotated(n,TAU*u*2.4)
			Prism._v(out,a+d*r*(1.0-u)+n*u*(0.16+pulse*0.31),0.095,BLUE if i%4 else CHROME)
		Prism._v(out,a+n*(0.19+pulse*0.31),0.162,CHROME,1.42)
