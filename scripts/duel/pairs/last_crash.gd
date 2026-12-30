extends "res://scripts/duel/pairs/tone_lot.gd"
## No public school colour or native sound during approach. Arrival
## starts the actual body once, from the last clear point of the trace.
const FOG := Color("b9b9b9")
var approaching := false
var front := Vector3.INF
var stop := Vector3.INF
var walked := 0.0
var veil: VoxelShape


func release_look() -> Dictionary:
	_seed()
	return {"chunks":[FOG,Color("707070")],"sparks":[FOG],"light":FOG,"n":5}


func start() -> void:
	_seed()
	if not Cards.valid(self,ticket,true) or not ev.tip.is_finite():
		retire()
		return
	front = ev.tip
	var range_ := minf(float(cfg.max_m),ev.tip.distance_to(ev.lock_point)) if ev.lock_point.is_finite() else float(cfg.max_m)
	if spec.form in ["imbue","nova"]:
		range_ = 0.0
	elif spec.form=="burst":
		range_ = minf(range_,float(cfg.nova_m))
	stop = ev.tip+ev.aim_dir*range_
	caster_first = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	approaching = true
	lasting = true
	note("veil",front)
	if DisplayServer.get_name()!="headless":
		veil = VoxelShape.new()
		veil.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(veil)
	if front.distance_to(stop)<=Tuning.f("combo.chaos.loud_late_m"):
		_arrived()


func _arrived() -> void:
	if not approaching or retired:
		return
	approaching = false
	if is_instance_valid(veil):
		veil.hide()
		veil.queue_free()
	if not is_instance_valid(source) or not source.alive or not home.live() or not Cards.valid(self,ticket,true):
		retire()
		return
	note("late",front)
	# The normal release is deliberately silent while the veil travels.
	# Start the paid voices here once, using the live caster for the
	# Ray lifetime. A cancelled approach never produces this cue.
	if is_instance_valid(court.sound) and is_instance_valid(ev.caster) and ev.caster.f==source and ev.get_meta(&"unique_pair",-1)==cast_id:
		var pen := ev.held_fn.get_object() as Caster if ev.held_fn.is_valid() else null
		if is_instance_valid(pen) and pen.wizard==ev.caster:
			court.sound.spell_release(spec.subject,spec.payload,spec.form,front,String(ev.caster.name),pen,ev)
	_signal(front)
	super.start()


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var copy := super(rolled,index,total)
	if spec.form=="bolt" and front.is_finite():
		copy.tip = front
	return copy


func step(dt: float) -> void:
	super(dt)
	if not approaching or retired:
		return
	if spec.form=="beam" and ev.held_fn.is_valid() and not ev.held_fn.call():
		retire()
		return
	var left := maxf(0.0,front.distance_to(stop)-Tuning.f("combo.chaos.loud_late_m"))
	var next := front.move_toward(stop,minf(left,dt*float(cfg.trace_mps)))
	if not front.is_equal_approx(next):
		var check := PhysicsRayQueryParameters3D.create(front,next,MASK|VoxelPart.LAYER_BODY,source_rids())
		var hit := get_world_3d().direct_space_state.intersect_ray(check)
		if not hit.is_empty():
			stop = hit.position
			_arrived()
			return
		walked += front.distance_to(next)
		front = next
	if front.distance_to(stop)<=Tuning.f("combo.chaos.loud_late_m")+0.001:
		_arrived()
	elif is_instance_valid(veil):
		var out := []
		_trace(out)
		veil.set_cubes(out)


func source_rids() -> Array[RID]:
	var ids: Array[RID] = []
	for p: VoxelPart in source.parts:
		if is_instance_valid(p):
			ids.append(p.get_rid())
	return ids


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if approaching and school=="time" and front.distance_to(at)<=r+0.24 and sees(at,front):
		note("rewound",front)
		retire()
		return
	super(school,at,r,energy,from)


func _trace(out: Array) -> void:
	if not approaching or retired:
		return
	var side := flat_aim().cross(UP)
	var n := 3 if spec.form=="burst" else 1
	for j: int in n:
		var pos := front+side*float(j-1)*0.41 if n==3 else front
		for s: float in [-1.0,1.0]:
			var end := pos+side*s*0.24-ev.aim_dir*0.18
			Etch.line(out,pos,end,0.044,FOG,0.27)
			Etch.line(out,end,end-ev.aim_dir*0.41,0.038,Color("878787"),0.22)


func paint(out: Array) -> void:
	if approaching:
		_trace(out)
	else:
		super(out)


func over() -> bool:
	return not approaching and super()


func retire() -> void:
	approaching = false
	if is_instance_valid(veil):
		veil.hide()
		if not veil.is_queued_for_deletion():
			veil.queue_free()
	super()
