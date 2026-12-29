extends "res://scripts/duel/pairs/well_cast.gd"
## A single paid piece, landing, gravity zone and cargo list. The other
## three bodies travel as pictures. Only real rubble betrays the pull.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Twin := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const NIGHT := Color("261943")
const VIOLET := Color("9c6df5")
const MILK := Color("e2d8ff")
var quiet := false
var exposed := false
var mirrors := []
var wake := {}


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[NIGHT,VIOLET,MILK],"sparks":[MILK,VIOLET],"light":VIOLET,"n":11}


func meets() -> bool:
	return false


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),j),school,kind,heat)
	if h!=null:
		h.set_meta(&"bone_safe",true)
	return h


func bolt() -> void:
	var p := throw_body("illusion",budget,_arrive,_flight,ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.can_sever = false
	p.kind = "blunt"
	p.g = 0.0
	p.g_after = 0.0
	note("images",3)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	if not exposed and (p.ward_hit or hit.get("ward",false)):
		wake = {"at":hit.at,"dir":hit.dir,"born":age,"end":age+0.17}
		note("passed")
	if p.caster!=source or p.ward_hit or hit.get("ward",false):
		p.state = SolidPieces.GONE
		if p.ward_hit or hit.get("ward",false):
			note("ward")
		return
	super(p,hit)


func _offset(i: int) -> Vector3:
	var side := flat_aim().cross(UP)
	if spec.form=="wall":
		return side*[1.0,-1.0,2.0][i]*float(cfg.curtain_m)
	return flat_aim().rotated(UP,TAU*(i+0.11)/3.0)*float(cfg.copy_m)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if _count>0:
		return
	super(at,r,k,wait,single)


func burst() -> void:
	var foot := feet_point()
	var a := ground(foot+flat_aim()*float(cfg.ring_m))
	if a.is_finite() and sees(foot+UP*0.39,a+UP*0.39):
		_point(a,float(cfg.burst_m),0.83,0.084)


func nova() -> void:
	_point(feet_point(),float(cfg.nova_m),0.77,0.13)


func wall() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.49):
		_point(a,float(cfg.wall_m),0.79,float(cfg.arm_s))


func imbue() -> void:
	super()
	for i in 3:
		var face := Twin.new()
		add_child(face)
		face.place(source,source.torso.global_position+_offset(i),coat)
		mirrors.append(face)
	note("mirrors",mirrors.size())


func opened(q: Dictionary) -> void:
	q.radius = maxf(float(q.r),float(cfg.well_m)*clampf(sqrt(spec.power*float(q.k)),0.73,1.0))
	q["merge"] = age+Tuning.f("combo.illusion_gravity.merge_s")
	note("well",q.at)


func guide(s: Dictionary,dt: float) -> bool:
	var f: Fighter = s.f
	var delta: Vector3 = (s.well.at-f.torso.global_position).slide(UP)
	if delta.length()<=0.097:
		return false
	var power := clampf(sqrt(spec.power*float(s.well.k)),0.58,1.0)
	var desired := (delta*4.11).limit_length(minf(float(cfg.pull_mps)*power,Tuning.f("combo.max_push")))
	if not carry(f,desired,float(cfg.accel)*power,dt):
		return false
	if not told.has("pull"):
		note("pull",desired)
	return true


func _clear_mirrors() -> void:
	for face: Node3D in mirrors:
		if is_instance_valid(face):
			face.hide()
			face.queue_free()
	mirrors.clear()


func after(dt: float) -> void:
	super(dt)
	if not wake.is_empty() and age>=float(wake.end):
		wake.clear()
	if coat<=0.0 or Reveal.marked(source):
		_clear_mirrors()
	for i: int in mirrors.size():
		var face = mirrors[i]
		if not is_instance_valid(face):
			continue
		var a := source.torso.global_position
		var off := _offset(i)*clampf(coat,0.0,1.0)+UP*clampf(coat,0.0,0.74)
		face.global_position = a+off
		face.visible = sees(a,a+off) and ground(a+off).is_finite()
		face.track(coat)
	for q: Dictionary in fields:
		if not exposed and age>=float(q.merge) and not told.has("merged"):
			note("merged",q.at)


func _copies(q: Dictionary) -> Array:
	if exposed:
		return []
	var u := 0.0
	if q.has("merge"):
		u = clampf((age-float(q.t))/maxf(0.01,float(q.merge)-float(q.t)),0.0,1.0)
	if u>=1.0:
		return []
	var out := []
	for i in 3:
		var off := _offset(i).rotated(UP,(0.0 if quiet else 2.64*u))*(1.0-u)
		out.append(q.at+off)
	return out


func _images(p: Vector3) -> Array:
	var out := []
	if not exposed:
		var side := flat_aim().cross(UP)
		var k := minf(0.89,ev.tip.distance_to(p)*0.21)
		for i in 3:
			out.append(p+side.rotated(flat_aim(),TAU*(i+0.24)/3.0)*k)
	return out


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired or exposed:
		return
	var pts := []
	for q: Dictionary in marks+fields+([trap] if not trap.is_empty() else []):
		for p: Vector3 in [q.at]+_copies(q):
			# A lit arm of the spiral exposes the bluff even when the
			# beam does not cross its hub. Preserve sight to the hub.
			var hub := p+UP*0.19
			var ray := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(hub,a,b)
			var span := float(q.get("radius",q.r))
			if absf(ray.y-hub.y)<=width+0.31 and (ray-hub).slide(UP).length()<=width+span and sees(ray,hub):
				pts.append(ray)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			pts.append(p.pos)
			pts.append_array(_images(p.pos))
	for face: Node3D in mirrors:
		if is_instance_valid(face):
			pts.append(face.global_position)
	for p: Vector3 in pts:
		var near_ := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_to(near_)<width+0.41 and sees(p,near_):
			exposed = true
			wake.clear()
			_clear_mirrors()
			note("revealed",p)
			break


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)
	else:
		super(school,at,r,energy,from)


func busy() -> bool:
	return super() or not wake.is_empty()


func retire() -> void:
	_clear_mirrors()
	wake.clear()
	super()


func _orb(out: Array,p: Vector3,t: float) -> void:
	out.append(VoxelShape.cube(p,0.24,NIGHT,0.38))
	for i in 6:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*i/6.0+(0.0 if quiet else t*4.78))
		Ink.line(out,p+side*0.16,p+Vector3.FORWARD*0.22,0.078,VIOLET if i%2 else MILK,0.89)


func _flight(t: float,_speed: float) -> Array:
	var out := []
	_orb(out,Vector3.ZERO,t)
	return out


func _spiral(out: Array,p: Vector3,r: float,live: bool) -> void:
	var t := 0.0 if quiet else age
	var a := p+UP*0.091
	out.append(VoxelShape.cube(a,0.34,NIGHT,0.27))
	for arm in 3:
		var last := a
		for j in 7:
			var u := float(j+1)/7.0
			var d := flat_aim().rotated(UP,arm*TAU/3.0+2.93*u-t*2.44)
			var pt := a+d*u*r+UP*(1.0-u)*0.23
			Ink.line(out,last,pt,0.094 if j<4 else 0.064,VIOLET if j%2 else MILK,0.93)
			last = pt
		if spec.form in ["raise","wall"]:
			Ink.line(out,last,last+UP*(2.27 if spec.form=="raise" else 1.41),0.083,VIOLET,1.04)
	if not live:
		_orb(out,a+UP*0.42,age)
	if spec.form=="beam" and not jet.is_empty():
		var curve: Vector3 = jet.from.lerp(a,0.58)+UP*0.51
		Ink.line(out,jet.from,curve,0.068,VIOLET,1.07)
		Ink.line(out,curve,a,0.058,MILK,1.02)


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var stem_a: Vector3 = jet.from
		var stem_b: Vector3 = jet.to
		for link: int in 9:
			Ink.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,Color("c7abff"),1.13)
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			for at: Vector3 in _images(p.pos):
				_orb(out,at,age)
	if not wake.is_empty():
		var at: Vector3 = wake.at+wake.dir*float(cfg.speed_mps)*(age-float(wake.born))
		for copy: Vector3 in _images(at):
			_orb(out,copy,age)
	for q: Dictionary in marks+fields+([trap] if not trap.is_empty() else []):
		var r := float(q.get("radius",q.r))
		_spiral(out,q.at,r,q.has("merge"))
		for pt: Vector3 in _copies(q):
			_spiral(out,pt,r,q.has("merge"))


func glows() -> Array:
	return []
