extends Node3D
## Cloisonné mirror stands, a faceted lamp, a tide of tiny arrows and three
## paper-finned koi. Scenery is batched once. Only arrows and fish animate.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const PEARL := Color("fff4d0")
const BLUE := Color("304671")
const JADE := Color("52dcc6")
const METAL := Color("ae683f")
const GOLD := Color("ffbd4e")
const GLASS := Color("ace6ff")
const VERMILION := Color("fc5e33")
const BLACK := Color("151529")
var m: Variant
var fittings := VoxelShape.new()
var moving := VoxelShape.new()
var _last := -1
var _orientation := -1
var _still := false


static func _cube(out: Array, p: Vector3, s: float, tint: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p,s,tint,glow,0.0 if glow>=0.5 else 1.0))


static func _bar(out: Array, p: Vector3, q: Vector3, s: float, tint: Color, glow := 0.0) -> void:
	var n := maxi(1,ceili(p.distance_to(q)/s))
	for j in n+1:
		_cube(out,p.lerp(q,float(j)/n),s,tint,glow)


func build(lesson) -> void:
	m = lesson
	var prefs: Variant = Save.get_value("settings",{})
	_still = prefs is Dictionary and prefs.get("camera_motion","") in ["off","reduced"]
	add_child(fittings)
	add_child(moving)
	pose()


func _base(out: Array, p: Vector3) -> void:
	var foot := p.slide(Y)
	for j in 3:
		var h := foot+Y*(0.08+j*0.13)
		for k in 8:
			_cube(out,h+X.rotated(Y,TAU*k/8.0)*(0.41-0.071*j),0.19,BLUE if j==1 else METAL,0.14)
	_bar(out,foot+Y*0.15,p-Y*0.51,0.22,BLUE,0.14)
	for j in 4:
		var arm := X.rotated(Y,j*PI/2.0)
		_bar(out,p-Y*0.86+arm*0.13,p-Y*0.58+arm*0.32,0.09,GOLD,0.49)
		_cube(out,p-Y*0.54+arm*0.32,0.093,JADE,0.72)


func _lamp(out: Array, p: Vector3) -> void:
	_base(out,p)
	for i in range(-6,7):
		var r := 0.36-absf(i)*0.051
		for j in 8:
			var side := X.rotated(Y,j*TAU/8.0)
			_cube(out,p+Y*i*0.09+side*r,0.106,GOLD if j%3 else PEARL,0.92)
	for s: float in [-1.0,1.0]:
		var outer := p+Z*s*0.59
		_bar(out,outer,p-Y*0.68,0.093,METAL,0.22)
		_bar(out,outer,p+Y*0.68,0.091,GOLD,0.52)
		_cube(out,outer,0.16,JADE,0.8)
	_cube(out,p+Y*0.76,0.145,PEARL,1.15)


func _mirror(out: Array, p: Vector3, n: Vector3, aligned: bool) -> void:
	_base(out,p)
	var axis := Y.cross(n)
	for u in range(-6,7):
		var limit := 8-maxi(0,absi(u)-3)
		for v in range(-limit,limit+1):
			var q := p+axis*(u*0.089)+Y*(v*0.091)
			if absi(v)==limit or absi(u)==6:
				_cube(out,q,0.123,GOLD,0.51)
			elif absi(v)==limit-1 or absi(u)==5:
				_cube(out,q,0.115,BLUE,0.13)
			elif v-u in [-5,-4,3]:
				_cube(out,q,0.105,PEARL,0.89)
			else:
				_cube(out,q,0.104,JADE if aligned else GLASS,0.35)
	for sign_i: float in [-1,1]:
		var hook := p+axis*sign_i*0.53
		_bar(out,hook,hook+axis*sign_i*0.18,0.111,METAL,0.26)
		_cube(out,hook+axis*sign_i*0.19,0.161,GOLD,0.7)
	if aligned:
		_bar(out,p+Y*0.98-Z*0.21,p+Y*0.84-Z*0.06,0.073,JADE,1.05)
		_bar(out,p+Y*0.84-Z*0.06,p+Y*1.14+Z*0.20,0.073,JADE,1.05)


func _arch(out: Array, p: Vector3) -> void:
	# A tilted pearl arch stays legible both across the room and from the side.
	var side := (X+Z).normalized() if m.stage==0 else Z
	for j in 29:
		var q := p+Y*0.2+(side*cos(PI*j/28.0)+Y*sin(PI*j/28.0))*0.83
		_cube(out,q,0.134,METAL,0.26)
		_cube(out,q-X*0.104,0.109,PEARL if j%2 else GOLD,0.95)
	for s: float in [-1.0,1.0]:
		var tip := p+side*s*0.83+Y*0.2
		var base := tip.slide(Y)+Y*0.14
		_bar(out,tip,base,0.18,BLUE,0.24)
		_bar(out,tip-X*0.112,base-X*0.112,0.041,GOLD,0.85)
		_cube(out,base,0.36,METAL,0.34)
		_cube(out,tip,0.216,JADE,0.96)
		for j in 4:
			var fin := tip+side*s*(0.038*j)+Y*(0.092*j)
			_bar(out,fin,fin+Y*(0.28-0.041*j)+side*s*(0.09+j*0.038),0.075,GOLD,0.65)
	_bar(out,p-side*0.76-Y*0.6,p+side*0.76-Y*0.6,0.129,JADE,0.51)
	_cube(out,p+Y*1.10,0.23,PEARL,1.19)


func _rebuild() -> void:
	var out := []
	_lamp(out,m.SOURCE)
	_mirror(out,m.FIRST,m.normal(0),m.aligned[0])
	if m.stage>0:
		_mirror(out,m.SECOND,m.normal(1),m.aligned[1])
	_arch(out,m.gate())
	fittings.set_cubes(out)


func _current(out: Array, p: Vector3, q: Vector3, tint: Color, time: float) -> void:
	var axis := p.direction_to(q)
	var side := axis.cross(Y)
	var count := maxi(2,floori(p.distance_to(q)/0.42))
	for i in count:
		var fraction := (i+fposmod(time*1.28,1.0))/count
		var head := p.lerp(q,fraction)+Y*0.06
		_cube(out,head,0.062,tint,0.85)
		for s: float in [-1.0,1.0]:
			_cube(out,head-axis*0.062+side*0.064*s,0.054,tint,0.81)


static func koi(out: Array, p: Vector3, axis: Vector3, time: float, scale_k := 1.0) -> void:
	var side := axis.cross(Y).normalized()*scale_k
	var up := side.cross(axis)
	var front := axis*scale_k
	for i in range(-4,5):
		var center := p+front*0.071*i+side*0.038*sin(time*6.0+i*0.7)
		var width := 2 if absi(i)<3 else 1
		for j in range(-width,width+1):
			var tint := GOLD if j>=0 else PEARL
			if i in [-2,2] and j>=0:
				tint = VERMILION
			_cube(out,center+up*0.068*j,0.085*scale_k,tint,0.81)
		for s: float in [-1.0,1.0]:
			_cube(out,center+side*s*0.069,0.081*scale_k,VERMILION if i==-1 else GOLD,0.65)
			if i==3:
				_cube(out,center+side*s*0.114+up*0.042,0.049*scale_k,BLACK)
	for s: float in [-1.0,1.0]:
		for j in 5:
			var tail := p-front*(0.32+0.055*j)+side*sin(7.0*time)*j*0.042
			_cube(out,tail+up*j*0.043*s,0.079*scale_k,PEARL if j==4 else GOLD,0.96)
			var wing := p+front*(0.07-0.048*j)+side*s*(0.09+0.045*j)
			_cube(out,wing-up*0.051,0.066*scale_k,PEARL,0.92)


func pose() -> void:
	var frame := floori(m.d.clock*24)
	if frame==_last:
		return
	_last = frame
	var rev := int(m.aligned[0])+2*int(m.aligned[1])
	if rev!=_orientation:
		_rebuild()
		_orientation = rev
	var out := []
	var t: float = 0.0 if _still else m.d.clock
	if m.completed>=0.0:
		var f := smoothstep(0.0,2.3,m.d.clock-m.completed)
		for i in (3 if m.stage==2 else 1):
			var spread := 0.0 if i==0 else (1.0 if i==1 else -1.0)
			var p: Vector3 = m.gate()+Y*f*(1.85+0.63*absf(spread))+Z*f*spread*1.26
			p += X*sin(PI*f)*1.05+Y*0.072*sin(t*4.0+i)
			koi(out,p,(Z+Y*0.19).normalized(),t+i,1.21)
	else:
		_current(out,m.SOURCE,m.FIRST,GOLD,t)
		for i in (1 if m.stage==0 else 2):
			var start: Vector3 = m.TARGETS[i+1]
			var end: Vector3 = m.SECOND if i==0 else m.EXIT
			var incoming := X if i==0 else Z
			var dir := incoming.bounce(m.normal(i))
			_current(out,start,end if m.aligned[i] else start+dir*m.MISS_RANGE,JADE if m.aligned[i] else VERMILION,t)
		if m.running:
			koi(out,m.fish,m.direction,t,1.19)
			for i in 7:
				_cube(out,m.fish-m.direction*(0.62+0.079*i)+Y*0.11*sin(t*6.0+i),0.075-0.006*i,PEARL,0.92)
		else:
			koi(out,m.SOURCE+Y*(1.18+0.074*sin(t*3.0)),Z,t)
		if m.stage==2 and m.running and m.leg<2 and not m.escaped and not m.aligned[1]:
			var rest: float = m.fish.distance_to(m.destination)
			if m.leg==0:
				rest += m.FIRST.distance_to(m.SECOND)
			var left := ceili(12.0*rest/(m.SOURCE.distance_to(m.FIRST)+m.FIRST.distance_to(m.SECOND)))
			for k in 12:
				_cube(out,m.SECOND+Y*1.08+Z*(k-5.5)*0.106,0.079,GOLD if k<left else BLUE,0.89 if k<left else 0.1)
	moving.set_cubes(out)
