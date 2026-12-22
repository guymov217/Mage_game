extends Node3D
## A small printing press. Static letter, rails, leaves and whale are baked
## once. Only the guides, ink and travelling paper flakes change at 24 Hz.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WOOD := Color("763040")
const VELVET := Color("202039")
const BLOT := Color("2f1c53")
const VIOLET := Color("d381ff")
const BRASS := Color("ac6236")
const GOLD := Color("ffc354")
const IVORY := Color("fff1bc")
const LEAF := Color("16857e")
const MINT := Color("70ffe5")
const FLAME := Color("ff762d")
const CUTS := [
	["11111","00100","00100","00100","00100","00100","11111"],
	["10001","11001","11001","10101","10011","10011","10001"],
	["10001","10010","10100","11000","10100","10010","10001"]
]
var m: Variant
var tile: VoxelShape
var frame: Node3D
var whale: VoxelShape
var covers: Array[VoxelShape] = []
var wings: Array[VoxelShape] = []
var fx := VoxelShape.new()
var _sample := -1
var _still := false


func _put(out: Array, p: Vector3, size: float, color: Color, energy := 0.0) -> void:
	out.append(VoxelShape.cube(p,size,color,energy,0.0 if energy>0.44 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, color: Color, energy := 0.0) -> void:
	var n := maxi(1,ceili(a.distance_to(b)/size))
	for i in n+1:
		_put(out,a.lerp(b,float(i)/n),size,color,energy)


func _part(parent: Node3D, cubes: Array, at := Vector3.ZERO) -> VoxelShape:
	var model := VoxelShape.new()
	model.set_cubes(cubes)
	parent.add_child(model)
	model.position = at
	return model


func build(relay) -> void:
	m = relay
	var prefs: Variant = Save.get_value("settings",{})
	_still = prefs is Dictionary and prefs.get("camera_motion","") in ["reduced","off"]
	var rail := []
	for j in m.track.size()-1:
		var a: Vector3 = m.track[j].slide(Y)+Y*0.056
		var b: Vector3 = m.track[j+1].slide(Y)+Y*0.056
		var side := a.direction_to(b).cross(Y)
		for s: int in [-1,1]:
			var offset := side*s*0.42
			_line(rail,a+offset,b+offset,0.083,BRASS,0.41)
			_line(rail,a+offset+Y*0.049,b+offset+Y*0.049,0.037,GOLD,0.71)
		for i in 5:
			var c := a.lerp(b,0.1+0.2*i)
			_line(rail,c-side*0.32,c+side*0.32,0.096,VELVET)
		for side_idx in 4:
			var v := Z.rotated(Y,PI*0.5*side_idx)
			_line(rail,a+v*0.14,a+v*0.31,0.083,LEAF,0.6)
	_part(self,rail)
	_stamp()
	_press()
	add_child(fx)
	pose()


func _stamp() -> void:
	var out := []
	for y in range(-4,5):
		for x in range(-4,5):
			var p := Vector3(x,y,0)*0.119
			var border := maxi(absi(x),absi(y))==4
			_put(out,p,0.133,BRASS if border else LEAF,0.24)
			if border:
				_put(out,p+Z*0.077,0.073,GOLD,0.88)
			elif absi(x)<=2 and CUTS[m.stage][3-y][x+2]=="1":
				_put(out,p+Z*0.108,0.112,IVORY,1.28)
			if absf(x)+absf(y)==8:
				_put(out,p+Z*0.112,0.119,MINT,0.91)
	tile = _part(self,out)
	if m.stage==1:
		for s: int in [-1,1]:
			var wing := []
			for j in 5:
				var root := Y*(0.22-0.11*j)
				var tip := root+X*s*(0.69-0.091*j)+Y*(0.19-0.071*j)
				_line(wing,root,tip,0.105,IVORY if j%2==0 else Color("d39149"),0.59)
				_put(wing,tip,0.118,MINT,0.91)
			wings.append(_part(tile,wing,X*s*0.50))


func _press() -> void:
	var axis: Vector3 = m.track[-2].direction_to(m.track[-1])
	frame = Node3D.new()
	add_child(frame)
	frame.transform = Transform3D(Basis(axis.cross(Y),Y,-axis),m.track[-1].slide(Y))
	var stand := []
	for i in 3:
		var w := 1.01-i*0.077
		for lane in range(-2,3):
			var p := Vector3(0,0.102+i*0.18,0.185*lane)
			_line(stand,p-X*w,p+X*w,0.19,BRASS if i==1 else VELVET,0.17)
	for s: int in [-1,1]:
		var pin := X*s*0.94-Z*0.25
		_line(stand,pin+Y*0.37,pin+Y*1.51,0.174,WOOD)
		_line(stand,pin+Z*0.108+Y*0.48,pin+Z*0.108+Y*1.48,0.063,GOLD,0.52)
		for y: float in [0.60,1.41,1.54]:
			_put(stand,pin+Y*y,0.229,BRASS,0.32)
		_put(stand,pin+Y*1.73,0.172,MINT,1.17)
		var page := []
		for j in 8:
			var p := X*s*(j+0.5)*0.105
			_line(page,p-Z*0.452,p+Z*0.452,0.115,WOOD,0.12)
			_line(page,p-Z*0.38+Y*0.086,p+Z*0.38+Y*0.086,0.095,IVORY,0.4)
			if j==7:
				_line(page,p-Z*0.42+Y*0.04,p+Z*0.42+Y*0.04,0.081,GOLD,0.84)
		for j in range(-2,3):
			var near := Vector3(s*0.12,0.142,j*0.134)
			_line(page,near,near+X*s*(0.4+0.09*cos(j)),0.033,LEAF,0.38)
		covers.append(_part(frame,page,Y*0.56-Z*0.26))
	_part(frame,stand)
	if m.stage==2:
		_whale()


func _whale() -> void:
	# A silhouette from the keeper's lost index foreshadows the Ink Vault.
	var out := []
	for j in 22:
		var k := j/21.0
		var r := 0.089+0.39*sin(pow(k,0.66)*PI)
		var p := Vector3((k-0.5)*2.66,0.26*k*k,0)
		for y in range(-4,5):
			if absi(y)*0.108>r:
				continue
			var q := p+Y*0.106*y
			var h := sqrt(maxf(r*r-0.011*y*y,0.0))*0.58
			_line(out,q-Z*h,q+Z*h,0.134,LEAF if y<=-2 else BLOT,0.24)
		if j>3 and j<19:
			_put(out,p+Vector3(0,r*0.23,r*0.59),0.062,GOLD,1.3)
	for wing: int in [-1,1]:
		for j in 4:
			var start := Vector3(1.25+j*0.095,0.26,0)
			_line(out,start,start+Vector3(0.19,0.41*wing,0),0.124,LEAF,0.54)
		_put(out,Vector3(-0.91,0.083,0.286*wing),0.117,MINT,1.67)
		_line(out,Vector3(-0.26,0,wing*0.25),Vector3(0.21,-0.29,wing*0.67),0.181,BLOT,0.46)
	whale = _part(frame,out)
	whale.visible = false


# Instance transforms belong to the same physics tick as the rail and
# its receiver. Keep the 24 Hz visual budget even on high-refresh screens.
func _physics_process(_dt: float) -> void:
	pose()


func pose() -> void:
	var now: float = m.d.clock
	var tick := floori(now*24.0)
	if tick==_sample:
		return
	_sample = tick
	var age: float = maxf(0.0,now-m.reveal) if m.reveal>=0.0 else 0.0
	var t := 0.32 if _still else now
	var landing := smoothstep(0.0,0.75,age)
	var axis: Vector3 = m.axis()
	var side := axis.cross(Y)
	tile.basis = Basis(side,Y,-axis)
	tile.position = m.tile.position+Y*(0.042*sin(t*2.71)-0.46*landing)
	tile.scale = Vector3.ONE*(1.0-0.81*landing)
	if not _still:
		var recoil := clampf(1.0-(now-float(m.rebound))/0.57,0.0,1.0)
		tile.rotate_object_local(Z,(recoil*0.23+0.035)*sin(18.0*t))
	for j in wings.size():
		wings[j].rotation.z = (2*j-1)*(0.16+0.23*sin(t*(10.0 if m.moving else 4.0)))
	for j in 2:
		covers[j].rotation.z = (2*j-1)*(1.27-1.17*landing)
	var out := []
	if m.reveal>=0.0:
		_finish(out,t,age,landing)
	else:
		if m.jammed:
			for j in 7:
				var p := tile.position+side*(j-3)*0.14-axis*0.231+Y*0.51
				var drip := 0.41+0.29*sin(t*2.1+j*3.5)
				_line(out,p,p-Y*drip,0.145,BLOT,0.29)
				_put(out,p-Y*drip,0.085,VIOLET,0.98)
		if m.tide():
			_gate(out,t,axis,side)
		if not m.moving:
			_guide(out,t,axis,side)
		else:
			for j in 13:
				var a := fposmod(j*0.39+t*0.88,1.0)
				var p := tile.position-axis*a+side*0.23*cos(j*2.4)
				_put(out,p-Y*(0.27+0.38*a),0.089-0.051*a,GOLD,1.42)
	fx.set_cubes(out)


func _guide(out: Array, t: float, axis: Vector3, side: Vector3) -> void:
	var feet: Vector3 = m.feet()+Y*0.091
	var tint := MINT if m.aligned() else GOLD
	# Two soles and their heels are distinct from the track's chevrons.
	for s: int in [-1,1]:
		var toe := feet+side*s*0.141
		_line(out,toe,toe+axis*0.142,0.141,tint,1.04)
		_put(out,toe-axis*0.162,0.108,tint,0.84)
	var start: Vector3 = m.track[m.phase].slide(Y)+Y*0.148
	var end: Vector3 = m.track[m.phase+1].slide(Y)+Y*0.148
	for j in 3:
		var p := start.lerp(end,(0.22*j+0.28+0.079*sin(t*4.62)))
		for s: int in [-1,1]:
			_line(out,p,p-axis*0.201+side*s*0.174,0.091,tint,1.06)
	var cast_from := feet+Y*1.26
	var u := fposmod(t*0.67,1.0)
	var fire: bool = m.jammed or m.gate_closed()
	var energy := FLAME if fire else (MINT if m.stage==1 else GOLD)
	if not _still:
		for i in 10:
			var k := u-i*0.028
			if k<0:
				continue
			var p := cast_from.lerp(tile.position,k)+Y*0.116*sin(k*PI)
			_put(out,p,0.116-i*0.008,energy,1.15)
	# Rehearse the gesture on the tile even when the player cannot see the
	# top-right exemplars from the corner of their eye.
	var symbol := "fire" if fire else ("air" if m.stage==1 else "earth")
	var path := GlyphShapes.build(m.d.glyph(symbol))
	var rect := Rect2(path[0],Vector2.ZERO)
	for pt in path:
		rect = rect.expand(pt)
	for j in 29:
		var a := float(j)/28.0
		var v: Vector2 = (path[roundi((path.size()-1)*a)]-rect.get_center())/maxf(1.0,maxf(rect.size.x,rect.size.y))
		var q := tile.position+Y*1.04+0.56*(side*v.x-Y*v.y)
		_put(out,q,0.058,IVORY if a<u else energy,1.03 if a<u else 0.64)


func _gate(out: Array, t: float, axis: Vector3, side: Vector3) -> void:
	var mid: Vector3 = m.track[m.phase].lerp(m.track[m.phase+1],0.55).slide(Y)
	var height := 1.0 if m.gate_closed() else 0.0
	if m.moving:
		height = 1.0 if m._blocked else 0.0
	var warning: bool = not m.moving and m.gate_time()>m.PERIOD-1.34
	for j in range(-3,4):
		var p := mid+side*j*0.174+Y*0.095
		var h := p+Y*(0.12+height*(1.5+0.095*sin(t*4+j)))
		_line(out,p,h,0.16,BLOT,0.21)
		_put(out,h+Y*0.074,0.122,VIOLET if height>0 or warning else MINT,1.4)
	if warning:
		for j in range(-3,4,2):
			var p := mid+side*j*0.174+Y*(0.48+0.15*sin(t*4))
			_put(out,p,0.093,VIOLET,1.4)


func _finish(out: Array, t: float, age: float, opening: float) -> void:
	var lift := smoothstep(0.4,1.5,age)
	for j in 24:
		var angle := t*2.5+j*2.39
		var p := Vector3(cos(angle),0.76+lift*(1.0+sin(j*4.3)),sin(angle))
		_put(out,frame.transform*p,0.035+0.048*opening,IVORY if j%2 else MINT,1.24)
	if whale:
		whale.visible = lift>0.01
		whale.scale = Vector3.ONE*maxf(0.01,lift)
		whale.position = Y*(0.81+1.35*lift)
		whale.rotation.z = -0.38+0.5*lift
		for j in 18:
			var u := fposmod(j*0.13+t*0.91,1.0)
			var q := Vector3(-0.36+u*u*0.68*(1 if j%2 else -1),2.45+sin(PI*u)*0.73,0)
			_put(out,frame.transform*q,maxf(0.006,0.074*lift),MINT,1.43)
