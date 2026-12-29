extends RefCounted
const Coal := preload("res://scripts/duel/pairs/charcoal_piece.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP


static func paint(c: Node,out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	if not c.jet.is_empty():
		for i in 34:
			var a: Vector3 = c.jet.from.lerp(c.jet.to,i/33.0)
			var offset := UP*sin(i*1.64-t*2.4)+side*cos(i*1.64-t*2.4)
			out.append(VoxelShape.cube(a+offset*0.079,0.095,Coal.BRASS if i%4==0 else Coal.COAL[i%4],0.38))
	if not c.trap.is_empty():
		for i in 27:
			var d := side.rotated(UP,TAU*i/27.0)
			var a: Vector3 = c.trap.at+d*(0.29+0.41*(i%2))+UP*0.067
			out.append(VoxelShape.cube(a,0.14,Coal.BRASS if i%5==0 else Coal.COAL[i%3],0.48))
	if c.coat>0.0 and is_instance_valid(c.source.torso):
		var p: VoxelPart = c.source.torso
		for i in 24:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/24.0)
			out.append(VoxelShape.cube(p.to_global(d*p.half_ext*1.31+UP*0.084*sin(i*1.78)),0.121,Coal.BRASS if i%6==0 else Coal.COAL[i%3],0.35))
	if c.spec.form in ["wall","raise"]:
		for q: Dictionary in c.marks+c.fields:
			var h := 2.54 if c.spec.form=="raise" else 1.22
			h *= clampf((c.age-float(q.born))/float(c.cfg.arm_s),0.073,1.0)
			if int(q.get("charges",1))==0:
				h *= 0.45
			var a: Vector3 = q.at+UP*h
			for i in 19:
				var step := (i/18.0-0.5)*1.26
				var top := a+side*step+UP*0.73*sin(PI*i/18.0)
				Line.line(out,q.at+side*step+UP*0.067,top,0.098,Coal.COAL[(i/3)%3],0.09)
				out.append(VoxelShape.cube(top,0.149,Coal.BRASS if i%3==0 else Coal.COAL[3],0.71))
			for i in 23:
				var a1 := i*2.399+t*0.47
				var d := Vector3(cos(a1),sin(i*1.69+t),sin(a1))
				out.append(VoxelShape.cube(a+UP*0.66+d*0.49,0.274-0.123*(i%2),Coal.COAL[i%4],0.098))
	for q: Dictionary in c.clouds:
		var r := float(q.r)*clampf(minf(c.age-float(q.born),float(q.end)-c.age)*4.7,0.13,1.0)
		for i in 43:
			if q.clear and i%3:
				continue
			var a := i*2.4+t*0.44
			var y := cos(i*1.753+t*0.69)*0.81
			var point: Vector3 = q.at+Vector3(cos(a),0,sin(a))*sqrt(1.0-y*y)*r+UP*y*r
			var size := (0.062 if q.clear else (0.238 if i%4 else 0.123))*r
			out.append(VoxelShape.cube(point,size,Coal.COAL[i%4],0.09))
			if i%4==0:
				out.append(VoxelShape.cube(point+UP*0.111,0.058,Coal.BRASS,0.77))
	for q: Dictionary in c.banks:
		var u := clampf((c.age-float(q.born))/0.5,0.0,1.0)
		var r := float(q.r)*(0.76 if c.quiet else 0.35+u*0.67)
		for i in 24:
			var d := side.rotated(UP,TAU*i/24.0)
			var at: Vector3 = q.at+d*r+UP*(0.126*sin(i)+u*0.57)
			out.append(VoxelShape.cube(at,0.187*(1.0-u),Coal.HOT if i%2 else Coal.BRASS,0.91))
