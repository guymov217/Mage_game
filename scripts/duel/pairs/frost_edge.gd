extends RefCounted
## The chisel-thin gold spine stays legible inside a double blue cutting edge.
## Rime grows in opposite branches along the actual angle of the incision.
const RazorArt := preload("res://scripts/duel/pairs/searing_art.gd")
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
const ICE := Color("44dffc")
const BLUE := Color("1269ae")
const SNOW := Color("e3ffff")
const GOLD := Color("ffdb7c")
const UP := Vector3.UP


static func flying(t: float, _speed: float, turn: float, half_m: float, bare := false) -> Array:
	var out := []
	_arc(out,Vector3.ZERO,Vector3.FORWARD,turn,half_m*1.58,t,10,bare)
	if bare:
		return out
	var e := RazorArt.edge(Vector3.FORWARD,turn)
	for i in 12:
		var u := fposmod(t*4.5+i*0.245,1.0)
		var a := e * half_m * (1.5-u*0.56) * (1.0 if i % 2 else -1.0)
		var curl := e.cross(Vector3.FORWARD) * sin(PI*u*2.0) * 0.06
		out.append(VoxelShape.cube(a+curl+Vector3.BACK*(u*0.62+0.13),half_m*(1.0-u)*0.28,SNOW,1.5))
	return out


static func _arc(out: Array, at: Vector3, way: Vector3, turn: float, span: float, t: float, n: int, bare := false) -> void:
	var e := RazorArt.edge(way,turn)
	var step := span/n
	for i in range(-n,n+1):
		var u := float(i)/n
		var mid := 1.0-u*u
		var p := at+span*(e*u+way*(0.69*mid-0.48))
		var shine := pow(maxf(0.0,cos(t*17.0-u*5.2)),7.0)
		out.append(VoxelShape.cube(p,step*1.48,GOLD,0.65))
		if bare:
			continue
		out.append(VoxelShape.cube(p+way*step,step*1.36,ICE.lerp(SNOW,shine),1.25+shine))
		if i % 2 == 0 and mid > 0.12:
			out.append(VoxelShape.cube(p-way*step,step*1.3,BLUE,0.22))
			out.append(VoxelShape.cube(p-way*step*(2.0+mid),step*1.05,ICE,1.18))


static func _wound(out: Array,s: Seam) -> void:
	if not s.valid() or not s.on.holds():
		return
	var normal := s.on.out()
	var edge := (s.on.part.global_basis*s.along).normalized()
	var side := normal.cross(edge).normalized()
	var a := s.on.at()+normal*0.048
	var fade := clampf((s.life-s.t)/0.2,0.0,1.0)
	var reach := clampf(s.t/0.14,0.13,1.0)
	for i in range(-8,9):
		var u := float(i)/8.0
		if absf(u) > reach:
			continue
		var base := a+edge*s.span*u
		out.append(VoxelShape.cube(base,0.049*fade,BLUE,0.24))
		out.append(VoxelShape.cube(base+normal*0.025,0.034*fade,SNOW,1.53))
		if i % 2:
			continue
		for sign_ in [-1.0,1.0]:
			var branch := side*float(sign_)+edge*(0.7 if i >= 0 else -0.7)+normal*0.27
			var n := 2 if i % 4 else 4
			for j in range(1,n+1):
				var point := base+branch*0.026*j*reach
				out.append(VoxelShape.cube(point,(0.041-j*0.004)*fade,SNOW if j == n else ICE,1.08))
				if j == 2 and n == 4:
					out.append(VoxelShape.cube(point-edge*0.03,0.022*fade,SNOW,1.1))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var cfg: Dictionary = c.cfg
	var flat: Vector3 = c.flat_aim()
	for s: Seam in c.seams:
		_wound(out,s)
	for lodged: Dictionary in c.stuck:
		if is_instance_valid(lodged.b):
			var way: Vector3 = (lodged.b.global_basis*lodged.d).normalized()
			_arc(out,lodged.b.to_global(lodged.a)-way*0.05,way,0.0,0.24,t,7,lodged.get("bare",false))
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b)/0.065),1,260)
		for i in n:
			var p := a.lerp(b,(i+fposmod(t*31.0,1.0))/n)
			out.append(VoxelShape.cube(p,0.076,ICE if i % 4 else SNOW,1.34))
			if i % 5 == 0:
				_arc(out,p,c.saw.dir,sin(t*14.0)*0.6,0.1,t,3)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		# Each rooted spine carries two opposing rows of splitting crystals.
		var across: Vector3 = flat.cross(UP)
		var spine := UP + across * (0.14 if i % 2 else -0.14)
		var high := float(cfg.wall_high_m) * (1.0 if i % 2 else 0.79)
		for j in 16:
			var u := j / 15.0
			var point := foot + spine * (0.08 + high * u)
			var glint := pow(maxf(0.0, cos(t * 6.0 - u * 6.4 + i)), 6.0)
			var size := 0.213 - 0.123 * pow(u, 3.0)
			out.append(VoxelShape.cube(point, size, BLUE.lerp(ICE, u), 0.38, 1.0, 1.0))
			out.append(VoxelShape.cube(point - flat * size * 0.45, size * 0.58, ICE.lerp(SNOW, glint), 0.55 + glint))
			if j in [2, 6, 10]:
				for branch in [-1, 1]:
					for k in range(1, 6):
						var at := point + (UP * 0.112 + across * (0.062 * float(branch)) - flat * 0.038) * k
						out.append(VoxelShape.cube(at, 0.153 - k * 0.016, ICE if k < 4 else SNOW, 0.58 + glint))
	if c.fan.is_finite():
		var r := float(c.spec.radius_m)*minf(1.0,t/float(cfg.ring_s))
		for i in 16:
			var d := flat.rotated(UP,TAU*i/16.0+t*3.2)
			_arc(out,c.fan+d*r,d,-PI/6.0,0.12+r*0.17,t,5)
	if not c.trap.is_empty():
		var armed := clampf(t/float(cfg.arm_s),0.0,1.0)
		for i in 6:
			var d := flat.rotated(UP,TAU*i/6.0)
			var center: Vector3 = c.trap.at+UP*0.051
			_arc(out,center+d*float(c.trap.r)*0.8,-d,-PI/6.0+armed*0.19,0.27,t,5)
			for j in 9:
				var pos := center+d*float(c.trap.r)*(j+1)*0.076
				out.append(VoxelShape.cube(pos,0.075,ICE if j % 3 else SNOW,0.35+armed))
				if j in [3,6]:
					for turn in [-0.79,0.79]:
						for k in range(1,4):
							out.append(VoxelShape.cube(pos+d.rotated(UP,turn)*0.06*k,0.056,BLUE,armed))
	if c.hunt.is_finite():
		var up := clampf(t/float(cfg.hunt_s),0.0,1.0)
		var a: Vector3 = c.hunt+UP*float(cfg.rise_m)*up
		_arc(out,a,flat.rotated(UP,t*6.0),t*4.0,0.36,t,9)
		for i in 18:
			var u := fposmod(t*1.6+i/18.0,1.0)
			var d := flat.rotated(UP,TAU*u*1.25)
			out.append(VoxelShape.cube(a+d*(0.34-0.27*u)-UP*u*up,0.06,ICE if i % 3 else GOLD,1.05))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL","forearmR"]:
			var arm: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed:
				for i in 3:
					var d := arm.global_basis.x.rotated(arm.global_basis.y,TAU*i/3.0+t*3.0)
					_arc(out,arm.global_position+d*0.115,d,-PI/6.0,0.15,t,5)
