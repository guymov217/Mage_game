extends "res://scripts/duel/pairs/transmute_cast.gd"
## Convert an upright bearing surface in place. Its collision shape and
## structural identity stay intact until it is actually felled.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Cover := preload("res://scripts/duel/pairs/fold_cover.gd")
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
const HOST := &"ord_living_pier"
const SPRING := Color("c5f770")
var stand: Cover
var trunks := []
var pending := {}
var grips := []


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	stand = Cover.new(self)
	court.hits.landed.connect(_caught)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,SPRING)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
		pending[h.get_instance_id()] = {"f":f,"p":p,"at":at,"before":before,"until":age+0.2}
	return h


func _caught(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id) or f is Creature:
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if retired or not is_instance_valid(source) or age>=q.until or h.caster_id!=source.slot or q.f!=f or q.p!=p or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	_bind(q)


func _bind(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone or p.freeze or f.in_air() or RuneTrap.has_status(f,"rooted") or is_instance_valid(f.holding):
		return
	var foot := ground(p.global_position)
	if not foot.is_finite() or not sees(foot+UP*0.16,p.global_position):
		return
	var span := control(f,float(cfg.grip_s))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	var until := RuneTrap.clock()+span
	RuneTrap._status[id]["rooted"] = until
	grips.append({"f":f,"p":p,"at":foot,"id":id,"until":until,"end":age+span})
	note("gripped",id)
	cue("root_snap",foot)


func _loose(q: Dictionary) -> void:
	grips.erase(q)
	var status: Dictionary = RuneTrap._status.get(q.id,{})
	if status.get("rooted",-1.0)==q.until:
		status.erase("rooted")


func _box(b: Breakable) -> AABB:
	if is_instance_valid(b.whole_shape) and b.whole_shape.shape is CylinderShape3D:
		var shaft := b.whole_shape.shape as CylinderShape3D
		var extent := Vector3(2.0*shaft.radius,shaft.height,2.0*shaft.radius)
		return b.whole_shape.transform*AABB(-extent*0.5,extent)
	if b.local_box.has_volume():
		return b.local_box
	if is_instance_valid(b.whole_shape) and b.whole_shape.shape is BoxShape3D:
		var size := (b.whole_shape.shape as BoxShape3D).size
		return b.whole_shape.transform*AABB(-size*0.5,size)
	return AABB()


func _touches(b: Breakable,at: Vector3,r: float) -> Vector3:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or not b.is_inside_tree():
		return Vector3.INF
	var box := _box(b)
	if not box.has_volume():
		return Vector3.INF
	var p := b.to_global(b.to_local(at).clamp(box.position,box.end))
	if is_instance_valid(b.whole_shape) and b.whole_shape.shape is CylinderShape3D:
		var shaft := b.whole_shape.shape as CylinderShape3D
		var local := b.whole_shape.to_local(at)
		var side := local.slide(UP).limit_length(shaft.radius)
		p = b.whole_shape.to_global(side+UP*clampf(local.y,-shaft.height*0.5,shaft.height*0.5))
	if at.distance_to(p)>r:
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(at,p,MASK,[b.get_rid()])
	return p if at.is_equal_approx(p) or get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else Vector3.INF


func obstacle(b: Breakable,a: Vector3,_n: Vector3,_d: Vector3) -> void:
	if retired or trunks.size()>=int(cfg.trunk_n) or not is_instance_valid(b) or b.kind not in ["stone","marble"] or not court.is_ancestor_of(b) or b.has_meta(HOST) or not _touches(b,a,0.22).is_finite():
		return
	var box := _box(b)
	if box.size.y<float(cfg.trunk_min_m) or box.size.x>float(cfg.side_m) or box.size.z>float(cfg.side_m) or box.size.y>float(cfg.top_m):
		return
	if not b.carrying or b.global_basis.y.dot(UP)<0.95 or b.hp<=0.0:
		return
	var q := {"b":b,"original":b.kind,"pid":b.pid,"root":b.global_transform,"box":box,"end":age+float(cfg.grow_s),"next":age,"burn":INF,"cut":0,"edge_at":-1.0}
	b.set_meta(HOST,self)
	b.kind = "wood"
	trunks.append(q)
	note("trunk",b)
	cue("root_snap",a)
	_crown(q)


func present(q: Dictionary) -> void:
	if spec.form not in ["raise","wall","nova","beam"]:
		return
	var at: Vector3 = q.at+UP*0.68
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.kind not in ["stone","marble"] or not court.is_ancestor_of(b) or b.get_world_3d()!=get_world_3d():
			continue
		var p := _touches(b,at,float(q.r))
		if p.is_finite() and sees(ev.tip,at):
			obstacle(b,p,UP,flat_aim())


func _crown(q: Dictionary) -> void:
	if stand._taken():
		return
	var b: Breakable = q.b
	var box: AABB = q.box
	var at := b.to_global(box.get_center()+UP*box.size.y*0.5)
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x+float(cfg.branch_m),0.19,box.size.z+0.41)
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = shape
	test.transform = Transform3D(b.global_basis,at+UP*0.12)
	test.collision_mask = MASK|VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	if not get_world_3d().direct_space_state.intersect_shape(test,1).is_empty():
		return
	if stand.slot==null:
		stand.slot = SpellFx.new()
		stand.slot.name = "LivingCover"
		add_child(stand.slot)
		var list := court.get_node_or_null("DuelSpells") as DuelSpells
		if list!=null:
			list._track_wall(ev.slot,stand.slot)
	if stand._taken():
		return
	var roof := Breakable.make(self,"","wood",at,b.global_rotation.y,shape,UP*0.12,[],{},false,float(cfg.wood_hp))
	roof.has_chunk_model = false
	stand.serial += 1
	roof.pid = 296000000+posmod(cast_id,1000000)*16+stand.serial
	roof.local_box = AABB(UP*0.12-shape.size*0.5,shape.size)
	stand.blocks.append({"b":roof,"at":at,"pid":roof.pid,"size":shape.size,"host":q})
	note("canopy",roof)


func glacier_cover() -> bool:
	return stand!=null and stand.active()


func _alive(q: Dictionary) -> bool:
	return is_instance_valid(q.b) and q.b.is_inside_tree() and not q.b.broken and not q.b.is_queued_for_deletion() and q.b.pid==q.pid and q.b.kind=="wood" and q.b.has_meta(HOST) and q.b.get_meta(HOST)==self


func _restore(q: Dictionary) -> void:
	trunks.erase(q)
	for cap: Dictionary in stand.blocks.duplicate():
		if is_same(cap.host,q):
			stand.dismiss(cap)
	if is_instance_valid(q.b) and q.b.has_meta(HOST) and q.b.get_meta(HOST)==self:
		if _alive(q):
			q.b.kind = q.original
		q.b.remove_meta(HOST)


func _drop(q: Dictionary) -> void:
	if _alive(q):
		var b: Breakable = q.b
		var box: AABB = q.box
		var spot := b.to_global(box.get_center()-UP*box.size.y*0.31)
		b.collapse(spot,flat_aim(),Breakable.J_MIN)
		note("felled",spot)
	_restore(q)


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in trunks.duplicate():
		if _alive(q) and _touches(q.b,at,r).is_finite():
			_restore(q)
			note("restored",at)
	for q: Dictionary in grips.duplicate():
		if at.distance_to(q.at)<=r+0.16 or (is_instance_valid(q.p) and at.distance_to(q.p.global_position)<=r+0.16):
			_loose(q)


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in trunks:
		if _alive(q) and _touches(q.b,at,r+0.06).is_finite():
			q.burn = minf(float(q.burn),age+Tuning.f("combo.living_pier.burn_s"))
			note("ember",q.b)
	for q: Dictionary in grips.duplicate():
		if at.distance_to(q.at)<r+0.23 or (is_instance_valid(q.p) and at.distance_to(q.p.global_position)<r+0.16):
			_loose(q)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in trunks.duplicate():
		if not _alive(q) or age<q.edge_at or not _touches(q.b,b,r+0.045).is_finite():
			continue
		q.edge_at = age+float(cfg.chop_s)
		q.cut += 1
		note("notch",q.cut)
		if q.cut>=int(cfg.chops):
			_drop(q)
	for q: Dictionary in grips.duplicate():
		if is_instance_valid(q.p):
			var nearest := Geometry3D.get_closest_points_between_segments(a,b,q.at+UP*0.06,q.p.global_position)
			if nearest[0].distance_to(nearest[1])<r+0.056 and sees(nearest[0],nearest[1]):
				_loose(q)


func travel(_dt: float) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if not eligible(q.f) or age>=q.until:
			pending.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(id)
			_bind(q)
	for q: Dictionary in grips.duplicate():
		if age>=q.end or not eligible(q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or not ground(q.at,0.49).is_finite() or not sees(q.at+UP*0.15,q.p.global_position):
			_loose(q)
	if stand._taken():
		stand.close()
	for cap: Dictionary in stand.blocks.duplicate():
		if not is_instance_valid(cap.b) or cap.b.broken:
			stand.dismiss(cap)
	for q: Dictionary in trunks.duplicate():
		if not _alive(q) or age>=q.end or not q.b.global_transform.is_equal_approx(q.root):
			_restore(q)
		elif age>=q.burn:
			_drop(q)
		elif age>=q.next:
			q.next = age+float(cfg.read_s)
			for f: Fighter in others():
				if eligible(f) and not struck.has(f.get_instance_id()) and not f.in_air():
					var foot := leg(f)
					if not is_instance_valid(foot):
						continue
					var p := _touches(q.b,foot.global_position,float(cfg.grip_m))
					if p.is_finite():
						_impact(f,foot,foot.global_position,foot.global_position-p,0.67,false)


func extra() -> bool:
	return not pending.is_empty() or not trunks.is_empty() or not grips.is_empty()


func clear_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_caught):
		court.hits.landed.disconnect(_caught)
	pending.clear()
	for q: Dictionary in grips.duplicate():
		_loose(q)
	for q: Dictionary in trunks.duplicate():
		_restore(q)
	if stand!=null:
		stand.close()


func details(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,3,Color("3abb88"),Color("e2ffb6"))
	if retired or stand==null:
		return
	for q: Dictionary in grips:
		if is_instance_valid(q.p):
			var a: Vector3 = q.at+UP*0.083
			var p: Vector3 = q.p.global_position
			for i in 3:
				var bend := flat_aim().rotated(UP,TAU*i/3.0+age*2.9)*0.16
				Etch.line(out,a+bend,a.lerp(p,0.61)-bend,0.057,Leaf.BARK[i])
				Etch.line(out,a.lerp(p,0.61)-bend,p,0.052,Leaf.LEAVES[i],0.59)
	for q: Dictionary in trunks:
		if not _alive(q):
			continue
		var b: Breakable = q.b
		var box: AABB = q.box
		for i in 12:
			var d := Vector3(cos(TAU*i/12.0),0.0,sin(TAU*i/12.0))
			if not is_instance_valid(b.whole_shape) or not b.whole_shape.shape is CylinderShape3D:
				d /= maxf(absf(d.x),absf(d.z))
			var a := b.to_global(box.get_center()+(d-UP)*box.size*0.5)
			var p := b.to_global(box.get_center()+(d+UP)*box.size*0.5)
			var bend := a.lerp(p,0.44)+b.global_basis*d*0.072
			Etch.line(out,a,bend,0.135,Color("ff692a") if q.burn<INF else Leaf.BARK[i%4],0.45 if q.burn<INF else 0.0)
			Etch.line(out,bend,p,0.112,Leaf.BARK[(i+1)%4])
			if i%2:
				Etch.line(out,p,p+b.global_basis*d*0.27,0.115,Leaf.LEAVES[i%4])
	for cap: Dictionary in stand.blocks:
		if not is_instance_valid(cap.b) or cap.b.broken:
			continue
		var b: Breakable = cap.b
		for i in 4:
			var a := (b.local_box as AABB).get_center()+Vector3.BACK*(i-1.5)*b.local_box.size.z*0.24
			var r := Vector3.RIGHT*b.local_box.size.x*0.49
			Etch.line(out,b.to_global(a-r),b.to_global(a+r),0.21,Leaf.LEAVES[i])
