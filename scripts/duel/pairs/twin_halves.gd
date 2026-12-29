extends "res://scripts/duel/pairs/razor.gd"
## One split consumes one removable object. The two chips and the
## discarded sleeve share the crescent's existing per-victim ledger.
const Salvage := preload("res://scripts/duel/pairs/prop_stock.gd")
const Brood := preload("res://scripts/duel/pairs/menagerie_lots.gd")
const Stitch := preload("res://scripts/duel/pairs/wing_etch.gd")
const HONEY := Color("d97e43")
const MINT := Color("80ffce")
const PLUM := Color("553356")
const TORN := Color("f1c88b")
var brood := []
var ribbons := []
var lashed := {}
var _owner_slot := -1
var _divided := false


class Half extends CharacterBody3D:
	var kg := 0.0
	var face := Vector3.FORWARD
	var sign_x := 1.0
	var born := 0.0
	var turncoat := false
	var keeper: Fighter
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		collision_layer = 0
		queue_free()


func start() -> void:
	court.solid.contacted.connect(_breaking)
	super()


func release_look() -> Dictionary:
	return {"chunks":[PLUM,HONEY],"sparks":[MINT,TORN],"light":MINT,"n":13}


func _flash() -> Dictionary:
	return Stitch.pay(false)


func _impact_colors() -> Array:
	return [MINT,PLUM,HONEY,TORN]


func _slice(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,turn := 0.0) -> void:
	if not is_instance_valid(f) or (not f is Creature and friend(f)):
		return
	super(f,p,at,way,k*float(cfg.open_k),turn)
	if struck.has(f.get_instance_id()):
		note("pressure",f.get_instance_id())


func _prepare(h: HitEvent) -> void:
	if h.kind!="cut":
		h.can_sever = false
		h.set_meta(&"bone_safe",true)
		if _owner_slot>=0:
			h.caster_id = _owner_slot


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.get_meta(&"razor",-1)!=cast_id or h.kind!="cut" or res.is_empty() or res.get("blocked",false):
		return
	var cloth: Dictionary = res.get("cloth",{})
	if int(cloth.get("opened",0))==0 and "slit" not in cloth.get("ops",[]):
		return
	if lashed.has(f.get_instance_id()) or not is_instance_valid(p) or not f.alive:
		return
	lashed[f.get_instance_id()] = true
	ribbons.append({"f":f,"from":h.point,"at":h.point,"d":h.velocity.normalized(),"born":age,"hit":false})
	note("cut_strip",p.part_name)


func _stitch(dt: float) -> void:
	for s: Dictionary in ribbons.duplicate():
		var t := age-float(s.born)
		if t>float(cfg.ribbon_s):
			ribbons.erase(s)
			continue
		if s.hit:
			s.at -= UP*dt*1.6
			continue
		var f: Fighter = s.f
		if not is_instance_valid(f) or not f.alive or not home.can_hit(f) or friend(f):
			ribbons.erase(s)
			continue
		var p := leg(f)
		if p==null or p.global_position.distance_to(s.from)>float(cfg.thread_m) or not sees(s.from,p.global_position):
			ribbons.erase(s)
			continue
		var u := minf(t/float(cfg.snap_s),1.0)
		s.at = (s.from as Vector3).lerp(p.global_position,u)+UP*0.18*sin(PI*u)
		if u<1.0:
			continue
		s.hit = true
		var d := -(s.d as Vector3).slide(UP).normalized()
		if d.is_zero_approx():
			d = -flat_aim()
		if DuelDodge.passing(f) or warded(f,d,s.at,"animation"):
			continue
		if blow(f,p,s.at,d,budget*float(cfg.lash_k),"animation")!=null:
			note("snapped",p.part_name)
			cue("hand_close",s.at)
			splash(s.at,UP,7,1.9,0.045,[PLUM,MINT,TORN])


func _prop(b: Breakable,at: Vector3,way: Vector3,k: float,swept := false) -> void:
	if not is_instance_valid(b) or b.broken or _props.has(b):
		return
	if _divided or b.kind not in ["wood","paper","straw"] or b.family=="tile" or not Salvage._accept(b,false):
		super(b,at,way,k,swept)
		return
	var box := Growth.box_of(b)
	var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
	var kg := litres*float(Breakable.KINDS[b.kind].density)
	# A glance that cannot cut the short axis only scores the object.
	var thickness := minf(box.size.x,box.size.z)
	if budget*k<float(cfg.min_slice) or thickness>float(cfg.max_thick) or kg>float(cfg.max_kg):
		super(b,at,way,k,swept)
		return
	_divided = true
	_props[b] = true
	var foot := Vector3(box.get_center().x,box.position.y,box.get_center().z)
	b.away()
	note("split",kg)
	cue("brand_clang",at)
	splash(at,UP,16,2.4,0.057,_impact_colors())
	var dir := way.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	for sign_x: float in [-1.0,1.0]:
		if Brood.free_slots(home,source)<=0:
			break
		_wake(foot+UP*0.23+dir.cross(UP)*sign_x*0.208,dir,sign_x,kg*0.5)


func _wake(at: Vector3,dir: Vector3,sign_x: float,kg: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.29,0.31,0.29)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY,at)
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		return
	var child := Half.new()
	child.collision_layer = Breakable.LAYER_RUBBLE
	child.collision_mask = MASK | VoxelPart.LAYER_BODY
	child.keeper = source
	child.kg = kg
	child.sign_x = sign_x
	child.born = age
	child.face = dir
	child.set_meta(&"raised_by",source.get_instance_id())
	var part := CollisionShape3D.new()
	part.shape = shape
	child.add_child(part)
	court.add_child(child)
	child.global_position = at
	if duel==null:
		home.room.d.projectiles.register_summon(child)
	brood.append(child)
	note("woke",int(told.get("woke",0))+1)


func _breaking(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.kind!="blunt" or hit.get("collider") not in brood:
		return
	var b: Half = hit.collider
	if is_instance_valid(b) and not b.is_queued_for_deletion():
		_crumble(b)
		note("smashed")


func _crumble(b: Half) -> void:
	splash(b.global_position,UP,11,2.3,0.047,[PLUM,HONEY,TORN])
	b.retire()
	brood.erase(b)


func _clear_to(b: Half,at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(b.global_position,at,MASK,[b.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _scuttle(b: Half,dt: float) -> void:
	if age-b.born>float(cfg.run_s) or not is_instance_valid(b.keeper) or not b.keeper.alive:
		_crumble(b)
		return
	var target: VoxelPart
	var best := float(cfg.track_m)
	var list := [source] if b.turncoat else others()
	for f: Fighter in list:
		if not is_instance_valid(f) or not f.alive or f==b.keeper or (not f is Creature and SpellHits.teammate(b.keeper.slot,f)):
			continue
		var p := leg(f)
		if not is_instance_valid(p):
			continue
		var gap := b.global_position.distance_to(p.global_position)
		if gap<best and _clear_to(b,p.global_position):
			target = p
			best = gap
	var speed := float(cfg.charge_mps)*Tuning.f("combo.half_prop.speed_mult")
	var course := Vector3.ZERO
	if target!=null:
		course = (target.global_position-b.global_position).slide(UP).normalized()
		if not course.is_zero_approx():
			b.face = course
		if best<float(cfg.bite_m) and age-b.born>float(cfg.wind_s):
			var f: Fighter = target.fighter
			if not DuelDodge.passing(f) and not warded(f,b.face,target.global_position,"animation"):
				_owner_slot = b.keeper.slot
				var J := minf(b.kg*speed,budget*float(cfg.half_k))
				if blow(f,target,target.global_position,b.face,J,"animation")!=null:
					pay_off(f,b.face,float(cfg.kick_mps),_flash(),"animation")
					note("bit",f.get_instance_id())
				_owner_slot = -1
			_crumble(b)
			return
	b.velocity = course*speed if age-b.born>float(cfg.wind_s) else Vector3.ZERO
	b.velocity.y = -3.0
	b.move_and_slide()


func felt(school: String,at: Vector3,r: float,energy: float,away: Vector3) -> void:
	super(school,at,r,energy,away)
	if school!="necromancy" or retired:
		return
	for b: Half in brood:
		if not is_instance_valid(b) or b.turncoat or b.global_position.distance_to(at)>r+0.14 or not _clear_to(b,at):
			continue
		var best := INF
		var thief: Fighter
		for f: Fighter in others():
			if f is Creature or friend(f) or not f.alive or Brood.free_slots(home,f)<1:
				continue
			var dist := f.torso.global_position.distance_to(away if away.is_finite() else at)
			if dist<best:
				best = dist
				thief = f
		if thief!=null:
			b.keeper = thief
			b.turncoat = true
			b.set_meta(&"raised_by",thief.get_instance_id())
			note("seized",thief.slot)
			cue("hand_close",b.global_position)


func _ring() -> void:
	if not _divided:
		var radius := spec.radius_m*minf(1.0,age/float(cfg.ring_s))
		for b: Breakable in Breakable.all.duplicate():
			if not is_instance_valid(b) or b.broken or b.kind!="wood" or not court.is_ancestor_of(b):
				continue
			var pos := Growth.box_of(b).get_center()
			if pos.distance_to(fan)>radius:
				continue
			var q := PhysicsRayQueryParameters3D.create(fan,pos,MASK,[b.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				_prop(b,pos,fan.direction_to(pos),1.0)
				if _divided:
					break
	super()


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_stitch(dt)
	for b: Variant in brood.duplicate():
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			brood.erase(b)
		else:
			_scuttle(b,dt)


func busy() -> bool:
	return super() or not brood.is_empty() or not ribbons.is_empty()


func _cleanup() -> void:
	for b: Variant in brood:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			b.retire()
	brood.clear()
	ribbons.clear()


func retire() -> void:
	_cleanup()
	super()


func _exit_tree() -> void:
	_cleanup()
	super()


func paint(out: Array) -> void:
	super(out)
	for b: Half in brood:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		var side := b.face.cross(UP)
		var gait := sin((age-b.born)*23.0+b.sign_x*0.9)
		var at := b.global_position+UP*(0.033+absf(gait)*0.031)
		var eye := Color("ff5d95") if b.turncoat else MINT
		for i in 4:
			var d := b.face*((i-1.5)*0.084)
			Stitch.line(out,at+d-side*0.147,at+d+side*(0.165+0.03*gait),0.092,HONEY if i%2 else PLUM,0.09)
			var s := float(i%2)*2.0-1.0
			var knee := at+side*s*0.155+d
			Stitch.line(out,knee,knee-UP*0.18+b.face*gait*s*0.112,0.058,TORN,0.08)
		for s: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(at+b.face*0.181+side*s*0.069+UP*0.032,0.071,eye,1.62))
			Stitch.line(out,at+UP*0.04,at+UP*0.2+side*s*0.096,0.038,eye)
	for s: Dictionary in ribbons:
		var tip: Vector3 = s.at
		var root: Vector3 = tip-Vector3.RIGHT*0.26+UP*0.13 if s.hit else s.from
		for i in 13:
			var u := i/12.0
			var point := root.lerp(tip,u)+flat_aim().cross(UP)*sin(PI*u)*cos(16.0*age)*0.13
			out.append(VoxelShape.cube(point,0.063,TORN if i%3 else MINT,0.57))
