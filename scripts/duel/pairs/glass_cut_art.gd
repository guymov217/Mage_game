extends RefCounted
## A single bright bevel, not a crescent. Walls grow into a stationary
## row of alternating high and low chisels with open V-shaped notches.
const Line := preload("res://scripts/duel/pairs/searing_art.gd")
const BLUE := Color("146295")
const ICE := Color("40cbec")
const WHITE := Color("f6ffff")
const FLASH := Color("b7ffef")
const BACK := Color("0b365e")
const UP := Vector3.UP


static func flying(t: float, _speed: float, turn: float, half_m: float, edge: Dictionary) -> Array:
	var out := []
	_wedge(out,Vector3.ZERO,Vector3.FORWARD,turn,half_m*2.35,edge.sharp,9)
	var side := Line.edge(Vector3.FORWARD,turn)
	for i in 9:
		var u := fposmod(t*3.5+i*0.17,1.0)
		var p := Vector3.BACK*(half_m*1.3+u*0.58)+side*(1.0-u)*half_m*0.79
		out.append(VoxelShape.cube(p,0.052*(1.0-u),WHITE if i % 3 else ICE,0.8))
	return out


static func _wedge(out: Array, at: Vector3, way: Vector3, turn: float, length: float, sharp: bool, n: int) -> void:
	var e := Line.edge(way,turn)
	var step := length/n
	for i in range(n+1):
		var a := at+way*length*(0.68-float(i)/n)
		var width := ceili(i*0.61)
		for j in range(width+1):
			var p := a+e*step*(0.22*i-j)
			var tint := WHITE if j == 0 and sharp else (ICE if j < width*0.62 else BLUE)
			out.append(VoxelShape.cube(p,step*1.21,tint,2.5 if j == 0 and sharp else 0.39,1.0,0.9))


static func _wall(out: Array, c: Node, s: Dictionary) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var up := clampf(float(c.age)/float(c.cfg.stand_s),0.0,1.0)
	var w := float(s.width)
	var h := float(s.height)*up
	var n := maxi(2,ceili(h/0.115))
	for i in range(n+1):
		var k := float(i)/n
		var mid: Vector3 = s.at+UP*(0.05+h*k)+side*(k*w*0.405*float(s.turn))
		var half := w*0.5*(1.0-k)
		var cols := maxi(1,ceili(half*2.0/0.12))
		for j in range(cols+1):
			var d := 1.0-2.0*j/cols
			var p := mid+side*d*half*float(s.turn)
			var tint := BLUE if j == 0 else (BACK if j == 1 else ICE)
			if j == cols:
				tint = WHITE
			out.append(VoxelShape.cube(p,0.13,tint,1.76 if j == cols else 0.24,1.0,1.0))
			if j > 0 and j < cols:
				var glint := FLASH if posmod(i+j,9) == int(c.age*5.0)%9 else tint
				out.append(VoxelShape.cube(p-c.flat_aim()*0.076,0.096,glint,0.47,1.0,1.0))


static func _score(out: Array, s: Dictionary, cfg: Dictionary) -> void:
	if not s.on.holds():
		return
	var t := float(s.t)
	var u := minf(1.0,t/float(cfg.warn_s))
	var alpha := clampf((float(cfg.line_s)-t)/0.22,0.0,1.0)
	var axis: Vector3 = s.on.part.global_basis*s.axis
	var n: Vector3 = s.on.out()
	var a: Vector3 = s.on.at()+n*0.047
	var span := 0.22 if s.cold else 0.135
	for i in range(-10,11):
		var k := float(i)/10.0
		if k > u*2.0-1.0:
			continue
		var p := a+axis*k*span
		out.append(VoxelShape.cube(p,0.046*alpha,BACK,0.12))
		out.append(VoxelShape.cube(p+n*0.024,0.031*alpha,WHITE if s.cold else ICE,2.1 if s.cold else 0.44))
		if i % 5 == 0 and s.cold:
			for j in range(-3,4):
				out.append(VoxelShape.cube(p+n.cross(axis)*0.022*j,0.022*alpha,FLASH,1.7))
	if s.snap:
		for i in 12:
			var d := n.cross(axis).rotated(axis,TAU*i/12.0)
			out.append(VoxelShape.cube(a+axis*(u*2.0-1.0)*span+d*0.077,0.033,WHITE,1.5))


static func paint(c: Node,out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var cfg: Dictionary = c.cfg
	for s: Dictionary in c.scores:
		_score(out,s,cfg)
	for s: Dictionary in c.teeth:
		_wall(out,c,s)
	if not c.saw.is_empty():
		var start: Vector3 = c.saw.from
		var end: Vector3 = c.saw.to
		var n := clampi(ceili(start.distance_to(end)/0.071),1,220)
		var axis := Line.edge(c.saw.dir,-PI/6.0)
		for i in n:
			var u := (i+fposmod(t*34.0,1.0))/n
			var p := start.lerp(end,u)
			out.append(VoxelShape.cube(p,0.082,BLUE,0.48))
			for j in range(i%4+1):
				out.append(VoxelShape.cube(p+axis*(0.048*j+0.026),0.071,WHITE if j == i%4 else ICE,0.91))
	if c.hunt.is_finite():
		var k := clampf(t/float(cfg.hunt_s),0.0,1.0)
		var p: Vector3 = c.hunt+UP*float(cfg.rise_m)*k
		_wedge(out,p,flat.rotated(UP,t*3.4),t*3.0,0.73,true,9)
		for i in 7:
			out.append(VoxelShape.cube(c.hunt+UP*(0.08+float(cfg.rise_m)*k*i/10.0),0.094-i*0.007,ICE,0.71))
	if c.fan.is_finite():
		var u := minf(1.0,t/float(cfg.ring_s))
		for i in 22:
			var d := flat.rotated(UP,TAU*i/22.0+u*0.66)
			_wedge(out,c.fan+d*c.spec.radius_m*u,d,-PI/6.0,0.19+0.29*u,true,4)
	if not c.trap.is_empty():
		for i in 5:
			var d := flat.rotated(UP,TAU*i/5.0)
			var s: Vector3 = c.trap.at+d*c.trap.r*0.72+UP*0.114
			var up := clampf(t/float(cfg.arm_s),0.0,1.0)
			_wedge(out,s,(-d+UP*up*0.7).normalized(),-PI/6.0,0.53,true,6)
			for j in 6:
				out.append(VoxelShape.cube(s-UP*0.07-d*j*0.117,0.098,BLUE if j % 2 else ICE,0.76))
	for s: Dictionary in c.stuck:
		if is_instance_valid(s.b):
			var d: Vector3 = (s.b.global_basis*s.d).normalized()
			_wedge(out,s.b.to_global(s.a)-d*0.19,d,0.0,0.48,true,7)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 8:
			var d := flat.rotated(UP,TAU*i/8.0)
			var p: Vector3 = c.source.torso.global_position+d*0.32
			_wedge(out,p,(d+UP*1.5).normalized(),-PI/6.0,0.4,true,5)
