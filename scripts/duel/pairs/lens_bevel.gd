extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const AMBER := Color("ffb547")
const BONE := Color("fff9df")
const RED := Color("e72352")
const BLOOD := Color("781633")
const TEAL := Color("13bcb4")
const PEARL := Color("c0fffc")
const ULTRA := Color("9258fa")
const DEEP := Color("513494")


static func ink(first: String,last: String) -> Array:
	if first=="sound" or last=="sound":
		return [TEAL,PEARL,BONE,AMBER]
	if first=="arcane":
		return [TEAL,PEARL,BONE,AMBER]
	return [BLOOD,RED,BONE,AMBER] if last=="blood" else [DEEP,ULTRA,PEARL,AMBER]


static func gem(out: Array,first: String,last: String,a: Vector3,k: float,t: float) -> void:
	var palette := ink(first,last)
	out.append(VoxelShape.cube(a,0.164*k,palette[1],0.83))
	for i in 14:
		var d := X.rotated(Z,i*TAU/14.0+t*2.21)
		if first=="arcane":
			out.append(VoxelShape.cube(a+d*0.121*k,0.056*k,TEAL,1.03))
			out.append(VoxelShape.cube(a+d*0.081*k-Z*0.072*k,0.053*k,BONE,1.21))
		elif last=="blood":
			out.append(VoxelShape.cube(a+d*0.084*k,0.067*k,BLOOD,0.45))
			out.append(VoxelShape.cube(a+d*0.127*k,0.047*k,AMBER,1.07))
		else:
			out.append(VoxelShape.cube(a+d*0.088*k,0.061*k,ULTRA,0.72))
			out.append(VoxelShape.cube(a+d*0.138*k,0.049*k,AMBER,1.18))
			out.append(VoxelShape.cube(a+d.rotated(UP,1.34)*0.125*k,0.052*k,PEARL,0.94))
	if last=="blood":
		for i in 5:
			out.append(VoxelShape.cube(a+Z*(0.09+i*0.051)*k,(0.128-i*0.018)*k,RED,0.67))
		out.append(VoxelShape.cube(a+(UP*0.058-X*0.049-Z*0.096)*k,0.056*k,BONE,1.05))


static func palm(out: Array,a: Vector3,d: Vector3,k: float) -> void:
	var side := d.cross(UP).normalized()
	out.append(VoxelShape.cube(a,0.243*k,PEARL,0.88))
	for i in 4:
		var root := a+side*(i-1.5)*0.088*k
		var tip := root+UP*float([0.286,0.378,0.341,0.26][i])*k
		Ink.line(out,root,tip,0.077*k,TEAL,0.84)
		out.append(VoxelShape.cube(tip,0.086*k,BONE,1.17))
	Ink.line(out,a,a+(side*0.258+d*0.1+UP*0.065)*k,0.088*k,BONE,0.94)


static func sketch(c: Node, out: Array) -> void:
	var palette := ink(c.spec.subject,c.spec.payload)
	var t: float = 0.0 if c.quiet else c.age
	var marks: Array = c.marks+c.fields
	if not c.trap.is_empty():
		marks.append(c.trap)
	for q: Dictionary in marks:
		var a: Vector3 = q.at + UP*0.066
		var r := float(q.r)
		var d: Vector3 = c.flat_aim()
		var live := q.has("measure")
		var n := 2 if c.spec.form=="wall" else 6
		for i in n:
			var v := d.rotated(UP,i*TAU/n)
			var x := v.cross(UP)
			var rim := a + v*r*0.936
			for side in [-1.0,1.0]:
				var b := rim - v*0.21 + x*float(side)*0.119
				Ink.line(out,rim,b,0.062,palette[1],0.94)
			out.append(VoxelShape.cube(rim - v*0.347,0.068,AMBER,0.97))
		if not live:
			out.append(VoxelShape.cube(a,0.148,palette[1],0.92))
			continue
		if c.spec.subject=="arcane":
			if c.spec.form=="raise":
				Ink.line(out,a,a+UP*1.39,0.146,BONE)
			var y := 1.36 if c.spec.form=="raise" else 0.75 if c.spec.form=="wall" else 0.17
			palm(out,a+UP*(y+sin(t*3.09)*0.055),d,1.19)
		elif c.spec.payload=="blood":
			var high := 1.61 if c.spec.form in ["wall","raise"] else 0.5
			for j in 3:
				var x := d.cross(UP)*(j-1.0)
				for i in 8:
					var u := (i+fposmod(t*4.3+j,1.0))/8.0
					var pt := a+UP*high*(2.89*u-2.23*u*u)+x*0.56*u
					out.append(VoxelShape.cube(pt,0.101-u*0.056,RED if j!=1 else BLOOD,0.84))
					if i==6:
						out.append(VoxelShape.cube(pt+UP*0.048,0.059,AMBER,0.93))
	if not c.jet.is_empty():
		for i in 13:
			var u := (i+fposmod(t*6.33,1.0))/13.0
			var at: Vector3 = c.jet.from.lerp(c.jet.to,u)
			var k: float = c.at_range(c.jet.from.distance_to(at))
			var d: Vector3 = c.jet.dir
			var side := d.cross(UP).normalized().rotated(d,i*1.46+t*1.13)
			out.append(VoxelShape.cube(at+side*k*0.124,0.094*k,palette[2] if i%3==0 else palette[1],1.09))
		Ink.line(out,c.jet.from,c.jet.to,0.058,palette[0],0.72)
