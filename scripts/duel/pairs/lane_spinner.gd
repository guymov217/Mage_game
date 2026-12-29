extends "res://scripts/duel/pairs/bench_drive.gd"
## The borrowed object never steers. Its transverse wind arrives just
## ahead of its face, so an edge runner may clear the real sweep entirely.
const Braced := preload("res://scripts/duel/pairs/wind_step.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const FOAM := Color("b8fffa")
const STREAM := Color("70e3df")
var swept := {}
var anchors := {}
var chips := {}
var trails := []


func wake_stock() -> Dictionary:
	return Stock.nearest(court,ev.tip,false)


func release_look() -> Dictionary:
	return {"chunks":[GRAIN,OAK,STREAM],"sparks":[FOAM,STAR],"light":STREAM,"n":13}


func _valid(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not f.alive or not home.can_hit(f) or not is_instance_valid(f.torso) or DuelDodge.passing(f) or other_gust(f):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _fire() -> void:
	var count := thrown.size()
	super()
	if thrown.size()>count:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO
		_sweep_from(p)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if p.caster==source:
		super(p,hit,k,native)


func _push(f: Fighter,origin: Vector3,axis: Vector3,gap: float) -> void:
	if not _valid(f):
		return
	var id := f.get_instance_id()
	if swept.has(id) or blocked.has(id):
		return
	if warded(f,axis,f.torso.global_position,"animation"):
		return
	swept[id] = true
	if anchors.has(id) or Braced.anchored(self,f) or Knockback.guarded(f) or f.state in ["down","rising"] or (f is Creature and f.boss):
		note("braced",id)
		return
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var lateral := (f.torso.global_position-origin).dot(side)
	if lateral<0.0:
		side = -side
	var share := Tuning.f("combo.payload_share")*clampf(sqrt(spec.power),0.49,1.0)
	var speed := float(cfg.side_mps)*share*sqrt(float(prop.k))*clampf(float(home.room.yields(f)),0.0,1.0)
	speed *= lerpf(1.0,0.58,clampf(gap/Tuning.f("combo.spinner.radius_m"),0.0,1.0))
	var gain := clampf(speed-f.torso.linear_velocity.dot(side),0.0,speed)
	if gain<=0.0 or not sees(f.torso.global_position,f.torso.global_position+side*0.35):
		return
	# Add one bounded sideways impulse to the whole body. Forward drive,
	# vertical velocity and the player's planned turn are untouched.
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and not limb.freeze and not limb.missing and not limb.severed:
			limb.apply_central_impulse(side*(limb.mass*gain))
	trails.append({"at":f.torso.global_position,"axis":side,"born":age})
	note("swept",id)
	note("sideways",side*gain)
	cue("snow_wind",origin)


func _sweep_from(p: SolidPieces.Piece) -> void:
	if retired or p.caster!=source or p.ward_hit or not p.in_flight() or p.vel.is_zero_approx():
		return
	var a := p.pos
	var axis := p.vel.normalized()
	var reach := float(cfg.leading_m)
	var radius := Tuning.f("combo.spinner.radius_m")
	for f: Fighter in others():
		if not _valid(f) or swept.has(f.get_instance_id()):
			continue
		var at := f.torso.global_position
		var run := (at-a).dot(axis)
		var center := a+axis*run
		var gap := center.distance_to(at)
		if run<0.0 or run>reach or gap>radius or not sees(a,center) or not sees(center,at) or not sees(a,at):
			continue
		# A physical Ward is spent only when the carrier reaches it.
		if not DuelWard.covers(f,axis):
			_push(f,center,axis,gap)
	if chips.size()>=8:
		return
	for b: Variant in Breakable.pieces:
		if not is_instance_valid(b) or not b is Breakable.Piece or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b):
			continue
		if b.freeze or b.collision_layer==0 or b.mass>float(cfg.chip_kg) or chips.has(b.get_instance_id()) or Stock._busy_piece(b):
			continue
		var delta: Vector3 = b.global_position-a
		if delta.dot(axis)<0.0 or delta.dot(axis)>reach or delta.slide(axis).length()>radius or not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b.global_position,MASK,[b.get_rid()])).is_empty():
			continue
		var across := axis.cross(UP).normalized()
		if delta.dot(across)<0.0:
			across = -across
		b.apply_central_impulse((across*1.91+UP*0.73)*b.mass)
		chips[b.get_instance_id()] = true
		note("debris",b.get_instance_id())
		if chips.size()>=8:
			break


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if retired or not _valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or blocked.has(f.get_instance_id()):
		return
	var axis := d.normalized() if not d.is_zero_approx() else flat_aim()
	var origin := at-axis*0.31
	if spec.form=="wall" and is_instance_valid(gate):
		axis = flat_aim()
		origin = gate.global_position+UP*0.71
	elif spec.form in ["nova","burst","imbue"]:
		origin = source.torso.global_position
	_push(f,origin,axis,0.0)
	if not blocked.has(f.get_instance_id()):
		super(f,p,at,axis,k)


func tick_extra(_dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		_sweep_from(p)
	while not trails.is_empty() and age-float(trails[0].born)>0.41:
		trails.pop_front()


func ongoing() -> bool:
	return not trails.is_empty()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="necromancy":
		for point: Vector3 in _points():
			if point.distance_to(at)<=r+0.34 and sees(at,point):
				note("seized",point)
				cue("hand_close",point)
				retire()
				return
	elif school=="earth":
		for f: Fighter in others():
			if _valid(f) and flat_gap(f,at)<=r and absf(f.torso.global_position.y-at.y)<r+1.32 and sees(at+UP*0.08,f.torso.global_position):
				anchors[f.get_instance_id()] = true


func finish_extra() -> void:
	swept.clear()
	chips.clear()
	anchors.clear()
	trails.clear()


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	var axis := s.cross(UP).normalized()
	var upper := UP.rotated(axis,t*13.2)
	var across := upper.cross(axis)
	var wood := Color("699ea2") if prop.get("kind","") in ["iron","bronze"] else OAK
	for j: int in [-1,1]:
		var seat := a+across*0.193*j*k
		Etch.line(out,seat-upper*0.21*k,seat+upper*0.32*k,0.088*k,wood,0.27)
		for i: int in [-1,1]:
			var tip := seat+axis*i*0.139*k
			Etch.line(out,tip,tip-upper*0.225*k,0.086*k,wood,0.41)
			out.append(VoxelShape.cube(tip-upper*0.228*k,0.082*k,BRASS,0.57))
		var prior := seat+upper*0.32*k
		for i in 11:
			var pt := a+(prior-a).rotated(axis,-0.153)*0.986-axis*0.048*k
			Etch.line(out,prior,pt,0.041*k,STREAM if i%3 else STAR,0.87)
			prior = pt
	for i in range(-2,3):
		Etch.line(out,a+across*i*0.089*k-axis*0.15*k,a+across*i*0.089*k+axis*0.15*k,0.092*k,GRAIN if i%2 else wood,0.39)
		out.append(VoxelShape.cube(a+across*i*0.086*k+upper*0.294*k,0.096*k,BRASS,0.63))


func detail(out: Array) -> void:
	if is_instance_valid(gate) and not gate.broken:
		var side := flat_aim().cross(UP)
		for i in range(-2,3):
			_draw_chair(out,gate.global_position+UP*(float(cfg.wall_height_m)+0.28)+side*i*0.58,side,0.76,0.0 if rest else age)
	for item: Dictionary in trails:
		var t := clampf((age-float(item.born))/0.41,0.0,1.0)
		var step: Vector3 = item.axis
		for i in 4:
			var a: Vector3 = item.at+UP*(0.17*i-0.19)+step*t*0.87
			Etch.line(out,a,a+step*(0.56-t*0.41),0.047,FOAM,1.18-t)
