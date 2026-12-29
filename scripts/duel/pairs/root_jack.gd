extends "res://scripts/duel/pairs/seam_roots.gd"
## Upheaval. An advancing root hooks real floor. Each useful slab
## tips from its lower edge only while the next pose is clear.
const LIFTED := &"jack_floor_sites"
var levers := []
var knot := false


func _soil(at: Vector3,span := 0.34) -> Dictionary:
	if not at.is_finite():
		return {}
	var query := PhysicsRayQueryParameters3D.create(at+UP*span,at-UP*span,VoxelPart.LAYER_WORLD)
	query.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<0.73 or hit.collider is FloorLayer:
		return {}
	var b := hit.collider as Breakable
	if b!=null and (b.broken or (b.family!="tile" and not b.has_meta(&"through_layer"))):
		return {}
	if hit.collider.has_meta(&"bedrock"):
		return {}
	return hit


func _remember(_a: Vector3,_b: Vector3) -> void:
	pass


func _old(_at: Vector3,_d: Vector3) -> bool:
	return false


func _reach() -> float:
	return float(cfg.flip_m)


func _path(end: Vector3) -> void:
	var from := feet_point()
	if not end.is_finite() or not from.is_finite():
		return
	var d := (end-from).slide(UP)
	if d.is_zero_approx():
		return
	_trace(from,d,minf(float(cfg.run_m),d.length()+float(cfg.catch_m)))
	cue("root_creep",from)


func bolt() -> void:
	_path(ev.lock_point)


func burst() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.24):
		_star(at,int(cfg.spokes),float(cfg.burst_m))


func _held_line() -> void:
	_path(jet.to)
	planted = true


func wall() -> void:
	for at: Vector3 in row(5,spec.radius_m):
		if sees(ev.tip,at+UP*0.26):
			_trace(at,flat_aim(),float(cfg.flip_m))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.26):
		_star(at,int(cfg.spokes),_reach())
		_lever(at,-flat_aim(),true)


func _spring(f: Fighter,at: Vector3) -> void:
	var axis := (f.torso.global_position-at).slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	_trace(at,axis,float(cfg.flip_m))
	_lever(at,axis,false)


func _reached(q: Dictionary,p: Vector3) -> void:
	if int(q.at)%int(cfg.slab_steps)==1:
		_lever(p,q.d,false)


func _lever(at: Vector3,d: Vector3,column: bool) -> void:
	if rocks.size()>=Tuning.i("combo.upheaval.slabs"):
		return
	var tiles: Array = home.scar.get_meta(LIFTED,[])
	for mark: Vector3 in tiles:
		if at.distance_to(mark)<float(cfg.spacing_m):
			return
	var soil := _soil(at)
	if soil.is_empty():
		return
	var block := soil.collider as Breakable
	if block!=null and terrain.has(block.get_instance_id()):
		return
	if block!=null and block.has_meta(&"through_layer"):
		if not block.broken and is_instance_valid(HitQueue.current):
			HitQueue.current.push_prop(block,at,float(cfg.layer_J),Vector3.DOWN)
			terrain[block.get_instance_id()] = true
			note("through",at)
		return
	var size := Vector3(0.62,1.56,0.57) if column else Vector3(0.74,0.16,0.93)
	var side := d.cross(UP)
	var start := at+side*(0.52 if spec.form in ["beam","bolt"] else 0.0)
	var slab := SeamStone.deposit(self,start,size,float(cfg.slab_kg),Vector3.ZERO,column)
	if not is_instance_valid(slab):
		return
	_chip(at)
	tiles.append(at)
	while tiles.size()>int(cfg.memory_n):
		tiles.pop_front()
	home.scar.set_meta(LIFTED,tiles)
	var target := 0.0 if column else float(cfg.tilt_rad)
	var axis := -flat_aim().cross(UP)
	if d.dot(flat_aim())<0.0:
		axis = -axis
	levers.append({"body":slab,"initial":slab.global_transform,"axis":axis,"born":age,
		"size":size,"angle":target,"base":at,"set":column})
	release_at = maxf(release_at,age+float(cfg.cover_s))
	note("slab",slab)


func _tip(q: Dictionary) -> void:
	if q.set or not is_instance_valid(q.body) or not q.body.freeze:
		return
	var body: Breakable.Piece = q.body
	var u := clampf((age-float(q.born))/float(cfg.tip_s),0.0,1.0)
	var angle := smoothstep(0.0,1.0,u)*float(q.angle)
	var pose: Transform3D = q.initial
	var shape := BoxShape3D.new()
	shape.size = q.size
	var hinge: Vector3 = q.axis.cross(UP)*shape.size.z*0.5-UP*shape.size.y*0.5
	var turn := Basis(q.axis,angle)
	pose.basis = turn*pose.basis
	pose.origin += hinge-turn*hinge
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = pose
	query.exclude = [body.get_rid()]
	query.collision_mask = MASK|VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		q.set = true
		note("braced",body)
		return
	body.global_transform = pose
	if u>=1.0:
		q.set = true
		note("tipped",body)


# The travelling root runs under the slabs it has just levered.
# Only this cast's hinged pieces are above the same live root.
# Dislodged rocks, another cast's rubble and ordinary cover still block it.
func _root_clear(a: Vector3,b: Vector3) -> bool:
	if levers.is_empty() or a.distance_squared_to(b)<0.0001:
		return super(a,b)
	var omit: Array[RID] = []
	for hinge: Dictionary in levers:
		var slab := hinge.body as Breakable.Piece
		if is_instance_valid(slab) and slab.freeze:
			omit.append(slab.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(a,b,MASK,omit)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _scan(q: Dictionary,_from: Vector3,to: Vector3) -> void:
	var a: Vector3 = q.pts[maxi(0,int(q.at)-2)]
	super(q,a,to)


func _catch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if caught.has(f.get_instance_id()) or warded(f,d,p.global_position,"nature"):
		return
	var way := (d+UP*float(cfg.lift_k)).normalized()
	var share_k := Tuning.f("combo.payload_share")
	var body := blow(f,p,p.global_position,way,budget*(1.0-share_k),"nature")
	if body==null:
		return
	body.set_meta(&"bone_safe",true)
	body.set_meta(&"school_trial",true)
	caught[f.get_instance_id()] = true
	var ankles := RuneTrap.shins_of(f)
	if f is Creature or ankles.is_empty():
		ankles = [p]
	var may_close := not knot
	if may_close:
		knot = true
		for shin: VoxelPart in ankles:
			if not is_instance_valid(shin) or shin.missing or shin.severed or not _root_clear(at+UP*0.2,shin.global_position):
				continue
			var hit := blow(f,shin,shin.global_position,way,budget*share_k/float(ankles.size()),"earth")
			if hit!=null:
				hit.set_meta(&"school_trial",true)
				hit.set_meta(&"bone_safe",hit.momentum()<float(cfg.bone_J))
				stamps.append({"limb":shin,"until":age+float(cfg.knot_s)})
		note("knot",f)
	pay_off(f,way,float(cfg.recoil_mps),preload("res://scripts/duel/pairs/ore_art.gd").dust(),"earth")
	note("levered",p)
	splash(at,UP,13,2.2,0.079,[PALE,ROOT,LEAF],0.49)
	if may_close and not f is Creature and f.state=="stand" and not Knockback.guarded(f):
		var span := float(cfg.down_s)
		if RuneTrap.claim_control(f,span):
			f.fall(span)
			note("tripped",f)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in tracks:
		if q.lost or q.at==0:
			continue
		var points := Geometry3D.get_closest_points_between_segments(a,b,q.pts[0],q.pts[q.at])
		if points[0].distance_to(points[1])<r+0.12:
			q.lost = true
			note("cut",points[1])


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in levers.duplicate():
		var body: Breakable.Piece = q.body
		if not is_instance_valid(body) or body.global_position.distance_to(at)>r+0.68:
			continue
		levers.erase(q)
		rocks.erase(body)
		body.freeze = false
		body.set_physics_process(true)
		var d := (body.global_position-at).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim().cross(UP)
		body.apply_central_impulse((d+UP*0.29)*body.mass*float(cfg.scatter_mps))
		note("swept",body)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in levers:
		_tip(q)


func _fall_cover() -> void:
	levers.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in levers:
		if not is_instance_valid(q.body):
			continue
		var foot: Vector3 = q.base+UP*0.034
		for i in range(-1,2):
			var off := flat_aim().cross(UP)*0.11*i
			var tip: Vector3 = q.body.global_position+off
			Ink.line(out,foot+off,tip,0.079,ROOT,0.29)
			Ink.line(out,foot+off+UP*0.041,tip+UP*0.052,0.036,LEAF,0.56)
	for mark: Dictionary in stamps:
		if not is_instance_valid(mark.limb):
			continue
		for i in 8:
			var radial := Vector3.RIGHT.rotated(UP,i*TAU/8.0)
			var at: Vector3 = mark.limb.global_position+radial*0.154+UP*(0.19-i*0.046)
			out.append(VoxelShape.cube(at,0.115,PALE if i%2 else ROOT,0.47))
