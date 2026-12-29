extends "res://scripts/duel/pairs/root_gate.gd"
## A rooted blow is followed by a silent, perfectly still flower bed.
## Only a single flower conceals a physical coil. No periodic damage.
const Bloom := preload("res://scripts/duel/pairs/petal_trick.gd")
var garden := {}
var planted := false
var chain: Node


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":Bloom.Petals,"light":Bloom.Petals[0],"n":11}


func _ground_step(a: Vector3,b: Vector3) -> Vector3:
	var next := super(a,b)
	return next if Bloom.soil(self,next) else Vector3.INF


func nova() -> void:
	var a := feet_point()
	_plant(a,flat_aim())
	super()


func raise() -> void:
	var a := spot_ahead()
	if Bloom.soil(self,a) and sees(ev.tip,a+UP*0.19):
		posts.append(a)
		next_post = age+float(cfg.arm_s)
		cue("orb_seat",a)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		var a := feet_point()
		if Bloom.soil(self,a):
			_thrust(f,p,flat_aim(),k)
			_plant(a,flat_aim())
		return
	super(f,p,from,k)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var colors := {"kind":"plaster","colors":Bloom.Petals,"size":0.051,"fill":0.16,"top":0.52,"climb_s":0.16,"burn_s":0.14,"linger_s":0.46}
	pay_off(f,way,speed,colors,"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var a: Vector3 = q.road[-1]
	if not Bloom.soil(self,a):
		return
	var radius := float(cfg.burst_m) if q.full else float(cfg.tip_m)
	for f: Fighter in others():
		var p := _shin(f,a)
		if p==null or struck.has(f.get_instance_id()) or flat_gap(f,a)>radius or not sees(a+UP*0.17,p.global_position):
			continue
		var d: Vector3 = q.d
		if not warded(f,d,p.global_position,"nature"):
			_thrust(f,p,d,q.k)
	if spec.form!="nova":
		_plant(a,q.d)


func _plant(a: Vector3,d: Vector3) -> void:
	if planted or retired or not Bloom.soil(self,a):
		return
	planted = true
	var r := Tuning.f("combo.flower_carpet.radius_m")
	var petals := [a]
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	if spec.form=="wall":
		axis = axis.cross(UP)
	var linear := spec.form in ["wall","beam"]
	for i in range(1,26):
		var u := sqrt(i/25.0)
		var l := axis.rotated(UP,i*2.39996)*u*r
		if linear:
			l = axis*axis.dot(l)*1.22+(l-axis*axis.dot(l))*0.32
		var foot := _ground_step(a,a+l)
		if foot.is_finite():
			petals.append(foot)
	var index := 0 if spec.form=="rune" else rng.randi_range(0,petals.size()-1)
	garden = {"at":a,"r":r,"points":petals,"root":petals[index],"shown":false,"ready":age+float(cfg.coil_s),
		"end":age+Tuning.f("combo.nature_illusion.s")*Tuning.f("combo.payload_share")}
	note("bloom",a)


func advance(dt: float) -> void:
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	if garden.is_empty():
		return
	var a: Vector3 = garden.root
	if age>=float(garden.end) or not Bloom.soil(self,a):
		garden.clear()
		return
	if age<float(garden.ready):
		return
	for f: Fighter in others():
		if not valid(f) or f.in_air() or flat_gap(f,a)>float(cfg.coil_m):
			continue
		var p := _shin(f,a)
		if p==null or not sees(a+UP*0.14,p.global_position):
			continue
		chain = Bloom.bind(self,f,a)
		if not is_instance_valid(chain):
			note("resisted",a)
		garden.clear()
		return


func moving() -> bool:
	return not races.is_empty() or not garden.is_empty() or (is_instance_valid(chain) and not chain.done)


func release_all() -> void:
	super()
	garden.clear()
	if is_instance_valid(chain):
		chain.release("time")


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if garden.is_empty() or garden.shown:
		return
	for f: Vector3 in garden.points:
		var pt := f+UP*0.15
		var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
		if q.distance_to(pt)<=width+0.19 and sees(q,pt):
			garden.shown = true
			note("revealed",garden.root)
			return


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	if not garden.is_empty():
		var pt: Vector3 = garden.root+UP*0.08
		var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
		if q.distance_to(pt)<r+0.21 and sees(q,pt):
			garden.clear()
			note("cut",pt)
	if is_instance_valid(chain) and not chain.done:
		var coil: Vector3 = chain.anchor+UP*0.11
		var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(coil,a,b)
		if near.distance_to(coil)<=r+0.33 and sees(near,coil):
			chain.release("cut")


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if is_instance_valid(chain) and not chain.done and chain.anchor.distance_to(at)<r+0.41 and sees(at,chain.anchor+UP*0.11):
		chain.burn()
	if garden.is_empty():
		return
	for f: Vector3 in garden.points:
		if at.distance_to(f)<r+0.23 and sees(at,f+UP*0.14):
			garden.clear()
			note("burnt",f)
			return


func paint(out: Array) -> void:
	super(out)
	if retired or garden.is_empty():
		return
	for i: int in garden.points.size():
		Bloom.flower(out,garden.points[i],i,0.14+0.042*(i%5))
	if garden.shown:
		for i in 3:
			Bloom.burst(out,garden.root,flat_aim().rotated(UP,i*TAU/3.0),0.32,true)
