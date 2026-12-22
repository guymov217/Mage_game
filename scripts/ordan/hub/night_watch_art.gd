extends Node3D
## Bookbinders' brass, cerulean enamel and a winged letter. The same paper
## silhouette marks the entrance, the launch surface and the final route.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("25234b")
const VIOLET := Color("9772ff")
const CERAMIC := Color("256681")
const DARK := Color("292033")
const RUST := Color("9a5539")
const GOLD := Color("ffbc52")
const RUBY := Color("fa4534")
const PAPER := Color("fff4cd")
const MINT := Color("78e8d6")
const LEAF := Color("6ac886")
const CRYSTAL := Color("ade8ff")
var m: Variant
var fixed := VoxelShape.new()
var moving := VoxelShape.new()
var _still := false
var _last := -1


static func _put(out: Array, p: Vector3, s: float, c: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p,s,c,glow,0.0 if glow>=0.55 else 1.0))


static func _line(out: Array, p: Vector3, q: Vector3, s: float, c: Color, glow := 0.0) -> void:
	var n := maxi(1,ceili(p.distance_to(q)/s))
	for j in n+1:
		_put(out,p.lerp(q,float(j)/n),s,c,glow)


static func _bird(out: Array, p: Vector3, b: Basis, flap: float) -> void:
	# Tapering paper wings and a wax seal. Local +X is flight direction.
	_line(out,p-b.x*0.31,p+b.x*0.25,0.155,PAPER,0.78)
	_line(out,p-b.x*0.24,p-b.x*0.5+b.y*0.22,0.108,GOLD,0.8)
	_line(out,p+b.x*0.19,p+b.x*0.46+b.y*0.314,0.098,PAPER,1.04)
	_line(out,p+b.x*0.46+b.y*0.314,p+b.x*0.64+b.y*0.26,0.069,GOLD,1.04)
	_put(out,p+b.x*0.47+b.y*0.327,0.061,DARK)
	for s: float in [-1.0,1.0]:
		var wing := b.z*s*cos(flap)+b.y*sin(flap)
		for j in 8:
			var root := p+b.x*(0.28-j*0.077)
			var edge := root+wing*(0.82-j*0.071)-b.x*0.492
			_line(out,root,edge,0.078,GOLD if j==0 else PAPER,0.92)
			if j in [1,5]:
				_put(out,edge+wing*0.055,0.067,MINT,1.05)
		_put(out,p+b.z*s*0.096-b.y*0.08,0.131,RUBY,0.74)


static func sign_at(door: HubSpot) -> void:
	var out := []
	for s: float in [-1.0,1.0]:
		var foot := Z*s*0.986-Y*1.19
		var top := foot+Y*2.95
		_line(out,foot,top,0.088,GOLD,0.64)
		for h: float in [0.16,1.57,2.8]:
			var lamp := foot+Y*h
			_line(out,lamp-Y*0.155,lamp+Y*0.151,0.182,MINT,0.93)
			_put(out,lamp+Y*0.208,0.139,GOLD,0.91)
		_line(out,top,Y*2.01,0.079,GOLD,0.77)
	_bird(out,Y*0.67,Basis(Y,0.77),0.54)
	var crest := VoxelShape.new()
	door.add_child(crest)
	crest.set_cubes(out)
	if DisplayServer.get_name()=="headless":
		return
	var sign := Label3D.new()
	door.add_child(sign)
	sign.position = Y*1.4+X*0.11
	sign.rotation.y = PI*0.5
	sign.modulate = PAPER
	sign.outline_modulate = DARK
	sign.outline_size = 14
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.shaded = false
	sign.font = HubFonts.face(true)
	sign.font_size = HubFonts.size_for(49)
	sign.text = Loc.t("Nera's night watch")
	var w := sign.font.get_string_size(sign.text,HORIZONTAL_ALIGNMENT_CENTER,-1,sign.font_size).x
	sign.pixel_size = minf(0.0064,1.88/maxf(1.0,w))


func build(route) -> void:
	m = route
	add_child(fixed)
	add_child(moving)
	var settings: Variant = Save.get_value("settings",{})
	_still = settings is Dictionary and settings.get("camera_motion","normal") in ["reduced","off"]
	var out := []
	if m.exam:
		_conservatory(out)
	elif m.river:
		_press_room(out)
	else:
		_launch(out)
	fixed.set_cubes(out)
	pose()


func _legs(out: Array, p: Vector3, side: float) -> void:
	for s: float in [-1.0,1.0]:
		var corner := p+Z*side*s
		_line(out,corner.slide(Y)+Y*0.08,corner,0.148,RUST,0.17)
		_put(out,corner.slide(Y)+Y*0.138,0.24,CERAMIC,0.34)
		_put(out,corner,0.204,GOLD,0.51)
	_line(out,p-Z*side,p+Z*side,0.126,RUST,0.32)


func _press_room(out: Array) -> void:
	var tray: Vector3 = m.PRESS-Y*0.6
	_legs(out,tray,0.735)
	for s: float in [-1.0,1.0]:
		var foot := tray+Z*s*0.73
		_line(out,foot,foot+Y*1.29,0.156,CERAMIC,0.29)
		_put(out,foot+Y*1.35,0.202,GOLD,0.53)
		# Brass rails along both edges of the channel.
		var near: Vector3 = m.MAP.slide(Y)+Y*0.085+Z*s*0.375
		var far: Vector3 = m.SOURCE+Y*0.085+Z*s*0.375
		_line(out,near,far,0.135,RUST,0.32)
		for j in 6:
			var v := near.lerp(far,(j+1.0)/7.0)
			_put(out,v+Y*0.088,0.095,GOLD,0.91)
	_line(out,tray+Y*1.25-Z*0.716,tray+Y*1.25+Z*0.716,0.127,RUST,0.32)
	for row in 4:
		var v := tray+Y*(1.31+0.09*row)
		_line(out,v-Z*(0.51-row*0.083),v+Z*(0.51-row*0.083),0.095,GOLD,0.63)
	var pipe: Vector3 = m.SOURCE
	_line(out,pipe+Y*0.158,pipe+Y*1.13,0.265,CERAMIC,0.39)
	_line(out,pipe+Y*1.08,pipe+Y*1.08-X*0.51,0.249,CERAMIC,0.36)
	_line(out,pipe+Y*1.11-X*0.48,pipe+Y*0.77-X*0.48,0.234,GOLD,0.43)
	_put(out,pipe+Y*1.29,0.285,RUST,0.45)
	for j in 8:
		var v: Vector3 = m.MAP+X*(0.052*j-0.208)-Y*0.36
		_line(out,v-Z*0.438,v+Z*0.438,0.084,PAPER,0.58)


func _stream(out: Array, t: float) -> void:
	var closed: bool = m.holding>=0.0
	var drain := clampf((m.d.clock-m.holding)*1.72,0.0,1.0) if closed else 0.0
	var width: float = 1.0-smoothstep(0.51,1.0,drain)
	if width>0.015:
		var outlet: Vector3 = m.SOURCE-X*0.48
		_line(out,outlet+Y*0.774,outlet+Y*0.126,0.106,VIOLET,0.64)
		var start_x: float = m.block_x if closed else m.MAP.x
		for i in 26:
			var x := lerpf(start_x,outlet.x,float(i)/25.0)
			var v := Vector3(x,0.115+0.016*sin(4.0*t+i*0.93),outlet.z)
			_line(out,v-Z*0.214,v+Z*0.214,0.192*maxf(0.45,width),INK,0.41)
		for i in 12:
			var f := fposmod(float(i)/12.0+t*0.217,1.0)
			var v := Vector3(lerpf(outlet.x,start_x,f),0.232,outlet.z)
			for s in [-1,1]:
				_line(out,v,v+X*0.104+Z*s*0.105,0.049,VIOLET,1.16)
	if not closed:
		for i in 5:
			var p: Vector3 = m.GRATE+X*(i-2)*0.52+Y*0.226
			_line(out,p-Z*0.39,p+Z*0.39,0.064,GOLD,1.17)
	var cool: bool = m.completed>=0.0
	var center: Vector3 = m.PRESS
	for j in range(-4,5):
		var half := 0.41-0.053*maxi(0,absi(j)-2)
		var v := center+Y*j*0.104
		_line(out,v-Z*half,v+Z*half,0.126,MINT if cool else RUBY,0.66)
	if not cool:
		for j in 11:
			var q := fposmod(t*0.89+j/11.0,1.0)
			_put(out,center-X*0.177+Y*(0.12+q*0.53)+Z*sin(2.32*j)*0.36,0.081*(1.1-q),GOLD,0.9)
	else:
		var f := smoothstep(0.0,1.65,m.d.clock-m.completed)
		var p: Vector3 = m.MAP.lerp(center+Y*1.25,f)+Y*0.65*sin(PI*f)
		_bird(out,p,Basis(Y,-0.98),0.34+sin(t*4.0)*0.26)


func _launch(out: Array) -> void:
	var kettle: Vector3 = m.BOILER
	_legs(out,kettle-Y*0.43,0.534)
	for j in range(-4,4):
		var h := 0.54-0.035*absi(j+1)
		var center := kettle+Y*j*0.102
		_line(out,center-Z*h,center+Z*h,0.121,GOLD if j==3 else CERAMIC,0.33)
	for s: float in [-1.0,1.0]:
		var port: Vector3 = m.ARCH+Z*s*1.42
		_line(out,port.slide(Y)+Y*0.08,port+Y*0.29,0.21,RUST,0.28)
		_line(out,port+Y*0.29,m.ARCH+Y*1.32,0.167,GOLD,0.72)
		for j in 6:
			var v := port+Y*(0.09-0.27*j)
			_put(out,v-X*0.117,0.115,MINT,1.05)
		var ear := kettle+Z*s*0.5
		_line(out,ear,ear+Z*s*0.277+Y*0.38,0.095,GOLD,0.72)
		_line(out,ear+Z*s*0.275+Y*0.38,ear+Y*0.27,0.078,GOLD,0.83)
		var outer: Vector3 = m.FEET+Z*s*0.373+Y*0.074
		_line(out,outer-X*0.49,outer+X*0.49,0.056,RUST,0.39)
	_put(out,kettle-X*0.135,0.302,GOLD,0.71)
	_put(out,kettle-X*0.295,0.165,PAPER,1.18)
	_put(out,m.ARCH+Y*1.39,0.261,MINT,1.03)


func _flight(out: Array, t: float) -> void:
	var p: Vector3 = m.BOILER+Y*0.57
	if m.phase==0:
		for i in range(-3,4):
			_line(out,p+X*i*0.069-Z*0.421,p+X*i*0.069+Z*0.421,0.087,PAPER,0.68)
		return
	var rising := smoothstep(0.0,m.LIFT,m.d.clock-m.opened) if m.phase==1 else 1.0
	p = p.lerp(m.WING,rising)+Y*sin(PI*rising)*0.85
	for i in 14:
		var f := fposmod(i/14.0+t*0.64,1.0)
		var w: Vector3 = m.BOILER+Y*(0.39+f*1.29)+Z*sin(t*4+i)*0.27
		_put(out,w,0.091+0.05*f,CRYSTAL,0.83)
	if m.completed<0.0:
		for s: float in [-1.0,1.0]:
			var shoe: Vector3 = m.FEET+Y*0.058+Z*s*0.176
			var hue := MINT if m.close() else GOLD
			_line(out,shoe,shoe+X*0.232,0.149,hue,1.1)
			_put(out,shoe-X*0.166,0.133,hue,1.12)
			for j in 4:
				var arrow: Vector3 = m.FEET+X*(0.754+0.54*j)+Y*0.074
				_line(out,arrow,arrow-X*0.141+Z*s*0.166,0.066,hue,1.14)
	else:
		var f := smoothstep(0.0,1.87,m.d.clock-m.completed)
		p = p.lerp(m.ARCH+X*1.55,f)+Y*sin(f*PI)*0.54
		for i in 9:
			var tail := p-X*(0.382+0.126*i)+Y*sin(t*2.71+i)*0.14
			_put(out,tail,0.123-i*0.009,MINT,1.07)
	_bird(out,p,Basis.IDENTITY,0.34+sin(4.2*t)*0.26)


func _conservatory(out: Array) -> void:
	for s: float in [-1.0,1.0]:
		for j in 3:
			var foot := Vector3(s*1.42,0,-0.61*j)
			var corner := foot+Y*1.98
			_line(out,foot+Y*0.095,corner,0.125,CERAMIC,0.39)
			_line(out,corner,corner-X*s*1.42+Y*0.84,0.094,MINT,0.94)
		for j in 6:
			var v := Vector3(s*1.36,0.27*j+0.14,-0.37)
			_put(out,v,0.157,GOLD,0.72)
	_line(out,Y*2.83,Y*2.83-Z*1.22,0.134,GOLD,0.78)


func _garden(out: Array,t: float) -> void:
	var grow := smoothstep(0.0,1.42,m.d.clock-m.completed)
	for i in 7:
		var row := Vector3((i-3)*0.296,0,-0.56)
		var flower := row+Vector3(sin(t+i)*0.055,0.1+grow*(0.69+0.38*sin(i*2.8)),0)
		_line(out,row,flower,0.061,LEAF,0.73)
		for j in 5:
			var rad := TAU*j/5.0
			_put(out,flower+Vector3(cos(rad),sin(rad),0)*0.104*grow,0.085,MINT if i%2 else PAPER,1.09)
		_put(out,flower+Z*0.05,0.097,GOLD,0.85)
	_bird(out,Y*(1.94+0.112*sin(2.1*t)),Basis(Y,0.67),0.42+0.34*sin(t*4.5))


func pose() -> void:
	var frame := floori(m.d.clock*24)
	if frame==_last:
		return
	_last = frame
	var t: float = 0.0 if _still else m.d.clock
	var out := []
	if m.exam:
		_garden(out,t)
	elif m.river:
		_stream(out,t)
	else:
		_flight(out,t)
	moving.set_cubes(out)
