extends RefCounted
## Small repeated architectural modules, built once and shared by the
## original destructible bays. Local +Z points into the courtyard.
const INK := Color("171b35")
const BLUE := Color("314366")
const TRIM := Color("806b67")
const EDGE := Color("8885a0")
const GILT := Color("e3a558")
const STONE := Color("605b74")
const LIGHT := Color("ffdc8a")
const COOL := Color("73dcff")
const FRONT := Vector3.BACK
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var _models := {}
var _blocks := []
var _cube := BoxMesh.new()


func _init() -> void:
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = preload("res://scripts/ordan/hub/academy_life.gd").GLOW
	mat.shader = shader
	_cube.material = mat


func install(b: Breakable, variant: int) -> void:
	var key := b.model+str(variant)
	if not _models.has(key):
		if b.model == "hub_wall_top":
			_storey(variant)
		else:
			_course(b.model == "hub_door_wall", variant)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = _cube
		batch.instance_count = _blocks.size()
		for i in _blocks.size():
			batch.set_instance_transform(i,_blocks[i][0])
			batch.set_instance_custom_data(i,_blocks[i][1])
		_blocks.clear()
		_models[key] = batch
	var model := MultiMeshInstance3D.new()
	model.name = &'Cloister'
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.multimesh = _models[key]
	model.rotation.y = PI
	b.add_child(model)


func _block(p: Vector3, size: Vector3, color: Color, light := .12, angle := 0.) -> void:
	var hue := color.srgb_to_linear()
	hue.a = light
	_blocks.append([Transform3D(Basis(Z,angle).scaled_local(size),p),hue])


func _stick(a: Vector3, b: Vector3, w: float, c: Color, light := .12) -> void:
	var span := b-a
	_block((a+b)*.5,Vector3(span.length()+w*.38,w,w),c,light,atan2(span.y,span.x))


func _storey(v: int) -> void:
	# Each window has a dark bed, alternating lit panes, and a pointed hood.
	for side: float in [-1.,1.]:
		var cold := (v == 2 or (v == 1 and side < 0.))
		var color := COOL if cold else LIGHT
		var p := Vector3(.54*side,.52,.425)
		_block(p+UP*.8,Vector3(.88,1.6,.11),INK)
		for i in 6:
			var k := i/6.
			var h := 1.6+.79*k
			var span := .44*(1.-k*k)
			_block(p+UP*h,Vector3(span*2.,.16,.1),INK)
			for sign_x: float in [-1.,1.]:
				_block(p+UP*h+X*(sign_x*(span+.08))+Z*.06,Vector3(.18,.17,.16),STONE)
		for j in 5:
			for i in 3:
				var glow := 1.03 if (j+2*i+v)%4 == 0 else .49
				var glass := color if (j+i)%3!=1 else (Color("527acb") if cold else Color("ff993f"))
				_block(p+Vector3((i-1)*.226,.22+.294*j,.08),Vector3(.194,.257,.043),glass,glow)
		for i in 3:
			_block(p+Vector3(0,1.6+i*.15,.08),Vector3(.53-.135*i,.13,.04),color,.72)
		for sign_x: float in [-1.,1.]:
			_block(p+Vector3(sign_x*.48,.76,.057),Vector3(.135,1.58,.17),STONE)
			_block(p+Vector3(sign_x*.42,.82,.14),Vector3(.023,1.64,.024),GILT,.33)
		_block(p+Vector3(0,2.08,.11),Vector3(.22,.22,.084),GILT,.58,PI*.25)
		_block(p+Vector3(0,2.08,.17),Vector3(.132,.132,.015),color,1.55,PI*.25)
		var x := 1.84*side
		_block(Vector3(x,1.81,.471),Vector3(.28,3.85,.26),STONE)
		for y in [.45,2.78,3.38]:
			_block(Vector3(x,y,.55),Vector3(.33,.15,.34),TRIM)
			_block(Vector3(x,y+.092,.55),Vector3(.33,.035,.35),GILT,.25)
	_block(Vector3(0,.45,.58),Vector3(2.53,.15,.41),EDGE)
	_block(Vector3(0,.33,.54),Vector3(2.28,.109,.29),BLUE)
	_block(Vector3(0,3.46,.49),Vector3(4.,.106,.23),TRIM)
	for k in 8:
		_block(Vector3(k*.5-1.75,3.25,.462),Vector3(.182,.32,.22),STONE)
	for i in 5:
		_block(Vector3(0,3.65+.15*i,0),Vector3(3.997,.18,1.6-.253*i),BLUE if i%2==0 else INK)
	_block(Vector3(0,4.397,0),Vector3(4.,.096,.46),TRIM)
	_vine(Vector3(1.52 if v%2 else -1.52,3.48,.71),v)


func _vine(p: Vector3, v: int) -> void:
	for j in 5:
		var start := p+X*((j-2)*.19)
		for i in 3+((j*3+v*7)%11):
			var pos := start+Vector3(.1*sin(i*.8+j),-.154*i,.052*cos(j+i))
			_block(pos,Vector3(.176,.198,.147),Color("277067") if (j+i)%3 else Color("57875b"),.23,sin(i*3.1+j)*.73)
			if (j+3*i)%7==0:
				_block(pos+Z*.088,Vector3(.106,.116,.087),Color("db88db"),.72,.61)


func _course(door: bool, v: int) -> void:
	_block(Vector3(0,4.91,.5),Vector3(4.,.175,.34),STONE)
	_block(Vector3(0,4.76,.54),Vector3(4.,.08,.24),TRIM)
	for side: float in [-1.,1.]:
		_block(Vector3(side*1.84,2.5,.464),Vector3(.27,4.75,.26),STONE)
		_block(Vector3(side*1.84,2.5,.62),Vector3(.088,4.66,.044),BLUE)
		for y in [.53,3.02,4.6]:
			_block(Vector3(side*1.84,y,.51),Vector3(.326,.21,.36),TRIM)
		var a := Vector3(1.7*side,3.06,.526)
		for i in 7:
			var phase := (i+1)/7.
			var b := Vector3(side*1.7*(1.-phase*phase),3.06+phase*1.52,.526)
			_stick(a,b,.135,EDGE if door else STONE)
			_stick(a+UP*.107+Z*.01,b+UP*.107+Z*.01,.039,GILT if door else TRIM,.24)
			a=b
	_block(Vector3(0,4.49,.61),Vector3(.29,.29,.18),TRIM,.19,.785)
	if door:
		_block(Vector3(0,4.49,.72),Vector3(.143,.143,.05),LIGHT,1.3,.785)
	else:
		_vine(Vector3(-1.51 if v%2 else 1.51,4.85,.71),v+1)
