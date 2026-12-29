extends "res://scripts/duel/pairs/cast_lens.gd"
## Only the touched patch changes material. A real landing is caught
## before Knockback spends the fall or clamps the returning impulse.
const Plate := preload("res://scripts/duel/pairs/rubber_plate.gd")
const CheckRoof := preload("res://scripts/duel/pairs/press_lift.gd")
const Nib := preload("res://scripts/duel/pairs/wing_etch.gd")
const GUM := [Color("241831"),Color("884aaa"),Color("ffab25"),Color("fff2bb")]
var pads := []
var cuffs := []
var rebounded := {}
var tracker: SolidPieces
var painted := false


func start() -> void:
	add_to_group(&"springstep_mat")
	if spec.form in ["wall","raise"]:
		tracker=court.solid
		if is_instance_valid(tracker):
			tracker.blade_walls.append(self)
	super()


func _cuff(p: VoxelPart) -> bool:
	var q := Plate.put(self,p,float(cfg.pad_s)*Tuning.f("combo.payload_share"))
	if q.is_empty():
		return false
	cuffs.append(q)
	return true


func imbue() -> void:
	super()
	_cuff(source.torso)
	for shin: VoxelPart in RuneTrap.shins_of(source):
		_cuff(shin)


func _patch(at: Vector3, r: float, tall := false) -> void:
	if not at.is_finite() or pads.size()>=int(cfg.damage_n):
		return
	pads.append({"at":at,"r":r,"end":age+float(cfg.pad_s),"hot":false,"tall":tall,
		"born":age,"spring":-1.0,"available":{}})
	note("pad",at)


func _watch_section(h: HitEvent, f: Fighter, p: VoxelPart, cells: int, data: Dictionary) -> void:
	h.set_meta(&"transmute_owner",get_instance_id())
	super(h,f,p,cells,data)


func rider(f: Fighter, p: VoxelPart, face: Vector3, d: Vector3, k: float) -> void:
	_cuff(p)
	if k>=1.56:
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and not limb.severed and limb.global_position.distance_to(face)<=float(cfg.rind_m)*0.42 and _cuff(limb):
				break
	if spec.form=="bolt":
		_patch(ground(face),float(cfg.pad_m)*k)
	elif spec.form in ["wall","raise","rune"]:
		if control(f,0.32)>0.0:
			_spring(f,d if f.torso.linear_velocity.dot(d)<=0.0 else -d,spec.form!="wall",1.0)


func on_surface(hit: Dictionary, k: float) -> void:
	if spec.form=="bolt":
		_patch(ground(hit.at+hit.normal*0.12),float(cfg.pad_m)*k)


func _lane(dt: float) -> void:
	super(dt)
	if painted or jet.is_empty():
		return
	painted=true
	for i in 7:
		var a: Vector3=jet.from.lerp(jet.to,(i+1)/7.0)
		var at := ground(a)
		if at.is_finite() and sees(a,at+UP*0.08):
			_patch(at,0.47+at_range(jet.from.distance_to(a))*0.58)


func burst() -> void:
	_point(feet_point(),float(cfg.burst_m),0.91,0.1)


func setup_site(q: Dictionary) -> void:
	if q.single==0:
		_patch(q.at,float(q.r),spec.form in ["wall","raise"])


func _spring(f: Fighter, axis: Vector3, high: bool, strength: float) -> bool:
	if f.torso.freeze or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f) or rebounded.has(f.get_instance_id()):
		return false
	if f is Creature and (f.boss or f.reactor().guarded()):
		return false
	var headroom := float(CheckRoof.room_above(self,f,1.18).space)
	if headroom<0.36:
		return false
	var vertical := minf(sqrt(14.5*headroom),float(cfg.lift_mps)*strength) if high else 0.95
	var d := axis.slide(UP).normalized()
	var v := f.torso.linear_velocity
	var kick := UP*clampf(vertical-v.y,0.0,vertical+1.2)
	if not high and sees(f.torso.global_position,f.torso.global_position+d*0.82):
		kick+=d*clampf(float(cfg.wall_mps)-d.dot(v),0.0,float(cfg.wall_mps)+0.5)
	kick=kick.limit_length(minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps)))
	if kick.length()<0.11:
		return false
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
			part.apply_central_impulse(kick*part.mass)
	if not f is Creature and f.state=="stand":
		f.jump_t=maxf(f.jump_t,0.27)
	rebounded[f.get_instance_id()]=true
	note("bounce",f.get_instance_id())
	flare(f.torso.global_position-UP*0.5,1.23)
	if is_instance_valid(court.sound):
		var speaker: Node=court.sound.play("cast.hold",f.torso.global_position,"springstep",-6.0)
		if is_instance_valid(speaker):
			speaker.set("pitch_scale",1.61)
	return true


func _grounded_pad(f: Fighter, q: Dictionary) -> bool:
	if age >= float(q.end) or flat_gap(f,q.at) > float(q.r):
		return false
	var at := f.torso.global_position
	var foot := ground(at)
	return foot.is_finite() and absf(foot.y-float(q.at.y))<0.19 and absf(foot.y-at.y)<1.52 and sees(q.at+UP*0.12,at)


func _under(f: Fighter) -> Dictionary:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d():
		return {}
	for q: Dictionary in pads:
		if not q.hot and _grounded_pad(f,q):
			return q
	return {}


func spring_land(f: Fighter, drop: float, before: Vector3) -> bool:
	if retired or drop<0.12 or before.y>=-0.31 or not home.live():
		return false
	var q := _under(f)
	if q.is_empty():
		return false
	if _spring(f,Vector3.ZERO,true,clampf(drop*0.22,0.59,1.0)):
		q.spring=age
		note("soft_landing",f.get_instance_id())
		return true
	return false


func upkeep(_dt: float) -> void:
	for q: Dictionary in cuffs.duplicate():
		if not Plate.live(self,q) or (q.f==source and coat<=0.0) \
				or (q.f!=source and (q.f.untouchable or not BodyStep.hostile(self,q.f))):
			Plate.lift(self,q)
			cuffs.erase(q)
	for q: Dictionary in pads.duplicate():
		if age>=float(q.end):
			pads.erase(q)
	if pads.is_empty():
		return
	for f: Fighter in others()+[source]:
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or rebounded.has(f.get_instance_id()):
			continue
		var id := f.get_instance_id()
		for q: Dictionary in pads:
			if q.hot and eligible(f) and not f.in_air() and mobile(f) and _grounded_pad(f,q) and control(f,0.29)>0.0:
				f.slow(0.29,0.63)
				note("sticky",id)
		if f.state!="stand":
			continue
		var pad := _under(f)
		if pad.is_empty():
			continue
		if f.in_air() and f.torso.linear_velocity.y< -1.2:
			pad.available[id]=age
		elif f.on_ground and age-float(pad.available.get(id,-1.0))<0.28 and _spring(f,Vector3.ZERO,true,0.83):
			pad.spring=age


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or p.school=="chaos" or p.state!=SolidPieces.FLY or p.has_meta(&"spring_return"):
		return {}
	var d := flat_aim()
	var travel := d.dot(motion)
	if absf(travel)<0.00001:
		return {}
	for q: Dictionary in pads:
		if not q.tall or q.hot:
			continue
		var u := d.dot(q.at-p.pos)/travel
		if u<0.0 or u>1.0:
			continue
		var a := p.pos+motion*u
		if a.y<float(q.at.y) or a.y>float(q.at.y)+2.19 or (a-q.at).slide(UP).length()>float(q.r):
			continue
		if sees(q.at+UP*0.12,a):
			return {"at":a,"fraction":u,"curtain":self,"pad":q}
	return {}


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or p.has_meta(&"spring_return") or cut.pad.hot:
		return false
	p.set_meta(&"spring_return",cast_id)
	p.pos=cut.at
	p.vel=p.vel.bounce(flat_aim())*0.76
	cut.pad.spring=age
	note("returned_piece",p.id)
	flare(p.pos,1.0)
	return true


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	disperse(at,r)
	for q: Dictionary in pads.duplicate():
		if q.at.distance_to(at)<=r+float(q.r):
			pads.erase(q)
			note("restored_floor")
	for q: Dictionary in cuffs.duplicate():
		if not is_instance_valid(q.p) or q.p.global_position.distance_to(at)<=r+0.26:
			Plate.lift(self,q)
			cuffs.erase(q)
			note("restored_plate")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in pads:
		if q.at.distance_to(at)<=r+float(q.r):
			q.hot=true
			note("melted",q.at)
	for q: Dictionary in cuffs.duplicate():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<=r+0.29:
			Plate.lift(self,q)
			cuffs.erase(q)
			var before := pads.size()
			_patch(ground(at),float(cfg.pad_m))
			if pads.size()>before:
				pads.back().hot=true


func stop_all() -> void:
	if is_instance_valid(tracker):
		tracker.blade_walls.erase(self)
	for q: Dictionary in cuffs:
		Plate.lift(self,q)
	cuffs.clear()
	pads.clear()


func extra() -> bool:
	return not pads.is_empty() or not cuffs.is_empty()


func release_look() -> Dictionary:
	return {"chunks":GUM,"sparks":[GUM[3],GUM[2]],"light":GUM[2],"n":13}


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	var k := float(lens.k)*0.13
	out.append(VoxelShape.cube(Vector3.ZERO,k*1.48,GUM[0],0.14,0.96,0.86))
	for i in 16:
		var a := TAU*i/16.0+(0.0 if quiet else t*2.1)
		var v := Vector3(cos(a),sin(a),sin(a)*0.23)
		out.append(VoxelShape.cube(v*k,k*0.49,GUM[3 if i%4==1 else 2],1.04))
	return out


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in marks+([] if trap.is_empty() else [trap]):
		for i in 16:
			var a: Vector3=q.at+UP*0.08+Vector3.RIGHT.rotated(UP,TAU*i/16.0)*float(q.r)
			out.append(VoxelShape.cube(a,0.104,GUM[2],0.82))
	for q: Dictionary in pads:
		var bounce := maxf(0.0,1.0-(age-float(q.spring))*3.1)
		for i in 22:
			var a := TAU*i/22.0
			var d := Vector3(cos(a),0,sin(a))
			var h := 0.111+sin(t*3.18+a*3.0)*0.042
			var p: Vector3=q.at+d*float(q.r)*0.91+UP*h
			out.append(VoxelShape.cube(p,0.113,GUM[2 if i%4==0 else 0],0.58,1.0,0.83))
			if q.tall and not q.hot and i%3==0:
				Nib.line(out,p,p+UP*2.06,0.069,GUM[1])
			for j in 3:
				var u := (j+1)/4.0
				var at: Vector3=q.at+d*u*float(q.r)+UP*(0.08+0.29*bounce*(1.0-u)+0.052*sin(8.0*u))
				out.append(VoxelShape.cube(at,0.131,Color("d94623") if q.hot else GUM[1 if i%6<2 else 0],0.29,1.0,0.88))
	for q: Dictionary in cuffs:
		if not is_instance_valid(q.p):
			continue
		for i in 11:
			var axis := Vector3.RIGHT.rotated(UP,TAU*i/11.0)
			var at: Vector3=q.p.global_position+axis*(float(q.p.half_ext.x)+0.044)
			out.append(VoxelShape.cube(at,0.067,GUM[3 if i%5==1 else 1],0.68,1.0,0.94))
	if not jet.is_empty():
		Nib.line(out,jet.from,jet.to,0.079,GUM[2],1.13)
