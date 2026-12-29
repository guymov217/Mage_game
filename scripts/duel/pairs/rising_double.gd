extends "res://scripts/duel/pairs/hanging_lens.gd"
## An orb touches the real coat once. Its picture owns the existing
## alternate aim slot for seekers, never another hurt box.
const Portrait := preload("res://scripts/duel/pairs/cast_echo.gd")
const Stitch := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("9966ff")
const SKY := Color("e6d8ff")
const SUN := Color("ffe290")
var echoes := {}


func start() -> void:
	super()
	# A double cannot resize, reflect or intercept another projectile.
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,SKY],"sparks":[SKY,SUN],"light":VIOLET,"n":14}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func _lift_copy(f: Fighter) -> void:
	if echoes.size()>=int(cfg.image_n) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var first := f.torso.global_position
	var cap := first+UP*Tuning.f("combo.rising_double.max_h_m")
	var ray := PhysicsRayQueryParameters3D.create(first,cap+UP*0.92,MASK)
	var ceiling := get_world_3d().direct_space_state.intersect_ray(ray)
	if not ceiling.is_empty():
		cap.y = minf(cap.y,float(ceiling.position.y)-0.92)
	if cap.y<first.y+0.29:
		return
	var span := Tuning.f("combo.rising_double.duration_s")
	var image := Portrait.new()
	if not Portrait.offer(self,f,first,span,image,true):
		image.free()
		return
	var q: Dictionary = echoes[f.get_instance_id()]
	q["base"] = first
	q["cap"] = cap
	q["angle"] = 0.0
	q["face"] = flat_aim()
	note("rising",f.get_instance_id())


func nova() -> void:
	super()
	_lift_copy(source)


func imbue() -> void:
	super()
	_lift_copy(source)


func measure(f: Fighter,_p: VoxelPart) -> float:
	if spec.form not in ["nova","imbue"]:
		_lift_copy(f)
	return 1.0


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Portrait.draw_aim(self,f,origin)


func upkeep(dt: float) -> void:
	super(dt)
	for q: Dictionary in echoes.values():
		if not Portrait.live(self,q):
			Portrait.strip(self,q)
			continue
		var old: Vector3 = q.at
		var next := old.move_toward(q.cap,dt*float(cfg.rise_mps))
		if not sees(old,next):
			Portrait.strip(self,q)
			continue
		q.at = next
		q.image.global_position = next
		var turn := smoothstep(0.11,float(cfg.turn_s),age-float(q.born))
		q.angle = PI*turn
		q.image.global_basis = Basis(q.face,float(q.angle))
		q.image.track(float(q.end)-age)


func extra() -> bool:
	return super() or not echoes.is_empty()


func stop_all() -> void:
	for q: Dictionary in echoes.values():
		Portrait.strip(self,q)
	super()


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	Portrait.shine(self,a,b,r,skin)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,origin)
	elif school=="light":
		for q: Dictionary in echoes.values():
			if at.distance_to(q.at)<=0.78+r and sees(at,q.at):
				Portrait.strip(self,q)


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var stem_a: Vector3 = jet.from
		var stem_b: Vector3 = jet.to
		for link: int in 9:
			Stitch.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,SKY,1.13)
	super(out)
	for gate: Dictionary in gates:
		var pivot: Vector3 = gate.at
		var d := flat_aim().cross(UP)
		for i in 5:
			var arm := d.rotated(UP,i*TAU/5.0+age*2.8)
			var at := pivot+arm*(0.13+0.035*sin(age*7.0))
			Stitch.line(out,at,at+UP*0.13-arm*0.046,0.062,SKY,1.19)
			out.append(VoxelShape.cube(at-UP*0.062,0.079,SUN,1.21))
	for q: Dictionary in echoes.values():
		var face: Vector3 = q.face
		var side := face.cross(UP)
		var tip: Vector3 = q.at-UP*0.45+side*0.39
		var hand := tip
		var phase := fposmod((age-float(q.born))*0.92,1.0)
		for i in 19:
			var u := (i+1.0)/19.0
			if u>phase:
				break
			var to := tip-UP*(u*0.93)+side*sin(TAU*u)*0.33+face*sin(PI*u)*0.24
			Stitch.line(out,hand,to,0.036,SKY if i%3 else VIOLET,0.87)
			hand = to
		out.append(VoxelShape.cube(hand,0.067,SUN,1.15))
