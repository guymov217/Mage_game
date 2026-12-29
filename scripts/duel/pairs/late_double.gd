extends "res://scripts/duel/pairs/tide_clock.gd"
## A loop of the recorded path immediately before contact. The actor
## is neither moved nor rewound. Time slows the real occupied bubble.
const Tape := preload("res://scripts/duel/pairs/grave_tape.gd")
const Portrait := preload("res://scripts/duel/pairs/cast_echo.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const HONEY := Color("ffc467")
const MIST := Color("b2f3ed")
const PLUM := Color("8254ae")
var echoes := {}
var reply := {}


func radius() -> float:
	return float(cfg.bubble_m)


func factor() -> float:
	return float(cfg.factor)


func release_look() -> Dictionary:
	return {"chunks":[PLUM,HONEY],"sparks":[MIST,HONEY],"light":HONEY,"n":13}


func _history(f: Fighter) -> Array:
	var path := []
	var record: Tape = home.get_meta(Tape.KEY,null) if home.has_meta(Tape.KEY) else null
	if record==null:
		return path
	var span := Tuning.f("combo.time.replay_s")
	var n := maxi(2,ceili(span/record.step_s))
	for i in range(n,-1,-1):
		var at := record.behind(f.get_instance_id(),span*i/n)
		if not at.is_finite():
			path.clear()
			continue
		if not path.is_empty() and at.distance_to(path.back())>float(cfg.warp_m):
			path.clear()
		path.append(at)
	return path


func _record(f: Fighter) -> void:
	if not is_instance_valid(f) or echoes.size()>=int(cfg.image_n) or echoes.has(f.get_instance_id()):
		return
	var path := _history(f)
	if path.size()<2:
		return
	var seconds := float(cfg.show_s)*Tuning.f("combo.payload_share")
	var image := Portrait.new()
	if not Portrait.offer(self,f,path[0],seconds,image):
		image.free()
		return
	var q: Dictionary = echoes[f.get_instance_id()]
	q["path"] = path
	q["repeat"] = Tuning.f("combo.time.replay_s")
	note("samples",path.size())


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Portrait.draw_aim(self,f,origin)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not _allowed(f) or not _live(p) or p.fighter!=f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f,way,at,"time"):
		return
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*k*float(cfg.hit_k))
	var h := blow(f,p,at,way,j,"time")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.gouge_m)*clampf(sqrt(spec.power*k),0.63,1.0))
	_touched[f.get_instance_id()] = true
	var centre := at if f is Creature else f.torso.global_position
	_pocket(centre,centre)
	_sync(0.0)
	var axis := way.slide(UP).normalized()
	var speed := float(cfg.push_mps)*clampf(sqrt(spec.power*k),0.68,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,flat_aim() if axis.is_zero_approx() else axis,speed,Art.pay(false),"time")
	prints.append({"at":h.point,"dir":way,"t":age})
	if spec.form not in ["nova","imbue"]:
		_record(f)
	note("pressure",f.get_instance_id())
	note("hit",p.part_name)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("bubble_pop",h.point)


func stations(_at: Vector3) -> void:
	_record(source)


func clothe() -> void:
	_record(source)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if not retired and coat>0.0 and _live(p) and h.momentum()>0.0:
		if h.school!="chaos":
			reply = coat_hit(h,p.global_position)
		coat = 0.0
		note("shed")


static func sample(path: Array,u: float) -> Vector3:
	if path.size()<2:
		return Vector3.INF
	var phase := fposmod(u,1.0)*(path.size()-1)
	var i := mini(floori(phase),path.size()-2)
	return (path[i] as Vector3).lerp(path[i+1],phase-i)


func advance(_dt: float) -> void:
	if not reply.is_empty():
		for f: Fighter in others():
			if not _allowed(f) or not coat_from(f,reply):
				continue
			var p := brushes(f,reply.at,float(cfg.coat_m))
			if _live(p) and sees(reply.at,p.global_position):
				_touch(f,p,p.global_position,p.global_position-reply.at,0.87)
				break
		reply.clear()
	for q: Dictionary in echoes.values():
		if not Portrait.live(self,q):
			Portrait.strip(self,q)
			continue
		var to := sample(q.path,(age-float(q.born))/float(q.repeat))
		q.at = to
		q.image.global_position = to
		q.image.track(float(q.end)-age)
		for row: Dictionary in q.image.get("_pieces").values():
			if is_instance_valid(row.image):
				row.image.transparency = 0.5


func active() -> bool:
	return not echoes.is_empty() or not reply.is_empty()


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	Portrait.shine(self,a,b,r,skin)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if school in ["light","chaos"]:
		for q: Dictionary in echoes.values():
			if q.at.distance_to(at)<=r+0.74 and sees(at,q.at):
				Portrait.strip(self,q)


func clear_objects() -> void:
	reply.clear()
	for q: Dictionary in echoes.values():
		Portrait.strip(self,q)


func picture(out: Array,t: float) -> void:
	if held>=0.0 and not ray.is_empty():
		var stem_a: Vector3 = ray.from
		var stem_b: Vector3 = ray.to
		for link: int in 9:
			Ink.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,Color("b1e1ff"),1.13)
	# Only the clock shows a trail. The copied wand never casts.
	for clock: Dictionary in pockets:
		var d := flat_aim().cross(UP)
		var centre: Vector3 = clock.a.lerp(clock.b,0.5)
		for i in 8:
			var axis := d.rotated(flat_aim(),i*PI*0.25)
			var p := centre+axis*float(clock.r)*0.79
			Ink.line(out,p,p+axis*0.13,0.063,HONEY if i%2 else MIST,0.82)
		for j in 3:
			var hand := d.rotated(flat_aim(),t*2.4-j*0.24)
			out.append(VoxelShape.cube(centre+hand*float(clock.r)*0.82,0.084,HONEY,1.15))
