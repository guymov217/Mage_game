extends "res://scripts/duel/pairs/cast_lens.gd"
## Dead timber and an actual wooden wand can both wake. Temporary
## shapes are checked against the world and the fighters before growth.
const Wand := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Nib := preload("res://scripts/duel/pairs/wing_etch.gd")
const WOOD := [Color("5a321f"),Color("97df41"),Color("ffd363"),Color("f2ffc0")]
const TAG := &"heartwood_twigs"
const GUARD := &"heartwood_guard"
var trees := []
var leaves := {}
var woke := {}
var serial := 0
var lane_done := false


func burst() -> void:
	_point(feet_point(),float(cfg.burst_m),0.83,0.1)


func imbue() -> void:
	super()
	_leaf(source,true)


func _leaf(f: Fighter, own: bool) -> bool:
	var w := Wand.wizard_of(self,f)
	if not is_instance_valid(w):
		return false
	var wand := w.held_wand()
	if not is_instance_valid(wand) or wand.has_meta(TAG) or wand.material_count(["wood"])==0 or wand.is_stub():
		return false
	var span := float(cfg.twig_s)*Tuning.f("combo.payload_share")
	if not own:
		span=control(f,span)
	if span<=0.0:
		return false
	var id := f.get_instance_id()
	leaves[id]={"f":f,"rod":wand,"w":w,"own":own,"end":age+span,"id":id}
	wand.set_meta(TAG,get_instance_id())
	if own:
		f.set_meta(GUARD,self)
	note("leaf",id)
	return true


func _strip(q: Dictionary) -> void:
	leaves.erase(q.id)
	if is_instance_valid(q.rod) and q.rod.get_meta(TAG,0)==get_instance_id():
		q.rod.remove_meta(TAG)
	if is_instance_valid(q.f) and q.f.has_meta(GUARD) and q.f.get_meta(GUARD)==self:
		q.f.remove_meta(GUARD)
	note("stripped",q.id)


func spend_leaf(f: Fighter, hit: HitEvent, part: VoxelPart) -> bool:
	if retired or f!=source or coat<=0.0 or not leaves.has(f.get_instance_id()) or (hit.caster_id==source.slot and not hit.has_meta(&"attacking_creature")) or hit.kind=="burn":
		return false
	var q: Dictionary=leaves[f.get_instance_id()]
	if not is_instance_valid(q.rod) or not is_instance_valid(q.w) or q.w.held_wand()!=q.rod or not is_instance_valid(part):
		return false
	var sender := coat_hit(hit,part.global_position)
	if not others().any(func(who: Fighter): return not friend(who) and coat_from(who,sender)):
		return false
	_strip(q)
	splash(part.global_position,UP,9,1.53,0.071,WOOD,0.53)
	note("caught",part)
	return true


func rider(f: Fighter,p: VoxelPart,face: Vector3,_axis: Vector3,k: float) -> void:
	var leafed := _leaf(f,false)
	if not leafed and mobile(f) and control(f,0.41)>0.0:
		f.slow(0.41,0.66)
		note("barbed",p)
	if spec.form in ["rune","wall","burst"]:
		var at := ground(face)
		if at.is_finite():
			_buckle(at,k,spec.form=="rune")
	if k>0.89 or not leafed:
		_waken(face,k)


func _support(at: Vector3, ignore: Breakable=null) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.13,at-UP*0.41,MASK)
	if is_instance_valid(ignore):
		ray.exclude=[ignore.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _build(at: Vector3, dimensions: Vector3, tilt: float, kind: String, host: Breakable=null) -> bool:
	if not at.is_finite() or serial>=int(cfg.stock_n):
		return false
	var box := BoxShape3D.new()
	box.size=dimensions
	var yaw := atan2(flat_aim().x,flat_aim().z)
	var basis := Basis(UP,yaw)*Basis(Vector3.RIGHT,tilt)
	var h := 0.5*(absf(sin(tilt))*dimensions.z+absf(cos(tilt))*dimensions.y)
	var pos := at+UP*(h+0.028)
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape=box
	shape.transform=Transform3D(basis,pos)
	shape.collision_mask=MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	shape.margin=0.014
	if not get_world_3d().direct_space_state.intersect_shape(shape,1).is_empty():
		return false
	if _support(at).is_empty():
		return false
	serial+=1
	var b := Breakable.make(court,"","wood",court.to_local(pos),yaw,box,Vector3.ZERO,[],{},false,0.49)
	b.global_basis=basis
	b.local_box=AABB(-0.5*dimensions,dimensions)
	b.has_chunk_model=false
	b.pid=313000000+posmod(int(cast_id),1000000)*8+serial
	b.set_meta(&"cover",true)
	b.set_meta(&"kind","wood")
	trees.append({"b":b,"host":host,"linked":host!=null,"at":at,"end":age+float(cfg.life_wood_s),
		"size":dimensions,"kind":kind})
	note(kind,b)
	return true


func _buckle(at: Vector3, k: float, planted: bool) -> void:
	var support := _support(at)
	if support.is_empty():
		return
	var b := SolidPieces.breakable_of(support.collider)
	var real: bool = (is_instance_valid(b) and b.kind in ["wood","oak","plank","bridge"]) or support.collider.get_meta(&"kind","") in ["wood","plank"]
	if not real and not planted:
		return
	var depth := clampf(k*1.16,0.89,1.91)
	for side: float in [0.0,1.0,-1.0]:
		var pos := at+flat_aim().cross(UP)*side*0.96
		if not sees(at+UP*0.09,pos+UP*0.09):
			continue
		if _build(pos,Vector3(0.94,0.11,depth),-0.218,"ramp",b):
			break


func _waken(at: Vector3, k: float) -> void:
	var radius := float(cfg.seed_m)*maxf(k,0.5)
	var candidates := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.kind!="wood" or b.has_meta(&"cover") or b.get_world_3d()!=get_world_3d() or woke.has(b.get_instance_id()):
			continue
		var bounds := Growth.box_of(b)
		var edge := at.clamp(bounds.position,bounds.end)
		if edge.distance_to(at)>radius:
			continue
		var check := PhysicsRayQueryParameters3D.create(at,bounds.get_center(),MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(check)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=b:
			continue
		candidates.append({"b":b,"at":edge,"d":at.distance_to(edge),"box":bounds})
	candidates.sort_custom(func(a: Dictionary,b: Dictionary):return a.d<b.d)
	for q: Dictionary in candidates:
		if woke.size()>=int(cfg.stock_n):
			return
		var b: Breakable=q.b
		var ok := false
		if "door" in String(b.model).to_lower():
			var floor_at := ground(q.at-flat_aim()*0.33)
			ok=_build(floor_at,Vector3(0.72,0.88,0.26),0.0,"wedge",b)
		elif Loose.available(self,b):
			var factor := lerpf(1.06,Tuning.f("combo.regrow.swell"),clampf(k*0.55,0.0,1.0))
			ok=borrow(b,factor,float(cfg.life_wood_s))
			if ok:
				note("grew",b)
				if k>1.46 and b.hp<float(b.hp_max)*0.42:
					b.struck(q.at,minf(39.0,budget*0.58),flat_aim())
					note("split_test",q.at)
		if ok:
			woke[b.get_instance_id()]=true
			if k<0.9:
				break


func on_surface(hit: Dictionary, k: float) -> void:
	var a: Vector3=hit.at+hit.normal*0.09
	_waken(a,k)
	var foot := ground(a)
	if foot.is_finite():
		_buckle(foot,k,false)


func _lane(dt: float) -> void:
	super(dt)
	if lane_done or jet.is_empty():
		return
	lane_done=true
	for i in 6:
		var at: Vector3=jet.from.lerp(jet.to,(i+1)/6.0)
		_waken(at,at_range(at.distance_to(jet.from)))


func setup_site(q: Dictionary) -> void:
	var k := at_range(ev.tip.distance_to(q.at))
	if spec.form=="nova" or spec.form=="burst":
		k=1.61
	_waken(q.at+UP*0.34,k)
	match spec.form:
		"wall":
			_build(q.at,Vector3(0.93,1.53,0.31),0.0,"hedge")
		"raise":
			if not _build(q.at,Vector3(0.51,2.37,0.51),0.0,"trunk"):
				_build(q.at+flat_aim().cross(UP)*0.83,Vector3(0.47,2.18,0.47),0.0,"trunk")
		"burst":
			for a: Vector3 in ring(5,1.76):
				if sees(q.at+UP*0.41,a+UP*0.41):
					_build(a,Vector3(0.51,0.95,0.29),0.0,"thorns")
		"rune":
			_buckle(q.at,k,true)


func _erase_tree(q: Dictionary) -> void:
	trees.erase(q)
	if is_instance_valid(q.b) and not q.b.broken and not q.b.is_queued_for_deletion():
		q.b.away()


func upkeep(_dt: float) -> void:
	for q: Dictionary in leaves.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.w) or not is_instance_valid(q.rod) or q.w.held_wand()!=q.rod or (q.own and coat<=0.0) \
				or (not q.own and (q.f.untouchable or not BodyStep.hostile(self,q.f))):
			_strip(q)
	for q: Dictionary in trees.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.b) or q.b.broken or (q.linked and (not is_instance_valid(q.host) or q.host.broken)) or _support(q.at,q.b).is_empty():
			_erase_tree(q)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	disperse(at,r)
	for q: Dictionary in leaves.values():
		if is_instance_valid(q.rod) and q.rod.tip_world().distance_to(at)<=r+0.68:
			_strip(q)
	for q: Dictionary in trees.duplicate():
		if is_instance_valid(q.b) and q.b.global_position.distance_to(at)<=r+float(q.size.y)*0.5:
			_erase_tree(q)
			note("charred")
	for q: Dictionary in loans.duplicate():
		if Loose.valid(q) and q.body.global_position.distance_to(at)<=r+0.89:
			give_back(q)
			note("charred")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in leaves.values():
		if is_instance_valid(q.rod):
			var at: Vector3=q.rod.tip_world()
			if Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<=r+0.33:
				_strip(q)


func stop_all() -> void:
	for q: Dictionary in leaves.values():
		_strip(q)
	for q: Dictionary in trees.duplicate():
		_erase_tree(q)


func extra() -> bool:
	return not trees.is_empty() or not leaves.is_empty()


func release_look() -> Dictionary:
	return {"chunks":WOOD,"sparks":[WOOD[2],WOOD[3]],"light":WOOD[1],"n":14}


func _twig(out: Array, a: Vector3, d: Vector3, k: float, t: float) -> void:
	var side := d.cross(UP)
	var b := a+UP*0.47*k+d*(0.13*k)
	Nib.line(out,a,b,0.065*k,WOOD[0],0.26)
	for i in 4:
		var s := 1.0 if i%2 else -1.0
		var p := a.lerp(b,(i+1)/4.0)
		var end := p+(side*0.19*s+UP*(0.095+sin(i+t*2.1)*0.036))*k
		Nib.line(out,p,end,0.059*k,WOOD[1])
		out.append(VoxelShape.cube(end,k*0.114,WOOD[2 if i==3 else 3],0.75))


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	var k := float(lens.k)
	out.append(VoxelShape.cube(Vector3.ZERO,0.175*k,WOOD[2],0.71,0.93))
	_twig(out,Vector3.ZERO,Vector3.BACK,0.43*k,0.0 if quiet else t)
	return out


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in trees:
		if not is_instance_valid(q.b):
			continue
		var sz: Vector3=q.size
		var count := ceili(sz.x/0.16)
		for i: int in count:
			var x := ((i+0.5)/count-0.5)*sz.x
			var a: Vector3=q.b.to_global(Vector3(x,-sz.y*0.5,-sz.z*0.5))
			var b: Vector3=q.b.to_global(Vector3(x,sz.y*0.5,sz.z*0.5))
			Nib.line(out,a,b,0.162,WOOD[0] if i%2 else Color("8d4927"),0.28)
			_twig(out,b,flat_aim(),1.62 if q.kind=="trunk" else 0.67,t)
	for q: Dictionary in loans:
		if Loose.valid(q):
			var box := Growth.box_of(q.body)
			for i in 3:
				var top := box.get_center()+UP*box.size.y*0.5
				_twig(out,top,flat_aim().rotated(UP,TAU*i/3.0),1.04,t)
	for q: Dictionary in leaves.values():
		if is_instance_valid(q.rod):
			_twig(out,q.rod.tip_world(),flat_aim(),0.81,t)
	for q: Dictionary in fields+marks+([] if trap.is_empty() else [trap]):
		for i in 9:
			var axis := flat_aim().rotated(UP,TAU*i/9.0)
			_twig(out,q.at+axis*float(q.r),axis,0.52,t)
	if not jet.is_empty():
		Nib.line(out,jet.from,jet.to,0.069,WOOD[2],1.06)
