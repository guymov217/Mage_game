extends RefCounted
## Pearl faces, basalt backs and yellow-white fractures cool from tip to root.
const UP := Vector3.UP
const SLATE := Color("434759")
const PEARL := Color("dad6bf")
const HEAT := Color("fffbe0")
const GOLD := Color("ffad31")


static func flash() -> Dictionary:
	return {"kind":"plaster", "colors":[GOLD,PEARL], "fill":0.13, "emit":1.15, "climb_s":0.1, "burn_s":0.18, "linger_s":0.43}


static func plate(out: Array, at: Vector3, n: Vector3, angle: float, size: float) -> void:
	var e := n.cross(UP)
	if e.length() < 0.05:
		e = n.cross(Vector3.RIGHT)
	e = e.normalized().rotated(n, angle)
	var v := e.cross(n)
	for i in range(-3,4):
		for j in range(-2,3):
			if absi(i) + absi(j) > 4 or i + j > 3:
				continue
			var point := at + size * (i * e + j * v)
			out.append(VoxelShape.cube(point,size * 1.08, PEARL if i-j > 0 else SLATE,0.0))
			if i == j or i == -3:
				out.append(VoxelShape.cube(point - n * size * 0.64,size * 0.81,GOLD,1.12))


static func flying(t: float, _speed: float) -> Array:
	var out := []
	plate(out, Vector3.ZERO, Vector3.FORWARD.rotated(Vector3.RIGHT, t*14.0),t*9.0,0.054)
	for i in 9:
		var u := fposmod(t * 4.0 + i * 0.234,1.0)
		var at := Vector3.RIGHT.rotated(Vector3.BACK, i*3.8) * (0.11+u*0.13) + Vector3.BACK * (0.09+u*0.76)
		out.append(VoxelShape.cube(at,0.051*(1.0-u),GOLD if i % 2 else PEARL,0.84))
	return out


static func crack(out: Array, at: Vector3, n: Vector3, span: float, heat: float) -> void:
	var e := n.cross(UP)
	if e.length() < 0.05:
		e = n.cross(Vector3.RIGHT)
	for i in 5:
		var d := e.normalized().rotated(n,i*TAU / 5.0 + sin(i*3.2)*0.32)
		var point := at + n * 0.028
		for j in 6:
			point += d.rotated(n,cos(j*4.6+i) * 0.56) * span / 6.0
			out.append(VoxelShape.cube(point,span / 5.8, SLATE.lerp(GOLD,heat),1.24 * heat))
			if j == 1 or j == 3:
				out.append(VoxelShape.cube(point + d.cross(n) * span * 0.103, span * 0.127, HEAT,1.5 * heat))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	for fault: Dictionary in c.faults:
		crack(out,fault.at,fault.n,0.29,1.0 - clampf((t - float(fault.born)) / float(c.cfg.scar_s),0.0,1.0))
	if not c.trap.is_empty():
		var glow := 0.66 + 0.32 * sin(t * 6.1)
		if not c.primed.is_empty():
			crack(out,c.primed.position,c.primed.normal,0.42,glow)
		crack(out,c.trap.at,UP,0.68,glow)
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP,i * TAU / 5.0)
			plate(out,c.trap.at + d * float(c.trap.r)*0.69 + UP*0.08, (UP+d*0.29).normalized(), i,0.064)
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		crack(out,base,UP,0.29,0.58)
		for j in 2:
			var u := fposmod(t*0.37 + j*0.5 + i*0.17,1.0)
			plate(out,base + UP * (0.15+1.51*u),c.flat_aim(),t+i,0.066*sin(PI*u)+0.015)
	if c.halo.is_finite():
		for i in 14:
			var d := Vector3.FORWARD.rotated(UP,i * TAU / 14.0)
			var u: float = t / float(c.cfg.ring_s)
			plate(out,c.halo-UP*0.61 + d * u * float(c.spec.radius_m),d,t*17.4,0.042)
	if c.lamp.is_finite():
		out.append(VoxelShape.cube(c.lamp,0.159,HEAT,1.83))
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP,t*3.9 + i*TAU/3.0)
			plate(out,c.lamp + d*0.24,d,t*3.4,0.037)
	if c.coat > 0.0:
		var p: VoxelPart = c.casting_arm()
		if is_instance_valid(p):
			plate(out,p.global_position,p.global_basis.y,t*1.6,0.046)
