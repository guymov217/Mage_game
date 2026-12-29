extends RefCounted
## Balloon silk has open vertical ribs, press weights have a horizontal
## shoe and a square boss, and a magnet carries two bent, opposite poles.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const FOAM := Color("fffcde")
const GOLD := Color("ffa931")
const SILK := Color("ba95ff")
const DARK := Color("36324a")
const STEEL := Color("677ea7")
const EDGE := Color("beddff")
const RED := Color("f14650")
const TEAL := Color("64e1dc")


static func palette(first: String, last: String) -> Array:
	if last == "levitation":
		return [Color("5e4398"),SILK,FOAM,GOLD]
	return [DARK,EDGE,FOAM,GOLD] if first == "metal" else [DARK,TEAL,GOLD,RED]


static func silk(out: Array, a: Vector3, k: float, t: float, open := false) -> void:
	var r := 0.145*k
	if not open:
		out.append(VoxelShape.cube(a, 0.187*k, SILK, 0.79))
	for i in 6:
		var across := X.rotated(UP, TAU*i/6.0 + t*0.754)
		var prev := a - UP*r*1.32
		for j in 4:
			var v := float([-0.48,0.29,0.84,1.1][j])
			var here := a + (UP*v + across * float([0.75,1.0,0.67,0.0][j]))*r
			var hue := GOLD if j == 0 else (SILK if i%2 else FOAM)
			if open:
				Ink.line(out, prev, here, 0.039, hue, 0.82)
			else:
				out.append(VoxelShape.cube(here,0.067*k,hue,0.93))
			prev = here
	var knot := a - UP*r*1.42
	out.append(VoxelShape.cube(knot,0.068*k,GOLD,0.82))
	if not open:
		Ink.line(out,knot,knot - UP*r*0.76 + Z*r*0.57,0.037*k,FOAM)


static func stud(out: Array, a: Vector3, k: float) -> void:
	out.append(VoxelShape.cube(a, 0.216*k, DARK, 0.29))
	for i in 4:
		var u := UP.rotated(Z, i*PI/2.0)
		for j in range(-1,2):
			out.append(VoxelShape.cube(a + (u*0.112 + Z*j*0.083)*k, 0.087*k, EDGE if j == -1 else STEEL, 0.53))
		out.append(VoxelShape.cube(a + (u*0.12 - Z*0.12)*k,0.046*k,GOLD,1.18))
	for s in [-1.0,1.0]:
		out.append(VoxelShape.cube(a + Z*float(s)*0.116*k,0.099*k,GOLD,1.03))


static func magnet(out: Array, a: Vector3, k: float, t: float) -> void:
	out.append(VoxelShape.cube(a,0.162*k,DARK,0.28))
	for i in 2:
		var u := X.rotated(Z, i*PI+t*2.87)
		var side := u.cross(Z)
		for j in range(-3,4):
			var v := u*cos(float(j)*0.38) + side*sin(float(j)*0.38)
			var rim := a + v*k*0.119
			out.append(VoxelShape.cube(rim,0.06*k,FOAM if absi(j) == 3 else (RED if i == 0 else TEAL),0.96))
			out.append(VoxelShape.cube(rim - Z*0.051*k,0.047*k,GOLD,0.75))
		out.append(VoxelShape.cube(a + Z*(i-0.5)*k*0.17,0.087*k,STEEL,0.32))


static func icon(out: Array, first: String, last: String, at: Vector3, k: float, t: float) -> void:
	if last == "levitation":
		silk(out,at,k,t)
	elif first == "metal":
		stud(out,at,k)
	else:
		magnet(out,at,k,t)


static func show(c: Node, out: Array) -> void:
	var first: String = c.spec.subject
	var last: String = c.spec.payload
	var ink := palette(first,last)
	var t: float = 0.0 if c.quiet else c.age
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		for i in 9:
			var at := a.lerp(b,(i+fposmod(t*5.7,1.0))/9.0)
			var k: float = c.at_range(at.distance_to(a))
			if i%3 == 2:
				icon(out,first,last,at,k,t)
			else:
				out.append(VoxelShape.cube(at,0.116*k,ink[1],1.09))
		Ink.line(out,a,b,0.061,ink[2],0.91)
	var rows: Array = c.marks + c.fields
	if not c.trap.is_empty():
		rows.append(c.trap)
	for q: Dictionary in rows:
		var a: Vector3 = q.at + UP*0.061
		var r := float(q.r)
		var primed := q.has("measure")
		var k := float(q.get("measure",0.54))
		var side: Vector3 = c.flat_aim().cross(UP)
		var legs := 2 if c.spec.form == "wall" else 6
		for i in legs:
			var d := side.rotated(UP,TAU*i/legs)
			var z := d.cross(UP)
			var point := a + d*r*0.92
			if last == "levitation":
				for s in [-1.0,1.0]:
					Ink.line(out,point + z*float(s)*0.12, point - d*0.18 + UP*(0.085 if primed else 0.0),0.055,SILK,0.8)
				out.append(VoxelShape.cube(point - d*0.27,0.066,GOLD,1.02))
			elif first == "metal":
				Ink.line(out,point + z*0.14, point - z*0.14,0.09,STEEL)
				Ink.line(out,point,point - d*0.23,0.077,GOLD,0.94)
			else:
				Ink.line(out,point,point - d*0.24 + z*0.17,0.059,RED if i%2 else TEAL,0.9)
				out.append(VoxelShape.cube(point,0.076,GOLD,0.99))
		if not primed:
			out.append(VoxelShape.cube(a,0.128,ink[2],1.23))
			continue
		var y := 0.33
		if last == "levitation":
			y = 0.89 + 0.17 * sin(t*3.0 + a.x)
		elif first == "metal":
			y = 0.18 if c.spec.form != "wall" else 0.91
		else:
			y = 0.74 if c.spec.form != "raise" else 1.36
			if c.spec.form == "raise":
				Ink.line(out,a,a+UP*y,0.184,STEEL)
		if c.spec.form == "wall":
			Ink.line(out,a,a+UP*1.84,0.084,ink[0])
			out.append(VoxelShape.cube(a + UP*1.84,0.154,ink[3],0.98))
		if not q.has("deck"):
			icon(out,first,last,a + UP*y,k*1.22,t)
	for q: Dictionary in c.pops:
		var u := clampf((float(c.age)-float(q.born))/0.45,0.0,1.0)
		for i in 8:
			var v := X.rotated(UP,i*PI/4.0)+UP*sin(i*2.86)
			out.append(VoxelShape.cube(q.at + v*u*0.47*float(q.k),0.078*(1.0-u),ink[2 if i%2 else 1],1.26))
