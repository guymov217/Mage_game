extends MultiMeshInstance3D
## One opaque batch. The tiled deck only appears on the active cells.
## Both faces of the floating bellows are open enough to aim through.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const CAP := 288
const INK := Color("292043")
const STEEL := Color("635590")
const VIOLET := Color("b483fb")
const BRASS := Color("e39b30")
const LIME := Color("d4fc59")
const WHITE := Color("fff2ff")
var used := 0
var released := false
var hanging := false
var reduced := false
var radius := 0.0
var cell := 0.0
var plates := PackedVector3Array()
var frame := -1
var age := 0.0
var end_k := 0.0


func setup(at: Vector3, vertical: bool, forward: Vector3, r: float, width: float, calm: bool) -> void:
	set_process(false)
	hanging = vertical
	reduced = calm
	radius = r
	cell = width
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = at
	if hanging:
		global_basis = Basis(forward.cross(U), U, -forward)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	material_override = mat
	wind(0.0)


func show_tiles(points: PackedVector3Array) -> void:
	if points!=plates:
		plates = points
		_paint()


func wind(amount: float) -> void:
	var step := floori(12.0*clampf(amount,0.0,1.0))
	if step!=frame:
		frame = step
		_paint()


func finish(_shatter: bool) -> void:
	if not released or reduced:
		hide()
		queue_free()
		return
	set_process(true)


func _process(dt: float) -> void:
	age += dt
	end_k = clampf(age/0.30,0.0,1.0)
	if end_k>=1.0:
		queue_free()
	else:
		_paint()


func _box(p: Vector3, size: Vector3, col: Color, basis_: Basis = Basis.IDENTITY) -> void:
	if used>=CAP:
		return
	var scale_k := maxf(0.01,1.0-end_k*end_k)
	multimesh.set_instance_transform(used,Transform3D(basis_*Basis.from_scale(size*scale_k),p))
	multimesh.set_instance_color(used,col)
	used += 1


func _strut(a: Vector3,b: Vector3,w: float,tint: Color) -> void:
	var v := b-a
	var up := U if absf(v.normalized().y)<0.975 else X
	_box((a+b)*0.5,Vector3(w,w,v.length()+w*0.2),tint,Basis.looking_at(v,up))


func _coil(start: Vector3, toward: Vector3, r: float, n: int, turns: float) -> void:
	var side := U if absf(toward.normalized().y)<0.975 else Z
	var prev := start+X*r
	for i in range(1,n+1):
		var u := float(i)/n
		var a := TAU*turns*u
		var tip := start+toward*u+(X*cos(a)+side*sin(a))*r
		_strut(prev,tip,r*0.46,WHITE if sin(a)>0.0 else VIOLET)
		prev = tip


func _paint() -> void:
	used = 0
	var ready := frame>=12 and not released
	var motion := 1.0 if reduced else float(frame)/12.0
	var pop := sin(PI*end_k)
	if hanging:
		_bellows(ready,motion,pop)
	else:
		_deck(ready,motion,pop)
	multimesh.visible_instance_count = used


func _deck(ready: bool, load_k: float, pop: float) -> void:
	var rim := LIME if ready else BRASS
	var feet := {}
	for pos in plates:
		var p := pos-global_position
		var k := Vector2i(roundi(pos.x/cell),roundi(pos.z/cell))
		var accent := absi(k.x+k.y)%2==0
		_box(p+U*0.022,Vector3(cell*0.97,0.037,cell*0.97),INK if accent else STEEL)
		_box(p+U*0.046,Vector3(cell*0.70,0.014,cell*0.13),rim if p.length()>1.13 else VIOLET)
		# Pick the four nearest surviving sockets, never a masked tile.
		var corner := Vector2i(signi(roundi(p.x/cell)),signi(roundi(p.z/cell)))
		if corner.x==0 or corner.y==0:
			continue
		var ideal := Vector3(corner.x,0,corner.y)*0.72
		if p.distance_squared_to(ideal)<0.24 and (not feet.has(corner) or p.distance_squared_to(ideal)<(feet[corner] as Vector3).distance_squared_to(ideal)):
			feet[corner] = p
	for foot: Vector3 in feet.values():
		var h := 0.08+0.14*(1.0-load_k)+0.45*pop
		_box(foot+U*0.065,Vector3(0.27,0.045,0.27),BRASS)
		_coil(foot+U*0.085,U*h,0.075,12,1.75)
		var cap := foot+U*(h+0.105)
		_box(cap,Vector3(0.29,0.055,0.29),STEEL)
		_box(cap+U*0.038,Vector3(0.22,0.025,0.22),rim)
		for side in [X,Z]:
			var base := cap+U*0.19
			for s: float in [-1.0,1.0]:
				_strut(base,base+side*s*0.10-U*0.10,0.032,WHITE if ready else VIOLET)


func _bellows(ready: bool, load_k: float, pop: float) -> void:
	var edge := LIME if ready else BRASS
	# Eight alternating brass teeth and four leaf springs around the hub.
	for i in 8:
		var axis := X.rotated(Z,TAU*i/8.0)
		var across := Z.cross(axis)
		var align := Basis(axis,across,Z)
		_box(axis*(radius-0.06),Vector3(0.11,0.36,0.115),BRASS,align)
		_box(axis*(radius-0.046),Vector3(0.04,0.24,0.15),edge,align)
		if i%2==0:
			var base := axis*0.17
			for j in 6:
				var tip := axis*(0.17+(radius-0.28)*float(j+1)/6.0)
				if j<5:
					tip += across*(0.046+load_k*0.027)*(-1.0 if j%2 else 1.0)
				_strut(base,tip,0.035,WHITE if j%2 else VIOLET)
				base = tip
	for s: float in [-1.0,1.0]:
		var out := Z*s
		var h := 0.13+0.10*(1.0-load_k)+0.35*pop
		_coil(Vector3.ZERO,out*h,0.115,16,2.0)
		var face := out*h
		_box(face,Vector3(0.43,0.37,0.07),VIOLET,Basis(Z,PI*0.25))
		_box(face+out*0.05,Vector3(0.39,0.29,0.05),INK)
		# The brass eyes spring out at contact.
		for eye: float in [-1.0,1.0]:
			var at := face+X*eye*0.095+U*0.043+out*(0.084+0.11*pop)
			_box(at,Vector3(0.074,0.10,0.046),WHITE if ready else BRASS)
			_box(at+out*0.027,Vector3(0.031,0.057,0.018),INK)
			_strut(face+out*0.09-U*0.092,face+out*0.09-U*0.045+X*eye*0.084,0.026,edge)
			var arrow := X*eye*0.79+out*(h+0.14)
			for up: float in [-1.0,1.0]:
				_strut(arrow,arrow+U*up*0.10-out*0.13,0.037,WHITE if ready else VIOLET)
