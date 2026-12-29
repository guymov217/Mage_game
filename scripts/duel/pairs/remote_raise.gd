extends "res://scripts/duel/pairs/door_cast.gd"
## A rising guard already owns its summon slot at the distant entrance.
## Only the completed pass spends bone. An empty portal still has its
## ordinary Space impact, but cannot conjure a skeleton out of nothing.
const Guard := preload("res://scripts/duel/pairs/marrow_guard.gd")
const Bone := preload("res://scripts/duel/pairs/bone_hands.gd")
const Art := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const CLAIM := &"ord_remote_bone"
var guards := []
var spent := 0
var quiet := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.solid.contacted.connect(_hit_guard)
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.BONE,"sparks":[Lip.JADE,Bone.IVORY],"light":Lip.JADE,"n":12}


func exit_vector(at: Vector3) -> Vector3:
	if spec.form in ["raise","rune"]:
		return UP*float(cfg.drop_m)
	var side := flat_aim().cross(UP)
	if spec.form in ["burst","nova"]:
		side = (feet_point()-at).slide(UP).normalized()
		if side.is_zero_approx():
			side = -flat_aim()
		side = side.rotated(UP,0.56)
	var offset := side*float(cfg.side_m)+UP*1.03
	if not Mouth.clear(self,at,at+offset,0.31):
		offset = -side*float(cfg.side_m)+UP*1.03
	return offset


func burst() -> void:
	var pt := ground(feet_point()+flat_aim()*float(cfg.blast_m))
	if pt.is_finite() and sees(ev.tip,pt+UP*0.62):
		_point(pt,float(cfg.burst_m),0.91)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	var count := marks.size()
	super(at,r,k,wait,single)
	if marks.size()==count:
		return
	var q: Dictionary = marks.back()
	q["low"] = spec.form in ["raise","rune"]
	if q.low:
		q.exit = at+UP*0.095
		q.dir = UP
	q["guard"] = null
	_reserve(q)


func _pool() -> Array:
	var pool := []
	for piece: SolidPieces.Piece in court.solid.pieces:
		if piece.cls=="bone":
			pool.append({"part":null,"piece":piece,"stock":piece})
	var bodies := Growth.bodies()
	if duel==null:
		for dead: Creature in home.room.d.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	for f: Fighter in bodies:
		if not is_instance_valid(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not court.is_ancestor_of(p) or p.has_meta(&"carried_bone"):
				continue
			if (p.severed or (p==f.torso and not f.alive)) and Bone.has_bone(p):
				pool.append({"part":p,"piece":null,"stock":p})
	var sorted := []
	for pick: Dictionary in pool:
		var pt := Bone.position(pick)
		if not pt.is_finite() or pick.stock.has_meta(CLAIM) or Bone.buried(self,pt):
			continue
		var gap := ev.tip.distance_to(pt)
		if gap>Tuning.f("combo.remote_raise.range_m"):
			continue
		pick["gap"] = gap
		pick["pt"] = pt
		sorted.append(pick)
	sorted.sort_custom(func(a,b):return a.gap<b.gap)
	return sorted


func _foot(body: Guard,at: Vector3,d: Vector3,limit: float) -> Vector3:
	var x := d.cross(UP)
	for shift: Vector3 in [Vector3.ZERO,d*0.83,-d*0.85,x*0.86,-x*0.86,d*1.14,-d*1.14]:
		var foot := ground(at+shift+UP*0.14)
		if not foot.is_finite() or absf(foot.y-at.y)>limit or Bone.buried(self,foot):
			continue
		if body.can_stand(self,foot) and sees(at+UP*0.16,foot+UP*0.65):
			return foot
	return Vector3.INF


func _reserve(q: Dictionary) -> void:
	var cap := 2 if spec.form in ["nova","wall"] else 1
	if spent>=cap or not Slots.enough(self) or not source.alive:
		return
	var body := Guard.new()
	for pick: Dictionary in _pool():
		var foot := _foot(body,pick.pt,flat_aim(),1.67)
		if not foot.is_finite():
			continue
		body.lead = {"stock":pick,"waiting":true,"next":INF,"n":0,"single":q.single,"end":q.due}
		pick.stock.set_meta(CLAIM,body.get_instance_id())
		body.wake(self,foot,flat_aim(),pick.pt,Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share"))
		guards.append(body)
		if duel==null:
			home.room.d.projectiles.register_summon(body)
		q.guard = body
		spent += 1
		cue("bone_click",pick.pt)
		note("entry",pick.pt)
		return
	body.free()
	note("bare")


func _present(body: Guard) -> bool:
	var pick: Dictionary = body.lead.stock
	var at := Bone.position(pick)
	if not at.is_finite() or Bone.buried(self,at) or at.distance_to(pick.pt)>float(cfg.slip_m):
		return false
	if pick.piece!=null and pick.piece not in court.solid.pieces:
		return false
	return pick.stock.get_meta(CLAIM,0)==body.get_instance_id()


func _release(body: Guard) -> void:
	if not body.lead.has("stock"):
		return
	var item: Variant = body.lead.stock.stock
	if is_instance_valid(item) and item.get_meta(CLAIM,0)==body.get_instance_id():
		item.remove_meta(CLAIM)
	body.lead.erase("stock")


func _hit_guard(piece: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or piece.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var body: Guard = hit.collider
	body.hp -= maxf(float(hit.get("J",0.0)),piece.mass_kg*float(hit.get("speed",0.0)))
	if body.hp<=0.0 or piece.school=="life":
		body.retire()


func dismiss(body: Guard) -> void:
	_release(body)
	guards.erase(body)
	if not retired:
		note("dust",body.get_instance_id())
		cue("bone_crack",body.global_position+UP)


func _hit(f: Fighter,p: VoxelPart,point: Vector3,d: Vector3,k: float,arrival: bool) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	var h := blow(f,p,point,d,budget*k,"space" if arrival else "necromancy")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power*1.7),0.53,1.0))
	var flat := d.slide(UP).normalized()
	var dv := float(cfg.push_mps)*clampf(sqrt(spec.power*k*1.77),0.47,1.0)
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),dv/maxf(0.1,Tuning.f("knockback.gain_hit")),Art.print_of(),"space" if arrival else "necromancy")
	note("pressure",f.get_instance_id())
	note("arrival" if arrival else "claw",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func unfold(q: Dictionary) -> void:
	q["end"] = age+float(cfg.glow_s)
	# A wall tests its moving fingers during the opening, not the
	# occupant of the whole radius when the portal first lights.
	for f: Fighter in others() if spec.form!="wall" else []:
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := brushes(f,q.exit,float(cfg.seek_m)) if f is Creature else (leg(f) if q.low else f.torso)
		if not is_instance_valid(p) or not sees(q.exit,p.global_position) or absf(p.global_position.y-q.at.y)>2.56:
			continue
		if not q.low and Mouth.guarded(self,f,q.gate,p.global_position,"space"):
			continue
		_hit(f,p,p.global_position,q.dir,float(cfg.hit_k)*float(q.k),true)
	if not is_instance_valid(q.guard) or q.guard.dead:
		return
	var body: Guard = q.guard
	var ref := Vector3(q.exit.x,q.at.y,q.exit.z)
	var way: Vector3 = flat_aim() if q.low else q.dir
	var exit := _foot(body,ref,way,0.46)
	if not exit.is_finite() or not _present(body) or not Bone.spend(body.lead.stock):
		body.retire()
		note("lost")
		return
	_release(body)
	body.lead.waiting = false
	body.lead.next = age+float(cfg.wind_s)
	body.global_position = exit
	body.face = way
	body.from_bone = q.exit
	body._height(0.12 if q.low else 0.46)
	body.born = age-body.growth*float(cfg.rise_s)
	body.reset_physics_interpolation()
	cue("bone_click",q.exit)
	note("stepped",body.get_instance_id())


func _hunt(body: Guard,dt: float) -> void:
	if body.lead.n>=int(cfg.blows_n):
		return
	var gap := float(cfg.seek_m)
	var foe_: Fighter
	var part: VoxelPart
	var center := body.global_position+UP*1.01
	for f: Fighter in others():
		if not eligible(f,body.lead.single) or left_for(f)<0.12 or not f.alive:
			continue
		var p := brushes(f,center,gap) if f is Creature else f.torso
		if not is_instance_valid(p) or not body.clear_to(p.global_position):
			continue
		var d := center.distance_to(p.global_position)
		if d<gap:
			gap = d
			foe_ = f
			part = p
	if foe_==null:
		return
	var point := part.global_position
	if not body.pursue(point,dt,float(cfg.walk_mps),float(cfg.claw_m)):
		return
	if age<body.lead.next:
		body.curl = 0.41
		return
	body.curl = 0.87
	body.fist = 1.0
	body.lead.next = age+float(cfg.recover_s)
	body.lead.n += 1
	if not warded(foe_,body.face,point,"necromancy"):
		_hit(foe_,part,point,body.face,float(cfg.claw_k),false)


func after(dt: float) -> void:
	for body: Guard in guards.duplicate():
		if not is_instance_valid(body):
			guards.erase(body)
			continue
		if body.dead:
			continue
		if body.lead.waiting:
			if not _present(body) or age>=float(body.lead.end):
				body.retire()
				continue
			body._height(clampf((age-body.born)/float(cfg.rise_s),0.05,1.0))
			body.curl = body.growth
			continue
		if body.step(dt):
			body.fist = move_toward(body.fist,0.0,dt*4.3)
			body.curl = move_toward(body.curl,0.0,dt*3.1)
			_hunt(body,dt)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["life","fire"]:
		return
	for body: Guard in guards.duplicate():
		if not is_instance_valid(body):
			continue
		if (school=="life" and body.gap(at)<=r) or (body.lead.waiting and body.from_bone.distance_to(at)<=r+0.31):
			body.retire()


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in marks.duplicate():
		if not is_instance_valid(q.guard) or q.guard.dead:
			continue
		if q.guard.from_bone.distance_to(at)<=r+0.31:
			marks.erase(q)
			note("sealed",at)
			q.guard.retire()
		elif near_door(q,at,r):
			q.guard.retire()
	super(at,r)


func busy() -> bool:
	return not guards.is_empty() or super()


func retire() -> void:
	if retired:
		return
	super()
	for body: Guard in guards.duplicate():
		if is_instance_valid(body):
			body.retire()
	guards.clear()


func details(out: Array) -> void:
	var clock := 0.0 if quiet else age
	for body: Guard in guards:
		if not is_instance_valid(body) or body.dead:
			continue
		var hands := body.pose(out,clock,0)
		if body.lead.waiting:
			var ring_at := body.global_position+UP*(0.28+body.growth*1.38)
			Lip.lip(out,ring_at,UP,0.73,clock,1.0)
			for pt: Vector3 in hands:
				Art.bone(out,pt,ring_at+pt.direction_to(ring_at)*0.14,0.061,Lip.JADE)
		else:
			for pt: Vector3 in hands:
				Lip.lip(out,pt,body.face,0.109+0.043*body.fist,clock,1.0)
	for q: Dictionary in marks+fields:
		var open := q.has("end")
		var axis: Vector3 = q.dir
		var side: Vector3 = axis.cross(UP).normalized() if not q.low else q.axis
		var up := UP if not q.low else side.cross(UP)
		Lip.lip(out,q.exit,axis,0.781,clock,1.0 if open else 0.76)
		for i in 9:
			var d := (side*cos(PI*i/8.0)+up*sin(PI*i/8.0))
			Art.bone(out,q.exit+d*0.68,q.exit+d*0.86+axis*(0.14 if open else 0.04),0.079)
		if open:
			_arriving_hands(q,out,true)


func _arriving_hands(q: Dictionary,out: Array,arms: bool) -> void:
	var axis: Vector3 = q.dir
	var side: Vector3 = axis.cross(UP).normalized() if not q.low else q.axis
	var up := UP if not q.low else side.cross(UP)
	var u := clampf((age-float(q.t))/float(cfg.glow_s),0.0,1.0)
	var palm: Vector3 = q.exit+axis*minf(2.35,q.exit.distance_to(q.at))*minf(u*3.0,1.0)
	for s: float in [-1.0,1.0]:
		var wrist := palm+side*s*0.24
		if arms:
			Art.bone(out,q.exit+side*s*0.38,wrist,0.094)
		Bone.hand(out,wrist,axis,up,0.96,1.0-u,s)


func refresh(q: Dictionary,_dt: float,_read: bool) -> void:
	if spec.form!="wall":
		return
	var hands := []
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id) or not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r):
			continue
		if hands.is_empty():
			_arriving_hands(q,hands,false)
		_wall_contact(q,f,hands)


func _wall_contact(q: Dictionary,f: Fighter,hands: Array) -> void:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var inverse := p.global_transform.affine_inverse()
		var unit := p.vf*p.part_scale
		for cube: Array in hands:
			var center: Vector3 = inverse*cube[0]
			var radius := (float(cube[1])+unit)*0.5
			if ((center.abs()-p.half_ext).max(Vector3.ZERO)).length_squared()>radius*radius:
				continue
			var cells := p.voxels_within(center,radius,1)
			if cells.is_empty():
				continue
			var touch := p.to_global(p.local_of(cells[0]))
			if not sees(q.exit,touch) or Mouth.guarded(self,f,q.gate,touch,"space"):
				return
			_hit(f,p,touch,q.dir,float(cfg.hit_k)*float(q.k),true)
			return
