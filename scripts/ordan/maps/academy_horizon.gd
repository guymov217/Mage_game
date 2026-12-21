extends Node3D
## Beyond the Academy Ward. One opaque, unlit batch for stone, pennants,
## pines and windows. All positions use the hub's physical metres, north = -Z.

const HEART := Vector3(-6,0,-25)
const UP := Vector3.UP
const STONE := Color("1c2845")
const BAND := Color("354566")
const ROOF := Color("141e38")
const SLATE := Color("324c70")
const COPPER := Color("c08b62")
const CANDLE := Color("ffb058")
const PEARL := Color("ffdb95")
const PINE := Color("12203a")
const TWILIGHT := [
	[329.0,73.0,Color("46527a"),Color("696487")],
	[222.0,43.0,Color("333e63"),Color("59608c")],
	[153.0,21.0,Color("1e3050"),Color("414e72")],
]
# Compass bearing, distance from the ward centre, scale, secondary turret.
# Deliberate gaps through the NE horizon under the moon and between districts.
const SPIRES := [
	[-163,121,0.68,false], [-155,113,1.04,true], [-131,122,0.72,false],
	[-107,124,0.91,true], [-98,108,0.58,false], [-73,135,1.13,true],
	[-57,118,0.76,false], [-44,132,1.11,true], [-34,108,0.68,false],
	[-12,118,0.83,true], [14,117,0.72,false], [29,123,1.08,true],
	[61,117,0.64,false], [70,115,0.90,true], [94,126,0.66,false],
	[117,118,1.12,true], [128,114,0.73,false], [149,131,0.87,true],
	[172,112,0.62,false],
]

var _vertices := PackedVector3Array()
var _inks := PackedColorArray()
var _marks := PackedVector2Array()
var _rng := RandomNumberGenerator.new()


func build(e: Environment) -> void:
	var dome := Sky.new()
	var air := ShaderMaterial.new()
	air.shader = preload("res://scripts/ordan/maps/academy_horizon_sky.gdshader")
	dome.sky_material = air
	dome.process_mode = Sky.PROCESS_MODE_REALTIME
	e.sky = dome
	_rng.seed = 117503
	for k in TWILIGHT.size():
		_peaks(k)
	_pine_belt()
	for spire: Array in SPIRES:
		var direction := Vector3.FORWARD.rotated(UP,-deg_to_rad(float(spire[0])))
		var p := HEART+direction*float(spire[1])
		var s := float(spire[2])
		var side := direction.cross(UP)
		_tower(p,s,direction,true)
		if spire[3]:
			var q := p+side*(13.0*s)
			_tower(q,s*0.63,direction,false)
			_arcade(p,q,s)
	_hamlets()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_COLOR] = _inks
	arrays[Mesh.ARRAY_TEX_UV] = _marks
	var batch := ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scripts/ordan/maps/academy_horizon_ink.gdshader")
	var view := MeshInstance3D.new()
	view.name = "TheHighValley"
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.mesh = batch
	view.material_override = paint
	add_child(view)
	_vertices.clear()
	_inks.clear()
	_marks.clear()


func _v(p: Vector3, ink: Color, mark := Vector2.ZERO) -> void:
	_vertices.append(p)
	_inks.append(ink)
	_marks.append(mark)


func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color,mark := Vector2.ZERO) -> void:
	var ink := color.srgb_to_linear()
	_v(a,ink,mark)
	_v(b,ink,mark)
	_v(c,ink,mark)


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color,mark := Vector2.ZERO) -> void:
	_tri(a,b,c,color,mark)
	_tri(a,c,d,color,mark)


func _peaks(k: int) -> void:
	var profile: Array = TWILIGHT[k]
	var radius := float(profile[0])
	var high := float(profile[1])
	var rock: Color = profile[2]
	var mist: Color = profile[3]
	var ridge := PackedVector3Array()
	var count := 281
	for j in count:
		var a := j*TAU/count
		var fold := cos(8*a+1.9*k)*0.19+sin(15*a+2.3*k)*0.15+cos(29*a+0.5*k)*0.11
		var height := high*(0.76+fold+_rng.randf_range(-0.105,0.105))
		var v := Vector3.FORWARD.rotated(UP,-a)
		ridge.append(HEART+v*radius+UP*height)
	for j in count:
		var a := ridge[j]
		var b := ridge[(j+1)%count]
		var lo := Vector3(a.x,-2,a.z)
		var hi := Vector3(b.x,-2,b.z)
		# Mist gathers at the foot of the crags.
		var tint := rock.lerp(mist,0.10 if a.y>b.y else 0.02)
		var dark := tint.srgb_to_linear()
		var pale := mist.srgb_to_linear()
		_v(lo,pale)
		_v(a,dark)
		_v(b,dark)
		_v(lo,pale)
		_v(b,dark)
		_v(hi,pale)
		if k==0 and maxf(a.y,b.y)>high*0.82:
			# Broken slivers of snow catch the last light along the saddle.
			var offset := (HEART-lo).normalized()*0.23
			var edge := a.lerp(b,_rng.randf_range(0.16,0.85))
			edge.y -= _rng.randf_range(2.4,8.0)
			_tri(a+offset,b+offset,edge+offset,mist.lightened(0.14 if a.y>b.y else 0.055))


func _pine_belt() -> void:
	# Both ellipses clear the corners of the rectangular ward.
	for layer in 2:
		var prev := Vector3.ZERO
		var first := Vector3.ZERO
		for j in 147:
			var a := j*TAU/146
			var p := HEART+Vector3((69+21*layer)*sin(a),0,-(88+21*layer)*cos(a))
			p.y = 1.4+layer*1.7+absf(cos(a*7.0+layer))*2.4+_rng.randf_range(0,1.4)
			if j==0:
				first = p
			if j==146:
				p = first
			var tint := PINE.lerp(BAND,0.31*layer)
			if j>0:
				_quad(prev-UP*12,prev,p,p-UP*12,tint)
			prev = p
			if j==146 or _rng.randf()<0.14:
				continue
			var h := _rng.randf_range(4.3,12.5)
			var side := Vector3(cos(a),0,sin(a))
			for b in 3:
				var w := h*(0.22-b*0.041)
				var tip := p+UP*(h*(0.38+0.31*b))
				var root := p+UP*(h*(-0.21+0.29*b))
				_tri(root-side*w,tip,root+side*w,tint)
				_tri(root-Vector3.FORWARD*w,tip,root+Vector3.FORWARD*w,tint)


# Each frustum is a course of octagonal stone or a flare of slate tiles.
func _course(p: Vector3, s: float, a: float, b: float, r: float, top: float, tint: Color) -> void:
	for j in 8:
		var n := Vector3.FORWARD.rotated(UP,j*TAU/8)
		var m := n.rotated(UP,TAU/8)
		var z := (0.5 + 0.5*n.x)*0.084
		_quad(p+s*(a*UP+r*n),p+s*(b*UP+top*n),p+s*(b*UP+top*m),p+s*(a*UP+r*m),tint.lightened(z))


func _tower(p: Vector3, s: float, outer: Vector3, flag: bool) -> void:
	_course(p,s,-1,20,4.3,3.75,STONE)
	_course(p,s,18.8,20.2,3.87,4.68,BAND)
	_course(p,s,20.2,21.2,4.68,4.68,ROOF)
	_course(p,s,21.2,26.4,4.6,4.6,STONE)
	_course(p,s,26.4,27.0,4.65,5.32,COPPER)
	_course(p,s,27.0,28.0,5.55,5.5,ROOF)
	_course(p,s,28.0,31.4,5.5,3.34,SLATE)
	_course(p,s,31.4,32.3,3.59,3.14,ROOF)
	_course(p,s,32.3,37.7,3.14,1.68,STONE)
	_course(p,s,37.7,38.0,1.85,1.73,COPPER)
	_course(p,s,38.0,45.3,1.73,0.08,ROOF)
	for j in 8:
		var n := Vector3.FORWARD.rotated(UP,(j+0.5)*TAU/8)
		if n.dot(outer)>0.59:
			continue
		var side := n.cross(UP)
		for k in [-1,1]:
			_lancet(p+(UP*22.14+n*4.29+side*0.79*k)*s,side,s,_rng.randf()>0.16)
		for k in 2:
			var y := 10.2+k*4.7
			_lancet(p+(UP*y+n*(4.04-y*0.024))*s,side,s*0.92,_rng.randf()>0.41)
	if flag:
		_course(p,s,44,50,0.12,0.11,COPPER)
		_pennant(p+UP*49.7*s,outer.cross(UP),s)


func _lancet(p: Vector3, side: Vector3, s: float, lit: bool) -> void:
	var ink := (PEARL if _rng.randf()<0.34 else CANDLE) if lit else ROOF
	var mark := Vector2(1.0,_rng.randf_range(0,TAU)) if lit else Vector2.ZERO
	var dx := side*0.42*s
	var q := p+UP*2.01*s
	_quad(p-dx,p+dx,q+dx,q-dx,ink,mark)
	_tri(q-dx,q+UP*0.81*s,q+dx,ink,mark)


func _pennant(p: Vector3, side: Vector3, s: float) -> void:
	var phase := _rng.randf_range(0,TAU)
	var ink := Color("e98f59").srgb_to_linear()
	var edge := Color("ffd695").srgb_to_linear()
	for j in 5:
		var t := j/5.0
		var u := (j+1)/5.0
		var a := p+side*(7.6*t*s)
		var b := p+side*(7.6*u*s)
		var low := a-UP*s*(2.72-2.6*t)
		var high := b-UP*s*(2.72-2.6*u)
		var x := Vector2(2.0+t,phase)
		var y := Vector2(2.0+u,phase)
		_v(a,edge,x)
		_v(low,ink,x)
		_v(b,edge,y)
		_v(low,ink,x)
		_v(high,ink,y)
		_v(b,edge,y)


func _arcade(a: Vector3, b: Vector3, s: float) -> void:
	var top := a+UP*12*s
	var end := b+UP*12*s
	var arch := [5.8,5.2,3.6,2.3,1.6,2.3,3.6,5.2,5.8]
	for j in 8:
		var p := top.lerp(end,j/8.0)
		var q := top.lerp(end,(j+1)/8.0)
		_quad(p,p-UP*float(arch[j])*s,q-UP*float(arch[j+1])*s,q,STONE)
	_quad(top,end,end+UP*s*0.34,top+UP*s*0.34,COPPER)


func _hamlets() -> void:
	# A few peaked dormitories on the lower ridge, with the occasional lit attic.
	for j in 42:
		var a := (j+_rng.randf_range(-0.33,0.33))*TAU/42
		var away := Vector3.FORWARD.rotated(UP,a)
		var side := away.cross(UP)
		var p := HEART+away*_rng.randf_range(96,124)
		var s := _rng.randf_range(0.63,1.34)
		var eave := p+UP*9.6*s
		var w := side*5.2*s
		_quad(p-w,p+w,eave+w,eave-w,STONE)
		_tri(eave-w,eave+w,eave+UP*5.1*s,SLATE)
		for k in range(-1,2):
			_lancet(p+side*2.78*k*s+UP*6.2*s-away*0.09,side,s*0.8,_rng.randf()>0.42)
