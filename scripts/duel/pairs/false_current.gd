extends "res://scripts/duel/pairs/spectral_current.gd"
## The live bolt travels once. Dead wires are VoxelShape strokes only.
## Their lifetime is independent of the charge on the original conductor.
var lattice := []


func remember(a: Vector3,b: Vector3) -> void:
	if exposed or not a.is_finite() or not b.is_finite() or a.distance_to(b)<0.052:
		return
	for q: Dictionary in lattice:
		if (q.a as Vector3).distance_to(a)<0.15 and (q.b as Vector3).distance_to(b)<0.15:
			q.until = age+Tuning.f("combo.lt_illusion.life_s")
			return
	if lattice.size()>=int(cfg.web_max):
		lattice.pop_front()
	lattice.append({"a":a,"b":b,"until":age+Tuning.f("combo.lt_illusion.life_s"),"key":lattice.size()+37})
	note("lattice",lattice.size())


func _web(a: Vector3,r: float) -> void:
	var last := a
	for point: Dictionary in Wire.conductors(self,a):
		var b: Vector3 = point.at
		if point.has("f") or b.distance_to(a)>r or not sees(last,b.lerp(last,0.05)):
			continue
		remember(last,b)
		last = b


func conduct_order(q: Dictionary) -> void:
	var origin: Vector3 = q.a
	var goal: Vector3 = q.b
	var directions := spec.form in ["bolt","burst","beam"]
	if directions:
		var targets := []
		for point: Dictionary in Wire.conductors(self,origin):
			if not point.has("f") or eligible(point.f):
				targets.append(point)
		var target := Wire.nearest(self,targets,origin,origin.distance_to(goal),origin.direction_to(goal))
		if not target.is_empty():
			q.b = target.at
			note("bent",q.b)
		var initial := route(q,{},target)
		if initial.is_empty() and spec.form=="burst" and not told.has("ward"):
			remember(origin,goal)
		fork(initial)
	else:
		fork(route(q))


func wall() -> void:
	super()
	for i in range(1,posts.size()):
		for h: float in [0.43,1.19]:
			remember(posts[i-1]+UP*h,posts[i]+UP*h)


func nova() -> void:
	super()
	_web(feet_point()+UP*0.67,float(cfg.nova_m))


func raise() -> void:
	super()
	if not posts.is_empty():
		_web(posts[0]+UP*1.31,float(cfg.raise_m))


func tick_images(_dt: float) -> void:
	lattice = lattice.filter(func(q):return age<float(q.until))


func reveal(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in lattice:
		var sides := Geometry3D.get_closest_points_between_segments(a,b,q.a,q.b) if not a.is_equal_approx(b) else PackedVector3Array()
		if near_line(q.a,q.b,a,r) or (sides.size()==2 and sides[0].distance_to(sides[1])<=r and sees(sides[0],sides[1])):
			lattice.clear()
			exposed = true
			note("revealed")
			return


func lingering() -> bool:
	return not lattice.is_empty()


func end_images() -> void:
	lattice.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in lattice:
		var tint := GOLD.lerp(VIOLET,0.12 if quiet else 0.18+0.11*sin(age*11.5+float(q.key)))
		flash(out,q.a,q.b,tint,0.94,q.key)
