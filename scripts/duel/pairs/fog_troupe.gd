extends "res://scripts/duel/pairs/lens_parade.gd"
## Four apparent launches. Only the swept seed and its own landing
## carry force. Three life-size images pace the resulting smoke bank.
const Twin := preload("res://scripts/duel/pairs/silent_twin.gd")
const Haze := preload("res://scripts/duel/pairs/veil.gd")
const DARK := [Color("191429"),Color("392650"),Color("5a436f"),Color("bc9fff")]
var fog := {}
var eyes := {}
var ignited := false


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func palette() -> Array:
	return DARK


func _wisp(out: Array,a: Vector3,x: Vector3,y: Vector3,t: float) -> void:
	var d := x.cross(y)
	for i in 12:
		var u := i/11.0
		var twist := x*cos(t+6.2*u)+y*sin(t+6.2*u)
		var at := a+d*0.61*u+twist*u*0.091
		out.append(VoxelShape.cube(at,0.162-u*0.103,DARK[0],0.0))
		if i%2==0:
			out.append(VoxelShape.cube(at+twist*0.11,0.071,DARK[3],0.18))


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	_wisp(out,Vector3.ZERO,Vector3.RIGHT,UP,0.0 if quiet else t*5.8)
	return out


func imbue() -> void:
	set_coat(_shed)
	_seed(source.torso.global_position)
	cue("orb_seat",ev.tip)


func _seed(at: Vector3) -> void:
	if retired or exposed or ignited or not at.is_finite() or not is_instance_valid(source.torso):
		return
	ignited = true
	var foot := ground(at)
	if not foot.is_finite():
		return
	var mid := foot+UP*clampf(at.y-foot.y,0.84,1.16)
	var span := minf(float(cfg.show_s),coat) if spec.form=="imbue" else float(cfg.show_s)
	fog = {"at":mid,"r":float(cfg.smoke_m),"axis":flat_aim(),"born":age,"end":age+span}
	for i in 3:
		var image := Twin.new()
		add_child(image)
		var point := _pivot(i)
		image.place(source,point if point.is_finite() else mid,span)
		if not point.is_finite():
			image.hide()
		projections.append(image)
	note("copies",projections.size())
	note("bank",mid)
	cue("mud_out",mid)


func _pivot(i: int) -> Vector3:
	var theta := i*TAU/3.0+(age-float(fog.born))*(0.47 if quiet else 1.18)
	var axis: Vector3 = fog.axis.rotated(UP,theta)
	var centre: Vector3 = fog.at
	var step := 0.0 if quiet else sin(10.0*age+i*1.1)*0.021
	var pivot := centre+axis*(float(fog.r)*0.61)
	var foot := ground(pivot)
	if not foot.is_finite() or absf(foot.y-centre.y)>1.73 or not sees(centre,foot+UP*0.94):
		return Vector3.INF
	var root := ground(source.torso.global_position)
	var h := source.torso.global_position.y-root.y if root.is_finite() else 1.08
	return foot+UP*(clampf(h,0.54,1.66)+step)


func on_surface(hit: Dictionary,_k: float) -> void:
	_seed(hit.at+hit.normal*0.24)


func _lane(dt: float) -> void:
	super(dt)
	if not ignited and not jet.is_empty() and not jet.hit.is_empty() and not is_instance_valid(jet.hit.get("fighter")) and not jet.hit.get("ward",false):
		_seed(jet.to-jet.dir*0.11)


func setup_site(q: Dictionary) -> void:
	super(q)
	if spec.form!="imbue" and not ignited and int(q.get("single",0))==0:
		if spec.form=="wall" and fields.size()<=int(cfg.wall_n)/2:
			return
		_seed(q.at+UP*0.92)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	if not super(f,p,at,way,frac,frozen):
		return false
	_seed(at)
	if not fog.is_empty() and f.torso.global_position.distance_to(fog.at)<=float(fog.r):
		_blur(f)
	return true


func measure(_f: Fighter,_p: VoxelPart) -> float:
	# This is the illusion body only. No Size or equipment changes.
	return 1.0


func _blur(f: Fighter) -> void:
	if home.blinded(f):
		return
	var span := control(f,minf(float(cfg.blind_s)*Tuning.f("combo.payload_share"),float(fog.end)-age))
	if span<=0.0:
		return
	home.blind(f,span)
	var q := {"f":f,"blind":f.get_meta(&"pair_blind")}
	if f is Creature:
		(f as Creature).stagger = maxf((f as Creature).stagger,minf(0.13,span))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var mask := Haze.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		mask.layers = MagisterCam.caster_layer(f.slot)
		(mask.material_override as ShaderMaterial).set_shader_parameter("rime",DARK[1])
		q.mask = mask
	eyes[f.get_instance_id()] = q
	note("dim",f.get_instance_id())


func _expose() -> void:
	for q: Dictionary in eyes.values():
		if is_instance_valid(q.f) and q.f.get_meta(&"pair_blind",-1.0)==q.blind:
			q.f.remove_meta(&"pair_blind")
		if is_instance_valid(q.get("mask")):
			q.mask.hide()
			q.mask.queue_free()
	eyes.clear()
	fog.clear()
	super()


func _lights(at: Vector3,r: float) -> void:
	if not fog.is_empty() and at.distance_to(fog.at)<r+float(fog.r) and sees(at,fog.at):
		_expose()
		return
	super(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if not fog.is_empty():
		_lights(Geometry3D.get_closest_point_to_segment(fog.at,a,b),width)
	super(a,b,width,skin)


func gust(at: Vector3,r: float) -> void:
	if not fog.is_empty() and at.distance_to(fog.at)<=r+float(fog.r) and sees(at,fog.at):
		_expose()
		note("scattered")


func obscures(a: Vector3,b: Vector3) -> bool:
	if retired or fog.is_empty():
		return false
	var nearest := Geometry3D.get_closest_point_to_segment(fog.at,a,b)
	return nearest.distance_to(fog.at)<float(fog.r) and sees(nearest,fog.at)


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	return is_instance_valid(viewer) and is_instance_valid(owner) and viewer!=owner and obscures(viewer.tip(),owner.tip())


func upkeep(_dt: float) -> void:
	if not drift.is_empty() and age-float(drift.born)>float(cfg.tail_s):
		drift.clear()
	if fog.is_empty():
		return
	if age>=float(fog.end) or (spec.form=="imbue" and coat<=0.0):
		_expose()
		return
	if spec.form=="imbue":
		fog.at = source.torso.global_position
	for i: int in projections.size():
		var image: Node3D = projections[i]
		if not is_instance_valid(image):
			continue
		var point := _pivot(i)
		image.visible = point.is_finite()
		if image.visible:
			image.global_position = point
			image.track(float(fog.end)-age)


func extra() -> bool:
	return super() or not fog.is_empty()


func stop_all() -> void:
	_expose()


func paint(out: Array) -> void:
	var d := flat_aim()
	var x := d.cross(UP)
	var t := 0.0 if quiet else age*4.1
	var pos := Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			pos = p.pos
	if not drift.is_empty():
		pos = drift.at+ev.aim_dir*float(cfg.speed_mps)*(age-float(drift.born))
	if pos.is_finite() and not exposed:
		for i in 3:
			_wisp(out,pos+x*(i-1)*0.66+UP*(0.54 if i==1 else -0.24),x,UP,t)
	var active: Array = [0] if exposed else [0,-1,1,2]
	if not jet.is_empty():
		for i: int in active:
			var tip: Vector3 = jet.to+x*i*0.46
			for j in 28:
				var a: Vector3 = jet.from.lerp(tip,j/27.0)
				out.append(VoxelShape.cube(a,0.141,DARK[0 if j%4 else 3],0.08))
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		for n: int in active:
			var a: Vector3 = q.at+UP*0.05+x*n*0.43+d*n*0.68
			var height := 2.29 if spec.form=="raise" else (1.62 if spec.form=="wall" else 0.16)
			for j in 10:
				var b := a+UP*height*(j/9.0)+x*0.17*sin(t+j)
				out.append(VoxelShape.cube(b,0.161,DARK[0 if j%3 else 3],0.0))
	if fog.is_empty():
		return
	for i in 19:
		var axis := d.rotated(UP,i*TAU/19.0+t*0.062)
		for j in 5:
			var slope := float(j)/4.0
			var bank: Vector3 = fog.at+axis*float(fog.r)*(0.56+0.22*sin(i+j*0.83))+UP*(slope*1.88-0.85)
			out.append(VoxelShape.cube(bank,0.39-0.11*slope,DARK[(i+j)%3],0.0))
		if i%2==0:
			_wisp(out,fog.at+axis*float(fog.r)*0.84+UP*0.58,x,UP,t)
