extends MeshInstance3D
## The violet hand is the moving centre. The eight broken chevrons
## mark its reach on real paving. The debris inside remains in SolidDraw.
const U := Vector3.UP
const X := Vector3.RIGHT
const INK := Color("150e31")
const NIGHT := Color("331c66")
const INDIGO := Color("6133a5")
const IRIS := Color("9452ed")
const LILAC := Color("d996ff")
const PEARL := Color("ffeeda")
const GOLD := Color("ffc263")
const OCHRE := Color("ac4e32")
const FINGERS := [0.82,1.0,0.94,0.72]
const N := 8
var pen := ImmediateMesh.new()
var limits := PackedFloat32Array()
var _x := Vector3.RIGHT
var _z := Vector3.BACK
var _radius := 0.0
var _reduced := false
var _frame := -1
var _phase := -1
var _alpha := 1.0


func build(forward: Vector3, radius: float, reduced: bool) -> void:
	_z = -forward
	_x = U.cross(_z)
	_radius = radius
	_reduced = reduced
	limits.resize(N)
	limits.fill(radius)
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dye := StandardMaterial3D.new()
	dye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dye.vertex_color_use_as_albedo = true
	dye.vertex_color_is_srgb = true
	dye.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = dye
	mesh = pen


func trim(slide, at: Vector3) -> void:
	var floor_point := at + U * 0.13
	for i in N:
		var end := floor_point + _ray(i) * _radius
		var h: Dictionary = slide._ray(floor_point,end)
		limits[i] = _radius if h.is_empty() else maxf(0.0, floor_point.distance_to(h.position) - 0.06)


func _ray(i: int) -> Vector3:
	return _x.rotated(U,TAU * float(i) / N)


func _tri(a: Vector3, b: Vector3, c: Vector3, dye: Color) -> void:
	pen.surface_set_color(Color(dye, _alpha * dye.a))
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,dye: Color) -> void:
	_tri(a,b,c,dye)
	_tri(c,b,d,dye)


func _box(p: Vector3,x: Vector3,y: Vector3,z: Vector3,dye: Color) -> void:
	_quad(p-x-y+z,p+x-y+z,p-x+y+z,p+x+y+z,dye)
	_quad(p-x-y-z,p+x-y-z,p-x+y-z,p+x+y-z,dye.darkened(0.3))
	_quad(p-x+y-z,p+x+y-z,p-x+y+z,p+x+y+z,dye.lightened(0.21))
	_quad(p-x-y-z,p+x-y-z,p-x-y+z,p+x-y+z,dye.darkened(0.48))
	_quad(p+x-y-z,p+x+y-z,p+x-y+z,p+x+y+z,dye.darkened(0.12))
	_quad(p-x-y-z,p-x+y-z,p-x-y+z,p-x+y+z,dye.darkened(0.26))


func _block(p: Vector3,w: float,h: float,d: float,dye: Color) -> void:
	_box(p,_x*w,U*h,_z*d,dye)


func _link(a: Vector3,b: Vector3,width: float,dye: Color) -> void:
	var y := a.direction_to(b)
	var z := _x.cross(y).normalized()
	_box((a+b)*0.5, y.cross(z)*width,(b-a)*0.52,z*width,dye)


func _hand(curl: float, lift: float, closed: bool) -> void:
	# A stepped gauntlet. Four articulated fingers fold over the
	# black stone while the thumb comes across from the caster's left.
	var heel := U*(0.16+lift) - _z*0.20
	_block(heel,0.25,0.12,0.115,NIGHT)
	_block(heel+U*0.045,0.285,0.052,0.14,OCHRE)
	_block(heel+U*0.09,0.286,0.021,0.141,GOLD)
	var palm := heel+U*0.25
	_block(palm,0.316,0.173,0.102,INDIGO)
	_block(palm+_z*0.09,0.267,0.149,0.046,IRIS)
	_block(palm+_x*0.305,0.046,0.145,0.093,LILAC)
	for i in 4:
		var h: float = FINGERS[i]
		var offset := float(i)-1.5
		var base := palm + U*0.132 + _x*(offset*0.155)
		var joint := base + U*(h*0.252) + _x*(offset*0.044) + _z*(curl*0.055)
		var bend := joint + U*(h*(0.211-0.153*curl)) + _x*(offset*0.05) + _z*(0.22*curl)
		var tip := bend + U*(h*(0.16-0.25*curl)) + _z*(0.19*curl)
		_link(base,joint,0.071,IRIS)
		_link(joint,bend,0.066,LILAC if i%2==0 else IRIS)
		_block(joint,0.075,0.032,0.074,GOLD if i==1 else INDIGO)
		_link(bend,tip,0.057,LILAC)
		_block(tip+_z*0.032,0.045,0.042,0.027,GOLD if closed else PEARL)
	var base_t := palm - _x*0.25 - U*0.06
	var thumb := base_t - _x*(0.286-0.11*curl) + U*0.14 + _z*0.19
	var top := thumb + U*(0.175-0.086*curl) + _x*(0.145*curl) + _z*0.168
	_link(base_t,thumb,0.099,INDIGO)
	_link(thumb,top,0.09,LILAC)
	_block(top+_z*0.044,0.059,0.056,0.043,GOLD)


func _stone(c: Vector3,r: float,spin: float,closed: bool) -> void:
	# Jagged rotating carapace, with gaps for the real captured rubble.
	var last := _x.rotated(U,spin)
	for i in 10:
		var next := _x.rotated(U,spin+TAU*float(i+1)/10.0)
		var v := (last+next).normalized()
		var ledge := c+v*r*1.06+U*r*(0.11 if i%2==0 else -0.14)
		var a := c+last*r
		var b := c+next*r
		_tri(c+U*r,a,b,NIGHT if i%2==0 else INDIGO)
		_tri(c-U*r,a,b,INK)
		_tri(ledge,a+U*0.031,b-U*0.011,GOLD if closed else LILAC)
		if i%2==0:
			var s := (v*r).rotated(U,0.32)
			var top := c + U*(r*0.7) + s*0.57
			_tri(top,c+last*r*0.92+U*r*0.18,ledge,INK)
		last = next
	# A broken gravity X on the near face. This also reads when motion
	# is reduced and the stone's spin is stopped.
	var mark := c + _z * (1.05*r)
	for sign_k: float in [-1.0,1.0]:
		var side := _x * sign_k
		var p := mark + (side+U)*r*0.53
		var q := mark - (side+U)*r*0.53
		var edge := (side-U)*r*0.10
		_quad(p-edge,p+edge,q-edge,q+edge,PEARL if closed else GOLD)


func _teeth(progress: float,spin: float,closed: bool) -> void:
	for i in N:
		var extent := limits[i]
		if extent < 0.5:
			continue
		var d := _ray(i)
		var side := d.cross(U)
		var tip := d*extent + U*0.033
		var tone := GOLD if closed else (PEARL if progress < 1.0 else LILAC)
		# No filled disc. Broken paving wedges and opposing cuts point
		# from the outer edge to the moving source of the pull.
		for sign_k: float in [-1.0,1.0]:
			var end := tip - d*0.035 + side*(0.15*sign_k)
			_quad(tip-d*0.30,tip-d*0.194,end-d*0.044,end,tone)
		if extent < 0.75:
			continue
		var f := fposmod(spin*0.46+float(i%3)*0.24,1.0)
		var dist := lerpf(extent-0.27,0.34,f)
		var root := d*dist + U*(0.045 + 0.05*f)
		var reach := d * (dist-0.35)*0.88
		_tri(root+side*0.086,root-side*0.086,root-reach,IRIS)
		_tri(root+side*0.074+U*0.009,root+U*0.022,root-reach+U*0.062,LILAC)


func paint(at: Vector3,age: float,warning: float,closed: bool,count: int,fade: float) -> void:
	transform = Transform3D(Basis.IDENTITY,at)
	var stage := 3 if fade > 0.0 else (2 if closed else (1 if warning >= 1.0 else 0))
	var frame := floori((age+fade*0.22)*30.0)
	if _frame == frame and _phase == stage:
		return
	_frame = frame
	_phase = stage
	_alpha = 1.0-clampf(fade,0.0,1.0)
	var curl := (1.0 if closed else 0.41*warning) * (1.0-fade)
	var spin := 0.0 if _reduced else age*2.8
	var lift := 0.018 * (1.0+sin(spin*2.0)) if not _reduced else 0.0
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_teeth(warning,spin,closed)
	_hand(curl,lift,closed)
	var centre := U*(0.47+lift) + _z*0.095
	var radius := 0.16 + 0.07*warning + 0.014*minf(4.0,float(count))
	_stone(centre,radius,spin,closed)
	pen.surface_end()
