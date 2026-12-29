extends "res://scripts/duel/pairs/transmute_cast.gd"
## The plate that sheltered a rival becomes a chaser with that same
## footprint. A blocked unfolding refunds the map piece immediately.
const ScalePet := preload("res://scripts/duel/pairs/sized_hunter.gd")
const Scale := preload("res://scripts/duel/pairs/slick_fold.gd")
const COAT := &"ord_scale_coat"
var pets := []
var leases := []
var spawned := 0


func can_bite(f: Fighter,single := 0) -> bool:
	return is_instance_valid(f) and f.alive and eligible(f,single) and left_for(f)>0.16


func diminish(pet: ScalePet) -> void:
	pet.retire("shrunk")


func _birth(at: Vector3,span: Vector3,lease: Dictionary,who := 0) -> bool:
	if not at.is_finite() or not span.is_finite() or minf(span.x,minf(span.y,span.z))<0.037 or spawned>=int(cfg.max_pets) or (spawned>0 and spec.form in ["bolt","imbue","rune","raise"]):
		return false
	var floor_ := ground(at+UP*0.12)
	if not floor_.is_finite() or absf(floor_.y-at.y)>0.69:
		return false
	var pet := ScalePet.new()
	var bulk := clampf(pow(span.x*span.y*span.z/0.116,0.46),0.51,3.06)
	if not pet.unfold(self,floor_,flat_aim(),float(cfg.pet_s),who,false,float(cfg.hp)*bulk):
		pet.free()
		return false
	pet.fit(1.0)
	var shape := BoxShape3D.new()
	shape.size = span
	var offset := UP*(0.071+span.y*0.5)
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.transform = Transform3D(Basis.IDENTITY,pet.global_position+offset)
	check.collision_mask = pet.SOLID|VoxelPart.LAYER_BODY
	check.exclude = pet.ignored()
	if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
		pet.retire("cramped")
		return false
	pet.hull.shape = shape
	pet.hull.position = offset
	pet.mass_kg = float(cfg.beast_kg)*bulk
	pet.set_meta(&"ord_scale_born",age)
	pet.set_meta(&"ord_scale_bulk",bulk)
	pet.ready_at = age+0.19
	if not lease.is_empty():
		lease["pet"] = pet
		leases.append(lease)
		note("vacated",lease.b)
	spawned += 1
	note("awake",pet.get_instance_id())
	note("extent",span)
	note("bulk",bulk)
	cue("bubble_pop",floor_)
	return true


func yield_cover(body: Node3D) -> void:
	# A stolen living piece cannot still be reversed by its old owner.
	for q: Dictionary in leases.duplicate():
		if q.pet==body:
			leases.erase(q)
			Scale.put_back(self,q,false)


func _wake(b: Breakable) -> bool:
	var q := Scale.hide_piece(self,b)
	if q.is_empty():
		return false
	var box: AABB = q.box
	var span := box.size*Tuning.f("combo.alch_beasts.size_from_piece")
	var at := box.get_center()-UP*box.size.y*0.5
	if _birth(at,span,q):
		return true
	Scale.put_back(self,q,true,false)
	return false


func obstacle(b: Breakable,_a: Vector3,_n: Vector3,_d: Vector3) -> void:
	_wake(b)


func pave(_p: SolidPieces.Piece,hit: Dictionary) -> bool:
	return is_instance_valid(SolidPieces.breakable_of(hit.get("collider")))


func dress(q: Dictionary) -> void:
	if spec.form not in ["bolt","burst"]:
		return
	var at := ground(q.p.global_position)
	if at.is_finite() and sees(q.p.global_position,at+UP*0.12):
		_birth(at,Vector3(0.41,0.32,0.48),{},q.f.get_instance_id())


func present(q: Dictionary) -> void:
	var at: Vector3 = q.at
	if spec.form in ["beam","nova","wall"]:
		var eye := at+UP*0.48
		for b: Breakable in Breakable.all.duplicate():
			if not Scale.safe(b) or b.get_world_3d()!=get_world_3d():
				continue
			var box := Growth.box_of(b)
			var face := eye.clamp(box.position,box.end)
			if eye.distance_to(face)>minf(float(q.r),float(cfg.surface_m) if spec.form!="nova" else float(cfg.nova_m)):
				continue
			if spec.form=="beam" and box.size.length()>1.59:
				continue
			if not sees(eye,face.lerp(eye,0.074)) or not _wake(b):
				continue
			if spec.form!="nova" or spawned>=int(cfg.max_pets):
				return
		if spawned>0 or spec.form=="wall" and at.distance_to(spot_ahead())>0.52:
			return
	var span := Vector3(0.44,0.38,0.54)
	if spec.form=="raise":
		span = Vector3(0.43,1.42,0.47)
	elif spec.form=="rune":
		span = Vector3(0.78,0.14,0.54)
	elif spec.form=="wall":
		span = Vector3(0.88,0.49,0.36)
	elif spec.form=="beam":
		span = Vector3(0.3,0.25,0.36)
	_birth(at,span,{},int(q.single))


func imbue() -> void:
	super()
	source.set_meta(COAT,get_instance_id())
	Scale.hide_grip(self,source)
	note("slick",source.get_instance_id())


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _unwrap() -> void:
	if is_instance_valid(source) and source.get_meta(COAT,0)==get_instance_id():
		source.remove_meta(COAT)


func travel(dt: float) -> void:
	if coat<=0.0:
		_unwrap()
	elif source.get_meta(COAT,0)!=get_instance_id():
		coat = 0.0
	for pet: ScalePet in pets.duplicate():
		if not is_instance_valid(pet):
			pets.erase(pet)
		elif age>=pet.until:
			pet.retire("expired")
		elif age>=pet.ready_at:
			_hunt(pet,dt)
	for q: Dictionary in leases.duplicate():
		if not is_instance_valid(q.pet) or q.pet.dead:
			Scale.put_back(self,q,false)
			leases.erase(q)


func _hunt(pet: ScalePet,dt: float) -> void:
	var q := pet.choose(float(cfg.seek_m),false)
	var bulk := float(pet.get_meta(&"ord_scale_bulk"))
	if q.is_empty():
		if pet.path<1.21 and spec.form=="wall":
			pet.walk(pet.global_position+flat_aim().cross(UP),dt,3.1)
		return
	var size_: Vector3 = pet.hull.shape.size
	var a := pet.global_position+pet.hull.position
	var b: Vector3 = q.at
	var edge := b.clamp(a-size_*0.5,a+size_*0.5)
	if b.distance_to(edge)>float(cfg.bite_m):
		pet.walk(b,dt,float(cfg.step_mps)/sqrt(bulk))
		return
	var d := a.direction_to(b)
	if d.is_zero_approx():
		d = pet.face
	if warded(q.f,d,b,"beasts"):
		pet.retire("repelled")
		return
	var share := clampf(Tuning.f("combo.payload_share")*sqrt(bulk),0.21,0.72)
	var h := blow(q.f,q.p,b,d,budget*share*(0.56 if q.p==q.f.head else 1.0),"beasts","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(share*maxf(0.22,spec.power)))
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = pet.face
	pet.face = push
	pet.snap = age
	pet.ready_at = age+float(cfg.rest_s)
	pet.strikes += 1
	var speed := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*bulk)
	pay_off(q.f,push,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Etch.pay(false),"beasts")
	note("bite",q.p)
	note("pressure",q.f.get_instance_id())
	if spec.form=="imbue":
		note("returned",q.f.get_instance_id())
	cue("vine_snap",b)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="psychic":
		return
	for pet: ScalePet in pets.duplicate():
		if (pet.global_position+pet.hull.position).distance_to(at)<=r+0.28:
			pet.retire("scared")


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in leases.duplicate():
		if not is_instance_valid(q.pet) or q.pet.dead:
			continue
		if at.distance_to(q.box.get_center())<=r+0.18 or at.distance_to(q.pet.global_position+q.pet.hull.position)<=r+0.27:
			q.pet.retire("undone")
			note("restored",Scale.put_back(self,q,true))
			leases.erase(q)
	for pet: ScalePet in pets.duplicate():
		if at.distance_to(pet.global_position+pet.hull.position)<=r+0.19:
			pet.retire("undone")
	if coat>0.0 and is_instance_valid(source) and at.distance_to(source.torso.global_position)<=r+0.4:
		coat = 0.0
		_unwrap()


func extra() -> bool:
	return not pets.is_empty() or not leases.is_empty()


func clear_all() -> void:
	_unwrap()
	for pet: ScalePet in pets.duplicate():
		if is_instance_valid(pet):
			pet.retire()
	for q: Dictionary in leases:
		Scale.put_back(self,q,false)
	leases.clear()


func details(out: Array) -> void:
	for pet: ScalePet in pets:
		Scale.paint(out,self,pet,false)
	if coat>0.0 and is_instance_valid(source):
		for i in 6:
			var d := Vector3.FORWARD.rotated(UP,i*TAU/6.0)
			Scale.skin(out,source.torso.global_position+d*0.22,d,0.129,0.0 if quiet else age)
