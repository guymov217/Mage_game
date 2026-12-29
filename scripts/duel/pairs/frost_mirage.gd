extends "res://scripts/duel/pairs/cold_stage.gd"
## The lens has no target list. Each viewer's ray must intersect a real
## band of ice, and a body still has to be visible at the shifted point.
const Coat := preload("res://scripts/duel/pairs/refracted_coat.gd")
const KEY := &"ord_shadow_echo"
var enrolled := {}
var shift := 0.0


func start() -> void:
	shift = Tuning.f("combo.cold_mirage.offset_m")*clampf(spec.power,0.68,1.27)*Tuning.f("combo.payload_share")
	super()


func _channel(dt: float) -> void:
	super(dt)
	if jet.is_empty() or not patches.is_empty() or not blocked.is_empty():
		return
	var n := clampi(ceili((jet.from as Vector3).distance_to(jet.to)/1.09),1,9)
	for i: int in n:
		_sheet((jet.from as Vector3).lerp(jet.to,(i+0.7)/float(n)),0.79)


func wall() -> void:
	super()
	for post: Dictionary in posts:
		_sheet(post.at,0.69)


func raise() -> void:
	super()
	for post: Dictionary in posts:
		_sheet(post.at,1.75)


func nova() -> void:
	super()
	for at: Vector3 in ring(9,1.73):
		_sheet(at,0.86)


func imbue() -> void:
	super()
	patches.append({"at":feet_point(),"r":0.83,"end":age+coat,"clear":false})


func _crossing(q: Dictionary,a: Vector3,b: Vector3,width: float) -> bool:
	var lo := a.slide(UP)
	var hi := b.slide(UP)
	var foot: Vector3 = q.at
	var hit := Geometry3D.get_closest_point_to_segment(foot.slide(UP),lo,hi) if not lo.is_equal_approx(hi) else lo
	var u := lo.distance_to(hit)/maxf(0.001,lo.distance_to(hi))
	var sight := a.lerp(b,u)
	if absf(sight.y-foot.y)>float(cfg.high_m)+width or hit.distance_to(foot.slide(UP))>float(q.r)+width:
		return false
	if spec.form=="imbue" or width>0.0:
		return true
	return ice!=null and not ice.around(hit+UP*foot.y,0.33).is_empty()


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	if retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or Reveal.marked(f):
		return Vector3.INF
	var a := f.torso.global_position
	if origin.distance_to(a)<1.19 or not sees(origin,a):
		return Vector3.INF
	var side := (a-origin).slide(UP).normalized().cross(UP)
	if side.is_zero_approx():
		return Vector3.INF
	for i: int in patches.size():
		var q: Dictionary = patches[i]
		if q["clear"] or not _crossing(q,origin,a,0.0):
			continue
		var signum := -1.0 if spec.form=="nova" or (spec.form=="burst" and i%2==1) else 1.0
		var b := a+side*shift*signum+UP*float(cfg.lift_m)
		if sees(origin,b) and sees(a,b):
			return b
	return Vector3.INF


func _restore(id: int) -> void:
	if not enrolled.has(id):
		return
	var q: Dictionary = enrolled[id]
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY)==self:
		q.f.remove_meta(KEY)
	if is_instance_valid(q.coat):
		q.coat.restore()
		q.coat.hide()
		q.coat.queue_free()
	enrolled.erase(id)


func _update() -> void:
	var cam := get_viewport().get_camera_3d()
	var seen := {}
	if patches.any(func(p):return not p["clear"]):
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d() or Reveal.marked(f):
				continue
			if f.has_meta(KEY) and is_instance_valid(f.get_meta(KEY)) and f.get_meta(KEY)!=self:
				continue
			var id := f.get_instance_id()
			if not enrolled.has(id):
				enrolled[id] = {"f":f,"coat":null}
				f.set_meta(KEY,self)
			seen[id] = true
			var record: Dictionary = enrolled[id]
			if not is_instance_valid(cam) or DisplayServer.get_name()=="headless":
				continue
			var point := reflection(f,cam.global_position)
			if point.is_finite():
				if not is_instance_valid(record.coat):
					record.coat = Coat.new()
					add_child(record.coat)
					record.coat.place(f,point,float(cfg.patch_s))
				record.coat.global_position = point
				record.coat.show()
			elif is_instance_valid(record.coat):
				record.coat.restore()
				record.coat.hide()
	for id: int in enrolled.keys():
		if not seen.has(id):
			_restore(id)


func maintain(_dt: float) -> void:
	if spec.form=="imbue" and not patches.is_empty():
		if coat<=0.0:
			patches.clear()
		else:
			patches[0].at = feet_point()
	_update()


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	var any := false
	for q: Dictionary in patches:
		if not q["clear"] and _crossing(q,a,b,maxf(0.05,r)):
			q["clear"] = true
			any = true
	if any:
		note("straight")
		_update()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_update()


func retire() -> void:
	for id: int in enrolled.keys():
		_restore(id)
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in patches:
		if q["clear"]:
			continue
		# The held lane joins several sheets into one curtain. A
		# pair of moving edges leaves the shifted silhouette readable.
		var linked := not jet.is_empty() and patches.size()>1
		for j in (2 if linked else 6):
			var d := flat_aim().rotated(UP,(j*PI+t*0.81) if linked else j*2.4)
			for i in (3 if linked else 5):
				var k := fposmod((0.35 if linked else 0.21)*i+j*0.36+t*0.44,1.0)
				var at: Vector3 = q.at+d*float(q.r)*(0.51+0.21*sin(k*TAU))+UP*(0.16+k*1.92)
				out.append(VoxelShape.cube(at,0.054,LILAC if i%3 else PEARL,0.67))
