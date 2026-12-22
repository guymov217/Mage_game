extends Node3D
## Two gilded aeolian harps, a rack of tuned storm bells and Lio's kite.
## Z is screen-right when approaching the instruments from the spawn.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BRASS := Color("b36c36")
const GOLD := Color("ffda72")
const ICE := Color("9ae1ff")
const LAPIS := Color("22436f")
const MARBLE := Color("bdd9dd")
const MINT := Color("7cffe3")
const PAPER := Color("fff5cd")
const VIOLET := Color("7d4aaf")
const PEACH := Color("ff7943")
var m: Variant
var moving := VoxelShape.new()
var bells: Array[VoxelShape] = []
var voice: Array[AudioStreamPlayer3D] = []
var _still := false
var _last := -1


static func _put(out: Array, p: Vector3, s: float, tint: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p,s,tint,glow,0.0 if glow>0.51 else 1.0))


static func _line(out: Array, a: Vector3, b: Vector3, s: float, tint: Color, glow := 0.0) -> void:
	var n := maxi(1,ceili(a.distance_to(b)/s))
	for j in n+1:
		_put(out,a.lerp(b,float(j)/n),s,tint,glow)


static func _rim(out: Array, center: Vector3, radius: float, s: float, tint: Color, glow := 0.0) -> void:
	var n := ceili(TAU*radius/s)
	for j in n:
		_put(out,center+X.rotated(Y,j*TAU/n)*radius,s,tint,glow)


func _mount(out: Array, pos: Vector3) -> VoxelShape:
	var model := VoxelShape.new()
	add_child(model)
	model.set_cubes(out)
	model.position = pos
	return model


func build(lesson) -> void:
	m = lesson
	var prefs: Variant = Save.get_value("settings",{})
	_still = prefs is Dictionary and prefs.get("camera_motion","") in ["off","reduced"]
	var fixed := []
	if m.tuning:
		for place: Vector3 in m.HARP:
			_harp(fixed,place)
	else:
		_rack(fixed)
	_mount(fixed,Vector3.ZERO)
	add_child(moving)
	pose()


func _harp(out: Array, p: Vector3) -> void:
	var foot := p.slide(Y)
	for j in 3:
		_rim(out,foot+Y*(0.089+0.13*j),0.64-0.117*j,0.163,BRASS if j==1 else LAPIS,0.13)
	for i in range(-3,4):
		var peg := p+Z*0.142*i+X*0.23
		_line(out,peg-Y*0.68,peg+Y*(0.69+i*0.069),0.029,ICE,0.81)
		_put(out,peg-Y*0.69,0.092,GOLD,0.76)
	for s: float in [-1.0,1.0]:
		var base := foot+Z*s*0.49+Y*0.30
		var elbow := p+Z*s*0.82+Y*0.36
		var point := p+Z*s*0.73+Y*1.06
		_line(out,base,elbow,0.137,BRASS,0.19)
		_line(out,base-X*0.08,elbow-X*0.08,0.058,GOLD,0.51)
		_line(out,elbow,point,0.126,LAPIS,0.27)
		for q in [base,elbow,point]:
			_put(out,q,0.191,BRASS,0.33)
			_put(out,q-X*0.123,0.092,MINT,0.98)
		_line(out,p-Y*0.57,base,0.129,BRASS)
		for j in 4:
			var plume := point-Z*s*0.054*j-Y*0.055*j
			_line(out,plume,plume+Z*(0.36-0.063*j)*s+Y*0.31,0.079,PAPER,0.77)
	_line(out,p+Y*0.48-Z*0.69+X*0.17,p+Y*1.02+Z*0.69+X*0.17,0.113,BRASS)
	for j in 60:
		var a := PI*(j-30)/30.0
		var in_arc: bool = absf(a)<=m.GOLD
		var dir := Y.rotated(X,a)
		_put(out,p+dir*0.68-X*0.19,0.098 if in_arc else 0.068,GOLD if in_arc else LAPIS,1.06 if in_arc else 0.42)
		if j%5==0:
			_put(out,p+dir*0.589-X*0.22,0.054,PAPER if in_arc else MARBLE,0.57)
	_put(out,p-X*0.31,0.27,BRASS,0.36)
	_put(out,p-X*0.454,0.115,PAPER,1.17)


func _rack(out: Array) -> void:
	var rail: Vector3 = m.STAFF-Y*0.58
	for side: float in [-1.0,1.0]:
		var q := rail+Z*side*3.65
		var base := q.slide(Y)
		_line(out,base+Y*0.10,q,0.23,LAPIS,0.13)
		_line(out,base+Y*0.32-X*0.14,q-X*0.14,0.065,GOLD,0.59)
		_line(out,q-Y*0.85,q-Z*side*0.85,0.135,BRASS,0.18)
		for i in 3:
			_rim(out,base+Y*(0.079+0.12*i),0.42-0.09*i,0.161,BRASS if i%2==1 else LAPIS,0.18)
		_put(out,q+Y*0.18,0.29,GOLD,0.42)
		_put(out,q+Y*0.43,0.20,ICE,1.24)
	_line(out,rail+Z*3.71,rail-Z*3.71,0.23,BRASS,0.16)
	_line(out,rail+Z*3.71-X*0.13,rail-Z*3.71-X*0.13,0.071,GOLD,0.79)
	_line(out,m.STAFF+Z*1.55,m.STAFF-Z*1.55,0.4,LAPIS,0.24)
	for i in 3:
		var place: Vector3 = m.BELLS[i]
		var anchor := place+Y*0.84
		_line(out,anchor,Vector3(rail.x,rail.y,place.z),0.092,GOLD,0.64)
		var bowl := []
		for j in 10:
			var r := 0.26+0.042*i+0.0037*j*j
			var seam := j in [0,3,8,9]
			_rim(bowl,-Y*(0.13+j*0.134),r,0.14,GOLD if seam else BRASS,0.72 if seam else 0.16)
		_line(bowl,Vector3.ZERO,-Y*1.44,0.113,LAPIS)
		_put(bowl,-Y*1.51,0.25,ICE,0.98)
		_mark(bowl,-Y*0.84-X*0.557,i,PAPER,0.18)
		bells.append(_mount(bowl,anchor))
		if DisplayServer.get_name()!="headless":
			var clips := SoundBank.files_of("cast.perfect")
			if not clips.is_empty():
				var sounder := AudioStreamPlayer3D.new()
				sounder.bus = 'SFX'
				sounder.stream = SoundBank.stream(clips[0])
				sounder.pitch_scale = [0.75,1.0,1.265][i]
				sounder.volume_db = -9.0
				sounder.unit_size = 5.0
				sounder.max_distance = 23.0
				add_child(sounder)
				sounder.position = place
				voice.append(sounder)


func sound(i: int) -> void:
	if i>=0 and i<voice.size():
		voice[i].play()


# The same count of ivory notes appears on the bell and the staff. Colour
# and pitch are redundant cues. A frozen-motion player sees the whole phrase.
static func _mark(out: Array, p: Vector3, i: int, c: Color, size: float) -> void:
	for j in i+1:
		var off := Z*(float(j)-i*0.5)*size*1.41
		_put(out,p+off+X*0.044,size*1.21,LAPIS,0.31)
		_put(out,p+off-X*0.058,size*0.89,c,1.36)


func pose() -> void:
	var frame := floori(m.d.clock*24.0)
	if frame==_last:
		return
	_last = frame
	var parts := []
	var age: float = m.d.clock
	var t := 0.0 if _still else age
	if m.tuning:
		_vanes(parts,t)
	else:
		_performance(parts,t)
	if m.completed>=0.0:
		var u := 1.0 if _still else smoothstep(0.0,1.81,age-m.completed)
		for j in 27:
			var thread := Z.rotated(Y,j*2.399)
			var at := thread*(0.46+u*1.72)+Y*(1.1+u*(1.35+1.05*sin(1.63*j)))
			_put(parts,at,0.057 if j%2==0 else 0.091,PAPER if j%2==0 else MINT,1.47)
	moving.set_cubes(parts)


func _vanes(out: Array, t: float) -> void:
	for i in 2:
		var p: Vector3 = m.HARP[i]-X*0.28
		var frozen: bool = i<m.round_i
		var current: bool = i==m.round_i
		var lit: bool = frozen or (current and m.gold(m.d.clock))
		var angle := 0.0 if frozen else PI
		if current and m.spinning:
			if _still:
				angle = 0.0 if lit else PI
			else:
				angle = m.angle(m.d.clock)
		var needle := Y.rotated(X,angle)
		var colour := MINT if lit else (PAPER if current else MARBLE)
		for j in 4:
			var v := needle.rotated(X,j*PI*0.5)
			var normal := v.rotated(X,PI*0.5)
			_line(out,p+v*0.11,p+v*0.46,0.066,BRASS,0.42)
			_line(out,p+v*0.28,p+v*0.45+normal*0.155,0.092,ICE if frozen else VIOLET,0.59)
		_line(out,p-X*0.121,p-X*0.121+needle*0.60,0.085,colour,1.65)
		_put(out,p-X*0.121+needle*0.621,0.143,colour,1.75)
		if frozen or lit:
			for k in 9:
				_put(out,p+Y.rotated(X,(k-4)*0.246)*0.819,0.079,ICE if frozen else MINT,1.45)
	if m.round_i>=2 or m.spinning:
		return
	var axis: Vector3 = m.axis()
	var side := axis.cross(Y)
	var feet: Vector3 = m.feet()+Y*0.052
	for signum: float in [-1.0,1.0]:
		var foot := feet+side*signum*0.217
		_line(out,foot-axis*0.195,foot+axis*0.07,0.132,MINT,1.01)
		_put(out,foot+axis*0.204,0.158,MINT,1.21)
		for j in 3:
			var q := feet+axis*(0.71+j*0.29)
			_line(out,q,q-axis*0.144+side*0.155*signum,0.062,GOLD,0.94+0.25*cos(j*2-t*5.1))


func _performance(out: Array, t: float) -> void:
	var order: Array = m.phrase()
	var on: int = m.sounding()
	var step: int = order[on] if on>=0 else -1
	for j in order.size():
		var place: Vector3 = m.STAFF-X*0.211+Z*((j-(order.size()-1)*0.5)*1.04)
		var tint := MINT if j<m.note_i or m.completed>=0.0 else (GOLD if j==on else PAPER)
		_mark(out,place,order[j],tint,0.197)
		if j==m.note_i and m.completed<0.0:
			_line(out,place-Z*0.31-Y*0.28,place+Z*0.31-Y*0.28,0.055,MINT,1.12)
		if j==on:
			_line(out,place-Z*0.31+Y*0.31,place+Z*0.31+Y*0.31,0.07,GOLD,1.40)
	for i in 3:
		var ring: float = m.d.clock-m.struck_at
		var note := i==step
		var tapped: bool = i==m.last and ring<0.7
		bells[i].rotation.x = 0.0 if _still else (0.166*sin(12.1*ring)*(1.0-ring/0.7) if tapped else (0.12*sin(t*9.0) if note else 0.0))
		if not tapped and not note:
			continue
		var paint := GOLD if note else MINT
		if tapped and m.replay==m.struck_at:
			paint = PEACH
		var p: Vector3 = m.BELLS[i]
		_rim(out,p-Y*0.631,0.82,0.087,paint,1.27)
		for j in 11:
			var glow := fposmod(t*0.96+j*0.63,1.0)
			_put(out,p+Z.rotated(Y,j*2.40)*0.86+Y*(glow-0.33),0.057,paint,1.24)


static func kite() -> Array:
	var out := []
	for row in range(-8,7):
		var span := 6-floori(absf(row)*(0.75 if row<0 else 1.0))
		for col in range(-span,span+1):
			var edge := absi(col)==span or col==0 or row==0
			var paper := PEACH if row*col<0 else LAPIS
			var p := Vector3(0.025*absi(col),0.114*row,0.112*col)
			_put(out,p,0.118,GOLD if edge else paper,0.87 if edge else 0.44)
			if absi(col)==2 and row==2:
				_put(out,p-X*0.1,0.109,MINT,1.59)
	for i in 17:
		var p := Vector3(0.031*i,-0.93-0.064*i,0.375*sin(0.32*i))
		_put(out,p,0.079,PAPER,0.83)
		if i%4==1:
			for s: int in [-1,1]:
				_put(out,p+Z*s*0.115,0.136,PEACH if i%8==1 else MINT,1.27)
	return out


static func squall(p: Vector3, to: Vector3, half: float, width: float, firing: bool, left: float, still: bool) -> Array:
	var out := []
	var tint := PAPER if firing else GOLD
	var k := 0.5 if still else 1.0-left
	var track := p+Y*0.065
	for side: int in [-1,1]:
		var q := track+X*side*width
		for j in 21:
			var at := q+to*(j*0.1-1.0)*half
			_put(out,at,0.109 if left>0.42 else 0.144,tint,1.09)
		for j in 5:
			var place := track+to*(j-2)*half*0.421
			_line(out,place,place-to*0.23+X*side*0.327,0.097,ICE,1.58)
	for i in 3:
		var root := track+X*(i-1)*0.62
		var start := root+to*half*(k*2.0-1.0 if firing else -1.0)
		for j in 14:
			var v := j/13.0
			var plume := start-to*(0.03+0.39*sin(v*PI))+Y*v*(1.28+0.24*sin(i*1.75+k))
			_put(out,plume,0.085+v*0.038,MINT if firing else ICE,1.54)
			if j%3==1:
				_line(out,plume,plume-to*0.29+Y*0.131,0.079,PAPER,0.88)
	return out
