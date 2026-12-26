extends RefCounted
## A long cyan, fork-barbed dart. A violet palm moves down its shaft and
## disappears with the broken tail. A small white cap remains on the skin.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const WHITE := Color("f3ffff")
const CYAN := Color("68e5fc")
const ICE := [Color("3271a5"),Color("4eb6de"),CYAN,WHITE]
const RED := [Color("722438"),Color("b84451")]
const UP := Vector3.UP


static func _point(out: Array, base: Vector3, axis: Vector3, size: float) -> void:
	var frame := Hand.facing(base,axis)
	for j in 9:
		var u := j/8.0
		var width := 0.044*size*(1.0-0.55*u)
		for x in range(-2,3):
			if absi(x) > 2.2*(1.0-u):
				continue
			var p := frame*(Vector3(x*0.038,0.0,-j*0.057)*size)
			out.append(VoxelShape.cube(p,width+0.016*size,ICE[3-absi(x)],0.95 if x == 0 else 0.30))
	for side in [-1.0,1.0]:
		for j in 4:
			var local := Vector3(float(side)*(0.062+j*0.024),0.0,-0.22+0.054*j)*size
			out.append(VoxelShape.cube(frame*local,0.058*size,ICE[2+j%2],0.85))


static func dart(t: float, _v: float) -> Array:
	var out := []
	_point(out,Vector3.BACK*0.23,Vector3.FORWARD,1.0)
	for i in 6:
		out.append(VoxelShape.cube(Vector3(sin(t*12.0+i)*0.023,0.0,0.25+0.077*i),0.075-i*0.009,ICE[3-i%3],1.33))
	return out


static func _pin(c: Node, out: Array, s: RefCounted) -> void:
	var t: Transform3D = s.on.frame()
	var axis := t.basis.y
	var u := clampf(float(s.t)/float(c.cfg.clamp_s),0.0,1.0)
	for i in int(s.pins):
		var spot := t.origin+t.basis.x*i*0.053
		if not s.flush:
			var tail := spot+axis*(0.42-0.24*smoothstep(0.16,0.93,u))
			_point(out,tail,-axis,0.86)
			if i == 0:
				var hand := Hand.round_limb(tail-axis*0.06,axis,t.basis.z,0.054,0.43)
				Hand.far_cubes(out,hand,0.43,0.17+0.81*minf(1.0,u*2.7),1.31)
		else:
			var fade := clampf((float(c.cfg.plug_s)+float(c.cfg.clamp_s)-float(s.t))*3.4,0.0,1.0)
			var top := spot+axis*0.039
			for x in range(-2,3):
				for z in range(-2,3):
					var rr := x*x+z*z
					if rr <= 5:
						var p := top+(t.basis.x*x+t.basis.z*z)*0.033
						out.append(VoxelShape.cube(p,0.042*fade,WHITE if rr <= 2 else CYAN,1.07))
			if i == 0:
				for j in 6:
					var a := j*TAU/6.0
					var d := t.basis.x*cos(a)+t.basis.z*sin(a)
					for k in 3:
						var at := top+d*(0.104+k*0.026)-axis*0.013*k
						out.append(VoxelShape.cube(at,0.031*fade,ICE[3-k],0.75))


static func _sites(c: Node, out: Array) -> void:
	for b: Dictionary in c.panels:
		var xf: Transform3D = b.body.global_transform
		for row in 8:
			for col in 3:
				var p := xf*Vector3((col-1)*b.size.x/3.0,(row-3.5)*b.size.y/8.0,0.0)
				out.append(VoxelShape.cube(p,0.232,ICE[1+(row+col)%2],0.18))
			if row%2 == 0:
				for sign_ in [-1.0,1.0]:
					var p := xf*Vector3(0,(row-3.5)*b.size.y/8.0,0.10*float(sign_))
					_point(out,p,xf.basis.z*float(sign_),0.52)
	if (c.post as Vector3).is_finite():
		for i in 10:
			var y := (i+0.5)*float(c.cfg.post_y)/10.0
			for j in 4:
				var a := j*PI*0.5+i*0.18
				var p: Vector3 = c.post+UP*y+Vector3(cos(a),0,sin(a))*0.087
				out.append(VoxelShape.cube(p,0.17,ICE[(i+j)%3],0.25))
		var tip: Vector3 = c.post+UP*float(c.cfg.post_y)
		_point(out,tip,c.flat_aim(),1.17)
		Hand.far_cubes(out,Hand.facing(tip+UP*0.15,c.flat_aim()),0.51,0.69)
	if not c.trap.is_empty():
		for i in range(-2,3):
			var dir: Vector3 = c.flat_aim().rotated(UP,i*0.52)
			var base: Vector3 = c.trap.at+dir*0.36+UP*0.052
			_point(out,base,(UP-dir*0.8).normalized(),0.56)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 7:
			var d: Vector3 = c.flat_aim().rotated(UP,TAU*i/7.0+float(c.age))
			var base: Vector3 = c.source.torso.global_position+d*0.28+UP*0.24
			_point(out,base,(d+UP*0.45).normalized(),0.61)


static func paint(c: Node, out: Array) -> void:
	for s: RefCounted in c.seals:
		if s.live() and s.on.holds():
			_pin(c,out,s)
	for tail: Dictionary in c.tails:
		var d := (tail.dir as Vector3).rotated(UP,float(tail.t)*17.0)
		_point(out,tail.at,d,0.53)
	if not c.jet.is_empty():
		var from: Vector3 = c.jet.from
		var to: Vector3 = c.jet.to
		var n := maxi(1,ceili(from.distance_to(to)/0.72))
		for i in n:
			var u := (i+fposmod(float(c.age)*12.0,1.0))/n
			_point(out,from.lerp(to,u),c.jet.dir,0.56)
	_sites(c,out)
