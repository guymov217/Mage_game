extends "res://scripts/duel/pairs/seam_stone.gd"
## Earth first changes existing shelter. Solid walls and course growth are
## contingent on the real space above and beside them staying clear.
const Course := preload("res://scripts/duel/pairs/stone_course.gd")
var courses := []
var panels := []
var serial := 0


func _span() -> float:
	return float(cfg.step_s)*Tuning.f("combo.payload_share")


func _fit(b: Breakable) -> bool:
	if courses.size()+taken >= int(cfg.cover_n) or not Course.solid(self,b):
		return false
	var piece := Course.new()
	if not piece.borrow(self,b,step_k(),Growth.box_of(b)):
		piece.free()
		return false
	courses.append({"lease":piece,"end":age+_span()})
	cue("rock_roll",b.global_position)
	note("course",b.pid)
	return true


func _pebble(p: Node3D) -> bool:
	if courses.size()+taken >= int(cfg.cover_n) or not p is Breakable.Piece or not Loose.available(self,p):
		return false
	if String(p.get_meta(&"kind","stone")) not in ["stone","earth","marble"]:
		return false
	return borrow(p,step_k(),_span())


func _nearby(at: Vector3, radius: float) -> void:
	var found := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.global_position.distance_to(at) > radius+3.2 or not Course.solid(self,b):
			continue
		var box := Growth.box_of(b)
		var pt := at.clamp(box.position,box.end)
		var dist := pt.distance_to(at)
		if dist <= radius and sees(at,pt.move_toward(at,0.073)):
			found.append({"b":b,"d":dist})
	found.sort_custom(func(a,b): return a.d < b.d)
	for q: Dictionary in found:
		if courses.size()+taken >= int(cfg.cover_n):
			return
		_fit(q.b)
	for p: Node3D in Loose.objects(self):
		if p.global_position.distance_to(at) <= radius and sees(at,p.global_position):
			_pebble(p)


func on_surface(hit: Dictionary, _k: float) -> void:
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if is_instance_valid(b):
		_fit(b)
	elif hit.get("collider") is Breakable.Piece:
		_pebble(hit.collider)


func rider(f: Fighter, p: VoxelPart, _face: Vector3, _d: Vector3, _k: float) -> void:
	var k := measure(f,p)
	note("wearer",k)


func burst() -> void:
	super()
	_nearby(source.torso.global_position,float(cfg.reach_prop_m))


func nova() -> void:
	super()
	_nearby(source.torso.global_position,float(cfg.nova_m))


func imbue() -> void:
	super()
	_nearby(source.torso.global_position,1.64)


func _clear(at: Vector3, dims: Vector3, basis_: Basis, omit: Breakable = null) -> bool:
	var shape := BoxShape3D.new()
	shape.size = dims
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = Course.MASK
	q.transform = Transform3D(basis_,at + UP*(0.026+dims.y*0.5))
	if is_instance_valid(omit):
		q.exclude = [omit.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		return false
	for other: Dictionary in panels:
		if is_instance_valid(other.b) and other.b != omit and other.at.distance_to(at) < (dims.x + float(other.dims.x))*0.5:
			return false
	return true


func setup_site(q: Dictionary) -> void:
	if spec.form not in ["wall","raise","rune"]:
		return
	var pillar := spec.form == "raise"
	var trap_ := spec.form == "rune"
	var dims := Vector3(0.939,0.39,0.44)
	if pillar:
		dims = Vector3(0.93,0.54,0.88)
	elif trap_:
		dims = Vector3(1.31,0.33,0.39)
	var d := flat_aim()
	var yaw := atan2(d.x,d.z)
	var basis_ := Basis(UP,yaw)
	var at: Vector3 = q.at
	var clear := false
	for off: float in [0.0,0.79,-0.79,1.25]:
		if off != 0.0 and spec.form=="wall":
			break
		var test := ground(q.at + d*off)
		if test.is_finite() and absf(test.y-float(q.at.y))<0.18 and sees(q.at+UP*0.18,test+UP*0.18) and _clear(test,dims,basis_):
			at = test + UP*0.026
			clear = true
			break
	if not clear or not wall_slot():
		note("tight",q.at)
		return
	var shape := BoxShape3D.new()
	shape.size = dims
	var b := Breakable.make(self,"","stone",to_local(at),yaw,shape,UP*dims.y*0.5,[],{},false,float(cfg.wall_hp))
	serial += 1
	b.pid = 243000000 + posmod(cast_id,1000000)*16 + serial
	b.has_chunk_model = false
	var max_y := (float(cfg.post_m) if pillar else 0.45 if trap_ else 0.98)*Tuning.f("size.max_scale")
	var target := max_y if pillar or trap_ else 0.82
	var panel := {"b":b,"at":at,"dims":dims,"target":target,"cap":max_y,"end":q.end,"basis":basis_}
	panels.append(panel)
	if spec.form=="wall":
		b.hit.connect(_joint.bind(panel))
	note("panel",b)


func _joint(b: Breakable, _at: Vector3, _j: float, _d: Vector3, panel: Dictionary) -> void:
	if retired or b.hp<=0.0 or not is_instance_valid(b.whole_shape):
		return
	panel.target = minf(panel.cap,float(panel.target)+0.38)
	note("new_course",panel.target)


func _remove(panel: Dictionary) -> void:
	panels.erase(panel)
	if is_instance_valid(panel.b) and not panel.b.broken:
		panel.b.away()


func _lift(panel: Dictionary, dt: float) -> void:
	var b: Breakable = panel.b
	var dims: Vector3 = panel.dims
	if not is_instance_valid(b) or b.broken or age>=float(panel.end) or not wall_slot():
		_remove(panel)
		return
	if dims.y >= float(panel.target) or not is_instance_valid(b.whole_shape):
		return
	dims.y = minf(float(panel.target),dims.y+float(cfg.step_rate)*dt)
	if not _clear(panel.at-UP*0.026,dims,panel.basis,b):
		note("tight",b.pid)
		return
	(b.whole_shape.shape as BoxShape3D).size = dims
	b.whole_shape.position = UP*dims.y*0.5
	panel.dims = dims


func _restore(q: Dictionary) -> void:
	courses.erase(q)
	if is_instance_valid(q.lease):
		q.lease.release()


func upkeep(dt: float) -> void:
	for q: Dictionary in courses.duplicate():
		if not is_instance_valid(q.lease) or not q.lease.valid() or age >= float(q.end):
			_restore(q)
		else:
			q.lease.advance(self,dt)
	for panel: Dictionary in panels.duplicate():
		_lift(panel,dt)


func felt(school: String, at: Vector3, r: float, energy: float, from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="size":
		return
	for q: Dictionary in courses.duplicate():
		if is_instance_valid(q.lease) and q.lease.valid():
			var box := Growth.box_of(q.lease.b)
			if at.distance_to(at.clamp(box.position,box.end)) <= r:
				_restore(q)
				note("reset")
	for q: Dictionary in panels.duplicate():
		if at.distance_to(q.at+UP*float(q.dims.y)*0.5) < r+float(q.dims.y)*0.5:
			_remove(q)


func stop_all() -> void:
	for q: Dictionary in courses.duplicate():
		_restore(q)
	for panel: Dictionary in panels.duplicate():
		_remove(panel)


func extra() -> bool:
	return not courses.is_empty() or not panels.is_empty()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in courses:
		if is_instance_valid(q.lease) and q.lease.valid():
			Rock.rising(out,Growth.box_of(q.lease.b),q.lease.factor,t)
	for q: Dictionary in panels:
		if is_instance_valid(q.b) and not q.b.broken:
			Rock.tower(out,q.at,q.basis.x,q.dims)
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			DrawGauge.clamps(out,q.f.torso.global_position,0.34*float(q.k),Rock.ROSE)
