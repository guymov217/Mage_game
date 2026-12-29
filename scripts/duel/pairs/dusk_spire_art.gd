extends RefCounted
## The heart stays opaque. Roll the broken rim around it, never the footprint.
const Stroke := preload("res://scripts/duel/pairs/wing_etch.gd")
const EDGE := Color("64435e")
const AMBER := Color("ffb443")
const INK := [Color("090813"), Color("191325"), Color("33213e"), EDGE]
const UP := Vector3.UP


static func seedling(k: float, t: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO, 0.18*k, INK[0], 0.0)]
	for j in 3:
		for i in 8:
			var u := i/8.0
			var tip := Vector3.RIGHT.rotated(Vector3.BACK, j*TAU/3 + u*2.6 + t*6.0)
			var p := (tip*(0.106-u*0.066) + Vector3.BACK*u*0.38)*k
			out.append(VoxelShape.cube(p, k*(0.089-u*0.064), INK[i/3], 0.0))
			if i < 4:
				out.append(VoxelShape.cube(p+tip*k*0.043, k*0.023, AMBER, 0.36))
	return out


static func _column(out: Array, at: Vector3, h: float, r: float, t: float) -> void:
	if h < 0.035:
		return
	var side := minf(r*1.49, h)
	var layers := maxi(1, ceili(h/(side*0.68)))
	for i in layers:
		var y := lerpf(side*0.5, h-side*0.5, i/float(maxi(1, layers-1)))
		var p := at+UP*y
		var twist := y*2.6+t
		out.append(VoxelShape.cube(p, side, INK[0], 0.0))
		for j in 5:
			var a := twist+j*TAU/5.0
			var arm := Vector3(cos(a), 0, sin(a))
			var roll := sin(3.0*a-t*4.0)
			var bulb := side*(0.48+0.13*roll)
			var lip := p+arm*r*0.61+UP*side*0.17*roll
			out.append(VoxelShape.cube(lip, bulb, INK[(i+j)%3], 0.0))
			if (i+j)%2 == 0:
				var curl := lip+arm*bulb*0.51
				out.append(VoxelShape.cube(curl, bulb*0.25, EDGE, 0.12))
				out.append(VoxelShape.cube(curl+UP*bulb*0.22, bulb*0.12, AMBER, 0.28))
	# A few loose tongues break the flat crown, each coiling back in.
	for j in 5:
		var v := Vector3.RIGHT.rotated(UP, j*2.4+t)
		for i in 5:
			var u := i/5.0
			var tip := at+UP*(h+side*(u*(0.21+0.06*j)-0.09))
			tip += v.rotated(UP, u*0.9)*r*(0.69-0.34*u)
			out.append(VoxelShape.cube(tip, side*(0.39-0.36*u), INK[(i+j)%3], 0.0))


static func _warning(out: Array, p: Vector3, axis: Vector3, u: float) -> void:
	# Two split shutters fold upward before the smoke is opaque.
	for sign_: float in [-1.0, 1.0]:
		var v := axis*sign_
		var heel := p+v*0.12+UP*0.05
		var elbow := heel+v*0.29+UP*(0.04+u*0.19)
		var tip := elbow-v*0.17+UP*u*0.37
		Stroke.line(out, heel, elbow, 0.085, INK[2], 0.08)
		Stroke.line(out, elbow, tip, 0.064, EDGE, 0.18)
		Stroke.line(out, tip, tip+UP*0.13, 0.041, AMBER)


# Catch the held beam's light on the facing skin of its own smoke.
# Neither the dark core nor the columns are cut away. Stop short of
# the receiver so the reflection never becomes a target marker.
static func _glints(c: Node, out: Array, first: int, a: Vector3, b: Vector3, t: float) -> void:
	var camera := c.get_viewport().get_camera_3d() if c.is_inside_tree() else null
	var length := a.distance_to(b)
	if not is_instance_valid(camera) or length<=0.7:
		return
	var eye := camera.global_position
	var plane := (a-eye).cross(b-eye).normalized()
	if plane.is_zero_approx():
		return
	# Only cubes intersecting the plane between the eye and the jet can
	# catch a glint. Keep ordinary 3D depth testing against all other cover.
	var extent := plane.abs().dot(Vector3.ONE)*0.5
	var surfaces: Array[AABB] = []
	for j in range(first,out.size()):
		var voxel: Array = out[j]
		var centre: Vector3 = voxel[0]
		var side: float = voxel[1]
		if side<0.08 or absf(plane.dot(centre-eye))>side*extent:
			continue
		var box := AABB(centre-Vector3.ONE*side*0.5, Vector3.ONE*side)
		if box.has_point(eye):
			return
		surfaces.append(box)
	var span := minf(length*0.81,length-0.65)
	var n := clampi(ceili(span/0.073),1,176)
	for i in n:
		var u := span*(i+0.5)/(n*length)
		var p := a.lerp(b,u)
		var skin := p.move_toward(eye,0.085+u*0.061)
		for box: AABB in surfaces:
			var near: Variant = box.intersects_segment(eye,skin)
			if near!=null:
				skin = near
		if skin.distance_squared_to(eye)<0.25:
			continue
		var glint := pow(maxf(0.0,cos(u*32.0-t*5.0)),4.0)
		out.append(VoxelShape.cube(skin,0.053+0.018*glint,AMBER.lerp(Color("fff0bc"),glint),1.15))


static func draw(c: Node, out: Array) -> void:
	var first := out.size()
	var t: float = 0.0 if c.quiet else c.age
	var right: Vector3 = c.flat_aim().cross(UP)
	for q: Dictionary in c.plumes:
		_column(out, q.at, c.height(q), c.cfg.width_m, t+q.at.x*1.6+q.at.z)
	for q: Dictionary in c.marks:
		_warning(out, q.at, right, smoothstep(q.born, q.due, c.age))
	if not c.trap.is_empty():
		for j in 3:
			var v := right.rotated(UP, j*TAU/3.0)
			_warning(out, c.trap.at+v*0.43, v.cross(UP), 0.18)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		_glints(c,out,first,a,b,t)
		var n := ceili(a.distance_to(b)/0.075)
		for i in n:
			var u := i/float(n)
			var p := a.lerp(b, u)
			var rim := right.rotated(c.jet.dir, u*23.0-t*5.0)
			out.append(VoxelShape.cube(p, 0.096+u*0.068, INK[0], 0.0))
			out.append(VoxelShape.cube(p+rim*(0.075+u*0.055), 0.044, AMBER if i%7<2 else EDGE, 0.32))
	if c.coat > 0.0 and is_instance_valid(c.source.torso):
		var facing: Vector3 = c.mantle_facing()
		right = facing.cross(UP)
		for j in 9:
			var x := (j-4)*0.085
			var shoulder: Vector3 = c.source.torso.global_position+right*x+UP*0.21-facing*0.21
			for i in 9:
				var p: Vector3 = shoulder-UP*i*0.088-facing*i*(0.03+0.017*sin(j+t*4.0))
				out.append(VoxelShape.cube(p, 0.103, INK[j%3], 0.0))
				if i == 8:
					out.append(VoxelShape.cube(p-UP*0.08, 0.044, AMBER, 0.26))
