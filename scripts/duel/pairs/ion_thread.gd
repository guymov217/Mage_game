extends "res://scripts/duel/pairs/felled_tree.gd"
## Every kink in the wire is shared by the drawing, the contact test
## and the conductor query. Standing in smoke cannot trigger a pulse.
const SMUT := Color("30233e")
const PLUM := Color("774685")
const STATIC_GOLD := Color("ffd745")
const FLASH := Color("fff5ce")
var threads := []
var inside := {}
var last_pos := {}
var next_read := 0.0
var trail := Vector3.INF
var legacy := false
var spool: Node
var trip_due := {}
var _ion_hits := BodyStep.Contacts.new()


func start() -> void:
	court.hits.landed.connect(_ion_landed)
	super()


func _ion_landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _ion_hits.waiting.has(h):
		return
	if not robe_contact(result):
		_ion_hits.waiting.erase(h)
		return
	_ion_hits.read(h, f, p, result)


func _watch_ion(h: HitEvent, f: Fighter, part: VoxelPart, values: Dictionary) -> void:
	h.set_meta(&"gauge_body", true)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	_ion_hits.watch(h, f, part, cells, self, values)


func _finish_ions() -> void:
	for q: Dictionary in _ion_hits.take(self):
		var p := _accepted_section(q)
		if p == null or q.f.untouchable:
			continue
		var f: Fighter = q.f
		if not q.has("piece"):
			_trip(f, p, q)
			continue
		if not is_instance_valid(spool) or not _original_body(q.piece):
			continue
		var previous: Dictionary = spool.last
		q.hit.part = p
		q.hit.at = q.at
		spool.resolve_reserved(q.piece, q.hit, q.axis, float(share.lightning) + float(share.shadow), q.track)
		if not is_same(previous, spool.last):
			note("pressure", f.get_instance_id())
			note("paid_off", f)
			body_affected.emit(f)


func bolt() -> void:
	# Preserve the old paid exercise: a single, actually swept bolt,
	# its real sampled path and one spent crossing. Do not add a
	# second arc, impulse or crossing when the School Lab owns it.
	if is_instance_valid(duel) and is_instance_valid(home.lab()) and preload("res://scripts/duel/shadow_wire.gd").eligible(duel,ev):
		legacy = true
		var plan := preload("res://scripts/duel/school_bolt.gd").recipe(spec,home.room.limits())
		var p := throw_body("lightning",plan.momentum,_exercise,_lab_eye,ev.tip,ev.aim_dir,plan.speed)
		if p!=null:
			p.hits = p.bounces+1
			p.can_sever = false
			spool = preload("res://scripts/duel/pairs/lab_weave.gd").begin(self,p)
		note("school_wire")
		return
	super()


func _lab_eye(t: float,_v: float) -> Array:
	var out := []
	for i in 7:
		out.append(VoxelShape.cube(Vector3.BACK*i*0.09+UP*sin(2.6*i+(0.0 if quiet else t*8.0))*0.043,
			0.11-0.007*i,FLASH if i==0 else STATIC_GOLD if i%2 else SMUT,1.1))
	return out


func _size(_p: SolidPieces.Piece) -> void:
	pass


func _exercise(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not _original_body(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if not is_instance_valid(spool) or p.caster!=source or p.has_meta(&"space_crossed"):
		return
	var axis := (hit.dir as Vector3).slide(UP).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	if hit.body:
		var f: Fighter = hit.fighter
		var part: VoxelPart = hit.part
		if not eligible(f) or not is_instance_valid(part) or part.missing or part.severed or warded(f,axis,hit.at,"lightning"):
			return
		var h := blow(f,part,hit.at,hit.dir,budget*float(cfg.impact),"lightning","burn")
		if h==null:
			return
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m))
		_watch_ion(h, f, part, {"at":h.point, "piece":p, "axis":axis, "hit":hit.duplicate(), "track":spool.reserve(p)})
		return
	spool.resolve(p,hit,axis,float(share.lightning)+float(share.shadow))


func _shock(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, power: float, linked: bool, k: float, visited := []) -> bool:
	if not super(f, p, at, d, power, linked, k, visited):
		return false
	# Occupancy is geometric. A refused direct hit is not a second
	# crossing. Only react_to_arc may grant the actual jolt timer.
	inside[f.get_instance_id()] = true
	return true



func _line(a: Vector3,b: Vector3,secondary: bool,k: float) -> void:
	super(a,b,secondary,k)
	_lay(a,b,0)


func _lay(a: Vector3,b: Vector3,single: int) -> void:
	if not a.is_finite() or not b.is_finite() or a.distance_to(b)<0.135:
		return
	var d := a.direction_to(b)
	var across := d.cross(UP).normalized()
	if across.is_zero_approx():
		across = flat_aim()
	var steps := clampi(ceili(a.distance_to(b)/0.73),2,22)
	var points := PackedVector3Array([a])
	for i in range(1,steps):
		var mid := a.lerp(b,float(i)/steps)
		var point := mid+across*(0.071 if i%2 else -0.071)+UP*0.063*sin(2.37*i)
		if not sees(points[-1],point) or not sees(point,b):
			point = mid
		points.append(point)
	points.append(b)
	if threads.size()>=int(cfg.wire_n):
		threads.pop_front()
	threads.append({"points":points,"owner":single,"born":age,"end":age+Tuning.f("combo.lt_shadow.life_s")})
	note("live_wire",threads.size())


func _lane(dt: float) -> void:
	if age>=beam_due:
		threads.clear()
	super(dt)


func react_to_arc(f: Fighter,p: VoxelPart,_flat: Vector3,_linked: bool,_k: float) -> void:
	inside[f.get_instance_id()] = true
	trip_due[f.get_instance_id()] = age+0.49
	if spec.form in ["bolt","beam","burst"]:
		return
	var target := p.global_position
	if spec.form=="rune":
		for item: Dictionary in PathArc.conductors(self,target):
			if item.has("f") or item.get("kind","")!="metal":
				continue
			if target.distance_to(item.at)<=Tuning.f("lightning.chain_range_m") and sees(target,item.at):
				_lay(target,item.at,0)
				return
	if spec.form in ["rune","raise"]:
		var a := target+UP*1.29
		if sees(a,target):
			_lay(a,target,0)
	elif spec.form=="nova" and sees(source.torso.global_position,target):
		_lay(source.torso.global_position,target,0)


func setup_site(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.59
	if spec.form=="wall":
		var across := flat_aim().cross(UP)*0.64
		if sees(a-across,a+across):
			_lay(a-across,a+across,0)
	elif spec.form=="raise" and sees(a,a+UP*1.42):
		_lay(a,a+UP*1.42,0)
	elif spec.form=="nova":
		for item: Dictionary in PathArc.conductors(self,a):
			if a.distance_to(item.at)<float(cfg.nova_m) and sees(a,item.at):
				_lay(a,item.at,0)


## The gap is to a finite strand, never to its infinite axis. A short
## sweep catches a running leg, not a teleport or an actual jump.
func _closest(q: Dictionary,f: Fighter,old: Vector3) -> Dictionary:
	var points: PackedVector3Array = q.points
	var center := f.torso.global_position
	var swept := old.is_finite() and old.distance_to(center)<0.93 and old.distance_to(center)>0.004
	var width := Tuning.f("combo.lt_shadow.width_m")
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var at := Geometry3D.get_closest_point_to_segment(center,a,b)
		if center.distance_to(at)>2.36 and not f is Creature:
			continue
		var p := brushes(f,at,width)
		if p!=null and sees(at,p.global_position):
			return {"at":at,"p":p,"axis":a.direction_to(b)}
		if not swept:
			continue
		# A quick step can finish clear of the wire. Bring its closest
		# point forward by the remaining torso travel to test the actual
		# part in its current pose, then require a clear path to it.
		var pair := Geometry3D.get_closest_points_between_segments(a,b,old,center)
		if pair[0].distance_to(pair[1])>=width+0.18:
			continue
		var carried := pair[0]+(center-pair[1])
		p = brushes(f,carried,width)
		if p!=null and sees(pair[0],p.global_position):
			return {"at":carried,"p":p,"axis":a.direction_to(b)}
	return {}


func iron_wet(f: Fighter) -> bool:
	return not retired and is_instance_valid(f) and bool(inside.get(f.get_instance_id(),false))


func _jolt(f: Fighter,contact: Dictionary) -> void:
	var id := f.get_instance_id()
	if age<float(trip_due.get(id,0.0)) or not eligible(f):
		return
	var d: Vector3 = contact.axis
	if warded(f,d,contact.at,"lightning"):
		return
	var p: VoxelPart = contact.p
	var j := minf(left_for(f),budget*Tuning.f("combo.lt_shadow.jolt_share"))
	if j<0.1:
		return
	var h := blow(f,p,contact.at,d,j,"lightning","burn")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.67)
	_watch_ion(h, f, p, {"at":h.point})


func _trip(f: Fighter, p: VoxelPart, q: Dictionary) -> void:
	var id := f.get_instance_id()
	q.h.charge_e = float(cfg.charge)*0.36
	SpellHits.element_side(q.h, f, p, q.at)
	var dir := f.torso.linear_velocity.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim().cross(UP)
	pay_off_at(f,-dir,float(cfg.hold_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),DrawGauge.pay("ice"),"lightning",p,q.at)
	trip_due[id] = age+0.31
	note("tripped",int(told.get("tripped",0))+1)
	cue("fuse_spit",q.at)


func _check() -> void:
	var now := {}
	var next := {}
	for f: Fighter in others():
		if not eligible(f):
			continue
		var id := f.get_instance_id()
		var center := f.torso.global_position
		next[id] = center
		for q: Dictionary in threads:
			if q.owner!=0 and q.owner!=id:
				continue
			var contact := _closest(q,f,last_pos.get(id,center))
			if contact.is_empty():
				continue
			now[id] = true
			if not inside.has(id):
				_jolt(f,contact)
			break
	last_pos = next
	inside = now


func upkeep(dt: float) -> void:
	_finish_ions()
	if legacy:
		return
	super(dt)
	threads = threads.filter(func(q):return age<float(q.end))
	if coat>0.0:
		var at := source.torso.global_position-UP*0.31
		if not trail.is_finite() or trail.distance_to(at)>2.31:
			trail = at
		elif trail.distance_to(at)>=float(cfg.trail_step_m):
			if sees(trail,at):
				_lay(trail,at,0)
			trail = at
	if age>=next_read:
		next_read = age+float(cfg.read_s)
		_check()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school not in ["earth","light","air"] or retired:
		return
	if school=="earth" and discharge and Geometry3D.get_closest_point_to_segment(at,ev.tip,ev.tip+ev.aim_dir*float(cfg.flight_m)).distance_to(at)<=r:
		discharge = false
		lost_power = true
	for q: Dictionary in threads.duplicate():
		var points: PackedVector3Array = q.points
		for i in range(1,points.size()):
			if Geometry3D.get_closest_point_to_segment(at,points[i-1],points[i]).distance_to(at)<=r+Tuning.f("combo.lt_shadow.width_m"):
				threads.erase(q)
				note("grounded" if school=="earth" else "scattered")
				break
	if threads.is_empty():
		inside.clear()
	if school=="earth":
		disperse(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Dictionary in threads.duplicate():
		var points: PackedVector3Array = q.points
		for i in range(1,points.size()):
			var pair := Geometry3D.get_closest_points_between_segments(a,b,points[i-1],points[i])
			if pair[0].distance_to(pair[1])<=width+Tuning.f("combo.lt_shadow.width_m"):
				felt("light",pair[1],width,0.0,a)
				break


func extra() -> bool:
	return not _ion_hits.waiting.is_empty() or not threads.is_empty()


func stop_all() -> void:
	_ion_hits.waiting.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_ion_landed):
		court.hits.landed.disconnect(_ion_landed)
	threads.clear()
	inside.clear()
	last_pos.clear()


func details(out: Array) -> void:
	for q: Dictionary in threads:
		var points: PackedVector3Array = q.points
		var t := age-float(q.born)
		for i in range(1,points.size()):
			var n := clampi(ceili(points[i-1].distance_to(points[i])/0.112),2,9)
			for j: int in n:
				var v := points[i-1].lerp(points[i],float(j)/n)
				var pulse := (i*3+j+(0 if quiet else int(t*14)))%9
				var c := STATIC_GOLD if pulse<2 else SMUT if j%2==0 else PLUM
				out.append(VoxelShape.cube(v,0.089 if pulse else 0.128,c,1.25 if pulse<2 else 0.22))
				if pulse==0:
					out.append(VoxelShape.cube(v+UP*0.102,0.051,FLASH,1.33))
