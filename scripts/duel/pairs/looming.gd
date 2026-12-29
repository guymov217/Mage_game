extends "res://scripts/duel/pairs/cast_lens.gd"
## Size before Illusion. Only the first touch is physical. A single
## counterfeit silhouette follows each real body in the path.
const Shadow := preload("res://scripts/duel/pairs/loom_copy.gd")
const Iris := preload("res://scripts/duel/pairs/parade_glass.gd")
const Linework := preload("res://scripts/duel/pairs/wing_etch.gd")
var giants := {}
var shown := {}


func burst() -> void:
	_point(feet_point(),float(cfg.burst_m),0.86,0.09)


func imbue() -> void:
	super()
	_collect(source,true)


func rider(f: Fighter, _p: VoxelPart, _face: Vector3, _way: Vector3, _k: float) -> void:
	_collect(f,false)


func _collect(f: Fighter, self_: bool) -> void:
	var id := f.get_instance_id()
	if shown.has(id) or giants.size()>=int(cfg.image_n) or not is_instance_valid(f.torso):
		return
	var at := ground(f.torso.global_position)
	if not at.is_finite():
		return
	var seconds := minf(float(cfg.giant_s)*Tuning.f("combo.payload_share"),coat if self_ else 6.0)
	var image := Shadow.new()
	image.opacity=float(cfg.opacity)
	add_child(image)
	var q := {"f":f,"copy":image,"base":at,"end":age+seconds,"start":age,"owned":self_,"k":1.0}
	giants[id]=q
	shown[id]=true
	image.place(f,f.torso.global_position,seconds)
	_track(q)
	note("giant",id)


func _track(q: Dictionary) -> void:
	var f: Fighter=q.f
	var image: Node3D=q.copy
	if spec.form!="raise":
		var foot := ground(f.torso.global_position)
		if foot.is_finite():
			q.base=foot
	var u := 1.0 if quiet else smoothstep(0.0,0.25 if spec.form=="rune" else 0.16,age-float(q.start))
	var k := lerpf(1.0,Tuning.f("size.min_scale" if reverse else "size.max_scale"),u)
	q.k=k
	var lift := clampf(f.torso.global_position.y-float(q.base.y),0.26,1.52)
	image.global_position=q.base+UP*lift*k
	image.scale=Vector3.ONE*k
	image.track(float(q.end)-age)


func _clear_one(id: int) -> void:
	var image: Node3D=giants[id].copy
	giants.erase(id)
	if is_instance_valid(image):
		image.hide()
		image.queue_free()


func upkeep(_dt: float) -> void:
	for id: int in giants.keys():
		var q: Dictionary=giants[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or (q.owned and coat<=0.0) \
				or (not q.owned and (q.f.untouchable or not BodyStep.hostile(self,q.f))):
			_clear_one(id)
		else:
			_track(q)


func stop_all() -> void:
	for id: int in giants.keys():
		_clear_one(id)


func extra() -> bool:
	return not giants.is_empty()


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired:
		return
	for id: int in giants.keys():
		var q: Dictionary=giants[id]
		var at: Vector3=q.copy.global_position
		var end: Vector3=at+(at-q.base)
		var near := Geometry3D.get_closest_points_between_segments(a,b,q.base,end)
		if near[0].distance_to(near[1])<=width+0.43*float(q.k) and sees(near[0],near[1]):
			_clear_one(id)
			note("revealed",id)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light":
		lit_segment(at-UP*0.09,at+UP*0.09,r,null)


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in giants.values():
		if q.k<1.31 or minf(a.y,b.y)<float(q.base.y)+0.31 or a.distance_to(q.copy.global_position)<1.15:
			continue
		var near := Geometry3D.get_closest_point_to_segment(q.copy.global_position,a,b)
		if near.distance_to(q.copy.global_position)<0.49*float(q.k):
			return true
	return false


func release_look() -> Dictionary:
	return {"chunks":Iris.LILAC,"sparks":[Iris.LILAC[1],Iris.LILAC[3]],"light":Iris.LILAC[1],"n":12}


func _picture(t: float, _speed: float, lens: Dictionary) -> Array:
	var out := []
	Iris.lens(out,Vector3.ZERO,Vector3.RIGHT,UP,lens.k*0.52,0.0 if quiet else t)
	return out


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	var forward := flat_aim()
	var side := forward.cross(UP)
	for q: Dictionary in giants.values():
		var k := float(q.k)
		var at: Vector3=q.base+UP*0.04
		var top: Vector3=q.copy.global_position*2.0-q.base
		# Fake hand and crown flattened on the actual ground. A corner
		# or a stair cuts off the shadow instead of bridging a gap.
		var axis := (forward*0.56-side*0.81).normalized()
		for i in 13:
			var point := at+axis*(0.12+i*0.145)*k
			var floor_at := ground(point+UP*0.15,0.45)
			if not floor_at.is_finite() or not sees(at+UP*0.11,point+UP*0.11):
				break
			var cross := 0.27 if i<8 else (0.34 if i==8 else 0.17-0.029*(i-9))
			for j in range(-2,3):
				out.append(VoxelShape.cube(floor_at+UP*0.017+axis.cross(UP)*(j*cross*0.48)*k,0.13*k,Iris.INK,0.0))
		# A broken, half-density trace spells out the false wand path.
		for i in range(-9,10):
			if i%3==0:
				continue
			var x := i/10.0
			var a := top-UP*0.27*k+side*x*k*0.6-forward*0.28*k
			a+=UP*sin(x*4.56+t*2.13)*0.22*k
			out.append(VoxelShape.cube(a,0.051*k,Iris.LILAC[3 if i%2 else 1],0.94))
	if not jet.is_empty():
		Linework.line(out,jet.from,jet.to,0.061,Iris.LILAC[3])
		for i in 5:
			var a: Vector3=jet.from.lerp(jet.to,(i+1)/5.0)
			Iris.lens(out,a,side,UP,0.66+0.18*i,t)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var y := 1.36 if spec.form=="wall" else (2.28 if spec.form=="raise" else 0.18)
		var at: Vector3=q.at+UP*y
		Iris.lens(out,at,side,UP,1.36,t)
		for j in 9:
			var angle := TAU*j/9.0
			var foot: Vector3=q.at+UP*0.06+forward.rotated(UP,angle)*float(q.r)
			out.append(VoxelShape.cube(foot,0.106,Iris.LILAC[3 if j%2 else 1],1.07))
		if y>1.0:
			Linework.line(out,q.at,at,0.056,Iris.LILAC[1])
