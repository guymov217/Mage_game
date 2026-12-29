extends "res://scripts/duel/pairs/plate_arc.gd"
## Arc routing is over before any root starts. Wood never creates
## additional conductors. Every runner checks its own ground segment.
const Bloom := preload("res://scripts/duel/pairs/petal_trick.gd")
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
var lines := []
var knots := []
var claimed := {}
var sown := false
var charred := false


func _catch(f: Fighter,a: Vector3,k: float) -> void:
	if not eligible(f) or f.in_air() or claimed.has(f.get_instance_id()) or not Bloom.soil(self,a):
		return
	if flat_gap(f,a)>float(cfg.catch_m) or not sees(a+UP*0.16,f.torso.global_position):
		return
	if not struck.has(f.get_instance_id()) and warded(f,(f.torso.global_position-a).normalized(),a,"nature"):
		return
	claimed[f.get_instance_id()] = true
	var grip := Bloom.bind(self,f,a,k)
	if is_instance_valid(grip):
		knots.append(grip)
		note("rooted",f.get_instance_id())


func after_burn(f: Fighter,_p: VoxelPart,linked: bool) -> void:
	if linked or charred or not eligible(f):
		return
	var a := ground(f.torso.global_position,2.78)
	if not Bloom.soil(self,a):
		return
	_catch(f,a,1.0)
	if sown or spec.form=="imbue":
		return
	sown = true
	var reach := Tuning.f("lightning.chain_range_m")
	var targets := Wire.conductors(self,a)
	targets.sort_custom(func(x,y):return a.distance_squared_to(x.at)<a.distance_squared_to(y.at))
	for item: Dictionary in targets:
		if item.has("f") and (not eligible(item.f) or item.f==f):
			continue
		var goal := ground(item.at+UP*0.29,3.31)
		if not Bloom.soil(self,goal) or goal.distance_to(a)>reach or goal.distance_to(a)<0.41:
			continue
		var close := false
		for line: Dictionary in lines:
			if goal.distance_to(line.to)<0.33:
				close = true
		if not close:
			lines.append({"to":goal,"road":[a],"move":0.0,"done":false,"end":age+float(cfg.live_s)})
		if lines.size()>=int(cfg.paths_n):
			break
	note("routes",lines.size())


func _advance(q: Dictionary,dt: float) -> void:
	if age>=float(q.end):
		lines.erase(q)
		return
	if q.done:
		return
	q.move += float(cfg.root_mps)*dt
	while float(q.move)>=float(cfg.step_m):
		q.move -= float(cfg.step_m)
		var a: Vector3 = q.road.back()
		var left: Vector3 = (q.to-a).slide(UP)
		if left.length()<0.03:
			q.done = true
			q.end = age+0.45
			note("arrived",a)
			for f: Fighter in others():
				_catch(f,a,Tuning.f("combo.chain_link_share"))
			return
		var next := ground(a+left.limit_length(float(cfg.step_m))+UP*0.23,0.49)
		if not Bloom.soil(self,next) or not sees(a+UP*0.12,next+UP*0.12):
			lines.erase(q)
			note("blocked_root",a)
			return
		q.road.append(next)


func tick_images(dt: float) -> void:
	knots = knots.filter(func(g):return is_instance_valid(g) and not g.done)
	for q: Dictionary in lines.duplicate():
		_advance(q,dt)


func _cut(a: Vector3,b: Vector3,r: float,fire: bool) -> void:
	for q: Dictionary in lines.duplicate():
		for foot: Vector3 in q.road:
			var pt := foot+UP*0.08
			var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
			if pt.distance_to(near)<r+0.176 and sees(near,pt):
				lines.erase(q)
				note("burnt" if fire else "cut",pt)
				break
	for g: Node in knots:
		if not is_instance_valid(g) or g.done:
			continue
		var pt: Vector3 = g.anchor+UP*0.17
		var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
		if near.distance_to(pt)<=r+0.25 and sees(near,pt):
			if fire:
				g.burn()
			else:
				g.release("cut")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_cut(a,b,r,false)


func flame(at: Vector3,r: float) -> void:
	_cut(at,at,r,true)
	for q: Dictionary in due:
		if near_line(q.a,q.b,at,r):
			charred = true
			note("dried",at)


func lingering() -> bool:
	return not lines.is_empty() or not knots.is_empty()


func end_images() -> void:
	for g: Node in knots:
		if is_instance_valid(g):
			g.release("time")
	knots.clear()
	lines.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in lines:
		for j in range(1,q.road.size()):
			var a: Vector3 = q.road[j-1]+UP*0.071
			var b: Vector3 = q.road[j]+UP*0.071
			Ink.line(out,a,b,0.094,Leaf.BARK[j%4],0.17)
			if j%3==1:
				var side := (b-a).cross(UP).normalized()*(0.11 if j%2 else -0.11)
				Ink.line(out,b,b+side+UP*0.11,0.064,Leaf.LEAVES[2],0.47)
		var tip: Vector3 = q.road.back()+UP*0.093
		if q.done:
			for i in 3:
				Bloom.burst(out,tip,flat_aim().rotated(UP,i*TAU/3.0),0.43,false)
		else:
			out.append(VoxelShape.cube(tip,0.156,GOLD,0.81))
	if not retired and spec.form=="wall":
		# Only the active electrodes have these low branching roots.
		var across := flat_aim().cross(UP)
		for post: Vector3 in posts:
			var collar := post+UP*0.61
			for sign_: float in [-1.0,1.0]:
				var fork := post+across*(sign_*0.23)+UP*0.31
				var tip := post+across*(sign_*0.47)+UP*0.064
				Ink.line(out,collar,fork,0.127,Leaf.BARK[1],0.59)
				Ink.line(out,fork,tip,0.102,GOLD,0.81)
				Ink.line(out,fork,fork+across*(sign_*0.18)+UP*0.21,0.081,Leaf.LEAVES[2],0.62)
				Ink.line(out,fork,post+across*(sign_*0.154)+UP*0.059,0.083,Leaf.BARK[2],0.49)
				out.append(VoxelShape.cube(tip,0.111,GOLD,1.06))
