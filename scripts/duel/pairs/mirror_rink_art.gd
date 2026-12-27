extends RefCounted
## Folded triangular skate blades, tall swept fins and a pink reverse
## image that follows the pose on the actual ice cells under his feet.
const UP := Vector3.UP
const ICE := [Color("15395e"),Color("2987ae"),Color("58c6dd"),Color("afeaff")]
const FROST := Color("e8fffd")
const ROSE := Color("ff75c8")
const PURPLE := Color("833e96")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":[ICE[1],FROST,ROSE],"size":0.058,"fill":0.073,"climb_s":0.16,"burn_s":0.21,"linger_s":0.62}


static func _edge(out: Array, tip: Vector3, d: Vector3, side: Vector3, size: float) -> void:
	for i in 8:
		var u := (i + 0.5) * 0.125
		var at := tip - d * u * size
		out.append(VoxelShape.cube(at,size * 0.145,FROST if i == 0 else ICE[i%4],0.52,0.9,0.95))
		for k: int in [-1,1]:
			var wing := at + side * k * size * 0.39 * u
			out.append(VoxelShape.cube(wing,size*0.137,ROSE if k < 0 and i > 3 else FROST,0.87,0.91,0.86))
			if i > 2:
				out.append(VoxelShape.cube(at.lerp(wing,0.55),size*0.154,ICE[3-i%3],0.45,0.91,0.86))


static func flight(t: float, speed: float) -> Array:
	var out := []
	var way := Vector3.FORWARD
	var side := Vector3.RIGHT.rotated(way,t*9.7)
	var top := side.cross(way)
	_edge(out,way*0.378,way,side,0.711)
	_edge(out,way*0.291,way,top,0.548)
	for j in 27:
		var u := fposmod(j/27.0 + t*3.7,1.0)
		var at := -way * u * minf(t*speed,1.75) + side.rotated(way,2.4*j+u*2.5)*0.173
		out.append(VoxelShape.cube(at,0.086*(1.0-u),ROSE if j%2 else ICE[3],0.93))
	return out


static func _bank(out: Array, q: Dictionary, way: Vector3, t: float, count: int) -> void:
	var h := float(q.size.y)
	var w := float(q.size.x)
	var thick := float(q.size.z)
	var foot: Vector3 = q.base
	var side := way.cross(UP)
	var n := maxi(3,ceili(h/0.148))
	var m := maxi(2,ceili(w/0.161))
	# Reversing chevrons travel across the foot of a real solid rib.
	for j in n:
		var v := (j+0.5)/n
		var ridge := foot + UP * h * v
		for i in m:
			var u := (i+0.5)/m - 0.5
			var at := ridge + side * w * u
			var shade := posmod(floori((u + 0.6 * v)*3.5),4)
			out.append(VoxelShape.cube(at,maxf(h/n,w/m)*1.11,ICE[shade],0.21,0.97,0.93))
		for k: int in [-1,1]:
			var fin := ridge + way * k * thick * 0.43 + side * w * 0.305 * sin(PI * v * 2.0)
			out.append(VoxelShape.cube(fin,0.134,ROSE if j%4 else FROST,0.52,0.93,0.87))
	for k: int in [-1,1]:
		var axis := (UP + side * k * (0.52 if q.post else 0.21)).normalized()
		var head := foot + UP * h + side * k * w * 0.21
		var gap := 0.421 + 0.188 * cos(foot.z * 3.17 + foot.x * 1.57)
		_edge(out,head + axis * gap,axis,side,gap * 1.13)
		var root := foot + way * k * (0.082 + thick * 0.5)
		_edge(out,root + UP * h * 0.577 - side*w*0.31,-side,UP,w * 0.72)
		for i in count:
			var u := fposmod(i/float(count) + t*0.33,1.0)
			var at := root + UP * h * (1.0-u) + side * w * 0.32
			out.append(VoxelShape.cube(at,0.077,ROSE if i%2 else FROST,1.02))


static func _echo(out: Array, c: Node, f: Fighter) -> void:
	var soles: Array = c.ice.under(f)
	if soles.is_empty():
		return
	var base: Vector3 = c.ice.place(soles[0])
	var root := f.torso.global_position
	var n := Vector3(sin(f.yaw),0.0,cos(f.yaw))
	var side := n.cross(UP)
	# Draw the reflected limbs on the ice. Reverse the silhouette as
	# well as his movement, clipping it at the edge of the sheet.
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var d := p.global_position-root
		var point := base + n * (0.51 - d.y * 0.65) - side * d.dot(side) * 0.67
		if not c.ice.has(point):
			continue
		var size := clampf(p.half_ext.length()*0.53,0.087,0.195)
		out.append(VoxelShape.cube(point + UP * 0.073,size,ROSE if p == f.head else PURPLE,0.66,0.77,0.97))
		if is_instance_valid(p.parent_part):
			var prev := p.parent_part.global_position - root
			var a := base + n * (0.51-prev.y*0.65) - side * prev.dot(side) * 0.67
			out.append(VoxelShape.cube(point.lerp(a,0.5) + UP * 0.083,0.088,ROSE,0.93))
	for k: int in [-1,1]:
		var rail := base + side * k * 0.415 + UP * 0.134
		_edge(out,rail + n*k*0.22,n*k,side,0.41)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for e: Dictionary in c.bank.panels:
		_bank(out,e,way,t,int(c.cfg.pearls))
	for k: Vector2i in c.ice.cells:
		if posmod(k.x+2*k.y,7) != 0:
			continue
		var at: Vector3 = c.ice.place(k)
		var v := float(c.ice.cells[k].t)
		var edge := minf(1.0,v*9.2) * 0.083
		out.append(VoxelShape.cube(at + UP * 0.053,edge,ROSE if k.x%2 else PURPLE,0.69,1.0,0.84))
	for e: Dictionary in c.echoes.values():
		if is_instance_valid(e.f) and is_instance_valid(e.f.torso):
			_echo(out,c,e.f)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at + UP * 0.076
		for k: int in [-1,1]:
			_edge(out,foot + side * k * 0.345 + way * k * 0.215,side*k,way,0.545)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var centre: Vector3 = c.feet_point()
		for i in 5:
			var d := way.rotated(UP,i*TAU/5.0-t*1.65)
			_edge(out,centre + UP * 0.147 + d * 0.644,d.cross(UP),d,0.338)
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var n := clampi(ceili(a.distance_to(b)/0.489),2,34)
		for i in n:
			var u := fposmod((i+t*5.62)/n,1.0)
			var point := a.lerp(b,u)
			_edge(out,point,c.ray.dir,side.rotated(c.ray.dir,u*TAU),0.438)
	for e: Dictionary in c.tips:
		var k := (t - float(e.born))/float(c.cfg.echo_s)
		var d: Vector3 = e.a.direction_to(e.b)
		var at: Vector3 = e.a.lerp(e.b,minf(k*2.69,1.0))
		_edge(out,at,d,side,0.603*float(e.size)*(1.0-k))
