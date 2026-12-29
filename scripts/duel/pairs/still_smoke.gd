extends "res://scripts/duel/pairs/tide_clock.gd"
## Time is the only control. The same narrow volume that clocks a body
## holds the smoke. After a pop, only an ordinary drifting remnant remains.
const NIGHT := [Color("19172f"),Color("3a2d50"),Color("674b74"),Color("9182a5")]
var remnants := []
var answer_to := {}
var mantle := {}


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.HONEY,NIGHT[1],NIGHT[2]],"sparks":[Art.PEARL],"light":Art.HONEY,"n":10}


func radius() -> float:
	return float(cfg.bubble_m)


func factor() -> float:
	return float(cfg.factor)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return
	_touched[f.get_instance_id()] = true
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * k * float(cfg.hit_k))
	var h := blow(f, p, at, way, j, "time", "blunt")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.61, 1.0))
	var centre := f.torso.global_position if not f is Creature else at
	if spec.form in ["bolt","rune","imbue"]:
		_pocket(centre,centre)
	var axis := way.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	# The first shove belongs to the bubble as well.
	_sync(0.0)
	var speed := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, axis, speed, Art.pay(crown), "time")
	prints.append({"at": h.point, "dir": way, "t": age})
	cue("bubble_pop", h.point)
	note("hit", p)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _pocket(a: Vector3,b: Vector3) -> Dictionary:
	var q := super(a,b)
	if not q.is_empty():
		q["pale"] = -1.0
		q["wind"] = Vector3.ZERO
		q["loose"] = false
		if spec.form=="wall":
			q.r = minf(1.09,radius())
		note("bank",q.id)
	return q


func stations(at: Vector3) -> void:
	for n in 7:
		var pos := at+flat_aim().rotated(UP,n*TAU/7.0)*2.16
		if sees(at,pos):
			_pocket(pos,pos)


func burst() -> void:
	var mid := feet_point()+UP*0.92
	for n: int in [0,-1,1]:
		var dest := mid+flat_aim().rotated(UP,0.51*n)*float(cfg.burst_m)*0.74
		if sees(mid,dest):
			_pocket(mid.lerp(dest,0.29),dest)
	for item: Array in near(mid,float(cfg.burst_m)):
		var at := skin_at(item[0],mid)
		var d := mid.direction_to(at)
		if d.slide(UP).normalized().dot(flat_aim())>=cos(deg_to_rad(float(cfg.half_deg))):
			_touch(item[0],item[2],at,d,0.72)
	cue("bubble_in",mid)


func clothe() -> void:
	mantle = _pocket(source.torso.global_position,source.torso.global_position)
	if not mantle.is_empty():
		mantle["sleeve"] = true
		mantle.r = 0.89
		mantle.end = age+coat


func _sync(dt: float) -> void:
	clockwork.clear()
	for q: Dictionary in pockets:
		if q.get("sleeve",false):
			if coat<=0.0 or not is_instance_valid(source.torso):
				q.end = age
				continue
			q.a = source.torso.global_position
			q.b = q.a
		clockwork.add(q.a,q.b,q.r,factor(),float(q.end)-age,q.get("sleeve",false))
	clockwork.step(dt)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not _live(p) or h.kind=="burn" or h.momentum()<=0.0:
		return
	coat = 0.0
	note("shed",p)
	if h.school=="chaos":
		cancel(p.global_position,0.88,"chaos")
	else:
		answer_to = coat_hit(h,p.global_position)


func advance(dt: float) -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		answer_to = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not answer_to.is_empty():
		var a: Vector3 = answer_to.at
		for f: Fighter in others():
			if not _allowed(f) or not coat_from(f,answer_to):
				continue
			var p := brushes(f,a,float(cfg.coat_m))
			if p!=null and sees(a,p.global_position):
				_touch(f,p,p.global_position,p.global_position-a,0.81)
			break
		answer_to.clear()
	for q: Dictionary in remnants.duplicate():
		if age>=float(q.end):
			remnants.erase(q)
			continue
		var move: Vector3 = (q.wind+UP*0.54)*dt
		if sees(q.a,q.a+move) and sees(q.b,q.b+move):
			q.a += move
			q.b += move
		q.r = maxf(0.08,float(q.r)-dt*0.49)


func finish(q: Dictionary) -> void:
	if q.get("sleeve",false) or q.loose:
		return
	q.end = age+float(cfg.drift_s)
	q.wind = (q.wind as Vector3).limit_length(3.1)+flat_aim()*0.52
	q.loose = true
	remnants.append(q)
	note("drift",q.id)


func cancel(at: Vector3,r: float,school: String) -> void:
	var old := pockets.duplicate()
	super(at,r,school)
	for q: Dictionary in old:
		if not pockets.has(q):
			if q.get("sleeve",false):
				coat = 0.0
			else:
				finish(q)


func active() -> bool:
	return not remnants.is_empty() or not answer_to.is_empty()


func clear_objects() -> void:
	answer_to.clear()
	remnants.clear()
	mantle.clear()


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in pockets+remnants:
		var a := closest(q,at)
		if a.distance_to(at)>r+float(q.r) or not sees(at,a):
			continue
		if q.loose:
			remnants.erase(q)
			note("scattered",q.id)
		elif age>=float(q.get("breeze",-1.0)):
			q.breeze = age+0.16
			var dir := at.direction_to(a)
			if dir.is_zero_approx():
				dir = flat_aim()
			q.wind = dir*2.2
			var move := dir*float(cfg.wind_m)*factor()
			if not q.get("sleeve",false) and sees(q.a,q.a+move) and sees(q.b,q.b+move):
				q.a += move
				q.b += move
			note("held_wind",q.id)


func _crossing_points(a: Vector3,b: Vector3,q: Dictionary) -> PackedVector3Array:
	if q.a==q.b:
		return PackedVector3Array([a if a==b else Geometry3D.get_closest_point_to_segment(q.a,a,b),q.a])
	if a==b:
		return PackedVector3Array([a,closest(q,a)])
	return Geometry3D.get_closest_points_between_segments(a,b,q.a,q.b)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Dictionary in pockets+remnants:
		var ends := _crossing_points(a,b,q)
		if ends[0].distance_to(ends[1])<=width+float(q.r) and sees(ends[0],ends[1]):
			q.pale = age+0.54
			note("lit",q.id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="air":
		gust(at,r)
	elif school=="light":
		lit_segment(at,at+UP*0.25,r,null)
	else:
		super(school,at,r,energy,from)


func obscures(a: Vector3,b: Vector3) -> bool:
	if retired:
		return false
	for q: Dictionary in pockets+remnants:
		if age<float(q.pale) or age>=float(q.end):
			continue
		var ends := _crossing_points(a,b,q)
		if ends[0].distance_to(ends[1])<=float(q.r) and sees(ends[0],ends[1]):
			return true
	return false


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	return is_instance_valid(viewer) and is_instance_valid(owner) and viewer!=owner and obscures(viewer.tip(),owner.tip())


func picture(out: Array,t: float) -> void:
	# While the ray feeds this bank, show the hour marks around the
	# envelope and keep its bright thread visible between the wisps.
	if not ray.is_empty():
		var a: Vector3 = ray.from
		var b: Vector3 = ray.to
		var cuts := clampi(ceili(a.distance_to(b) / 0.11), 1, 152)
		for i: int in cuts:
			var u := (i + 0.5) / cuts
			var tick: bool = posmod(i - int(t * 5.0), 12) == 0
			out.append(VoxelShape.cube(a.lerp(b, u), 0.159 if tick else 0.123, Art.PEARL if tick else Art.HONEY, 1.16))
	for q: Dictionary in pockets+remnants:
		var puff := clampf((age-float(q.born))*9.5,0.28,1.0)
		var r := float(q.r)*puff
		var n := clampi(ceili(q.a.distance_to(q.b)*1.6),1,14)
		for j: int in n:
			var mid: Vector3 = q.a.lerp(q.b,(j+0.5)/float(n))
			var fog := age>=float(q.pale)
			if not ray.is_empty() and not q.loose:
				var side := flat_aim().cross(UP).normalized()
				for h: int in 12:
					var arc := TAU * h / 12.0 + 0.36 * j + 0.52 * t
					var radial := side * cos(arc) + UP * sin(arc)
					var w := 0.13 + 0.052 * cos(arc * 3.0 + j)
					if fog:
						out.append(VoxelShape.cube(mid + radial * r * 0.8, r * w, NIGHT[(j + h) % 4], 0.0))
					if h % 3 == 0:
						out.append(VoxelShape.cube(mid + radial * r * 0.93, 0.073, Art.HONEY, 0.48))
				continue
			for i in 23:
				var d := Vector3.RIGHT.rotated(UP,i*2.39996)
				var h := 1.0-2.0*(i+0.5)/23.0
				var pos := mid+r*(UP*h+d*sqrt(1.0-h*h)*0.77)
				if fog:
					out.append(VoxelShape.cube(pos,r*(0.43+0.12*sin(i*2.3)),NIGHT[i%3],0.0))
				if not q.loose and i%3==0:
					var tip := pos+d*0.11+UP*(0.081*sin(i+t))
					out.append(VoxelShape.cube(tip,0.106,Art.HONEY,0.61))
			if fog:
				out.append(VoxelShape.cube(mid,r*1.12,NIGHT[0],0.0))
