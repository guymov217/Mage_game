extends "res://scripts/duel/pairs/perfect_quartet.gd"
## Only the thickening stem can close. A missed root cannot change
## its mind and grab a second fighter who arrives late.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Mint := Color("a4ec87")
const Plum := Color("cd98ff")
const Stem := Color("347851")
var planted := {}
var knots := []
var slab: Breakable
var claim: SpellFx
var wall_tried := false


func _allowed(f: Fighter) -> bool:
	if not retired and f!=source and Suture.friendly(self,f) and is_instance_valid(f.torso):
		return true
	return super(f)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if f!=source and _allowed(f) and Suture.friendly(self,f):
		if not _touched.has(f.get_instance_id()):
			_touched[f.get_instance_id()] = true
			_plant(f,true)
		return false
	return super(f,p,at,d,k)


func _send(d: Vector3,k: float) -> void:
	var p := throw_body("life",budget*k,_contact.bind(k),_empty,ev.tip,d,float(cfg.bolt_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.g = 0.0
		p.can_sever = false
		p.set_meta(&"violet_share",k)
		travelling(p)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,amount: float,_school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	return super(f,p,at,d,amount,"life",kind,heat)


func deliver(f: Fighter,_p: VoxelPart) -> void:
	_plant(f,false)


func _plant(f: Fighter,ally: bool) -> void:
	if retired or not is_instance_valid(f.torso):
		return
	var a := f.torso.global_position
	var base := ground(a+flat_aim()*(0.0 if ally else 0.42))
	if not base.is_finite() or not sees(a,base+UP*0.13):
		return
	var buds := [base]
	for j in 3:
		var point := ground(base+flat_aim().rotated(UP,j*TAU/3.0)*0.83+UP*0.15)
		if point.is_finite() and sees(base+UP*0.24,point+UP*0.24):
			buds.append(point)
	var id := f.get_instance_id()
	planted[id] = {"f":f,"at":base,"buds":buds,"ally":ally,"born":age}
	note("sprout",id)


func _close(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not _allowed(f) or f.in_air() or flat_gap(f,q.at)>float(cfg.snare_m) or not sees(q.at+UP*0.15,f.torso.global_position):
		note("stepped_out")
		return
	if q.ally:
		if Suture.friendly(self,f):
			if preload("res://scripts/duel/pairs/false_target.gd").spend(f,q.at):
				note("decoy",f)
				return
			var cuts := Suture.wounds(f,q.at)
			if not cuts.is_empty() and Suture.close(cuts[0]):
				note("stitched",cuts[0])
		return
	if Suture.friendly(self,f):
		return
	var span := float(cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(spec.power,0.72,1.0)
	var rope := hold(f,q.at,span,{"colors":[Stem,Mint,Plum],"width_m":0.068,"turns":2.42,"emit":0.23})
	if rope!=null:
		knots.append(rope)
		note("caught",f.get_instance_id())
		cue("vine_snap",q.at)
	else:
		note("resisted")


func _hedge() -> void:
	wall_tried = true
	var at: Vector3 = sites[sites.size()>>1].at
	var d := flat_aim()
	var yaw := atan2(d.x,d.z)
	var box := BoxShape3D.new()
	box.size = Vector3(float(cfg.half_m)*2.0,1.39,0.28)
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = box
	check.collision_mask = MASK|VoxelPart.LAYER_BODY
	check.transform = Transform3D(Basis(UP,yaw),at+UP*0.74)
	if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
		note("crowded")
		return
	claim = SpellFx.new()
	claim.name = "LivingTell"
	add_child(claim)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if is_instance_valid(spells):
		spells._track_wall(ev.slot,claim)
	else:
		var existing := []
		for other: Node in home._alive():
			if other!=self and not other.retired and other.source==source and other.has_method("_lose_cover") and is_instance_valid(other.slab):
				existing.append(other)
		while existing.size()>=maxi(1,Tuning.i("duel.max_walls")):
			existing.pop_front()._lose_cover()
	if claim.done or claim.is_queued_for_deletion():
		return
	slab = Breakable.make(self,"","wood",to_local(at),yaw,box,UP*0.74,[],{},false,float(cfg.hedge_hp))
	slab.has_chunk_model = false
	slab.pid = 293000000+posmod(cast_id,1000000)
	slab.set_meta(&"awake_wall",true)
	note("hedge",slab.pid)


func _lose_cover() -> void:
	if is_instance_valid(slab) and not slab.broken:
		slab.away()
	if is_instance_valid(claim):
		claim.done = true
		claim.queue_free()
	slab = null
	claim = null
	sites.clear()


func advance(dt: float) -> void:
	super(dt)
	var delay := Tuning.f("combo.illusion_life.grow_s")
	if spec.form=="wall" and not wall_tried and not sites.is_empty() and age>=delay:
		_hedge()
	if slab!=null and (not is_instance_valid(slab) or slab.broken or sites.is_empty() or not is_instance_valid(claim) or claim.done or claim.is_queued_for_deletion()):
		_lose_cover()
	for id: int in planted.keys():
		var q: Dictionary = planted[id]
		if not is_instance_valid(q.f) or not q.f.alive:
			planted.erase(id)
		elif age>=float(q.born)+delay:
			planted.erase(id)
			_close(q)
	knots = knots.filter(func(g):return is_instance_valid(g) and not g.done)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	# Light removes the images. Fire only consumes the live plant.
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("singed",-1)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.25 and sees(at,trap.at+UP*0.093):
		trap.clear()
	if not ray.is_empty() and Geometry3D.get_closest_point_to_segment(at,ray.from,ray.to).distance_to(at)<=r:
		held = -1.0
		ray.clear()
	if coat>0.0 and brushes(source,at,r)!=null:
		coat = 0.0
	for q: Dictionary in sites.duplicate():
		if (q.at+UP*0.67).distance_to(at)<r+0.72:
			if spec.form=="wall":
				_lose_cover()
				break
			sites.erase(q)
	for id: int in planted.keys():
		var a: Vector3 = planted[id].at
		if a.distance_to(at)<r+0.43 and sees(a+UP*0.15,at):
			planted.erase(id)
			note("singed",id)
	for g: Grip in knots:
		if is_instance_valid(g) and not g.done and g.anchor.distance_to(at)<r+0.89:
			g.burn()
	if is_instance_valid(slab) and flat_aim().dot(at-slab.global_position) < r+0.39:
		var pos := slab.to_local(at)
		if absf(pos.z)<=r+0.39 and absf(pos.x)<r+float(cfg.half_m) and absf(pos.y-0.74)<r+0.74:
			_lose_cover()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if opened or retired:
		return
	for q: Dictionary in planted.values():
		for pt: Vector3 in q.buds:
			if skin==q.f or _crosses(a,b,pt+UP*0.19,width+0.34):
				_expose()
				return


func active() -> bool:
	return super() or not planted.is_empty() or not knots.is_empty() or is_instance_valid(slab)


func clear_objects() -> void:
	for g: Grip in knots:
		if is_instance_valid(g) and not g.done:
			g.release("gone")
	knots.clear()
	planted.clear()
	_lose_cover()
	super()


func _stem(out: Array,base: Vector3,u: float,k: float) -> void:
	var prev := base
	var d := flat_aim().cross(UP)
	for i in 8:
		var v := (i+1)/8.0
		var axis := d.rotated(UP,v*TAU+u*0.62)
		var next := base+(axis*(0.034+u*0.13)+UP*(0.21+u*0.93)*v)*k
		Etch.line(out,prev,next,0.057+u*0.041,Stem,0.31)
		if i%2:
			var tip := next+(axis*(0.12+u*0.29)+UP*0.11)*k
			Etch.line(out,next,tip,0.044+u*0.041,Mint,0.57)
			out.append(VoxelShape.cube(tip,0.073+u*0.051,Plum,0.81))
		prev = next


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	out.append(VoxelShape.cube(a,0.17*scale_,Plum,1.07))
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for j in 5:
		var wing := side.rotated(d,j*TAU/5.0)*0.159*scale_
		Etch.line(out,a+d*0.119*scale_,a+wing,0.063*scale_,Mint,0.82)
		Etch.line(out,a+wing,a-d*0.32*scale_,0.054*scale_,Stem,0.4)


func _panel(out: Array,a: Vector3,high: bool,_t: float) -> void:
	var u := 0.0
	for q: Dictionary in sites:
		if a.is_equal_approx(q.at):
			u = clampf(age/Tuning.f("combo.illusion_life.grow_s"),0.0,1.0)
	var x := flat_aim().cross(UP)
	for i in range(-1,2):
		_stem(out,a+x*i*0.29,u,1.54 if high else 1.17)
	if u>0.0:
		Etch.line(out,a-x*0.54+UP*1.0*u,a+x*0.54+UP*1.0*u,0.093,Stem,0.4)


func picture(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in planted.values():
		var u := clampf((age-float(q.born))/Tuning.f("combo.illusion_life.grow_s"),0.0,1.0)
		for i: int in q.buds.size():
			if i==0 or not opened:
				_stem(out,q.buds[i],u if i==0 else 0.0,1.0)
