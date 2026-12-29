extends "res://scripts/duel/pairs/spectral_current.gd"
## Three silent arrivals never query Ward. The final contact samples
## live conductors and traces both sides of the bend independently.
const Coat := preload("res://scripts/duel/pairs/mirage_coat.gd")
var doubles := Coat.new()
var feints := []
var limped := {}


func burst() -> void:
	queue(ev.tip,ev.tip+ev.aim_dir*float(cfg.fan_m),0.9)


func queue(a: Vector3,b: Vector3,k: float,only := 0) -> void:
	var before := due.size()
	super(a,b,k,only)
	if due.size()==before:
		return
	var q: Dictionary = due.back()
	if spec.form in ["bolt","burst"]:
		var range_m := clampf(a.distance_to(ev.lock_point)+0.45,0.54,a.distance_to(b))
		q.b = a+a.direction_to(b)*range_m
	var gap := float(cfg.interval_s)
	q.at = age+gap*2.0+Tuning.f("combo.illusion_lightning.delay_s")
	if not exposed:
		for i in 3:
			feints.append({"a":a,"b":q.b,"born":age+i*gap,"end":age+(i+1)*gap,"index":i})
		note("feints",3)


func _find(a: Vector3,b: Vector3) -> Dictionary:
	var max_gap := Tuning.f("combo.illusion_lightning.detour_m")
	var choice := {}
	for q: Dictionary in Wire.conductors(self,a):
		var at: Vector3 = q.at
		if q.has("f") and (not eligible(q.f) or q.kind!="metal"):
			continue
		var close := Geometry3D.get_closest_point_to_segment(at,a,b)
		var gap := close.distance_to(at)
		if gap>max_gap or close.distance_to(a)<0.32 or close.distance_to(b)<0.25 or gap<0.18:
			continue
		if Wire.nearest(self,[q],a,a.distance_to(at)+0.11).is_empty():
			continue
		var skip: Array[RID] = []
		if is_instance_valid(q.get("prop")):
			skip.append(q.prop.get_rid())
		var query := PhysicsRayQueryParameters3D.create(at,b,MASK,skip)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		max_gap = gap
		choice = q
	return choice


func conduct_order(q: Dictionary) -> void:
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var chosen := _find(a,b) if spec.form!="imbue" else {}
	if chosen.is_empty():
		note("direct")
		super(q)
		return
	var turn := route({"a":a,"b":chosen.at,"k":float(q.k)*0.55},{},chosen)
	if turn.is_empty():
		return
	if is_instance_valid(turn.f) and turn.f!=chosen.get("f"):
		fork(turn)
		return
	var point: Vector3 = turn.at
	note("detour",point)
	var real := route({"a":point,"b":b,"k":q.k},turn)
	fork(real,point)


func after_burn(f: Fighter,p: VoxelPart,linked: bool) -> void:
	if linked or limped.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f:
		return
	limped[f.get_instance_id()] = true
	var span := float(cfg.limp_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		note("limp",f.get_instance_id())


func imbue() -> void:
	super()
	doubles.begin(self)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return doubles.view(self,f,origin)


func tick_images(_dt: float) -> void:
	feints = feints.filter(func(q):return age<float(q.end))
	doubles.track(self)


func reveal(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in feints:
		if near_line(q.a,q.b,a,r) or near_line(a,b,q.b,r):
			exposed = true
	for skin: Node3D in doubles.images:
		if skin.visible and near_line(a,b,skin.global_position,r+0.65):
			exposed = true
	for point: Vector3 in posts:
		if near_line(a,b,point+UP*0.74,r+0.52):
			exposed = true
	if not trap.is_empty() and near_line(a,b,trap.at+UP*0.12,r+0.53):
		exposed = true
	if exposed:
		end_images()
		note("revealed")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="earth":
		for q: Dictionary in due.duplicate():
			if spec.form=="imbue":
				continue
			var turn := _find(q.a,q.b)
			if not turn.is_empty() and (near_line(q.a,turn.at,at,r) or near_line(turn.at,q.b,at,r)):
				due.erase(q)
				note("grounded",at)
	super(school,at,r,energy,from)


func end_images() -> void:
	doubles.stop(self)
	feints.clear()


func _exit_tree() -> void:
	doubles.stop(self)
	super()


func paint(out: Array) -> void:
	super(out)
	if exposed or retired:
		return
	var side := flat_aim().cross(UP)
	for q: Dictionary in feints:
		if age<float(q.born):
			continue
		var offset := side*0.105*(int(q.index)-1)+UP*0.07
		flash(out,q.a+offset,q.b+offset,VIOLET.lerp(SKY,0.55),1.16,11+q.index)
	for skin: Node3D in doubles.images:
		if skin.visible:
			var a := skin.global_position
			flash(out,a+UP*0.61,a+side*0.48,VIOLET,1.08,19)
			flash(out,a-side*0.38,a+UP*0.55,SKY,0.94,5)
	for j in 3:
		var d := flat_aim().rotated(UP,TAU*j/3.0+0.63)
		if not trap.is_empty():
			var a: Vector3 = trap.at+d*0.97+UP*0.083
			flash(out,a,a+d.cross(UP)*0.46,VIOLET,1.15,8+j)
		for foot: Vector3 in posts:
			flash(out,foot+d*0.71+UP*0.068,foot+d*0.81+UP*1.41,SKY,0.91,13+j)
