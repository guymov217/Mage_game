extends "res://scripts/duel/pairs/hanging_lens.gd"
## Carousel. The orbit is a bounded force, never a transform. Debris
## keeps its swept collision and its spent status throughout the ride.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("51248b")
const PEARL := Color("f3e7ff")
const HOLD := &"ord_carousel"
var proof := Proof.new()
var centre := {}
var riders := {}
var chips := {}
var spent_stones := {}
var next_pick := 0.0


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	court.hits.landed.connect(_knocked_out)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,Prism.LILAC],"sparks":[PEARL,Prism.PLUM],"light":Prism.LILAC,"n":14}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func bolt() -> void:
	if ev.has_meta(&"ord_drop_anchor"):
		var a: Vector3 = ev.get_meta(&"ord_drop_anchor")
		if a.is_finite() and sees(ev.tip,a+UP*float(cfg.high_m)):
			_gate(ev.tip,a+UP*float(cfg.high_m),ev.aim_dir,float(cfg.orb_m),"sail")
	else:
		super()


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var a: Vector3 = jet.to-jet.dir*0.46
	if gates.is_empty() and serial==0:
		_gate(a,a,jet.dir,float(cfg.orb_m),"tow")
	if gates.is_empty() or gates[0].mode!="tow":
		return
	var q: Dictionary = gates[0]
	q.at = a
	q.n = jet.dir
	if is_instance_valid(jet.hit.get("fighter")):
		centre = q
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.88,false)
		centre = {}


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _touch_gate(q: Dictionary) -> void:
	centre = q
	super(q)
	centre = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not centre.is_empty():
		if centre.mode in ["train","wheel","slide"]:
			_park(centre)
		proof.record(self,h,f,p,before,centre)
	return h


func _can_turn(f: Fighter,q: Dictionary) -> bool:
	if not is_instance_valid(f) or not eligible(f) or not mobile(f) or not is_instance_valid(f.torso) or f.torso.freeze or f.state!="stand" or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return false
	var a := f.torso.global_position
	return q in gates and q.mode!="fall" and a.distance_to(q.at)<=float(cfg.escape_m) and sees(a,q.at)


func _board(f: Fighter,_p: VoxelPart,q: Dictionary) -> void:
	if not _can_turn(f,q) or q.get("freed",false):
		return
	var span := control(f,float(cfg.ride_s))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	riders[id] = {"f":f,"gate":q,"until":age+span,"given":0.0,"start":age,"id":id}
	note("orbit",id)


func _knocked_out(h: HitEvent,f: Fighter,_p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(f) or result.is_empty() or h.momentum()<=0.0 or result.get("stopped",false) or result.get("blocked",false):
		return
	var ride: Dictionary = riders.get(f.get_instance_id(),{})
	if not ride.is_empty():
		ride.until = age
		note("hit_out",ride.id)


func _drive(ride: Dictionary,dt: float) -> void:
	var f: Fighter = ride.f
	var q: Dictionary = ride.gate
	if not _can_turn(f,q) or q.get("freed",false):
		riders.erase(ride.id)
		note("escaped",ride.id)
		return
	var a := f.torso.global_position
	var rel: Vector3 = (a-q.at).slide(UP)
	var spoke := rel.normalized() if rel.length()>0.14 else flat_aim()
	var tangent := spoke.cross(UP)
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var speed := minf(cap,Tuning.f("combo.carousel.tangent_speed")*sqrt(spec.power*float(q.k)*Tuning.f("combo.payload_share")))
	var release := age>=float(ride.until) or age+dt>=float(q.end)
	var want := tangent*speed
	if not release:
		want += spoke*clampf((Tuning.f("combo.carousel.radius_m")-rel.length())*4.2,-2.5,1.3)
		want.y = clampf(1.24+(float(q.at.y)-a.y)*1.8,0.48,2.2)
	var flank := spoke*0.26
	var path := want.normalized()*0.43
	for i: int in [-1,0,1]:
		var b := a+flank*i
		if not sees(a,b) or not sees(b,b+path):
			riders.erase(ride.id)
			note("braced",ride.id)
			return
	var rate := float(cfg.steer_mps2)*dt
	var v := f.torso.linear_velocity
	var dv := (want.limit_length(cap)-v).limit_length(rate)
	if release:
		# Only add missing tangent speed. Keep an existing escape or hit.
		dv = tangent*clampf(speed-v.dot(tangent),0.0,minf(1.26,maxf(0.0,cap-v.length())))
		riders.erase(ride.id)
		note("fling",ride.id)
	else:
		dv = dv.limit_length(maxf(0.0,float(cfg.total_mps)-float(ride.given)))
		ride.given += dv.length()
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and part.fighter==f and not part.severed and not part.freeze and not part.missing:
			part.apply_central_impulse(part.mass*dv*clampf(home.room.yields(f),0.0,1.0))


func _loose(p: SolidPieces.Piece) -> bool:
	# A chip already used for this screen cannot be caught straight
	# back out of its exit velocity. Other spells retain their claims.
	if spent_stones.has(p.id):
		return false
	for tag: StringName in [&"wash_stock",&"trawl_load",&"ord_calcified",&"ord_blood_thread",&"loose_rust",&"frost_lift",&"falling_palm",&"ball_chain"]:
		if p.has_meta(tag):
			return false
	return p.state in [SolidPieces.LOOSE,SolidPieces.REST] and p.mat in ["stone_pebble","stone","iron","wood","clay"] and not p.energy and p.fade_s<=0.0 and p.heat<=0.0 and p.charge<=0.0 and not p.has_meta(&"water_globe") and not p.has_meta(&"catcher_hold")


func _collect() -> void:
	if not is_instance_valid(watch):
		return
	for p: SolidPieces.Piece in watch.pieces:
		if chips.size()>=int(cfg.chip_cap):
			break
		if not _loose(p) or p.has_meta(HOLD):
			continue
		for q: Dictionary in gates:
			if q.mode not in ["park","wand","tow"] or p.pos.distance_to(q.at)>float(cfg.collect_m) or not sees(p.pos,q.at):
				continue
			p.set_meta(HOLD,self)
			chips[p.id] = {"p":p,"gate":q}
			note("chip",p.id)
			break


func _let_go(p: SolidPieces.Piece) -> void:
	if p.has_meta(HOLD) and p.get_meta(HOLD)==self:
		p.remove_meta(HOLD)
	chips.erase(p.id)


func _spinning(p: SolidPieces.Piece,q: Dictionary) -> bool:
	return is_instance_valid(watch) and p in watch.pieces and p.has_meta(HOLD) and p.get_meta(HOLD)==self and _loose(p) and q in gates and q.mode!="fall" and p.pos.distance_to(q.at)<float(cfg.collect_m)+0.22 and sees(q.at,p.pos)


func _spin(p: SolidPieces.Piece,q: Dictionary,dt: float) -> void:
	if not _spinning(p,q):
		_let_go(p)
		return
	var axis := Vector3(0.13,1.0,-0.36).normalized()
	var arm: Vector3 = p.pos-q.at
	var radial := arm.slide(axis)
	var spoke := radial.normalized() if radial.length()>0.1 else Vector3.RIGHT
	var desired := spoke.cross(axis)*Tuning.f("combo.carousel.tangent_speed")
	desired += spoke*(Tuning.f("combo.carousel.radius_m")-radial.length())*5.1-axis*arm.dot(axis)*4.6
	p.ground = false
	p.state = SolidPieces.LOOSE
	p.vel = p.vel.move_toward(desired.limit_length(4.7)+UP*p.g*dt,dt*36.0)


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster)):
		return {}
	var best := {}
	for q: Dictionary in chips.values():
		var chip: SolidPieces.Piece = q.p
		if not _spinning(chip,q.gate):
			continue
		var u := Sweep.entry(p.pos,p.pos+motion,chip.pos,chip.radius+p.radius)
		if not is_finite(u) or u>=float(best.get("fraction",2.0)):
			continue
		var a := p.pos+motion*u
		if sees(a,chip.pos):
			best = {"curtain":self,"fraction":u,"at":a,"chip":chip}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or p.ward_hit or p.has_meta(&"catcher_hold") or (is_instance_valid(p.caster) and not Garden.still_opposed(source,p.caster)):
		return false
	var chip: SolidPieces.Piece = cut.chip
	if not chips.has(chip.id) or not _spinning(chip,chips[chip.id].gate):
		return false
	spent_stones[chip.id] = true
	_let_go(chip)
	chip.state = SolidPieces.LOOSE
	chip.vel = motion_axis(p)*2.15
	watch.cut_at_curtain(p,cut.at,-motion_axis(p))
	note("screened",p.id)
	_flash(cut.at,UP,1.0)
	return true


func upkeep(dt: float) -> void:
	super(dt)
	proof.step(self,_board)
	for ride: Dictionary in riders.values():
		_drive(ride,dt)
	if age>=next_pick and not gates.is_empty():
		next_pick = age+float(cfg.gather_s)
		_collect()
	for q: Dictionary in chips.values():
		_spin(q.p,q.gate,dt)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school not in ["gravity","levitation"]:
		return
	for q: Dictionary in gates:
		if q.mode=="fall" or q.at.distance_to(at)>float(q.r)+r or not sees(at,q.at):
			continue
		if school=="gravity":
			if q.mode=="wand":
				coat = 0.0
			if q.mode=="tow":
				held = -1.0
				jet.clear()
			var a := ground(q.at,13.0)
			q.goal = a+UP*0.07 if a.is_finite() else q.at-UP*2.0
			q.mode = "fall"
			q.end = age+1.2
			note("dropped",q.id)
		else:
			q["freed"] = true
			note("freed",q.id)
	if school=="levitation":
		for ride: Dictionary in riders.values():
			var f: Fighter = ride.f
			if is_instance_valid(f) and is_instance_valid(f.torso) and f.torso.global_position.distance_to(at)<r+0.48 and sees(at,f.torso.global_position):
				riders.erase(ride.id)
				note("freed",ride.id)


func stop_all() -> void:
	for q: Dictionary in chips.values():
		_let_go(q.p)
	proof.pending.clear()
	riders.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits):
		if court.hits.landed.is_connected(proof.confirm):
			court.hits.landed.disconnect(proof.confirm)
		if court.hits.landed.is_connected(_knocked_out):
			court.hits.landed.disconnect(_knocked_out)
	super()


func glows() -> Array:
	var list := super()
	for e: Dictionary in list:
		e.c = Prism.LILAC
	return list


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
			var facet_lit := fposmod(facet_u*5.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("ffebd2") if facet_lit else Color("9a73ff"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# Pendants belong to the real orbit. A second ribbon appears only for a rider.
	if spec.form=="wall":
		for canopy_q: Dictionary in gates:
			if canopy_q.mode!="park":
				continue
			var canopy_roof: Vector3 = canopy_q.at+UP*0.61
			for canopy_i: int in 5:
				var canopy_root := canopy_roof+Vector3.RIGHT.rotated(UP,TAU*canopy_i/5.0+(0.0 if quiet else age*1.53))*0.46
				Ink.line(out,canopy_roof+UP*0.245,canopy_root,0.093,PEARL if canopy_i%2 else VIOLET,0.77)
				Ink.line(out,canopy_root,canopy_root-UP*0.45,0.057,VIOLET,0.38)
				out.append(VoxelShape.cube(canopy_root-UP*0.47,0.128,PEARL,1.28))
	for swirl_q: Dictionary in riders.values():
		if not is_instance_valid(swirl_q.f) or not is_instance_valid(swirl_q.f.torso):
			continue
		var swirl_at: Vector3 = swirl_q.f.torso.global_position
		var swirl_dir: Vector3 = (swirl_at-swirl_q.gate.at).slide(UP).normalized()
		for swirl_i: int in 14:
			var swirl_side: Vector3 = swirl_dir.rotated(UP,TAU*swirl_i/14.0-(0.0 if quiet else age*3.11))
			out.append(VoxelShape.cube(swirl_at+swirl_side*0.41+UP*(swirl_i*0.034-0.28),0.091,PEARL if swirl_i%3==0 else Prism.LILAC,1.11))
	var t := 0.0 if quiet else age
	if not trap.is_empty() or not marks.is_empty():
		Prism.paint(self,out)
	if not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.066,Prism.LILAC,0.75)
	var axis := Vector3(0.13,1.0,-0.36).normalized()
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var wheel_scale := 0.42 if q.mode=="fall" else 1.0
		var r := wheel_scale*Tuning.f("combo.carousel.radius_m")
		Prism._v(out,a,0.32*wheel_scale,VIOLET)
		for j in 3:
			var start := Vector3.RIGHT.slide(axis).normalized().rotated(axis,j*TAU/3.0-t*3.9)
			Ink.line(out,a+start*r*0.23,a+start*r*0.41,0.086,PEARL,1.06)
			for i in 9:
				var d := start.rotated(axis,i*0.113)
				var b := a+d*r*(1.0-i*0.04)
				Prism._v(out,b,wheel_scale*(0.126-0.008*i),PEARL if i==0 else Prism.LILAC if i<5 else VIOLET)
	for ride: Dictionary in riders.values():
		if is_instance_valid(ride.f) and is_instance_valid(ride.f.torso):
			var a: Vector3 = ride.f.torso.global_position
			var d: Vector3 = (a-ride.gate.at).slide(UP).normalized().cross(UP)
			Ink.line(out,a-d*0.43,a-d*0.91,0.078,Prism.LILAC,1.1)
	for flash: Dictionary in flashes:
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/7.0)
			var v := float(age-flash.born)
			Prism._v(out,flash.at+d*v*2.62+UP*v,0.081,PEARL)
