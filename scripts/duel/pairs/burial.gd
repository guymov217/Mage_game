extends "res://scripts/duel/pairs/marrow_cast.gd"
## No faction filter on the dead. A patch tests actual remains on
## each pass, including the ones that fell after it first flowered.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const LEAF := Color("57b754")
const PETAL := Color("f4daab")
var beds := []
var sinking := []
var inspect_at := 0.0


func start() -> void:
	super()
	tint = LEAF
	add_to_group(&"ord_burial")


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("life",budget*part,_arrive,_pod,ev.tip,dir,float(cfg.speed_mps))
	if p!=null:
		p.kind = "blunt"
		p.hits = p.bounces+1
		p.can_sever = false
		p.g = 0.0
		p.g_after = 0.0


func _pod(_t: float,_v: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO,0.19,PETAL,0.33)]
	for i in 7:
		var a := UP.rotated(Vector3.FORWARD,i*TAU/7.0)
		for j in 5:
			out.append(VoxelShape.cube(a*(0.13+sin(j*0.84)*0.044)+Vector3.BACK*(j-2)*0.087,0.088,LEAF if j<4 else SOUL,0.17))
	return out


func denies_raise(at: Vector3) -> bool:
	return is_buried(at)


func is_buried(at: Vector3) -> bool:
	if retired:
		return false
	for q: Dictionary in beds:
		if age<float(q.end) and at.distance_to(q.at)<=float(q.r) and sees(q.at+UP*0.16,at+UP*0.08):
			return true
	return false


func _plant(at: Vector3,range_m: float) -> void:
	if not at.is_finite() or beds.size()>=9:
		return
	var foot := ground(at)
	if not foot.is_finite() or not sees(at+UP*0.07,foot+UP*0.13):
		return
	for q: Dictionary in beds:
		if q.at.distance_to(foot)<0.43:
			return
	beds.append({"at":foot,"r":range_m,"end":age+Tuning.f("combo.burial.deny_s"),"born":age})
	inspect_at = age
	note("planted",foot)
	cue("rune_carve",foot)


func _open(q: Dictionary) -> void:
	q.t = age
	q.end = age+float(cfg.zone_s)
	q.measure = 1.0
	q.peak = q.r
	fields.append(q)
	_sweep(q)
	_plant(q.at,float(q.r) if spec.form in ["wall","nova"] else Tuning.f("combo.burial.radius_m"))


func rider(f: Fighter,_p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	note("pod_hit",f.get_instance_id())
	if spec.form in ["beam","bolt","burst"]:
		_plant(face,Tuning.f("combo.burial.radius_m"))


func on_surface(hit: Dictionary,_k: float) -> void:
	_plant(hit.at+hit.normal*0.092,Tuning.f("combo.burial.radius_m"))


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or told.has("ward") or told.has("lashed"):
		return
	for i in range(1,7):
		var a: Vector3 = jet.from.lerp(jet.to,i/6.0)
		_plant(a,1.21)
	note("lashed")


func _stepper() -> void:
	if age>=float(trap.arm):
		for c: Node in home._alive():
			if c==self or c.retired or "necromancy" not in [c.spec.subject,c.spec.payload]:
				continue
			for child: Node in court.get_children():
				if child is Node3D and child.has_meta(&"raised_by") and child.get("pair")==c and child.global_position.distance_to(trap.at)<=float(trap.r):
					_plant(trap.at,Tuning.f("combo.burial.radius_m"))
					trap.clear()
					note("grave_step")
					return
	super()


func _sink(item: Dictionary) -> void:
	if not Fingers.spend(item):
		return
	var p: VoxelPart = item.part
	if p!=null and p.severed:
		p.freeze = true
		p.collision_layer = 0
		p.collision_mask = 0
		sinking.append({"p":p,"start":p.global_position,"born":age})
	splash(item.at,UP,7,1.36,0.052,[LEAF,PETAL])
	note("buried",item.at)


func _purge(q: Dictionary) -> void:
	for c: Node in home._alive():
		if c==self or c.retired or "necromancy" not in [c.spec.subject,c.spec.payload] or c.spec.subject=="life":
			continue
		# The patch targets dead matter. Passing a blood caster must
		# not close their living forearm or cancel a dart in flight.
		if c.has_method(&"_space_for_bone"):
			for guard: Node in c.guards.duplicate():
				if is_instance_valid(guard) and guard.gap(q.at+UP*0.39)<=float(q.r) and guard.clear_to(q.at+UP*0.39):
					guard.retire()
					c.note("dust")
			continue
		c.felt("life",q.at+UP*0.39,q.r,0.0,q.at)
	for e: Dictionary in Plot.remains(court,q.at,q.r):
		if is_buried(e.at):
			_sink(e)
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.cls=="bone" and p.state in [SolidPieces.REST,SolidPieces.LOOSE] and is_buried(p.pos):
			_sink({"piece":p,"part":null,"at":p.pos})


func _after_guard(_dt: float) -> void:
	for e: Dictionary in sinking.duplicate():
		if not is_instance_valid(e.p):
			sinking.erase(e)
			continue
		var u := clampf((age-float(e.born))/0.39,0.0,1.0)
		e.p.global_position = e.start-UP*smoothstep(0.0,1.0,u)*1.58
		if u>=1.0:
			e.p.visible = false
			sinking.erase(e)
	if age<inspect_at:
		return
	inspect_at = age+0.092
	if coat>0.0:
		for child: Node in court.get_children():
			if not child is Node3D or not child.has_meta(&"raised_by") or child.get_meta(&"raised_by")==source.get_instance_id():
				continue
			var c: Variant = child.get("pair")
			if is_instance_valid(c) and c in home._alive() and "necromancy" in [c.spec.subject,c.spec.payload] and child.global_position.distance_to(feet_point())<1.47:
				_plant(feet_point(),Tuning.f("combo.burial.radius_m"))
				coat = 0.0
				note("shed")
				break
	for q: Dictionary in beds.duplicate():
		if age>=float(q.end):
			beds.erase(q)
		else:
			_purge(q)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	disperse(at,r)
	for q: Dictionary in beds.duplicate():
		if q.at.distance_to(at)<=r+float(q.r):
			beds.erase(q)
			note("opened")


func extra() -> bool:
	return not beds.is_empty() or not sinking.is_empty()


func _leave() -> void:
	for e: Dictionary in sinking:
		if is_instance_valid(e.p):
			e.p.visible = false
	sinking.clear()
	beds.clear()


func paint(out: Array) -> void:
	for q: Dictionary in beds+marks:
		var k := clampf((age-float(q.born))*3.1,0.11,1.0)
		var radius := float(q.r)
		for i in 27:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/27.0)
			var pt: Vector3 = q.at+d*radius+UP*0.056
			var bud := pt+UP*k*(0.16+0.13*sin(2.6*i))
			Anatomy.bone(out,pt,bud,0.061,LEAF)
			out.append(VoxelShape.cube(bud,0.091,PETAL,0.18))
			if i%3==0:
				Anatomy.bone(out,pt,q.at+UP*0.04,0.047,LEAF)
		if spec.form=="raise":
			for i in 8:
				out.append(VoxelShape.cube(q.at+UP*(0.07+i*0.078),0.71-i*0.066,LEAF if i<6 else PETAL,0.19))
		if spec.form=="wall":
			for i in 7:
				var a: Vector3 = q.at+flat_aim().cross(UP)*(i-3)*0.14
				Anatomy.bone(out,a,a+UP*k*(1.14+0.23*sin(i)),0.139,LEAF)
	if not trap.is_empty():
		_site_art(out,trap.at,trap.r,age,true)
	if coat>0.0 and is_instance_valid(source.torso):
		for i in 20:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/20.0)
			out.append(VoxelShape.cube(source.torso.global_position+d*0.34+UP*0.14*sin(i),0.11,LEAF,0.27))
	if not jet.is_empty():
		for i in 84:
			var a: Vector3 = jet.from.lerp(jet.to,i/84.0)
			out.append(VoxelShape.cube(a+UP*0.057*sin(0.49*i),0.13,LEAF if i%4 else PETAL,0.19))
