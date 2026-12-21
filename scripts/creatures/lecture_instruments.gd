extends Node3D
## A brass pipe organ under the gallery and an illuminated score. The
## writing follows the actual glyph templates in their screen orientation.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DARK := Color("211c30")
const WINE := Color("6f2442")
const CHESTNUT := Color("703421")
const BRONZE := Color("b36536")
const GOLD := Color("e9af55")
const LEMON := Color("ffe878")
const IVORY := Color("ffefcc")
const PAPER := Color("f8dac0")
const STONE := Color("335153")
const TEAL := Color("439686")
const SEA := Color("68ffce")
const ICE := Color("9fecff")
const EMBER := Color("ff9167")

var _pipes := false
var _points: Array[Vector3]
var _fx := VoxelShape.new()
var _light := OmniLight3D.new()
var _ball: VoxelShape
var _rime: VoxelShape
var _pen: VoxelShape
var _bird: VoxelShape
var _wings: Array[VoxelShape] = []
var _strokes: Array[PackedVector3Array] = []
var _frame := -1
var _last := 0


func build(pipes: bool, points: Array[Vector3]) -> void:
	_pipes = pipes
	_points = points
	var metal := []
	if pipes:
		_organ(metal)
	else:
		_manuscript(metal)
	_part(metal)
	add_child(_fx)
	add_child(_light)
	_light.light_color = GOLD
	_light.omni_range = 4.35
	_light.position = points[0] - X


func _part(out: Array, p := Vector3.ZERO, parent: Node3D = null) -> VoxelShape:
	var part := VoxelShape.new()
	part.set_cubes(out)
	part.position = p
	if parent:
		parent.add_child(part)
	else:
		add_child(part)
	return part


func _v(out: Array, p: Vector3, size: float, color: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p,size,color,glow,0.0 if glow>0.4 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, color: Color, glow := 0.0) -> void:
	var steps := maxi(1,ceili(a.distance_to(b)/size))
	for i in steps + 1:
		_v(out,a.lerp(b,i/float(steps)),size,color,glow)


func _rim(out: Array, at: Vector3, axis: Vector3, r: float, size: float, color: Color, glow := 0.0) -> void:
	var steps := ceili(TAU*r/size)
	for i in steps:
		_v(out,at + Z.rotated(axis,i*TAU/steps)*r,size,color,glow)


func _stand(out: Array, at: Vector3, width: float, height: float) -> void:
	for j in 6:
		var side := 0.31 if j in [0,5] else 0.19
		for i in range(-1,2):
			var edge := at + X*i*side + Y*(0.097+j*height*0.162)
			_line(out,edge - Z*width,edge + Z*width,0.215,BRONZE if j in [0,5] else CHESTNUT)
	for j in 2:
		var rim := at + Y*(0.19+j*(height-0.28)) - X*0.411
		_line(out,rim-Z*width,rim+Z*width,0.075,GOLD,0.25)


func _organ(out: Array) -> void:
	var c := _points[0]
	_stand(out,Vector3(0.91,0,0),2.71,0.79)
	for s: float in [-1.0,1.0]:
		for i in 6:
			var foot := Vector3(0.92,0.83,s*(0.95+i*0.33))
			var h := 1.54 + 0.48*absf(i-2.0) + 0.108*i
			var crown := foot + Y*h
			for j in 6:
				var off := Z.rotated(Y,TAU*j/6)*0.082
				_line(out,foot+off,crown+off,0.11,GOLD if j==4 else BRONZE,0.085)
			for j in [0.13,0.21,h-0.12,h]:
				_rim(out,foot + Y*j,Y,0.12,0.083,GOLD,0.33)
			_v(out,foot-X*0.172+Y*0.39,0.138,DARK)
			_v(out,foot-X*0.195+Y*0.49,0.088,LEMON,0.65)
		for i in 9:
			var key := Vector3(0.44,0.80,s*(0.84+i*0.208))
			_line(out,key-X*0.13,key+X*0.18,0.18,IVORY,0.16)
			if i%4 != 0:
				_v(out,key + Y*0.15 + Z*s*0.091,0.153,DARK)
		_line(out,c + Z*s*0.61,c + Y*0.96,0.112,CHESTNUT)
	_rim(out,c,X,0.698,0.173,CHESTNUT)
	_rim(out,c-X*0.103,X,0.673,0.092,GOLD,0.36)
	for i in 12:
		var ray := Y.rotated(X,i*PI/6)
		_line(out,c+ray*0.106,c+ray*0.62,0.069,STONE)
		_v(out,c+ray*0.72-X*0.137,0.117,LEMON if i%3 else SEA,0.62)
	# Carved organ stop with three parallel silver sound waves.
	for j in 3:
		for i in 17:
			var ray := Z.rotated(X,(i/16.0-0.5)*1.77)
			_v(out,c - X*0.217 - Z*0.41 + ray*(0.25+0.19*j),0.073,IVORY,0.96)
	var ball := []
	var shell := []
	for i in range(-4,5):
		var r := sqrt(maxf(0,0.175 - i*i*0.009))
		_rim(ball,Y*i*0.095,Y,r,0.113,GOLD if i%3 else BRONZE,0.29)
	_rim(ball,Vector3.ZERO,Y,0.458,0.092,LEMON,0.87)
	_v(ball,-X*0.423,0.203,IVORY,1.02)
	for i in 8:
		var ray := Y.rotated(X,PI*i/4)
		_line(shell,ray*0.29,ray*0.67,0.095,ICE,0.68)
		for s: float in [-1.0,1.0]:
			_line(shell,ray*0.44,ray.rotated(X,s*0.25)*0.52,0.064,IVORY,0.88)
	_rim(shell,-X*0.22,X,0.361,0.142,ICE,0.82)
	_ball = _part(ball,_points[1])
	_rime = _part(shell,_points[1])
	_rime.visible = false


func _manuscript(out: Array) -> void:
	var center := _points[1]
	var pen := _points[0]
	_stand(out,Vector3(center.x,0,center.z),1.42,0.83)
	_stand(out,Vector3(pen.x,0,pen.z),0.36,1.05)
	for i in 4:
		_rim(out,Vector3(pen.x,1.14+i*0.106,pen.z),Y,0.239 if i<3 else 0.175,0.131,STONE if i<3 else GOLD)
	_v(out,Vector3(pen.x,1.456,pen.z),0.265,SEA,0.49)
	for side: float in [-1.0,1.0]:
		for k in range(0,15):
			var p := center + Vector3(-0.138*sin(PI*k/15.0),0,side*(0.046+0.102*k))
			var extent := Y*(1.06+0.095*sin(PI*k/15.0))
			_line(out,p-extent,p+extent,0.118,WINE if k==14 else PAPER,0.13)
			for tip: float in [-1.0,1.0]:
				_v(out,p+extent*tip,0.124,GOLD,0.29)
				if k>0 and k<14:
					_v(out,p+extent*tip*0.82-X*0.081,0.058,CHESTNUT)
				if k in [2,7,12]:
					_v(out,p+extent*tip*0.74-X*0.089,0.081,TEAL,0.32)
		# Each line is generated from the same template as the HUD, in
		# drawing order. The animated pen pauses between the two pages.
		var glyph := GlyphShapes.build("wave" if side<0 else "square")
		var bounds := Rect2(glyph[0],Vector2.ZERO)
		for pt in glyph:
			bounds = bounds.expand(pt)
		var factor := 1.02 / maxf(bounds.size.x,bounds.size.y)
		var path := PackedVector3Array()
		for pt in glyph:
			var uv := (pt-bounds.get_center()) * factor
			var v := center + Vector3(-0.26,-uv.y,0.739*side+uv.x)
			if not path.is_empty():
				_line(out,path[-1],v,0.047,BRONZE,0.17)
			path.append(v)
		_strokes.append(path)
	_line(out,center-Y*1.07,center+Y*1.07,0.118,CHESTNUT)
	_line(out,center-X*0.08-Y*1.07,center-X*0.08+Y*1.07,0.05,GOLD,0.41)
	var quill := []
	for j in 21:
		var u := j/20.0
		var p := Y*1.39*u+Z*0.42*u*u
		if j>4:
			var w := 0.202 * sin(PI*(u-0.2)/0.8)
			_line(quill,p,p+Vector3(0,0.081,w),0.078,IVORY if j%3 else GOLD,0.33)
			_line(quill,p,p+Vector3(0,0.145,-w*0.81),0.079,SEA if j%3 else TEAL,0.49)
		_v(quill,p-X*0.048,0.077,GOLD if j>3 else BRONZE,0.23)
	_v(quill,Vector3.ZERO,0.094,DARK)
	_pen = _part(quill,pen - Y*0.516)
	_owl()


func _owl() -> void:
	var body := []
	for j in range(-3,4):
		var w := 0.32-0.013*j*j
		_line(body,Y*j*0.09-Z*w,Y*j*0.09+Z*w,0.104,IVORY,0.48)
	for s: float in [-1.0,1.0]:
		var face := Vector3(-0.098,0.27,s*0.156)
		_line(body,face,face+Vector3(0,0.249,s*0.134),0.118,GOLD,0.43)
		_rim(body,face-X*0.127,X,0.116,0.079,GOLD,0.56)
		_v(body,face-X*0.128,0.154,DARK)
		_v(body,face-X*0.209,0.061,SEA,0.81)
	_v(body,Vector3(-0.21,0.128,0),0.11,BRONZE)
	_bird = _part(body,_points[1])
	for s: float in [-1.0,1.0]:
		var wing := []
		for j in 10:
			var p := Vector3(0,j*0.034,s*j*0.089)
			var tip := p+Vector3(0,-0.55+0.038*j,s*0.23)
			_line(wing,p,tip,0.104,PAPER if j%3 else IVORY,0.49)
			_v(wing,tip,0.104,TEAL,0.53)
		_wings.append(_part(wing,Vector3(0,0.155,s*0.225),_bird))
	_bird.visible = false


func pose(clock: float, phase: int, stamps: Array[float], completed: float) -> void:
	var frame := floori(clock*30)
	if _frame==frame:
		return
	_frame = frame
	var age := clock-completed if completed>=0 else 0.0
	_light.light_energy = 1.36+0.15*sin(clock*5.3)
	var out := []
	if _pipes:
		_play(out,clock,phase,stamps[0],age)
	else:
		_write(out,clock,phase,stamps[0],age)
	_last = phase
	_fx.set_cubes(out)


func _play(out: Array, clock: float, phase: int, opened: float, age: float) -> void:
	var center := _points[0]
	var ball := _points[1]
	if _last==0 and phase>0 and DisplayServer.get_name()!="headless":
		Sfx.play("horn",center,0.39)
	_ball.visible = phase<3
	_rime.visible = phase==2
	_light.position = (center if phase==0 else ball)-X*0.82
	_light.light_color = ICE if phase>=2 else GOLD
	if phase==1:
		_ball.rotation.y = (clock-opened)*3.2
		_ball.position.y = ball.y + sin(5.81*(clock-opened))*0.127
	elif phase==2:
		_ball.position = ball
	if phase>0:
		for j in range(-5,6):
			var beat := sin(clock*6.5+j*0.765)
			var p := center+Vector3(-0.16,0.833,0.177*j)
			_line(out,p,p+Y*(0.23+0.2*beat),0.073,ICE if phase==2 else LEMON,0.94)
	else:
		for j in 13:
			_v(out,center-X*0.17+Y.rotated(X,j*TAU/13+clock*0.77)*0.557,0.073,SEA,0.99)
	if phase<3:
		_line(out,center-Y*0.44,_ball.position,0.089,BRONZE,0.28)
	else:
		for i in 48:
			var u := fposmod(i*0.218,1.0)
			var a := i*2.39
			var radius := (0.53+u*0.51)*age
			var p := ball + Vector3(-sin(a)*radius,age*(3.8+u*0.57)-age*age*1.38,cos(a)*radius)
			_v(out,p,0.094-0.023*age,ICE if i%2 else LEMON,0.96)


func _write(out: Array, clock: float, phase: int, opened: float, age: float) -> void:
	var tip := _points[0]-Y*0.516
	if phase>0:
		var elapsed := clock-opened
		var loop := fposmod(elapsed,4.12)
		var u := smoothstep(0.0,0.61,elapsed)
		for i in 2:
			var stroke := _strokes[i]
			var progress := clampf((loop-0.48-i*1.78)/1.22,0.0,1.0)
			var end := floori((stroke.size()-1)*progress)
			for j in range(end):
				_line(out,stroke[j]-X*0.071,stroke[j+1]-X*0.071,0.078,TEAL if i==0 else WINE,0.41)
			if i==0 or loop>=2.26:
				tip = tip.lerp(stroke[end]-X*0.102,u)
	else:
		for i in 13:
			var p := tip + Y*(0.437+0.91*i/13.0) + Z.rotated(Y,i*1.27-clock*2.8)*0.266
			_v(out,p,0.051,SEA,0.85)
	_pen.position = tip
	_pen.rotation.x = 0.16*cos(clock*3.6)
	_pen.visible = age<0.26
	_light.position = tip-X*0.74
	_light.light_color = GOLD.lerp(ICE,smoothstep(0.0,1.14,age))
	_bird.visible = age>0.0
	if _bird.visible:
		var f := smoothstep(0.0,1.61,age)
		_bird.position = _points[1] + Vector3(-0.53-1.62*f,0.77*f+0.109*cos(8.17*clock),-0.412*f)
		_bird.scale = Vector3.ONE*(0.11+0.94*smoothstep(0.0,0.49,age))
		for i in 2:
			_wings[i].rotation.x = (1 if i else -1)*sin(9.4*clock)*0.61
		for j in 28:
			var p := _bird.position + Y.rotated(X,j*1.41)*f*(0.78+fposmod(j*0.82,1.93))
			_v(out,p,0.061,LEMON if j%3 else SEA,0.88)
