extends "res://scripts/duel/pairs/bench_drive.gd"
## One real item pays for the outbound impact and one return. All
## fragments have to travel back to the same site to launch the replay.
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
var pile := {}
var pass_id := 0
var used_pass := -1
var replays := {}


func wake_stock() -> Dictionary:
	return Stock.nearest(court,ev.tip,false)


func _straight(p: SolidPieces.Piece) -> void:
	p.g = 0.0
	p.g_after = 0.0
	p.drag = 0.0
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO
	p.kind = "blunt"
	p.can_sever = false
	p.hits = p.bounces+1


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()>n:
		pass_id += 1
		_straight(thrown.back())


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _repeat() -> void:
	if pile.is_empty() and replays.is_empty():
		super()


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if spec.form=="raise" and is_instance_valid(f) and used_pass!=pass_id:
		struck.erase(f.get_instance_id())
		_touched.erase(f.get_instance_id())
	super(f,p,at,d,k)


func _fragment(at: Vector3,axis: Vector3,i: int) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.collision_layer = 0
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.mass = clampf(float(prop.kg)*0.17,0.09,0.94)
	b.set_meta(&"ord_woken_prop",self)
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.086,0.089,0.186)
	hull.shape = box
	b.add_child(hull)
	var node := VoxelShape.new()
	b.add_child(node)
	var wood := Color("7397a9") if prop.kind in ["iron","bronze"] else OAK
	node.set_cubes([VoxelShape.cube(Vector3.FORWARD*0.05,0.102,wood,0.35),VoxelShape.cube(Vector3.BACK*0.05,0.099,BRASS,0.93)])
	court.add_child(b)
	b.global_position = at
	var d := axis.cross(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim().cross(UP)
	var side := d.rotated(UP,TAU*i/6.0)
	b.linear_velocity = side*(1.06+0.26*(i%3))+UP*(1.84+0.36*(i%2))
	b.angular_velocity = side.cross(UP)*5.8
	return b


func on_arrival(f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if used_pass==pass_id or not pile.is_empty() or not is_instance_valid(f):
		return
	used_pass = pass_id
	var due := age+Tuning.f("combo.time_replay_s")
	pile = {"at":at,"dir":d.normalized(),"end":due,"k":k,"parts":[],"from":[]}
	for i in 6:
		pile.parts.append(_fragment(at,d,i))
	plumes.clear()
	note("scattered",at)
	note("axis",pile.dir)


func _mine(b: Variant) -> bool:
	return is_instance_valid(b) and b is Breakable.Piece and not b.is_queued_for_deletion() and b.has_meta(&"ord_woken_prop") and b.get_meta(&"ord_woken_prop")==self


func _clear_pile() -> void:
	if pile.is_empty():
		return
	for b: Variant in pile.parts:
		if _mine(b):
			b.queue_free()
	pile.clear()


func _launch_again() -> void:
	var at: Vector3 = pile.at
	var d: Vector3 = pile.dir
	var k: float = pile.k
	_clear_pile()
	var j := budget*(float(cfg.body_k)+float(cfg.launch_k))*k*Tuning.f("combo.payload_share")
	var p := throw_body("animation",j,_end_again.bind(j,k),_flight(),at,d,by_size("speed_mps"))
	if p==null:
		return
	_straight(p)
	replays[p.id] = p
	cue("hand_close",at)
	note("reassembled",at)
	note("heading",d)
	note("launches",int(told.get("launches",0))+1)


func _end_again(p: SolidPieces.Piece,hit: Dictionary,j: float,k: float) -> void:
	if retired or not _owns_prop(p) or not replays.has(p.id) or not hit.get("first",false) or hit.get("curtain",false):
		return
	replays.erase(p.id)
	p.state = SolidPieces.GONE
	_break(hit.at,hit.normal)
	var f: Fighter = hit.get("fighter")
	if p.ward_hit or hit.get("ward",false) or not is_instance_valid(f) or f==source or not home.can_hit(f) or DuelDodge.passing(f):
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	var part: VoxelPart = hit.part
	var d: Vector3 = hit.dir
	if not is_instance_valid(part) or part.fighter!=f or part.severed or part.missing or warded(f,d,hit.at,"animation"):
		return
	var h := blow(f,part,hit.at,d,minf(j,p.mass_kg*float(hit.speed)),"animation")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.chip_m)*sqrt(k*Tuning.f("combo.payload_share")))
	var way := d.slide(UP).normalized()
	pay_off(f,flat_aim() if way.is_zero_approx() else way,float(cfg.echo_mps)*sqrt(k),_flash(),"animation")
	note("second",f.get_instance_id())


func tick_extra(_dt: float) -> void:
	for p: SolidPieces.Piece in replays.values():
		if not p.in_flight() or not _owns_prop(p):
			replays.erase(p.id)
	if pile.is_empty():
		return
	var u := clampf(1.0-(float(pile.end)-age)/float(cfg.return_s),0.0,1.0)
	if u<=0.0:
		return
	var grab: bool = pile.from.is_empty()
	for i: int in pile.parts.size():
		if not _mine(pile.parts[i]) or not sees(pile.parts[i].global_position,pile.at):
			_clear_pile()
			note("blocked_replay")
			return
		var b: Breakable.Piece = pile.parts[i]
		if grab:
			b.freeze = true
			pile.from.append(b.global_position)
		b.global_position = pile.from[i].lerp(pile.at,u*u)+UP*0.33*sin(PI*u)
	if age>=float(pile.end):
		_launch_again()


func ongoing() -> bool:
	return not pile.is_empty() or not replays.is_empty()


func _points() -> Array:
	var out := super()
	if not pile.is_empty():
		out.append(pile.at)
	return out


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	if school=="chaos":
		if not pile.is_empty() and pile.at.distance_to(at)<=r+0.26 and sees(at,pile.at):
			_clear_pile()
			note("scrambled")
		for p: SolidPieces.Piece in replays.values():
			if p.in_flight() and _owns_prop(p) and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
				p.state = SolidPieces.GONE
				replays.erase(p.id)
				note("scrambled")
	else:
		super(school,at,r,power,from)


func finish_extra() -> void:
	_clear_pile()
	replays.clear()


func detail(out: Array) -> void:
	if pile.is_empty():
		return
	var a: Vector3 = pile.at
	var d: Vector3 = pile.dir
	var side := flat_aim().cross(UP)
	var left := float(pile.end)-age
	var u := clampf(1.0-left/Tuning.f("combo.time_replay_s"),0.0,1.0)
	for i in 12:
		var v := side.rotated(d,i*TAU/12.0)
		Etch.line(out,a+v*0.35,a+v*(0.47 if i%3==0 else 0.42),0.066,BRASS if i/12.0<=u else GRAIN,1.07)
	for b: Variant in pile.parts:
		if _mine(b):
			var p: Vector3 = b.global_position
			if left<float(cfg.return_s):
				Etch.line(out,p,p.lerp(a,0.44),0.045,STAR,1.06)
	for i in 3:
		var p := a+d*(0.56+0.29*i+(0.0 if rest else 0.093*sin(age*8.0)))
		Etch.line(out,p-side*0.12-d*0.16,p,0.069,BRASS,0.85)
		Etch.line(out,p+side*0.12-d*0.16,p,0.069,BRASS,0.85)
