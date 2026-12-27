extends RefCounted
## The floor is made from the cells the water really reached. No
## ripples until a heel or a piece of ice shatters the reflection.
const UP := Vector3.UP
const DEEP := [Color("0e3350"),Color("174476"),Color("166790"),Color("388ca9")]
const ROSE := Color("ff8eb3")
const SKY := Color("8ee4ff")
const GOLD := Color("ebbd76")
const PEARL := Color("fff3db")
const DARK := Color("210f3f")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":[SKY,DEEP[2],ROSE],"size":0.059,"fill":0.095,"climb_s":0.11,"burn_s":0.29,"linger_s":0.63}


static func _eye(out: Array, at: Vector3, side: Vector3, top: Vector3, r: float, open: float) -> void:
	for i in range(-5,6):
		var u := float(i) * 0.2
		var edge := at + side * r * u
		for k: int in [-1,1]:
			out.append(VoxelShape.cube(edge + top * (1.0 - u*u) * k * open * r * 0.51, r * 0.214, ROSE if k == 1 else GOLD, 0.61, 0.91, 0.74))
	if open > 0.25:
		out.append(VoxelShape.cube(at,r * 0.64 * open,DARK,0.09))
		out.append(VoxelShape.cube(at + top * r * 0.23 + side * r * 0.22,r * 0.32 * open,PEARL,1.21))


static func _stream(out: Array, a: Vector3, b: Vector3, t: float, k: float) -> void:
	var way := a.direction_to(b)
	if way.is_zero_approx():
		return
	var side := way.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var n := clampi(ceili(a.distance_to(b) * 8.0), 2, 66)
	for i in n:
		var u := fposmod(i + t * 9.3, n) / n
		var at := a.lerp(b, u)
		var spin := side.rotated(way,u * TAU * 2.0 - t * 4.0)
		out.append(VoxelShape.cube(at, 0.144 * k, DEEP[i%4], 0.28, 0.94, 0.73))
		out.append(VoxelShape.cube(at + spin * 0.12 * k,0.082 * k,ROSE if i%7 == 0 else SKY,0.76))


static func flight(t: float, speed: float) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD, 0.48 * sin(t * 6.5))
	var top := side.cross(Vector3.FORWARD)
	var forward := Vector3.FORWARD
	_stream(out, -forward * minf(2.5, speed * t), Vector3.ZERO, t, 1.0)
	for i in 7:
		var at := forward * (0.104 * i - 0.33)
		var wide := 0.281 * sin((i+1) * PI * 0.125)
		out.append(VoxelShape.cube(at,0.184,DEEP[3],0.23,0.89,0.89))
		for k: int in [-1,1]:
			out.append(VoxelShape.cube(at + side * k * wide,0.124,SKY,0.77))
			out.append(VoxelShape.cube(at + top * k * wide * 0.54,0.105,ROSE if i%3 == 0 else DEEP[2],0.4))
	_eye(out,forward * 0.332,side,top,0.265,1.0)
	return out


static func _mirror(out: Array, e: Dictionary, t: float, arm: float) -> void:
	var side: Vector3 = e.dir.cross(UP)
	var n: Vector3 = e.dir
	var base: Vector3 = e.at
	var tall: bool = e.tall
	var h := 2.66 if tall else 2.11 + 0.19 * cos(base.z * 3.1 + base.x * 2.2)
	var rise := smoothstep(0.0,arm, t - float(e.born))
	var w := 0.824 if tall else 0.44
	# A line of faceted hand mirrors. The frame grows from a gold
	# grip and is topped by offset pearl teardrops.
	for i in 14:
		var v := (i + 0.5) / 14.0
		var centre := base + UP * h * v * rise
		if i < 3:
			out.append(VoxelShape.cube(centre,0.178,GOLD,0.184,1.0,0.88))
			continue
		var width := w * minf(1.0, minf((i - 2) * 0.34, (14 - i) * 0.34))
		var m := maxi(1,ceili(width / 0.151))
		for j in range(-m,m+1):
			var at := centre + side * width * float(j) / m
			if absi(j) == m:
				out.append(VoxelShape.cube(at,0.158,PEARL if i in [4,12] else GOLD,0.43,0.9,0.76))
			else:
				var tint: Color = SKY if i+j in [7,8] else DEEP[absi(i-j)%4]
				out.append(VoxelShape.cube(at,0.165,tint,0.31,0.61,0.91))
	var cap := base + UP * h * rise
	for k: int in [-1,1]:
		var eye := base + UP * h * rise * 0.607 + n * k * 0.131
		_eye(out,eye,side,UP,w * 0.84,1.0)
		out.append(VoxelShape.cube(cap + side * k * 0.114 + UP * 0.076,0.143,GOLD,0.48,1.0,0.91))
		out.append(VoxelShape.cube(cap + side * k * 0.212 + UP * 0.15,0.103,SKY,1.167))
	out.append(VoxelShape.cube(cap + UP * 0.241,0.145,ROSE,0.92))


## Project the live head and shoulders from the wearer's own pose.
## Foreshorten the silhouette in the plane and clip each cell to water.
static func _reflection(c: Node, out: Array, face: Dictionary) -> void:
	if not is_instance_valid(face.f) or not is_instance_valid(face.f.torso):
		return
	var f: Fighter = face.f
	var centre: Vector3 = face.at
	var root := f.torso.global_position
	var n := (centre-root).slide(UP).normalized()
	if n.is_zero_approx():
		n = c.flat_aim()
	var side := n.cross(UP)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var delta := p.global_position - root
		var point := centre + side * delta.dot(side) * 0.58 + n * (delta.y * 0.56 + 0.22 * delta.dot(n))
		var k := Vector2i(floori(point.x/0.2), floori(point.z/0.2))
		if not c.pool.has(point) or c._broken.has(k):
			continue
		out.append(VoxelShape.cube(point,clampf(p.half_ext.length() * 0.53,0.083,0.197),DARK,0.17,0.92,0.86))
		if p == f.head:
			for i: int in [-1,1]:
				out.append(VoxelShape.cube(point + UP * 0.083 + side * i * 0.044,0.045,ROSE,0.83))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var n: Vector3 = c.flat_aim()
	var side := n.cross(UP)
	for k: Vector2i in c.pool.cells:
		var e: Dictionary = c.pool.cells[k]
		var why: String = c._broken.get(k,"")
		if why == "dried":
			continue
		var at: Vector3 = c.pool.place(k)
		var still := minf(1.0,float(e.t)/float(c.cfg.settle_s))
		var tint: Color = SKY if why == "frozen" else DEEP[1 + absi(k.x/2 + k.y/3)%3]
		out.append(VoxelShape.cube(at - UP * 0.064,0.204 * (0.61 + 0.39 * still),tint,0.24,0.91,0.96))
		if why == "" and (k.x + 2 * k.y)%9 == 0:
			out.append(VoxelShape.cube(at + UP * 0.031,0.051,ROSE,0.56))
	for e: Dictionary in c.faces:
		_reflection(c,out,e)
	for e: Dictionary in c.leaves:
		_mirror(out,e,t,float(c.cfg.arm_s))
	if not c.trap.is_empty():
		var base: Vector3 = c.trap.at + UP * 0.083
		_eye(out,base,side,n,0.567,0.45)
		for i in range(-4,5):
			out.append(VoxelShape.cube(base + side * i * 0.108 - UP * 0.058,0.144,DEEP[2],0.32,0.95,0.9))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var p: VoxelPart = c.source.torso
		_eye(out,p.to_global(Vector3.BACK * (p.half_ext.z + 0.139)),p.global_basis.x,p.global_basis.y,0.275,1.0)
	if not c.ray.is_empty():
		_stream(out,c.ray.from,c.ray.to,t,0.98)
	for s: Dictionary in c.strokes:
		_stream(out,s.a,s.b,t,1.0 - (t - float(s.born))/float(c.cfg.shimmer_s))
	for e: Dictionary in c.wakes:
		var u := (t - float(e.born))/float(c.cfg.wink_s if e.wink else c.cfg.stamp_s)
		if e.wink:
			_eye(out,e.at + UP * u * 0.83,side,UP,0.42,absf(2.0*u - 1.0))
		else:
			for i in 24:
				var direction := n.rotated(UP, i * 2.41)
				var tip: Vector3 = e.at + direction * u * (0.8 + 0.07 * (i%6)) + UP * 0.86 * u * (1.0-u)
				out.append(VoxelShape.cube(tip,0.13*(1.0-u),SKY,0.86))
