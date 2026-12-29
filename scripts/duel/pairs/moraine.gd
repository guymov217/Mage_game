extends "res://scripts/duel/pairs/seam_stone.gd"
## A pellet spends its one damaging hit, then its remaining horizontal
## momentum buys a clearing pass. The stopped mass is anyone's cover.
const Core := preload("res://scripts/duel/pairs/rolling_core.gd")
var rolling := []
var streaks := []
var created := 0
var plates := 0
var grab_at := 0.0
var shell: SolidPieces
var placed_stream := false


func _start(at: Vector3, way: Vector3, k: float, moving: bool, high := false) -> void:
	if created >= int(cfg.carry_n) or not at.is_finite():
		return
	var pivot := ground(at)
	if not pivot.is_finite():
		return
	if spec.form == "wall" and not wall_slot():
		return
	var flat := way.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var scale_k := clampf(k*0.65, Tuning.f("size.min_scale"),1.32)
	if spec.form == "burst":
		scale_k = maxf(Tuning.f("size.min_scale"),scale_k*0.77)
	var speed := float(cfg.roll_mps)*sqrt(load_k(k)) if moving else 0.0
	var side := flat.cross(UP)
	var reach := 0.74+scale_k*float(cfg.core_m)
	for shift: Vector3 in [Vector3.ZERO,flat,side,-side]:
		if not shift.is_zero_approx() and spec.form == "wall":
			continue
		var base := ground(pivot + shift*reach)
		if not base.is_finite() or absf(base.y-pivot.y)>0.19 or not sees(pivot+UP*0.27,base+UP*0.27):
			continue
		var q := Core.start(self,base,flat,scale_k,speed,high)
		if q.is_empty():
			continue
		created += 1
		rolling.append(q)
		cue("rock_roll",q.base)
		note("rolling" if moving else "placed",q.p)
		return
	note("tight",at)


func _beam_core(at: Vector3, way: Vector3, k: float) -> void:
	if not placed_stream:
		placed_stream = true
		_start(at,way,k*0.69,false)


func rider(_f: Fighter, _p: VoxelPart, face: Vector3, d: Vector3, k: float) -> void:
	match spec.form:
		"beam": _beam_core(face,d,k)
		"bolt","burst": _start(face,d,k,true)


func on_surface(hit: Dictionary, k: float) -> void:
	var at: Vector3 = hit.at + hit.normal*0.147
	if spec.form=="beam":
		_beam_core(at,hit.dir,k)
	else:
		_start(at,hit.dir,k,true)


func update_site(q: Dictionary, _dt: float) -> void:
	if q.has("seed") or spec.form=="imbue" or (not reverse and float(q.measure)<1.56):
		return
	q["seed"] = true
	var d: Vector3 = (q.at-source.torso.global_position).slide(UP).normalized()
	match spec.form:
		"wall": _start(q.at,d,q.measure,false)
		"raise": _start(q.at,d,q.measure,false,true)
		"nova","rune": _start(q.at,d,q.measure,true)


func _stop(q: Dictionary, remove := false) -> void:
	rolling.erase(q)
	if not Core.valid(q):
		return
	Core.settle(q,remove)
	if not remove:
		note("stopped_at",q.base)
		note("travelled",q.distance)
		note("resting",q.p)


func _stream(q: Dictionary) -> void:
	# The later beads of one continuous ray pack into one core. Interrupt
	# the beam or move the tip away and even that extra mass stops.
	if jet.is_empty() or age < float(q.get("pack",0.0)) or q.p.global_position.distance_to(jet.to)>2.56:
		return
	q["pack"] = age+0.21
	var r := minf(float(q.r)+0.047,float(cfg.core_m)*1.63)
	if r > float(q.r) and Core.fits(self,q,r,[q.p.get_rid()]):
		q.p.mass += 0.39
		Core.resize(q,r)
		note("packed",q.p.mass)


func imbue() -> void:
	super()
	shell = court.solid
	shell.blade_walls.append(self)


func crossing(_from: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func _can_plate(p: SolidPieces.Piece) -> bool:
	return not retired and coat > 0.0 and plates > 0 and p.state == SolidPieces.FLY and not p.energy \
		and p.mass_kg > 0.0 and not p.ward_hit and p.contacts == 0 and BodyStep.hostile(self,p.caster) \
		and not p.has_meta(&"catcher_hold") and not p.has_meta(&"water_globe")


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if motion.is_zero_approx() or not _can_plate(p):
		return {}
	var centre := source.torso.global_position
	var offset := p.pos-centre
	var dot := motion.dot(offset)
	var sq := motion.length_squared()
	var r := p.radius+0.438
	var disc := dot*dot-sq*(offset.length_squared()-r*r)
	if disc<0.0 or dot>=0.0:
		return {}
	var u := (-dot-sqrt(disc))/sq
	var at := p.pos + motion*u
	if u<0.0 or u>1.0 or not sees(centre,at) or not sees(p.pos,at):
		return {}
	return {"at":at,"fraction":u,"curtain":self}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if cut.get("curtain") != self or not _can_plate(p):
		return false
	plates -= 1
	shell.cut_at_curtain(p,cut.at,-p.vel.normalized())
	flare(cut.at,1.0)
	note("plated",p.id)
	return true


func _mill() -> void:
	mantle_k = 0.65 + float(plates)*0.46
	if age < grab_at or plates>=2:
		return
	grab_at = age + 0.097
	var at := ground(source.torso.global_position)
	if not at.is_finite():
		return
	var available := Core.candidates(self,at+UP*0.23,0.76)
	if not available.is_empty():
		Core.consume(self,available[0],source.torso.global_position)
		plates += 1
		note("acquired",plates)


func upkeep(dt: float) -> void:
	while not streaks.is_empty() and age-float(streaks[0].born)>0.25:
		streaks.pop_front()
	if coat>0.0:
		_mill()
	for q: Dictionary in rolling.duplicate():
		if spec.form=="wall" and not wall_slot():
			_stop(q,true)
			continue
		if not Core.advance(self,q,dt):
			_stop(q,spec.form=="wall")
			continue
		if spec.form=="beam":
			_stream(q)


func reverse_at(at: Vector3, r: float) -> void:
	super(at,r)
	for q: Dictionary in rolling.duplicate():
		if Core.valid(q) and q.p.global_position.distance_to(at) <= r + float(q.r):
			flare(q.p.global_position,0.65)
			_stop(q,true)
			note("gravel")
	if coat > 0.0 and source.torso.global_position.distance_to(at)<r+0.69:
		plates = 0


func gust(at: Vector3, r: float) -> void:
	super(at,r)
	for q: Dictionary in rolling:
		if Core.valid(q) and float(q.speed)>0.0 and q.p.global_position.distance_to(at) <= r+float(q.r):
			var side := 1.0 if q.d.cross(at-q.p.global_position).y<=0.0 else -1.0
			q.d = q.d.rotated(UP,side*1.12)
			q.speed *= 0.79
			note("veered",q.d)


func extra() -> bool:
	return not rolling.is_empty() or not streaks.is_empty()


func stop_all() -> void:
	if is_instance_valid(shell):
		shell.blade_walls.erase(self)
	for q: Dictionary in rolling.duplicate():
		_stop(q,spec.form=="wall")
	streaks.clear()


func details(out: Array) -> void:
	for q: Dictionary in rolling:
		if not Core.valid(q):
			continue
		var centre: Vector3 = q.p.global_position
		var axis := UP.cross(q.d).normalized()
		var r := float(q.r)*1.048
		for i in range(-4,5):
			var ridge := UP.rotated(axis,i*0.256+(0.0 if quiet else float(q.spin)))
			out.append(VoxelShape.cube(centre+ridge*r,0.052,Rock.AMBER,0.84))
	for q: Dictionary in streaks:
		var u := clampf((age-float(q.born))/0.25,0.0,1.0)
		var here: Vector3 = q.from.lerp(q.to,u)+UP*(u*(1.0-u))
		out.append(VoxelShape.cube(here,0.13*(1.0-u),Rock.GREY,0.31))
		out.append(VoxelShape.cube(here+UP*0.048,0.056,Rock.AMBER,0.71))
