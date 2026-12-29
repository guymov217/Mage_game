extends "res://scripts/duel/pairs/die_rubble.gd"
## A rigid path has no bank shot. No rolled prop or lens gets a
## clear shot through a real wall merely because the name changed.
const Cover := preload("res://scripts/duel/pairs/crater_stone.gd")
const ASH := Color("ada8ac")
var rocks := []
var supports_at := -1.0


func start() -> void:
	_seed()
	if ticket.is_empty():
		retire()
		return
	if spec.form in ["bolt","beam","burst"] and ev.lock_point.is_finite():
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ev.tip,ev.lock_point,MASK))
		if not hit.is_empty() and ev.tip.distance_to(hit.position)+float(cfg.lip_m)<ev.tip.distance_to(ev.lock_point):
			_setup()
			note("stopped",hit.position)
			_deposit(hit.position-ev.aim_dir*0.22)
			return
	super()
	if not retired and spec.form in ["wall","raise"] and card_id!="earth":
		supports_at = age+float(cfg.brace_s)


func _brace() -> void:
	var at := ground(ev.lock_point+UP*0.16)
	if not at.is_finite() or not sees(ev.tip,at+UP*0.43):
		return
	var side := flat_aim().cross(UP)
	var pillar := spec.form=="raise"
	var tint := Die.color(card_id)
	var n := 1 if pillar else 3
	for i: int in n:
		var where := at+side*0.93*(i-(n>>1))
		var size := Vector3(0.68,1.56,0.68) if pillar else Vector3(0.89,1.22,0.41)
		var b := Cover.deposit(self,where,size,float(cfg.column_kg),Vector3.ZERO,true)
		if not is_instance_valid(b):
			continue
		b.set_meta(&"rock_school",card_id)
		for mesh: Node in b.get_children():
			if mesh is MeshInstance3D and mesh.mesh is BoxMesh and mesh.mesh.material is StandardMaterial3D:
				var finish := mesh.mesh.material as StandardMaterial3D
				finish.albedo_color = finish.albedo_color.lerp(tint,0.52)
		note("standing",b)


func _hit_roll(c: Node,at: Vector3,r: float) -> bool:
	for b: Breakable.Piece in rocks:
		if is_instance_valid(b) and b.global_position.distance_to(at)<r+0.81:
			return true
	return super(c,at,r)


func _unseat(rewind: bool) -> void:
	for b: Breakable.Piece in rocks:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		if rewind:
			b.queue_free()
		else:
			b.freeze = false
			b.set_physics_process(true)
			b.linear_velocity = -flat_aim()*0.32
	rocks.clear()


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if supports_at>=0.0 and age>=supports_at:
		supports_at = -1.0
		_brace()
	if not rocks.is_empty() and age>=spec.duration_s:
		_unseat(false)


func over() -> bool:
	if not retired and (supports_at>=0.0 or not rocks.is_empty()):
		return false
	return super()


func retire() -> void:
	_unseat(true)
	super()


func _vein(out: Array,mid: Vector3,k: float) -> void:
	var d := flat_aim()
	var side := d.cross(UP)
	var tint := Die.color(card_id if fixed else hint)
	for i in range(-1,2):
		var a := mid+side*i*0.14-UP*0.19
		var last := a
		for j in range(1,7):
			var at := a+UP*0.062*j+side*((j%2)*0.07-0.035)
			var colour := PINK.lerp(ASH,k)
			Etch.line(out,last,at,0.101,colour,0.23)
			if k>0.38 and float(j)/6.0<k+0.05:
				Etch.line(out,last-d*0.06,at-d*0.06,0.033,tint,1.24)
			last = at


func _marks(out: Array) -> void:
	if card_id.is_empty() or retired:
		return
	var k := smoothstep(0.0,float(cfg.settle_s),age)
	var airborne := false
	for p: SolidPieces.Piece in thrown:
		if p.cast==cast_id and p.caster==source and p.in_flight():
			_vein(out,p.pos,k)
			airborne = true
	if not airborne and age<float(cfg.mark_s):
		_vein(out,ev.tip+ev.aim_dir*0.67,k)
	for b: Breakable.Piece in rocks:
		if is_instance_valid(b):
			_vein(out,b.global_position-flat_aim()*0.28,k)
