extends MultiMeshInstance3D
## A single moving flower bed. In the hall these are lessons in watering.
## In the conservatory the same flowers grow behind the Academy Ward.
const UP := Vector3.UP
const BARK := Color("32664f")
const LEAF := Color("64ae65")
const HONEY := Color("ffce54")
const MILK := Color("fff0d6")
const PETALS := [Color("fa8c56"),Color("e680aa"),Color("92c3fc"),Color("d58af5")]
const CAPACITY := 160
var _idx := 0
var _phase := 0.0
var _age := 0.0
var _stamp := -1.0
var _petal := MILK
var _water := false
var _stage := 0


func plant(at: Vector3, variant: int, watering: bool) -> void:
	name = "MoonOrchids"
	position = at
	_phase = float(variant) * 2.37
	_water = watering
	_petal = PETALS[posmod(variant, PETALS.size())]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78
	if watering:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cube := BoxMesh.new()
	cube.material = mat
	multimesh = MultiMesh.new()
	multimesh.mesh = cube
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = CAPACITY
	multimesh.custom_aabb = AABB(Vector3(-2.6,-0.1,-1.7),Vector3(5.2,3.5,3.4))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 39.0
	_grow()


func set_stage(stage: int) -> void:
	_stage = stage
	_stamp = -1.0


func _process(dt: float) -> void:
	_age += dt
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var d := eye.global_position.distance_squared_to(global_position)
	if d > 1521.0 or eye.is_position_behind(global_position + UP):
		return
	var tick := 0.04 if d < 100 else (0.08 if d < 400 else 0.16)
	if _age - _stamp >= tick:
		_stamp = _age
		_grow()


func _piece(at: Vector3, size: Vector3, hue: Color, axes := Basis.IDENTITY) -> void:
	multimesh.set_instance_transform(_idx, Transform3D(axes.scaled_local(size), at))
	multimesh.set_instance_color(_idx, hue.srgb_to_linear())
	_idx += 1


func _stem(a: Vector3, b: Vector3, w: float, hue: Color) -> void:
	var dir := a.direction_to(b)
	var x := dir.cross(Vector3.BACK).normalized()
	_piece((a+b)*0.5, Vector3(w,a.distance_to(b)+0.015,w), hue, Basis(x,dir,x.cross(dir)))


func _grow() -> void:
	_idx = 0
	var t := _phase + _age
	for j in 3:
		var u := fposmod(t*0.125 + 0.25 - j*0.25,1.0)
		var lift := smoothstep(0.035,0.34,u)*(1.0-smoothstep(0.74,1.0,u))
		if not _water:
			lift = 0.67 + 0.33*sin(t*0.72+j*1.6)
		elif _stage >= 2:
			lift = 0.32+0.68*lift
		var foot := Vector3(0.94*(j-1),0,0.11*cos(j*PI))
		var h := (0.63+lift*0.82)*(1.0+0.16*sin(_phase+2.0*j))
		var knee := foot+Vector3(0.12*cos(t*0.72+j),h*0.6,0)
		var tip := foot+Vector3(0.18*cos(t*0.72+j+0.5),h,0)
		_stem(foot,knee,0.077,BARK)
		_stem(knee,tip,0.05,LEAF)
		for k in 5:
			var axes := Basis(UP,k*2.4+j)*Basis(Vector3.BACK,0.34+0.19*k)
			var root := foot.lerp(knee,0.08+0.21*k)
			var hue := BARK.lerp(LEAF,0.21*k)
			_piece(root+axes.x*0.24, Vector3(0.49,0.065,0.19),hue,axes)
			_piece(root+axes.x*0.53, Vector3(0.14,0.05,0.10),hue.lightened(0.17),axes)
		var flower := Basis(Vector3.RIGHT,0.82)*Basis(UP,t*0.17+j)
		var petals := _petal.lerp(MILK,0.16*j)
		for k in 7:
			var angle := 1.29-1.12*lift+0.12*sin(0.98*t+k)
			var leaf := flower*Basis(UP,k*TAU/7.0)*Basis(Vector3.BACK,angle)
			_piece(tip+leaf.x*0.17,Vector3(0.32,0.072,0.16),petals,leaf)
			_piece(tip+leaf.x*0.34,Vector3(0.12,0.055,0.11),petals.lerp(MILK,0.47),leaf)
		_piece(tip+flower.y*0.08,Vector3(0.19,0.14,0.19),HONEY,flower)
		_piece(tip+flower.y*0.165,Vector3(0.10,0.045,0.10),MILK,flower)
	if _water:
		_watering_can(t)
	if not _water or _stage >= 2:
		for i in 2:
			_moth(t+i*4.2,i)
	multimesh.visible_instance_count = _idx


func _moth(t: float, i: int) -> void:
	var p := Vector3(1.31*sin(1.2*t),1.91+0.21*cos(2.5*t),0.45*sin(2.4*t))
	var turn := Basis(UP, atan2(cos(1.2*t),0.70*cos(2.4*t)))
	_piece(p,Vector3(0.043,0.047,0.21),BARK,turn)
	for s: float in [-1.0,1.0]:
		var wing := turn*Basis(Vector3.BACK,s*(0.48+0.88*sin(16*t)))
		var hue := MILK if i == 0 else HONEY
		_piece(p+wing.x*s*0.097+wing.z*0.05,Vector3(0.19,0.022,0.11),hue,wing)
		_piece(p+wing.x*s*0.07-wing.z*0.045,Vector3(0.12,0.021,0.086),hue,wing)


func _watering_can(t: float) -> void:
	# The spout passes each seed a moment before that flower unfurls.
	var lip := Vector3(sin(t*PI*0.25),2.30+0.067*cos(4*t),0.12)
	var metal := Color("55c2b4")
	var axes := Basis(Vector3.BACK,0.66+0.18*sin(1.6*t))
	var body := lip+axes.x*0.56-axes.y*0.22
	_piece(body,Vector3(0.43,0.42,0.39),metal,axes)
	_piece(body+axes.y*0.21,Vector3(0.49,0.057,0.45),HONEY,axes)
	_stem(body-axes.y*0.11,lip,0.092,metal)
	_piece(lip,Vector3(0.13,0.077,0.16),HONEY,axes)
	for k in 6:
		var a := PI*k/6.0
		var b := PI*(k+1)/6.0
		var h := body+axes.x*0.21
		_stem(h+axes*Vector3(sin(a),cos(a),0)*0.16,h+axes*Vector3(sin(b),cos(b),0)*0.16,0.038,HONEY)
	for k in 12:
		var u := fposmod(t*1.87+k/12.0,1.0)
		var q := lip+Vector3(sin(t*PI*0.25-u*0.4)-lip.x, -0.04-u*u*2.19,0.058*cos(28*u))
		_piece(q,Vector3(0.049,0.068+0.05*u,0.05),Color("9ce9ff"))
