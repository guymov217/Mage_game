extends RefCounted
## White pressure ribbons flare past the robe. Violet fingers stay fixed
## to the limb instead of travelling down the wind lane.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const WHITE := [Color("f8fbff"),Color("d4ebf2"),Color("9cbccb"),Color("7794ab")]
const UP := Vector3.UP


static func _wind(c: Node, g: Dictionary, out: Array) -> void:
	var tip: float = c.wind.head(g)
	var tail: float = c.wind.tail(g)
	var reach := tip-tail
	if reach <= 0.0:
		return
	var n := 32 if g.ring else 14
	var dir: Vector3 = g.dir
	var origin: Vector3 = g.from
	for i in n:
		var angle := TAU*i/n if g.ring else float(g.half)*(2.0*(i+0.5)/n-1.0)
		var way := Vector3(cos(angle),0,sin(angle)) if g.ring else dir.rotated(UP,angle)
		var u := fposmod(i*0.618+float(g.t)*1.43,1.0)
		var d := tip-reach*u*0.90
		var lift := UP*minf(d*0.12,0.5)*sin(i*2.40+float(g.t)*3.0)
		var at := origin+way*d+lift
		if not c.sees(origin,at):
			continue
		for j in 9:
			var t := j/8.0
			var p := at-way*minf(d,0.97)*t+UP*0.12*t*t
			out.append(VoxelShape.cube(p,0.092-0.051*t,WHITE[j/3],1.17-0.72*t))


static func _hold(c: Node, out: Array) -> void:
	for g: Node in c.grips:
		if g.done or not is_instance_valid(g.limb):
			continue
		var p: VoxelPart = g.limb
		var center := p.global_position
		var u := minf(1.0,float(g.dt_alive)/float(c.cfg.yank_s))
		if not g.dropped:
			var arm := p.global_transform.basis.y.normalized()
			var size := clampf(p.half_ext.x*3.2,0.40,0.62)
			var t := Hand.round_limb(center,arm,-g.dir,p.half_ext.z,size)
			Hand.far_cubes(out,t,size,0.22+0.77*sqrt(u),1.26,float(g.turn)<0.0)
			# The imprint trails back only as far as the original grip.
			for i in 5:
				var at := center.lerp(g.anchor,i*0.2)
				out.append(VoxelShape.cube(at,0.088-i*0.011,Hand.RIM,1.6))
		if not is_instance_valid(g.f) or not is_instance_valid(g.f.torso):
			continue
		var around: Vector3 = g.f.torso.global_position
		var fade := clampf(1.0-(float(g.dt_alive)-float(c.cfg.yank_s))/float(c.cfg.settle_s),0.0,1.0)
		for row in 3:
			for j in 11:
				var a := (u*3.4-j*0.15)*float(g.turn)+row*2.1
				var offset := Vector3(cos(a)*0.47,0.14-row*0.22+j*0.019,sin(a)*0.47)
				out.append(VoxelShape.cube(around+offset,fade*(0.098-0.006*j),WHITE[j/4],0.62))


static func _posts(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var age := float(c.age)
	for i in c.gate.size():
		var foot: Vector3 = c.gate[i]
		var back := 1.0 if i%2 == 0 else -1.0
		for j in 19:
			var y := fposmod(j/19.0+age*0.81,1.0)
			var p := foot+UP*(0.11+1.81*y)+dir*(0.23*sin(4.4*y)*back)
			out.append(VoxelShape.cube(p,0.084+0.052*sin(y*PI),WHITE[j%3],0.64))
		Hand.far_cubes(out,Hand.facing(foot+UP*(0.66+0.17*back)-dir*0.17*back,dir*back),0.34,0.21)
	if (c.mast as Vector3).is_finite():
		for i in 40:
			var h := i/39.0
			var d := dir.rotated(UP,h*7.5+age*3.4)
			out.append(VoxelShape.cube(c.mast+UP*(0.05+1.49*h)+d*(0.20+0.22*h),0.14,WHITE[i%3],0.87))
		Hand.far_cubes(out,Hand.facing(c.mast+UP*1.64,c.rotating),0.59,0.56)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		for i in range(-2,3):
			for j in 10:
				var t := j/9.0
				var p := foot+side*i*0.17+dir*(t-0.5)*(1.24-0.15*absi(i))
				p.y += 0.055+0.16*t*t
				out.append(VoxelShape.cube(p,0.117,WHITE[i+2 if i < 2 else 3],0.8))
		Hand.far_cubes(out,Hand.facing(foot-dir*0.35+UP*0.16,dir),0.53,0.16)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var at: Vector3 = c.source.torso.global_position
		for row in 3:
			for i in 10:
				var a := age*2.1+row*2.1-i*0.16
				out.append(VoxelShape.cube(at+Vector3(cos(a),0.58-0.06*i,sin(a))*0.39,0.092-0.004*i,WHITE[i%3],0.85))
		Hand.far_cubes(out,Hand.facing(at+UP*0.22-dir*0.36,dir),0.36,0.37)


static func paint(c: Node, out: Array) -> void:
	if c.wind != null:
		for g: Dictionary in c.wind.gusts:
			_wind(c,g,out)
	_hold(c,out)
	_posts(c,out)
