extends RefCounted
## Tears join into a waterfall. Each free drop accelerates down and
## shatters into a pair of spray beads at its lowest point.
const UP := Vector3.UP
const BLUE := Color("46d8ef")
const SHADE := Color("116ca5")
const GLASS := Color("c4fbff")
const IRIS := Color("d388ff")


static func _drop(out: Array, p: Vector3, down: Vector3, side: Vector3, r: float, frost := false) -> void:
	for i in 5:
		var wide := 1.0 - 0.19 * i
		var at := p - down * (1.0 - 0.5 * wide) * i * r * 0.62
		out.append(VoxelShape.cube(at,r * wide,GLASS if frost or i == 3 else BLUE,0.63,0.78,0.87))
		if i < 2:
			out.append(VoxelShape.cube(at + side * 0.49 * r,r * 0.53,GLASS,0.93))
			out.append(VoxelShape.cube(at - side * 0.49 * r,r * 0.56,SHADE,0.28))


static func _fall(out: Array, top: Vector3, down: Vector3, side: Vector3, h: float, t: float, width: float) -> void:
	var u := fposmod(t,1.0)
	_drop(out,top + down * (u*u*h),down,side,width)
	var r := u*u*h
	for i in 8:
		var v := r * i * 0.125
		out.append(VoxelShape.cube(top + down * v + side * 0.097 * width * sin(i+t),width * (0.44 + 0.35 * v/h),BLUE if i%2 else SHADE,0.43))
	var v := clampf((u-0.78)/0.22,0.0,1.0)
	if v > 0.0:
		for k: int in [-1,1]:
			var at := top + down * (h - width * 3.4 * v * (1.0-v)) + side * width * v * 2.46 * k
			out.append(VoxelShape.cube(at,width*0.64*(1.0-v),GLASS,0.86))


static func flight(out: Array, t: float, speed: float) -> void:
	for k: int in [-1,1]:
		var side := Vector3.RIGHT * k
		_fall(out,side * 0.181,Vector3.DOWN,side,0.386,t * 2.62 + k * 0.23,0.102)
		for i in 9:
			var u := fposmod(t * 2.2 + i / 9.0,1.0)
			var p := Vector3.BACK * u * minf(1.31,speed*t) + side * (0.218 + 0.22 * u) - UP * 0.69 * u*u
			out.append(VoxelShape.cube(p,0.092*(1.0-u),BLUE if i%2 else GLASS,0.84))


static func _curtain(c: Node, out: Array, t: float) -> void:
	var at: Vector3 = c.pane.at
	var side: Vector3 = c.pane.side
	var span := float(c.pane.r)
	var foot := at - UP * float(c.gaze.wall_h)
	for i in range(-10,11):
		var u := i * 0.1
		var top := at + side * span * u - UP * span * 0.218 * (1.0-u*u)
		var h := maxf(0.23, top.y - foot.y)
		var rate := 1.18 + 0.09 * sin(6.0*i)
		_fall(out,top,-UP,side,h,t*rate + 0.72*i,0.147)
		var at_floor := foot + side * span * u + UP * 0.069
		out.append(VoxelShape.cube(at_floor,0.201,SHADE,0.41,0.89,0.89))
		# Winged plumes lift from the outer corners of the weeping lid.
		if absi(i) < 4:
			continue
		for j in 9:
			var v := j * 0.125
			var centre := at + side * span * u * (1.0 + 0.24*v)
			var tip := centre + UP * (0.146 + v * (0.78 + 0.31 * cos(t * 1.9 + i)))
			out.append(VoxelShape.cube(tip,0.193 - v * 0.123,GLASS if j == 8 else IRIS if j == 6 else BLUE,0.58))


static func _fountain(c: Node, out: Array, t: float, n: Vector3) -> void:
	var foot: Vector3 = c.tower - UP * float(c.gaze.pipe_h)
	var at := foot.lerp(c.tower,smoothstep(0.0,float(c.gaze.pipe_s),t))
	for i in 9:
		var side := n.rotated(UP, TAU * i / 9.0)
		for j in 14:
			var u := fposmod(t * 0.84 + j / 14.0 + i * 0.264,1.0)
			var p := at.lerp(foot,u*u) + UP * 2.84 * u * (1.0-u)
			p += side * u * (0.75 + 0.34 * sin(2.4 * t + i))
			out.append(VoxelShape.cube(p, 0.139 - 0.047*u,GLASS if j%4 == 0 else BLUE,0.69))


static func _cheeks(c: Node, out: Array, e: Dictionary, t: float) -> void:
	if not c._live(e) or (not e.f is Creature and c.home.room.mine(e.f)):
		return
	var p: VoxelPart = e.p
	var side := p.global_basis.x
	var normal := p.global_basis.z
	var face := p.global_position + normal * (p.half_ext.z + 0.046)
	if e.f is Creature:
		face = e.f.part_target("head") + normal * p.half_ext.z * 0.38
	for k: int in [-1,1]:
		var corner := face + side * k * minf(p.half_ext.x * 0.51,0.183)
		if e.frost:
			_drop(out,corner - UP * 0.132,-UP,side,0.074,true)
		elif e.blur:
			_fall(out,corner,-UP,side,0.247,t * 1.68 + k * 0.26,0.061)
		elif e.conductor:
			out.append(VoxelShape.cube(corner,0.054,BLUE,0.49,1.0,0.96))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var n: Vector3 = c.flat_aim()
	var side := n.cross(UP)
	if not c.pane.is_empty():
		_curtain(c,out,t)
	if c.tower.is_finite():
		_fountain(c,out,t,n)
	if not c.jet.is_empty():
		for i in 12:
			var spot: Vector3 = c.jet.from.lerp(c.jet.to, fposmod(i/12.0+t*1.1,1.0))
			_drop(out,spot - UP * 0.128,-UP,side,0.091)
	if not c.trap.is_empty():
		for j: int in [-1,1]:
			_drop(out,c.trap.at + side * j * 0.478 - n * 0.624 + UP * 0.083,-n,side,0.179)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var d := n.rotated(UP, TAU * i / 3.0 + t * 1.61)
			_fall(out,c.source.torso.global_position + d * 0.415,-UP,d.cross(UP),0.41,t*1.8+i*0.3,0.074)
	for g: Dictionary in c.gleams:
		var u := clampf((t - float(g.born)) / float(c.gaze.ease_s),0.0,1.0)
		for i in 12:
			var dir: Vector3 = g.axis.rotated(UP,float(g.half)*((i+0.5)/6.0-1.0))
			_drop(out,g.at + dir * float(g.r) * u - UP * 0.74 * u*u,-UP,dir.cross(UP),0.12 - u*0.054)
	for e: Dictionary in c.tears.values():
		_cheeks(c,out,e,t)
