extends Node3D
## Enamel paving, hinged paper wings, a moving gold thread. Two opaque
## batches share the evening classes' cube, plus one short nearby caption.
const STATIC := 290
const MOVING := 272
const DARK := Color("142038")
const LAPIS := Color("35466d")
const COPPER := Color("b76c42")
const AMBER := Color("ffbd4d")
const PEARL := Color("fff4cf")
const WATER := Color("68dfec")
const PETAL := [Color("79ecf8"),Color("d496ff"),Color("ff957e")]
const U := Vector3.UP
const YAW := Vector3.BACK
var caption: Label3D
var ground: MultiMesh
var flights: MultiMesh
var fixed_count := 0
var written := 0
var _batch: MultiMesh


func _make(cube: BoxMesh, maximum: int) -> MultiMesh:
	var canvas := MultiMeshInstance3D.new()
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	canvas.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_batch = MultiMesh.new()
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_custom_data = true
	_batch.mesh = cube
	_batch.instance_count = maximum
	_batch.custom_aabb = AABB(Vector3(-8,-1,2),Vector3(16,7,16))
	_batch.visible_instance_count = 0
	canvas.multimesh = _batch
	add_child(canvas)
	written = 0
	return _batch


func _box(p: Vector3, size: Vector3, ink: Color, light := 0.28, axes := Basis.IDENTITY) -> void:
	if written < _batch.instance_count:
		var tint := ink.srgb_to_linear()
		tint.a = light
		_batch.set_instance_transform(written,Transform3D(axes.scaled_local(size),p))
		_batch.set_instance_custom_data(written,tint)
	written += 1


func _bar(p: Vector3, q: Vector3, width: float, hue: Color, glow := 0.7) -> void:
	var axis := p.direction_to(q)
	var x := axis.cross(YAW if absf(axis.z)<0.85 else Vector3.RIGHT).normalized()
	_box((p+q)*0.5,Vector3(width,p.distance_to(q)+0.007,width),hue,glow,Basis(x,axis,x.cross(axis)))


func _tile(at: Vector3, row: int) -> void:
	# Overlapping slabs make one shallow octagonal piece. The repeated
	# rune identifies the row even without colour or the moving thread.
	for i in 2:
		var axes := Basis(U,i*PI*0.25)
		_box(at+U*(0.016+i*0.001),Vector3(1.64,0.046,1.64),COPPER,0.40,axes)
		_box(at+U*(0.039+i*0.001),Vector3(1.49,0.018,1.49),DARK,0.23,axes)
	for j in 8:
		var turn := Basis(U,TAU*j/8.0)
		_box(at+turn.x*0.74+U*0.056,Vector3(0.035,0.024,0.5),AMBER,0.69,turn)
	var cap := at+U*0.065
	var points: Array = [
		[Vector2(-0.40,0.30), Vector2(0,-0.42),Vector2(0.40,0.30),Vector2(-0.40,0.30)],
		[Vector2(-0.46,0.24),Vector2(-0.25,-0.26),Vector2(0,0.25),Vector2(0.25,-0.26),Vector2(0.46,0.24)],
		[Vector2(-0.28,-0.34),Vector2(0.28,-0.34),Vector2(-0.28,0.34),Vector2(0.28,0.34),Vector2(-0.28,-0.34)]
	][row]
	for k in range(1,points.size()):
		var a: Vector2 = points[k-1]
		var b: Vector2 = points[k]
		_bar(cap+Vector3(a.x,0,a.y),cap+Vector3(b.x,0,b.y),0.069,PETAL[row],0.84)


func build(game, cube: BoxMesh) -> void:
	ground = _make(cube,STATIC)
	for i in 6:
		_tile(game.pad(i),floori(i*0.5))
	# A glassy spine connects the pairs. Chevron-shaped brass catches
	# point away from its middle on both sides.
	var origin: Vector3 = game.CENTRE
	_box(origin+U*0.025,Vector3(0.22,0.025,8.12),LAPIS,0.23)
	_box(origin+U*0.05,Vector3(0.045,0.027,8.13),WATER,1.65)
	for row in 3:
		var centre := origin+YAW*((row-1)*2.86)
		_box(centre+U*0.061,Vector3(0.41,0.035,0.41),COPPER,0.79,Basis(U,PI*0.25))
		_box(centre+U*0.09,Vector3(0.21,0.04,0.21),WATER,1.32,Basis(U,PI*0.25))
		for side: int in [-1,1]:
			for i in 6:
				var point := centre+Vector3(side*(0.54+0.20*i),0.052,0)
				_box(point,Vector3(0.08,0.012,0.08),PETAL[row],0.7,Basis(U,PI*0.25))
	var start: Vector3 = game.START
	for j in 2:
		_box(start+U*(0.015+j*0.005),Vector3(1.51,0.04,1.51),DARK,0.31,Basis(U,j*PI*0.25))
	_moth(start+U*0.128,1.13,Basis(Vector3.RIGHT,-PI*0.5),0.0,AMBER,true)
	fixed_count = written
	ground.visible_instance_count = mini(written,STATIC)
	flights = _make(cube,MOVING)
	if DisplayServer.get_name() == "headless":
		return
	caption = Label3D.new()
	caption.visible = false
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	caption.modulate = PEARL
	caption.outline_modulate = DARK
	caption.outline_size = 16
	caption.shaded = false
	add_child(caption)


func _moth(p: Vector3, size: float, face: Basis, t: float, hue: Color, quiet: bool) -> void:
	var body := face.scaled(Vector3.ONE*size)
	var gold := hue.lerp(PEARL,0.44)
	var ember := hue.lerp(COPPER,0.65)
	_box(p,Vector3(0.104,0.51,0.11),gold,1.94,body)
	_box(p+body.y*0.247,Vector3.ONE*0.155,PEARL,1.77,body)
	var beat := 0.0 if quiet else 0.22+0.54*sin(t*9.0)
	for side: int in [-1,1]:
		var wing := body * Basis(U,side*beat)
		var point := p+wing.y*0.28
		_bar(point,point+wing*Vector3(0.18*side,0.19,0),0.029*size,gold,1.65)
		for j in 4:
			var span: float = [0.44,0.61,0.54,0.29][j]
			var y := 0.08+j*0.11
			var x := (0.056+j*0.092+span*0.5)*side
			_box(p+wing*Vector3(x,y,0),Vector3(span,0.119,0.051),gold if j==3 else hue,1.20,wing)
		var eye := p+wing*Vector3(0.43*side,0.24,0)
		var star := wing*Basis(YAW,PI*0.25)
		_box(eye,Vector3(0.195,0.195,0.069),DARK,0.26,star)
		_box(eye,Vector3(0.114,0.114,0.09),PEARL,2.1,star)
		_box(p+wing*Vector3(0.28*side,-0.115,0),Vector3(0.395,0.21,0.061),ember,1.13,star)
		_box(p+wing*Vector3(0.32*side,-0.30,0),Vector3(0.084,0.39,0.06),hue,1.56,wing)
		_box(p+wing*Vector3(0.32*side,-0.52,0),Vector3(0.122,0.122,0.082),gold,1.77,star)


func _face(point: Vector3, eye: Vector3) -> Basis:
	return Basis(U,atan2(eye.x-point.x,eye.z-point.z))


func _letters(at: Vector3, eye: Vector3, sight: Vector3, key: String, progress: String) -> void:
	if caption == null:
		return
	var delta := at-eye
	caption.visible = delta.length_squared()<140.0 and sight.dot(delta.normalized())>0.79
	if not caption.visible:
		return
	caption.position = at
	var words := Loc.t(key)+progress
	if caption.text != words:
		caption.text = words
		caption.font = HubFonts.face(true)
		caption.font_size = HubFonts.size_for(48)
	var width := caption.font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.font_size).x
	caption.pixel_size = minf(0.0054,clampf(delta.length()*0.72,2.55,4.85)/maxf(1.0,width))


func _halo(p: Vector3, colour: Color, glowing: int) -> void:
	for i in 8:
		var axes := Basis(U,i*PI*0.25)
		_box(p+U*0.082+axes.x*0.74,Vector3(0.063,0.032,0.56),
			colour if i<glowing else COPPER,2.0 if i<glowing else 0.55,axes)


func paint(game, player: Vector3, eye: Vector3, sight: Vector3) -> void:
	written = 0
	var calm: bool = game.still
	var t: float = 0.0 if calm else game.age
	var start: Vector3 = game.START
	var centre: Vector3 = game.CENTRE
	var position_hint := start+U*2.23
	var message := "Stand on the brass moth to wake it."
	var progress := ""
	var source: int = game.source()
	var last: int = game.rescued.size()-1
	if not game.running:
		var idle := start+U*(1.07+0.10*sin(2.7*t))
		_moth(idle,0.83,_face(idle,eye),t,AMBER,calm)
		_halo(start,AMBER,ceili(8.0*game.wake/game.WAKE))
	elif source>=0:
		var at: Vector3 = game.pad(source)
		var other: Vector3 = game.pad(game.target())
		var point := at+U*(1.24+0.12*sin(2.6*t))
		var k := 1.0 if calm else smoothstep(0.0,game.CROSS,game.since)
		var from: Vector3 = (game.pad(game.rescued[last]) if last>=0 else start)+U
		var flight := from.lerp(point,k)+U*0.66*sin(PI*k)
		_moth(flight,0.88,_face(flight,eye),t,AMBER,calm)
		_halo(at,AMBER,8)
		for j in 4:
			var q := at+U*(0.23+0.178*j)
			_box(q,Vector3.ONE*0.068,PEARL,1.84,Basis(YAW,PI*0.25))
		if game.hinted or game.since > game.HELP:
			_halo(other,WATER,8)
			var sign_x := signf(other.x-at.x)
			for j in 11:
				var phase := fposmod(j/11.0+t*0.51,1.0)
				var arrow := at.lerp(other,phase)+U*(0.24+0.42*sin(phase*PI))
				for side: int in [-1,1]:
					_bar(arrow,arrow+Vector3(-0.12*sign_x,0,side*0.115),0.041,WATER,1.87)
		message = "Stand on the tile opposite the moth."
		progress = "    %d / %d" % [last+1,game.ROUTES[game.route].size()]
		position_hint = at+U*2.31
	else:
		var crown := centre+U*(2.51+0.14*sin(t*1.4))
		_moth(crown,1.60,_face(crown,eye),t,AMBER,calm)
		for j in 24:
			var angle := TAU*j/24.0+t*0.43
			var p := crown+Vector3(cos(angle)*1.98,sin(angle)*1.26,0.42*sin(angle*3.0))
			_box(p,Vector3.ONE*0.091,PETAL[j%3],1.97,Basis(YAW,angle))
		message = "The moths are free!"
		position_hint = centre+U*4.13
	for i: int in game.rescued.size():
		var index: int = game.rescued[i]
		var tile: Vector3 = game.pad(index)
		var colour: Color = PETAL[floori(index*0.5)]
		var a := TAU*i/5.0+t*1.33
		var p := player+Vector3(0.91*cos(a),0.74+0.14*sin(2.0*a),0.88*sin(a))
		if game.finale > 0.0:
			a = TAU*i/maxi(1,game.rescued.size())+t*0.80
			p = centre+Vector3(2.35*cos(a),2.3+0.64*sin(a*2.0),1.84*sin(a))
		if i == last and not calm:
			var k := smoothstep(0.0,game.CROSS,game.since)
			p = tile.lerp(p,k)+U*sin(k*PI)
		_moth(p,0.29 if game.finale<=0.0 else 0.47,_face(p,eye),t+i,colour,calm)
	# The garden is optional. A player entering the main courtyard
	# should only get the invitation on approaching the moth itself.
	if game.running or (player-start).slide(U).length_squared()<=4.0*4.0:
		_letters(position_hint,eye,sight,message,progress)
	elif caption != null:
		caption.visible = false
	flights.visible_instance_count = mini(written,MOVING)
