extends RefCounted
## Apparent size and speed are deliberately unreliable. A real footprint
## is a grounded black diamond, never duplicated for a projection.
const LILAC := [Color("674589"),Color("c388fc"),Color("fff2e6"),Color("ffb258")]
const INK := Color("221b37")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP


static func touch() -> Dictionary:
	return {"kind":"plaster","colors":LILAC,"size":0.049,"fill":0.12,
		"top":1.0,"climb_s":0.17,"burn_s":0.08,"linger_s":0.49,"emit":0.56}


static func lens(out: Array,at: Vector3,x: Vector3,y: Vector3,k: float,t: float) -> void:
	var d := x.cross(y)
	for i in range(-5,6):
		var u := i/5.0
		var point := at+x*0.27*k*u
		for side: int in [-1,1]:
			var p := point+y*side*(1.0-u*u)*0.15*k
			out.append(VoxelShape.cube(p,0.078*k,LILAC[3] if side>0 else LILAC[1],0.89))
	var iris := at+x*k*0.052*sin(t*2.6)
	out.append(VoxelShape.cube(iris,k*0.174,LILAC[0],0.23))
	out.append(VoxelShape.cube(iris+d*0.09*k,k*0.093,LILAC[2],1.04))


static func _shadow(c: Node,out: Array,a: Vector3,k: float) -> void:
	var foot: Vector3 = c.ground(a)
	if not foot.is_finite():
		return
	for i in 7:
		var offset := (i-3)*0.058*k
		var p := foot+Vector3.RIGHT*offset+UP*0.041
		out.append(VoxelShape.cube(p,0.081,INK,0.0))
		if i>0 and i<6:
			out.append(VoxelShape.cube(p+Vector3.BACK*0.067,0.074,INK,0.0))


static func show(c: Node,out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	var real := int(c.real_index)
	var active: Array = [real] if c.exposed else [0,1,2,3]
	var place := Vector3.INF
	for shot: SolidPieces.Piece in c.thrown:
		if shot.in_flight():
			place = shot.pos
			_shadow(c,out,place,float(c.scales[real]))
			break
	if not c.drift.is_empty():
		place = c.drift.at+c.ev.aim_dir*float(c.cfg.speed_mps)*(t-float(c.drift.born) if not c.quiet else 0.03)
	if place.is_finite() and not c.exposed:
		for j: int in c.masks.size():
			var k := float(c.scales[c.masks[j]])
			var anchor: Vector3 = c.ev.tip
			var a := anchor.lerp(place,clampf(1.24-k*0.23,0.68,1.11))
			var side := x*(j-1)*0.72+UP*(0.62 if j==1 else -0.23)
			lens(out,a+side,x,UP,k,t)
	for q: Dictionary in c.marks+c.fields+([] if c.trap.is_empty() else [c.trap]):
		var r := float(q.r)
		var a: Vector3 = q.at+UP*0.085
		_shadow(c,out,a,1.14)
		for i: int in active:
			var k := float(c.scales[i])
			var shift := Vector3.ZERO if i==real else x*(i-real)*0.54+d*((i%2)-0.5)*1.26
			var p := a+shift
			var h := k*(1.92 if c.spec.form=="raise" else 1.14 if c.spec.form=="wall" else 0.19)
			for j in 9:
				var edge := d.rotated(UP,j*TAU/9.0)
				var bead := p+edge*minf(k*r*0.71,2.9)
				out.append(VoxelShape.cube(bead,0.109,LILAC[1+j%3],0.67))
			if h>0.34:
				Line.line(out,p,p+UP*h,0.137,LILAC[0],0.61)
			lens(out,p+UP*h,x,UP,k,t)
		if out.size()>830:
			break
	if not c.jet.is_empty():
		for i: int in active:
			var k := float(c.scales[i])
			var tip: Vector3 = c.jet.to
			var shift := Vector3.ZERO if i==real else x*0.41*(i-real)+UP*0.21*(i%2)
			# Weave the four threads together until the last third, then fan out.
			# All four keep the same glint so the true lens is not singled out.
			var count := clampi(ceili(c.jet.from.distance_to(tip)/0.21),12,74)
			for j in count:
				var u := (j+0.25*i)/float(count)
				var spread := smoothstep(0.65,1.0,u)
				var turn := (u*2.5-t*0.7)*TAU+float(i)*PI*0.5
				var braid := (x*cos(turn)+UP*sin(turn))*0.049
				var p: Vector3 = c.jet.from.lerp(tip,u)+braid.lerp(shift,spread)
				out.append(VoxelShape.cube(p,lerpf(0.093,0.117*k,spread),LILAC[1+(j+i)%3],0.92))
			lens(out,tip+shift,x,UP,k,t)
		_shadow(c,out,c.jet.to,1.0)
	for q: Dictionary in c.changes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var foot: Vector3 = q.f.torso.global_position
		lens(out,foot+UP*1.04,x,UP,float(q.k),t)
