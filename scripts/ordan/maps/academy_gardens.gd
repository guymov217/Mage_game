extends Node3D
## Unraised paths through the orchards and tower districts. Coordinates on
## the gardener's plan are (east,north), like AcademyHub and AcademyLife.
## Four opaque batches, no physics, added lights or per-frame script work.

const UP := Vector3.UP
const ILLUMINATED := Vector2(0,1)
const SANDSTONE := [Color("535d79"),Color("48566d"),Color("55607b"),Color("404e67"),Color("485872")]
const GRASSES := [Color("326459"),Color("316675"),Color("277162"),Color("46756c")]
const PETALS := [Color("c7cffd"),Color("f5b08f"),Color("edcc8e"),Color("959de7"),Color("9ce4e5")]
const LANTERN := Color("ffb65b")
const BRASS := Color("ad7750")
const BRONZE := Color("513e43")
const STUD := Color("dbb484")
const NIGHT := Color("18283c")
const TOWERS := [Vector2(-32,46),Vector2(-24,70),Vector2(0,78),Vector2(24,70),Vector2(32,46)]
# Allow the existing lesson circles and orchid displays to keep their own light.
const BEDS := [
	Vector2(-13,-10),Vector2(-11.5,-8.2),Vector2(-10,-7.5),Vector2(9.5,-8.2),
	Vector2(7.2,-19.8),Vector2(11.3,-26),Vector2(-4,-17),Vector2(3.6,-18.5),
	Vector2(-23,26.6),Vector2(22.4,24.5),Vector2(-22.5,32),Vector2(22.5,32),
	Vector2(-19.7,48),Vector2(19.7,47.5),Vector2(23,41),Vector2(-24,44),
	Vector2(-13.4,64.5),Vector2(14.1,65.4),Vector2(-3.7,65.5),Vector2(9.6,61),Vector2(-9,67)
]
var _seed := RandomNumberGenerator.new()
var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _codes := PackedVector2Array()
var _stones := {}
var _lanterns := PackedVector2Array()
var _shader := ShaderMaterial.new()


func build() -> void:
	_seed.seed = 631490
	_shader.shader = preload("res://scripts/ordan/maps/academy_gardens.gdshader")
	# South. Paths fork at the arrival gate, meet again under the orchard
	# and continue between the wand house and the southern flowering beds.
	_walk([0,-4.0, 0,-7, -1.9,-12, -0.3,-18, -1.4,-22.5, 0,-27.9])
	_walk([0,-5.3, -4.8,-6.5, -7,-11, -7.2,-16.9, -9,-21.8, -11.4,-27, -2,-28, 0,-27.9])
	_walk([-5,-6.5, -7,-4.45, -10.7,-4.15, -14,-6.9])
	_walk([0,-6.4, 4,-7, 6,-10, 5,-14.5, 0,-15])
	_walk([5,-14.5, 6.2,-17.4, 5.2,-20.3, 2.6,-23.4, 1.7,-28.1])
	_walk([4,-7, 7.2,-5.7, 11.5,-5.5, 13,-8, 12,-13, 12.3,-18.4, 16,-20.7, 22,-22.7, 26,-26.5])
	_walk([0,-27.9, 6,-28.5, 11.6,-29, 18,-26.6, 22,-22.7])
	_walk([22,-22.7, 27,-19.8, 32,-20.1, 33.3,-12, 33,-4, 33.8,4.5, 33,14])
	_sow(Rect2(-13.7,-31,26.5,26.8),85)
	_sow(Rect2(13,-31,20.8,11),30)
	_finish("SouthOrchard")
	# Main side walks follow the students at +/-20.8 exactly along the hall.
	for side: int in [-1,1]:
		_walk([15.9,28, 20.8,30, 20.8,41.5, 21.8,46.2, 20.8,50.6,
				20.8,55.9, 18.9,61.3, 20,65.3],side)
		_walk([15.8,47.5, 17.2,45.8, 21.8,46.2, 26.1,45.2],side)
		_walk([20.8,30, 24.3,29.3, 26.4,34.2, 24.6,38.5, 25.8,43.8, 26.1,45.2],side)
		_walk([25.9,45.7, 24.8,49.5, 26.7,54.4, 25.6,59, 23.5,63.7],side)
		_walk([20.8,55.9, 23.4,56.3, 26.4,55.9],side)
		if side < 0:
			_walk([-24.3,29.3, -29.2,26.8, -35.1,28.2, -40,34.5, -41,41,
					-40,50, -34.3,55.4, -30.2,59.6, -27.5,64.5])
			_walk([-40,34.5, -39.4,29.1, -44,26.7, -46.1,18.7, -46.2,1.1, -44,-10, -43,-24])
			_sow(Rect2(-46,24,8,39),35)
		else:
			_walk([33,14, 31.2,18.2, 26,21.2, 25,25, 24.3,29.3])
		_sow(Rect2(16.5 if side>0 else -30.0,24.0,13.5,37),46)
		_finish("WestColonnade" if side<0 else "EastColonnade")
	# North. The walk opens into a crescent between the three round towers.
	_walk([0,59.8, 0,72.35])
	for side: int in [-1,1]:
		_walk([0,63.8, 6.4,64, 11.4,63, 16,62.1, 18.9,61.3],side)
		_walk([0,71.4, 9,71.6, 15.2,71.8, 18.4,70.4],side)
		_walk([5.6,76.7, 11.1,75, 15.2,71.8],side)
	_sow(Rect2(-32,61.6,64,20.2),112)
	_finish("NorthernCrescent")
	_stones.clear()
	_lanterns.clear()


func _finish(label: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _codes
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = _shader
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(item)
	_points.clear()
	_colors.clear()
	_codes.clear()


func _v(at: Vector3, color: Color, code := Vector2.ZERO) -> void:
	_points.append(at)
	_colors.append(color)
	_codes.append(code)


func _tri(p: Vector3,q: Vector3,r: Vector3,color: Color,code := Vector2.ZERO) -> void:
	_v(p,color,code)
	_v(q,color,code)
	_v(r,color,code)


func _quad(p: Vector3,q: Vector3,r: Vector3,s: Vector3,color: Color,code := Vector2.ZERO) -> void:
	_tri(p,q,r,color,code)
	_tri(p,r,s,color,code)


func _pick(swatches: Array) -> Color:
	return swatches[_seed.randi_range(0,swatches.size()-1)]


func _on_lawn(p: Vector2) -> bool:
	if p.x < -47.4 or p.x > 35.4 or p.y < -33.4 or p.y > 83.4:
		return false
	if p.y < -3.96:
		if Rect2(-40,-30,26,26).has_point(p) or Rect2(13.4,-18.8,18.2,14.6).has_point(p):
			return false
	elif p.y < 59.45:
		if absf(p.x)<15.55 or (p.x < 0 and p.x > -45.4 and p.y < 23.45):
			return false
		if p.x > 0 and (p.distance_squared_to(Vector2(24,8.5))<73.96 or (p.x<20 and p.y<5)):
			return false
	for center: Vector2 in TOWERS:
		if p.distance_squared_to(center)<29.16:
			return false
	return true


func _clear(p: Vector2) -> bool:
	if not _on_lawn(p):
		return false
	if absf(absf(p.x)-20.8)<0.7 and p.y>32 and p.y<55:
		return false
	if absf(p.x)<15 and (absf(p.y-64)<0.72 or absf(p.y-71.5)<0.72):
		return false
	for bed: Vector2 in BEDS:
		if p.distance_squared_to(bed)<2.15:
			return false
	return true


func _near_step(p: Vector2, distance: float) -> bool:
	var cell := Vector2i(p.floor())
	for x in range(-1,2):
		for y in range(-1,2):
			var key := cell+Vector2i(x,y)
			if _stones.has(key):
				var q: Vector2 = _stones[key]
				if p.distance_squared_to(q)<distance*distance:
					return true
	return false


func _walk(path: Array, mirror := 1) -> void:
	var rest := _seed.randf_range(0.0,0.6)
	var next_lamp := _seed.randi_range(2,6)
	var idx := 0
	for i in range(2,path.size(),2):
		var a := Vector2(path[i-2]*mirror,path[i-1])
		var b := Vector2(path[i]*mirror,path[i+1])
		var along := a.direction_to(b)
		var side := along.orthogonal()
		var length := a.distance_to(b)
		while rest < length:
			var p := a+along*rest+side*_seed.randf_range(-0.085,0.085)
			rest += _seed.randf_range(0.82,0.95)
			if not _on_lawn(p) or _near_step(p,0.72):
				continue
			_stones[Vector2i(p.floor())] = p
			var across := HubKit.at(side.x,side.y).rotated(UP,_seed.randf_range(-0.12,0.12))
			var width := _seed.randf_range(0.59,0.84)
			var at := HubKit.at(p.x,p.y,_seed.randf_range(0.003,0.012))
			_slab(at,across,width,_seed.randf_range(0.31,0.385),_pick(SANDSTONE))
			if idx%5==2:
				_inlay(at,across)
			var edge := side*(1.0 if _seed.randf()<0.5 else -1.0)
			var q := p+edge*(width+0.25)
			if _on_lawn(q) and _seed.randf()<0.65:
				_slab(HubKit.at(q.x,q.y,0.001),across,0.153,0.21,_pick(SANDSTONE).darkened(0.16))
			idx+=1
			var margin := p+edge*_seed.randf_range(1.33,1.64)
			if not _clear(margin) or _near_step(margin,0.93):
				continue
			if idx>=next_lamp and _lamp_space(margin):
				_lamp(margin)
				next_lamp = idx+_seed.randi_range(10,14)
			elif _seed.randf()<0.43:
				_clump(margin,3)
		rest -= length


# Four hand-clipped corners. The tops sit within 12 mm of the walkable plane.
func _slab(p: Vector3, side: Vector3, w: float, d: float, tint: Color) -> void:
	var x := side*w
	var z := side.cross(UP)*d
	var rim := [p-x*0.77-z,p+x*0.76-z,p+x-z*0.56,p+x+z*0.68,
			p+x*0.7+z,p-x*0.82+z,p-x+z*0.69,p-x-z*0.57]
	for i in 8:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i+1)%8]
		_tri(p,a,b,tint)
		_quad(a,b,b-UP*0.04,a-UP*0.04,tint.darkened(0.52))


func _inlay(p: Vector3, x: Vector3) -> void:
	var center := p+UP*0.003
	var z := x.cross(UP)
	for j in 4:
		var next := x.rotated(UP,PI*0.5)
		var ray := center+x*0.21
		var corner := center+(x+next)*0.047
		_tri(center,ray,corner,STUD)
		_tri(center,corner,center+next*0.21,BRASS)
		x = next
	center += UP*0.002
	_quad(center-z*0.035-x*0.036,center-z*0.035+x*0.036,center+z*0.035+x*0.036,
			center+z*0.035-x*0.036,STUD,ILLUMINATED)


func _lamp_space(p: Vector2) -> bool:
	for q in _lanterns:
		if p.distance_squared_to(q)<31.0:
			return false
	return true


func _lamp(p: Vector2) -> void:
	_lanterns.append(p)
	var at := HubKit.at(p.x,p.y)
	# A shallow wash baked into the moss instead of another light.
	for i in 12:
		var a := Vector3.RIGHT.rotated(UP,TAU*i/12.0)
		var b := a.rotated(UP,TAU/12)
		var pool := at-UP*0.006
		_v(pool,BRASS)
		_v(pool+a*0.78,NIGHT)
		_v(pool+b*0.78,NIGHT)
	for i in 4:
		var d := Vector3.RIGHT.rotated(UP,i*PI*0.5)
		var r := d.cross(UP)
		var a := at+(d-r)*0.164
		var b := at+(d+r)*0.164
		_quad(a-UP*0.03,b-UP*0.03,b+UP*0.13,a+UP*0.13,NIGHT)
		_quad(a+UP*0.13,b+UP*0.13,b+UP*0.164,a+UP*0.164,BRASS)
		var u := (d-r)*0.112
		var v := (d+r)*0.112
		var base := at+UP*0.155
		var cap := at+UP*0.394
		_quad(base+u,base+v,cap+v,cap+u,LANTERN,ILLUMINATED)
		_quad(base+u*1.04,base+u*1.04+r*0.029,cap+u*1.04+r*0.029,cap+u*1.04,BRONZE)
		_quad(base+u*1.46,base+v*1.46,base+v,base+u,BRONZE)
		_quad(cap+u,cap+v,cap+v*1.55,cap+u*1.55,BRASS)
		_tri(cap+u*1.55,cap+v*1.55,cap+UP*0.153,BRONZE if i%2 else BRASS)
		_tri(cap+UP*0.126+u*0.31,cap+UP*0.126+v*0.31,cap+UP*0.218,STUD,ILLUMINATED)
	for i in 2:
		var tuft := p+Vector2.from_angle(TAU*_seed.randf())*0.45
		if _clear(tuft):
			_clump(tuft,2)


func _sow(area: Rect2, patches: int) -> void:
	for i in patches:
		var p := area.position+Vector2(_seed.randf(),_seed.randf())*area.size
		if not _clear(p) or _near_step(p,0.99):
			continue
		_clump(p,_seed.randi_range(3,6))


func _clump(p: Vector2, count: int) -> void:
	var green := _pick(GRASSES)
	var bloom := _pick(PETALS)
	var blooming := _seed.randf()<0.59
	var wind := Vector2.from_angle(TAU*_seed.randf())
	for i in count:
		var f := _seed.randf_range(-0.48,0.6)
		var q := p+wind*f+wind.orthogonal()*_seed.randf_range(-0.22,0.22)
		if not _clear(q) or _near_step(q,0.86):
			continue
		var at := HubKit.at(q.x,q.y)
		var h := _seed.randf_range(0.12,0.31)
		var angle := TAU*_seed.randf()
		# Keep wildflowers off both rows of mirror tiles and the brass start.
		# Draw the random values first to preserve every other flower bed.
		if absf(q.x)<4.52 and q.y < -4.28 and q.y > -15.69:
			continue
		var root := at-UP*0.013
		var side := Vector3.RIGHT.rotated(UP,angle)
		var moss := green.darkened(0.52)
		var z := side.cross(UP)
		var x := side*h*0.98
		_quad(root-x-z*h*0.71,root+x-z*h*0.71,root+x+z*h*0.71,root-x+z*h*0.71,moss)
		for j in 5:
			var d := side.rotated(UP,j*2.39)
			var u := d.cross(UP)*h*0.129
			var rise := h*(1.0-0.081*j)
			var toe := root+d*0.043
			var tip := toe+UP*rise+d*(h*0.116*(1+j))
			_v(toe-u,moss)
			_v(toe+u,green)
			_v(tip,green.lightened(0.13),Vector2(rise,0))
		if blooming and i%2==0:
			_wildflower(root,side,h*1.36,bloom)


func _wildflower(at: Vector3, side: Vector3, h: float, tint: Color) -> void:
	var head := at+UP*h+side*0.075
	var stem := side.cross(UP)*0.012
	var flex := Vector2(h,0)
	var leaf := Color("4b8e71")
	_v(at-stem,leaf)
	_v(at+stem,leaf)
	_v(head+stem,leaf,flex)
	_v(at-stem,leaf)
	_v(head+stem,leaf,flex)
	_v(head-stem,leaf,flex)
	for i in 4:
		var d := side.rotated(UP,i*PI*0.5)
		var edge := d.cross(UP)*0.037
		var rim := head+d*0.088+UP*(0.042+0.006*i)
		_quad(head-edge,head+edge,rim+edge,rim-edge,tint,flex)
		_tri(head+edge,head+d*0.037,head+UP*0.067,Color("ffcf7c"),Vector2(h,0.46))
