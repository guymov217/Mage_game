extends "res://scripts/duel/pairs/live_filament.gd"
## Real connected iron gives the light somewhere to apply torque.
## No camera, movement axis, facing input or linear velocity writes.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const BRASS := Color("f3ac58")
const POLE := &"ord_compass"
var pivots := {}


func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	# Keep the incident light below knockdown. Existing guards still block the turn.
	var speed := minf(dv, 1.42) if school == "light" and not f is Creature else dv
	return super(f, way, speed, look, school)


func start() -> void:
	enamel = BRASS
	super()


func worn(f: Fighter,original: Array = [],capture := false) -> float:
	if not is_instance_valid(f) or f is Creature:
		return 0.0
	var kg := 0.0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not ClashSound.is_metal(ad.mat) or Fighter._cosmetic(ad.id) or int(ad.alive)<=0 or 1 not in ad.on:
				continue
			if capture:
				original.append({"part":p,"gear":ad})
			elif not original.is_empty() and not original.any(func(row):return row.part==p and is_same(row.gear,ad)):
				continue
			kg += int(ad.alive)*float(Data.material(String(ad.mat)).get("mass",0.03))*Armory.KG_PER_CELL
	return kg


func _material(anchor: Variant) -> Dictionary:
	if not is_instance_valid(anchor):
		return {}
	if anchor is SolidPieces.Piece:
		var p := anchor as SolidPieces.Piece
		if p.state not in [SolidPieces.REST,SolidPieces.LOOSE] or p.has_meta(&"catcher_hold") or p not in court.solid.pieces:
			return {}
		if p.mass_kg>=Tuning.f("combo.compass.min_mass") and (p.school=="metal" or p.mat.begins_with("metal")):
			return {"at":p.pos,"anchor":p}
	elif is_instance_valid(anchor) and anchor is Breakable:
		var b := anchor as Breakable
		if b.broken or not b.is_inside_tree() or b.is_queued_for_deletion() or b.kind!="iron" or b.get_world_3d()!=get_world_3d():
			return {}
		var box := Growth.box_of(b)
		if box.get_volume()*7800.0>=Tuning.f("combo.compass.min_mass"):
			return {"at":box.get_center(),"anchor":b,"prop":b}
	return {}


func _pole(a: Vector3) -> Dictionary:
	var best := Tuning.f("metal.home_range")
	var result := {}
	var candidates := court.solid.live()
	candidates.append_array(Breakable.all)
	for item: Variant in candidates:
		var row := _material(item)
		if row.is_empty() or (row.at-a).slide(UP).length()<0.19:
			continue
		var point := Iron.nearest(self,a,[row],best)
		if point.is_finite():
			best = a.distance_to(point)
			row["point"] = point
			result = row
	return result


func _free(f: Fighter) -> bool:
	return targetable(f) and not Knockback.guarded(f) and f.state not in ["down","rising"] and not f.torso.freeze and not is_instance_valid(f.grabbed_by)


func gained(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,k: float) -> void:
	if not _free(f) or f.has_meta(POLE) or Tuning.i("combo.zone_control_hits")<1:
		return
	var original := []
	var kg := worn(f,original,true)
	if kg<=0.0:
		note("unplated",f.get_instance_id())
		return
	var row := _pole(f.torso.global_position)
	if row.is_empty():
		note("no_pole",f.get_instance_id())
		return
	var span := Tuning.f("combo.compass.hold_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.06 or not RuneTrap.claim_control(f,span):
		return
	f.set_meta(POLE,self)
	var id := f.get_instance_id()
	pivots[id] = {"f":f,"id":id,"pole":row.anchor,"pt":row.point,"plates":original,"kg":kg,"k":k,"end":age+span,"spent":0.0}
	note("needle",row.point)


func _let_go(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(POLE) and q.f.get_meta(POLE)==self:
		q.f.remove_meta(POLE)
	pivots.erase(q.id)


func _torque(q: Dictionary,dt: float) -> void:
	if age>=float(q.end) or not is_instance_valid(q.f) or not _free(q.f) or not q.f.has_meta(POLE) or q.f.get_meta(POLE)!=self or not is_instance_valid(q.pole):
		_let_go(q)
		return
	var p: VoxelPart = q.f.torso
	var a := p.global_position
	var mass := minf(float(q.kg),worn(q.f,q.plates))
	var row := _material(q.pole)
	if mass<=0.0 or row.is_empty():
		_let_go(q)
		return
	var tip := Iron.nearest(self,a,[row],Tuning.f("metal.home_range"))
	if not tip.is_finite() or (tip-a).slide(UP).length()<0.19:
		_let_go(q)
		return
	q.pt = tip
	var front := p.global_basis.z.slide(UP).normalized()
	var desired := (tip-a).slide(UP).normalized()
	var delta := front.signed_angle_to(desired,UP)
	if absf(delta)<0.05 or front.is_zero_approx():
		return
	var cap := float(cfg.spin_rad_s)
	var speed := p.angular_velocity.y*signf(delta)
	var force := mass*Tuning.f("combo.compass.torque")*float(q.k)
	var push := minf(float(cfg.step_cap)*dt,force*dt*minf(1.0,absf(delta)))
	push = minf(push,float(cfg.impulse_cap)-float(q.spent))
	if speed<cap and push>0.0:
		p.apply_torque_impulse(UP*signf(delta)*push)
		q.spent += push
		note("rotated",q.spent)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in pivots.values():
		if not is_instance_valid(q.f):
			continue
		for piece: Dictionary in q.plates:
			var p: VoxelPart = piece.part
			if not is_instance_valid(p) or p.fighter!=q.f or p.severed or p.missing:
				continue
			var current: Array = p.get_meta(&"armor",[])
			if not current.any(func(ad):return is_same(ad,piece.gear)) or int(piece.gear.alive)<=0 or 1 not in piece.gear.on:
				continue
			var point := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
			if at.distance_to(point)<=r+0.06 and sees(at,point):
				_let_go(q)
				note("discharged",p)
				break


func shade(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in pivots.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and at.distance_to(q.f.torso.global_position)<r+0.29 and sees(at,q.f.torso.global_position):
			_let_go(q)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in pivots.values():
		_torque(q,dt)


func busy() -> bool:
	return super() or not pivots.is_empty()


func retire() -> void:
	for q: Dictionary in pivots.values():
		_let_go(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in pivots.values():
		_let_go(q)
	super()


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var vane_side := flat_aim().cross(UP)
		var vane_t := 0.0 if still_frame else age
		for hinge_at: Vector3 in posts:
			var hinge := hinge_at+UP*0.78
			var needle_axis := vane_side.rotated(flat_aim(),0.35+0.10*sin(vane_t*3.1))
			for pole_sign: int in [-1,1]:
				var needle_tip := hinge+needle_axis*0.475*pole_sign
				var brass_tip := BRASS if pole_sign==1 else PEARL
				Ink.line(out,hinge+UP*0.118,needle_tip,0.094,brass_tip,0.96)
				Ink.line(out,hinge-UP*0.118,needle_tip,0.084,brass_tip,0.92)
				out.append(VoxelShape.cube(needle_tip,0.118,enamel,1.07))
	if spec.form=="beam" and held>=0.0 and not retired and not streaks.is_empty():
		var pulse_stamp: float = streaks.back().born
		var pulse_t := 0.0 if still_frame else age
		for trace_leg: Dictionary in streaks:
			if float(trace_leg.born)!=pulse_stamp:
				continue
			var ray_in: Vector3 = trace_leg.a
			var ray_out: Vector3 = trace_leg.b
			var ray_len := ray_in.distance_to(ray_out)
			if ray_len<0.01:
				continue
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.104),1,172)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.107,BRASS,0.95))
				if ray_i%12==6:
					var rose_axis := ray_side.rotated(ray_axis,0.44*sin(pulse_t*3.7))
					Ink.line(out,ray_pt-rose_axis*0.153,ray_pt+rose_axis*0.153,0.078,PEARL,1.12)
	super(out)
	for q: Dictionary in pivots.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position+UP*0.34
		var d: Vector3 = (q.pt-a).slide(UP).normalized()
		var x := d.cross(UP)
		var tip := a+d*0.81
		for side: int in [-1,1]:
			var bend := a+x*side*0.19
			Ink.line(out,bend,tip,0.076,BRASS,1.22)
			Ink.line(out,bend,a-d*0.43,0.061,PEARL,0.84)
		for i in 6:
			var u := (i+(0.4 if still_frame else fmod(age*4.6,1.0)))/6.0
			var centre := tip.lerp(q.pt,u)
			Ink.line(out,centre,centre+d*0.091,0.041,BRASS,0.85)
