extends RefCounted
## A low four-footed hound and a three-crease paper ambusher.
## The visible eyes always share the same nose and bite direction.
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const NIGHT := [Color("17131f"),Color("2c273b"),Color("48405c"),Color("645370")]
const AMBER := Color("ffb338")
const IRIS := Color("d19cff")
const UP := Vector3.UP


static func contact(c: Node,school: String,a: Vector3,b: Vector3,r: float) -> void:
	if c.retired or school not in ["light","psychic"]:
		return
	for body: CharacterBody3D in c.pets.duplicate():
		if not is_instance_valid(body) or body.dead:
			continue
		var center: Vector3 = body.global_position+UP*0.26
		var spot := a if a==b else Geometry3D.get_closest_point_to_segment(center,a,b)
		if spot.distance_to(center)<=r+0.38 and body.clear_line(spot,center):
			if school=="psychic":
				body.retire("scared")
			else:
				body.reveal()


static func eyes(out: Array,at: Vector3,d: Vector3,k: float,fold: bool) -> void:
	var side := d.cross(UP)
	for sign_: float in [-1.0,1.0]:
		var eye := at+side*0.122*k*sign_
		out.append(VoxelShape.cube(eye,0.104*k,IRIS if fold else AMBER,1.27))
		out.append(VoxelShape.cube(eye+side*sign_*0.069*k+UP*(0.047 if fold else 0.022)*k,0.053*k,IRIS if fold else AMBER,0.97))
		out.append(VoxelShape.cube(eye+d*0.051*k,0.036*k,NIGHT[0],0.053))


static func _hound(out: Array,at: Vector3,d: Vector3,k: float,t: float,jaw: float) -> void:
	var x := d.cross(UP)
	var shoulder := at+UP*0.31*k
	for j in range(-3,4):
		var h := shoulder+d*float(j)*0.093*k
		out.append(VoxelShape.cube(h,(0.25+0.032*cos(j))*k,NIGHT[1],0.093))
		if j>0:
			out.append(VoxelShape.cube(h+UP*0.12*k,0.127*k,NIGHT[2],0.13))
	for s: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var phase := t+(PI if end*s<0.0 else 0.0)
			var root := shoulder+(x*s*0.113+d*0.228*end)*k
			var knee := root+(d*(sin(phase)*0.09-end*0.067)-UP*0.126)*k
			var pad := root+(d*sin(phase)*0.155-UP*(0.264-maxf(0.0,cos(phase))*0.092))*k
			Line.line(out,root,knee,0.103*k,NIGHT[2],0.12)
			Line.line(out,knee,pad,0.079*k,NIGHT[0],0.11)
			out.append(VoxelShape.cube(pad,0.108*k,NIGHT[3],0.14))
	var skull := shoulder+(d*0.316+UP*0.073)*k
	out.append(VoxelShape.cube(skull,0.261*k,NIGHT[1],0.081))
	out.append(VoxelShape.cube(skull+d*0.168*k-UP*0.034*k,0.136*k,NIGHT[0],0.056))
	out.append(VoxelShape.cube(skull+d*0.15*k-UP*(0.108+jaw*0.089)*k,0.101*k,NIGHT[2],0.094))
	for q: float in [-1.0,1.0]:
		Line.line(out,skull+x*q*0.071*k,skull+(x*q*0.168+UP*0.244-d*0.055)*k,0.082*k,NIGHT[2],0.102)
	for i in 9:
		var u := i/8.0
		var pos := shoulder+(-d*(0.287+0.369*u)+UP*(0.28*u*u)+x*sin(t*0.41+u*3.0)*u*0.16)*k
		out.append(VoxelShape.cube(pos,0.115*k*(1.0-0.55*u),NIGHT[1],0.071))


static func _fold(out: Array,at: Vector3,d: Vector3,t: float,jaw: float) -> void:
	var x := d.cross(UP)
	var spine := at+UP*0.28
	for s: float in [-1.0,1.0]:
		for i in 11:
			var u := i*0.1
			var p := spine+d*(u*0.72-0.35)+x*s*0.041
			var edge := p+x*s*0.244*sin(PI*u)+UP*(0.19+0.052*cos(t*0.9))*sin(PI*u)-d*0.21
			Line.line(out,p,edge,0.083,NIGHT[i%3],0.13)
			if i%3==0:
				Line.line(out,edge,edge-UP*0.24+d*0.065,0.052,NIGHT[3],0.18)
		var knee := spine+x*s*0.19-d*0.11
		var foot := knee+d*(0.15+sin(t)*0.106)-UP*(0.23-0.09*maxf(0.0,cos(t)))
		Line.line(out,knee,foot,0.093,NIGHT[2],0.14)
		Line.line(out,spine,spine+d*0.55+x*s*0.056-UP*(0.01+0.065*jaw),0.103,NIGHT[1],0.15)


static func draw(c: Node,out: Array,calm: bool) -> void:
	for body: CharacterBody3D in c.pets:
		if not is_instance_valid(body) or body.dead:
			continue
		var at: Vector3 = body.global_position
		var d: Vector3 = body.face
		var k := 0.8 if body.small else 1.0
		var jaw := clampf(1.0-(float(c.age)-float(body.snap))*4.1,0.0,1.0) if body.bites else 0.0
		var t := 0.0 if calm else float(body.stride)
		if not body.dark:
			if body.folded:
				_fold(out,at,d,t,jaw)
			else:
				_hound(out,at,d,k,t,jaw)
		var nose := at+(UP*0.416+d*0.416)*k
		eyes(out,nose,d,k,body.folded)
