extends "res://scripts/duel/pairs/loom_wisp.gd"
## One wisp. The image belongs to the person actually touched, including
## their worn kit and posed wand. No phantom ever enters the damage queue.
const Twin := preload("res://scripts/duel/pairs/shadow_twin.gd")
const Floor := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const SILVER := Color("beb4ee")
var echoes := {}


func _seat(f: Fighter,requested: Vector3) -> Vector3:
	var current := f.torso.global_position
	var base := ground(current)
	if not base.is_finite():
		return Vector3.INF
	var foot := Floor._floor(self,Vector3(requested.x,base.y,requested.z))
	if not foot.is_finite():
		return Vector3.INF
	var pos := foot+UP*clampf(current.y-base.y,0.38,1.83)
	if not sees(current,pos) or not sees(foot+UP*0.14,pos):
		return Vector3.INF
	return pos


func _peel(f: Fighter,fixed := Vector3.INF) -> void:
	if retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or Reveal.marked(f):
		return
	if f.has_meta(Twin.KEY) and is_instance_valid(f.get_meta(Twin.KEY)):
		return
	var at := f.torso.global_position
	var axis := flat_aim().cross(UP)
	var spot := Vector3.INF
	if fixed.is_finite():
		spot = _seat(f,fixed)
	else:
		for i: int in [0,3,1,4,2,5]:
			var d := axis.rotated(UP,TAU*i/6.0)
			spot = _seat(f,at+d*float(cfg.mirror_m))
			if spot.is_finite():
				axis = d
				break
	if not spot.is_finite():
		return
	var span := float(cfg.copy_s)*Tuning.f("combo.payload_share")
	var twin := Twin.new()
	add_child(twin)
	var q := {"id":f.get_instance_id(),"f":f,"at":spot,"anchor":spot,"start":at,
		"d":axis,"born":age,"end":age+span,"still":fixed.is_finite(),"image":twin}
	echoes[q.id] = q
	f.set_meta(Twin.KEY,self)
	twin.place(f,spot,span)
	note("peeled",q.id)


func imbue() -> void:
	super()
	_peel(source)


func raise() -> void:
	super()
	if rise.is_finite():
		_peel(source,rise)


func _after_contact(f: Fighter,_at: Vector3,_k: float) -> void:
	if spec.form not in ["raise","imbue"]:
		_peel(f)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	var q: Dictionary = echoes.get(f.get_instance_id(),{})
	if retired or q.is_empty() or not is_instance_valid(q.image) or not q.image.visible or age>=float(q.end) or Reveal.marked(f):
		return Vector3.INF
	var at: Vector3 = q.at
	if not sees(origin,at):
		return Vector3.INF
	return at


func _follow(q: Dictionary) -> void:
	var f: Fighter = q.f
	var image: Node3D = q.image
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not is_instance_valid(image) or age>=float(q.end) or Reveal.marked(f):
		_pop(q)
		return
	if not q.still:
		var now := f.torso.global_position
		var drift := (now-(q.start as Vector3)).slide(UP)
		var mirror := (drift-(q.d as Vector3)*(2.0*drift.dot(q.d))).limit_length(float(cfg.walk_m))
		var next := _seat(f,q.anchor+mirror)
		if not next.is_finite() or not sees(q.at,next):
			_pop(q)
			return
		q.at = next
		image.global_position = next
	image.track(float(q.end)-age)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in echoes.values():
		_follow(q)


func _pop(q: Dictionary) -> void:
	echoes.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(Twin.KEY) and q.f.get_meta(Twin.KEY)==self:
		q.f.remove_meta(Twin.KEY)
	if is_instance_valid(q.image):
		q.image.restore()
		q.image.hide()
		q.image.queue_free()
	note("dispelled",q.id)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	for q: Dictionary in echoes.values():
		var at: Vector3 = q.at
		var spot := Geometry3D.get_closest_point_to_segment(at,a,b)
		if skin==q.f or (spot.distance_to(at)<width+0.73 and sees(spot,at)):
			_pop(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light":
		lit_segment(at,at+UP*0.87,r,null)


func busy() -> bool:
	return super() or not echoes.is_empty()


func retire() -> void:
	for q: Dictionary in echoes.values():
		_pop(q)
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func _false_stroke(out: Array,q: Dictionary) -> void:
	var f: Fighter = q.f
	if f is Creature:
		return
	for child: Node in court.get_children():
		if not child is CasterInput:
			continue
		var ci := child as CasterInput
		if not is_instance_valid(ci.wizard) or ci.wizard.f!=f or not ci.drawing or not is_instance_valid(ci.trace):
			continue
		var trace := ci.trace
		if not trace.visible or trace.pts.size()<2:
			return
		var stride := maxi(1,ceili(trace.pts.size()/48.0))
		for n in range(0,trace.pts.size(),stride):
			var local := trace.local_of(trace.pts[n])
			local.x *= -1.0
			var point: Vector3 = q.at+(trace.to_global(local)-f.torso.global_position)
			out.append(VoxelShape.cube(point,0.034,SILVER,0.27))
		return


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in echoes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		_false_stroke(out,q)
		var u := clampf((age-float(q.born))*2.62,0.0,1.0)
		if u<1.0:
			var a: Vector3 = q.f.torso.global_position-UP*0.82
			var b: Vector3 = q.at-UP*0.84
			for j in 16:
				var k := j/15.0
				var point := a.lerp(b,k)+UP*(0.086+u*0.39*sin(PI*k))
				out.append(VoxelShape.cube(point,0.126-0.047*u,Night.INK[j%2],0.0))
				out.append(VoxelShape.cube(point+UP*0.09,0.053,SILVER,0.12))
	for plume_: Dictionary in mounts:
		if plume_.kind in ["touch","coat"]:
			continue
		for n in 7:
			var d := flat_aim().rotated(UP,TAU*n/7.0)
			for j in 5:
				var tip: Vector3 = plume_.foot+d*float(plume_.r)*(0.26+j*0.111)+UP*(0.064+j*(0.29 if plume_.kind=="wall" else 0.086))
				out.append(VoxelShape.cube(tip,0.135-j*0.014,SILVER if j==4 else Night.INK[j%2],0.0))
