extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ROSE := Color("ff6584")
const AMBER := Color("ffad3b")
const CHALK := Color("ffedca")
const RED := Color("88452e")
const CLAY := Color("ce8652")
const SLATE := Color("494458")
const GREY := Color("8c91a8")
static var settled: ArrayMesh


static func palette(course: bool) -> Array:
	return [RED,CLAY,ROSE,CHALK] if course else [SLATE,GREY,AMBER,CHALK]


static func shot(k: float, t: float, course: bool) -> Array:
	var out := []
	var ink := palette(course)
	out.append(VoxelShape.cube(Vector3.ZERO,0.205*k,ink[0],0.18))
	for i in 9:
		var d := X.rotated(Z,i*TAU/9.0 + t*3.1)
		var p := d*k*0.105
		out.append(VoxelShape.cube(p,0.077*k,ink[i%2],0.21))
		out.append(VoxelShape.cube(p+Z*0.071*k,0.057*k,ink[2],0.84))
		if course:
			out.append(VoxelShape.cube(p*1.48+Z*k*0.14,0.044*k,CHALK if i%3 else ROSE,0.91))
		else:
			out.append(VoxelShape.cube(p*0.68-Z*k*0.086,0.064*k,AMBER if i%3 else SLATE,0.68))
	return out


static func draw(c: Node,out: Array) -> void:
	var clay: bool = not c.distance_body
	var t: float = 0.0 if c.quiet else c.age
	var ink := palette(clay)
	var rows: Array = c.marks + c.fields
	if not c.trap.is_empty():
		rows.append(c.trap)
	for q: Dictionary in rows:
		var a: Vector3 = q.at + UP*0.074
		var r := float(q.r)
		var n := 2 if c.spec.form in ["wall","nova"] else 6
		for i in n:
			var d: Vector3 = c.flat_aim().rotated(UP,TAU*i/n)
			var x := d.cross(UP)
			var edge := a+d*r*0.92
			if clay:
				for j in range(-1,2):
					out.append(VoxelShape.cube(edge+x*0.117*j,0.119,CLAY if j!=0 else RED,0.27))
				Ink.line(out,edge,edge-d*0.36,0.055,ROSE,0.92)
				out.append(VoxelShape.cube(edge-d*0.36,0.078,CHALK,0.95))
			else:
				for j in 6:
					var ang := j*0.29
					var v := d*cos(ang)+x*sin(ang)
					var stone := a+v*r*(0.86-j*0.113)
					out.append(VoxelShape.cube(stone,0.086-j*0.006,AMBER if j%2==1 else GREY,0.82))
		if not q.has("measure"):
			var y := sin(t*4.0)*0.041+0.117
			out.append(VoxelShape.cube(a+UP*y,0.13,ink[2],1.01))
	if not c.jet.is_empty():
		for i in 13:
			var u := (i+fposmod(t*7.0,1.0))/13.0
			var p: Vector3 = c.jet.from.lerp(c.jet.to,u)
			var k: float = c.at_range(p.distance_to(c.jet.from))
			out.append(VoxelShape.cube(p,0.138*k,ink[i%2],0.31))
			if not clay:
				out.append(VoxelShape.cube(p+UP*0.126*k,0.078*k,AMBER,0.97))
		Ink.line(out,c.jet.from,c.jet.to,0.056,ink[2],0.92)
	if c.coat>0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 6:
			var d := X.rotated(UP,i*PI/3.0+t*0.68)
			var here: Vector3 = c.source.torso.global_position + d*0.436
			var k: float = 1.0 if clay else c.mantle_k
			out.append(VoxelShape.cube(here,0.142*k,ink[0],0.18))
			out.append(VoxelShape.cube(here+d*0.072*k,0.073*k,ink[2],0.82))


static func rising(out: Array, box: AABB, k: float, t: float) -> void:
	var at := box.get_center()
	var half := box.size * 0.5
	for i in 4:
		var d := X.rotated(UP,i*PI/2.0)
		var side := d.cross(UP)
		var front := at + d*(absf(half.dot(d))+0.038)
		for dir in [-1.0,1.0]:
			var sign_ := float(dir)
			var y := minf(0.41,half.y*0.71)
			var step := sign_*(y+sin(t*5.31)*0.044)
			if k<1.0:
				step *= 0.24
			for j in [-1.0,1.0]:
				var edge := front + side*float(j)*minf(0.15,half.dot(side.abs())*0.51)
				var offset := 0.125*sign_*(1.0 if k > 1.0 else -1.0)
				Ink.line(out,edge+UP*(step-offset),front+UP*step,0.053,ROSE,0.95)
			out.append(VoxelShape.cube(front+UP*step,0.067,CHALK,1.03))


static func tower(out: Array, at: Vector3, side: Vector3, size: Vector3) -> void:
	var n := maxi(2,ceili(size.y/0.214))
	var m := maxi(2,ceili(size.x/0.215))
	var width := size.x/m
	var face := side.cross(UP)
	for row in n:
		for col in m:
			var p := at+side*((col+0.5)*width-size.x*0.5)+UP*((row+0.5)*size.y/n)
			var hue := CLAY if (row+col*2)%4 else RED
			for s in [-1.0,1.0]:
				out.append(VoxelShape.cube(p+face*float(s)*(size.z*0.5-width*0.5),width,hue,0.18))
			if row==n-1 and col%2==0:
				out.append(VoxelShape.cube(p+UP*0.103,width*0.75,ROSE,0.93))


## Real MeshInstance3D so a pile still draws after Debris absorbs the
## sleeping piece. Unit-radius rock, dark core and broken warm mineral seam.
static func boulder() -> ArrayMesh:
	if settled != null:
		return settled
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE*0.28
	var arrays := unit.get_mesh_arrays()
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(-3,4):
		for j in range(-3,4):
			for h in range(-3,4):
				var v := Vector3(i,j,h)
				var d := v.length_squared()
				if d<6.0 or d>12.0:
					continue
				var seam := absi(i*2+j-h)==1
				var colour := (AMBER if seam else (SLATE if (i+2*j+h)%3==0 else GREY)).srgb_to_linear()
				for index: int in indices:
					st.set_color(colour)
					st.set_normal(normals[index])
					st.add_vertex(v*0.278+pts[index])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.91
	st.set_material(mat)
	settled = st.commit()
	return settled
