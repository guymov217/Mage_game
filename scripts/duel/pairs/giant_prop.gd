extends "res://scripts/duel/pairs/bench_drive.gd"
## The wooden carrier always flies at ordinary scale. Enlargement and
## the one movement claim occur on contact. A broken frame frees its
## victim. If no frame fits the pin is still short and dodgeable.
const Bulk := preload("res://scripts/duel/pairs/measure_body.gd")
var holds := []
var tiny := []
var claimed := {}
var queued := {}
var frame := false
var steps := 0


func mobile(f: Fighter) -> bool:
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or f.torso.freeze:
		return false
	return not f is Creature or (not (f as Creature).boss and not (f as Creature).reactor().guarded())


func control(f: Fighter,span: float) -> float:
	var id := f.get_instance_id()
	if claimed.has(id) or not mobile(f) or Tuning.i("combo.zone_control_hits")<1:
		return 0.0
	claimed[id] = true
	span *= clampf(float(home.room.dazes(f)),0.0,1.0)
	return span if span>=0.06 and RuneTrap.claim_control(f,span) else 0.0


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	var scale_at := Tuning.f("size.payload_step_down" if little else "size.payload_step_up")
	var factor := lerpf(1.0,scale_at,clampf(Tuning.f("combo.payload_share")*spec.power,0.56,1.0))
	super(f,p,at,d,k*factor)


# Keep the single paid recoil below a knockdown on a wizard. A fall
# would guard the victim from this same carrier's pin, shrink or stool.
# Existing recovery, Ward and creature resistance still own their checks.
func pay_off_at(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String, limb: VoxelPart, point: Vector3) -> Payoff:
	if not f is Creature:
		var edge := float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k")
		dv = minf(dv,edge / maxf(0.001,Tuning.f("knockback.gain_hit")))
	return super(f,way,dv,look,school,limb,point)


func on_arrival(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	steps += 1
	# Below the former force floor, leave the small hit but skip growth,
	# shrink and the grip. A post divides its budget across all charges.
	if spec.form in ["bolt","beam","raise"] and k<0.22/(float(cfg.raise_max) if spec.form=="raise" else 1.0):
		return
	if little:
		var q := Bulk.begin(self,f,p,Tuning.f("size.payload_step_down"),float(cfg.shrink_s))
		if not q.is_empty():
			Bulk.track_pose(q)
			tiny.append(q)
			note("pebble",q.id)
		return
	note("grown",f.get_instance_id())
	if spec.form=="rune":
		if mobile(f) and sees(f.torso.global_position,f.torso.global_position+UP*1.34):
			Knockback.push_only(f,Knockback.body_mass(f)*1.67,UP+flat_aim()*0.21,at,"size")
			note("stool")
	elif spec.form!="wall" and not frame and queued.is_empty():
		queued = {"at":at,"d":d,"near":false}
	var span := Tuning.f("combo.giant_prop.pin_s")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if not mobile(f) or claimed.has(f.get_instance_id()) or span<0.06 or spec.form=="rune":
		return
	claimed[f.get_instance_id()] = true
	var grip := hold(f,f.torso.global_position,span,{"colors":[BRASS,INK,OAK],"width_m":0.076,"turns":1.4})
	if is_instance_valid(grip):
		holds.append(grip)
		note("pinned",f.get_instance_id())


func burst() -> void:
	if not little:
		queued = {"at":source.torso.global_position,"d":flat_aim(),"near":true}
	super()


func wall() -> void:
	super()
	frame = is_instance_valid(gate)
	if frame and little:
		_remove_wall()
		frame = false
		var at := spot_ahead()
		if at.is_finite():
			for item: Array in near(at+UP*0.76,float(cfg.wall_touch_m)+0.25):
				var p: VoxelPart = item[2]
				_body(item[0],p,p.global_position,flat_aim(),float(prop.k))


func _remove_wall() -> void:
	if not retired and frame and spec.form!="wall" and is_instance_valid(gate) and not gate.broken and age<cover_until and is_instance_valid(source) and source.alive:
		return
	super()


func _frame() -> void:
	var a: Vector3 = queued.at
	var near_ := bool(queued.near)
	queued.clear()
	if frame or not is_instance_valid(source) or not source.alive:
		return
	var forward := flat_aim()
	var side := forward.cross(UP)
	var size := Vector3(2.0*float(cfg.wall_half_m),float(cfg.wall_height_m),float(cfg.wall_depth_m))
	var rise := UP*(size.y*0.5)
	var yaw := atan2(forward.x,forward.z)
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	for offset: float in [1.0,1.29,1.62,1.98]:
		var pt := ground(a+forward*(float(offset) if near_ else -float(offset))+UP*0.12)
		if not pt.is_finite() or not sees(a,pt+rise):
			continue
		query.transform = Transform3D(Basis(UP,yaw),pt+rise+UP*0.038)
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			continue
		var ok := true
		for sign_: int in [-1,1]:
			var support := ground(pt+side*float(cfg.wall_half_m)*sign_+UP*0.26,0.78)
			if not support.is_finite() or absf(support.y-pt.y)>0.18:
				ok = false
		if not ok:
			continue
		gate = Breakable.make(court,"ac_low_wall","wood",pt,yaw,box,rise,[],{},false,0.31)
		gate.pid = 222000000+posmod(cast_id,1000000)
		gate.has_chunk_model = false
		gate.set_meta(&"awake_wall",true)
		frame = true
		cover_until = age+float(cfg.clear_s)
		note("barricade",pt)
		cue("chunk_rise",pt)
		return
	note("occupied")


func tick_extra(_dt: float) -> void:
	if not queued.is_empty():
		_frame()
	for grip: Grip in holds.duplicate():
		if not is_instance_valid(grip) or grip.done:
			holds.erase(grip)
		elif frame and not is_instance_valid(gate):
			grip.release("broken")
	for q: Dictionary in tiny.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or age>=float(q.end):
			Bulk.finish(self,q)
			tiny.erase(q)


func _points() -> Array:
	var out := super()
	for grip: Grip in holds:
		if is_instance_valid(grip) and is_instance_valid(grip.f) and is_instance_valid(grip.f.torso):
			out.append(grip.f.torso.global_position)
	for q: Dictionary in tiny:
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			out.append(q.f.torso.global_position)
	return out


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if not retired and school=="size":
		for pos: Vector3 in _points():
			if pos.distance_to(at)<=r+0.78:
				note("folded")
				retire()
				return


func ongoing() -> bool:
	return not holds.is_empty() or not queued.is_empty() or not tiny.is_empty()


func finish_extra() -> void:
	for grip: Grip in holds:
		if is_instance_valid(grip):
			grip.release("folded")
	holds.clear()
	for q: Dictionary in tiny:
		Bulk.finish(self,q)
	tiny.clear()
	queued.clear()


func detail(out: Array) -> void:
	for g: Grip in holds:
		if is_instance_valid(g) and not g.done and is_instance_valid(g.f) and is_instance_valid(g.f.torso):
			var side := flat_aim().cross(UP)
			var at := g.f.torso.global_position+UP*0.63
			for i in 11:
				var p := at+side*(i-5)*0.093
				out.append(VoxelShape.cube(p,0.134,GRAIN if i%2 else OAK,0.61))
				if i in [0,10]:
					for j in 6:
						out.append(VoxelShape.cube(p-UP*(j+1)*0.13,0.123,BRASS if j==5 else INK,0.63))
