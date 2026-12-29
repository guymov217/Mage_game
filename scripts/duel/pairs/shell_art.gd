extends RefCounted
## Two elytra, three separately hinged legs per side, a split horn and
## closing pincers. The frame follows the shell on the moving limb.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const STEEL := Color("9fb3c8")
const NIGHT := Color("253754")
const COBALT := Color("4b739c")
const SPARK := Color("79edff")
const RUST := Color("b75430")
const CINDER := Color("ffb34d")
const RED := Color("632a2f")
const UP := Vector3.UP


static func insect(out: Array,a: Vector3,axis: Vector3,roof: Vector3,k: float,t: float,rust: bool,grinding: bool) -> void:
	var up := roof.normalized()
	if up.is_zero_approx():
		up = UP
	var d := axis.slide(up).normalized()
	if d.is_zero_approx():
		d = up.cross(Vector3.RIGHT if absf(up.x)<0.8 else UP).normalized()
	var side := d.cross(up)
	var dark := RED if rust else NIGHT
	var glow := CINDER if rust else SPARK
	var coat := RUST if rust else COBALT
	var rim := CINDER if rust else STEEL
	var nose := a+d*0.156*k
	var spread := k*(0.066+0.032*sin(t*17.0)) if grinding else k*0.103
	for s: float in [-1.0,1.0]:
		var x := side*s
		for i in 5:
			var arch := sin((i+1)*PI/6.0)
			var b := a+d*(i-2.6)*k*0.078+x*(0.049+0.016*arch)*k
			out.append(VoxelShape.cube(b,0.116*k,dark,0.0))
			out.append(VoxelShape.cube(b+up*k*0.068*arch,k*(0.079+0.053*arch),coat,0.1))
			if i<4:
				out.append(VoxelShape.cube(b+up*0.132*k*arch,k*0.045,rim,0.36))
		Ink.line(out,nose+x*k*0.066,nose+d*k*0.11+x*spread,k*0.065,dark)
		Ink.line(out,nose+d*k*0.11+x*spread,nose+d*k*0.149+x*spread*0.29-up*0.054*k,k*0.045,rim,0.39)
		out.append(VoxelShape.cube(nose+x*k*0.069+up*k*0.047,k*0.053,glow,1.27))
		var horn := nose+up*0.084*k
		Ink.line(out,horn,horn+d*0.067*k+x*0.14*k+up*0.075*k,k*0.031,rim)
		for j in 3:
			var phase := t*12.0+(PI if s<0 else 0.0)+j*PI
			var root := a+d*(j-1.26)*k*0.118+x*k*0.091
			var knee := root+x*0.092*k+up*0.048*k+d*0.038*k*sin(phase)
			var toe := root+x*0.147*k+d*k*((j-1)*0.071+sin(phase)*0.048)-up*k*(0.117-0.052*maxf(0.0,cos(phase)))
			Ink.line(out,root,knee,k*0.045,dark)
			Ink.line(out,knee,toe,k*0.038,rim,0.17)
	if grinding and not rust:
		for i in 3:
			var last := a-side*k*0.29+d*(i-1)*k*0.147
			for j in range(1,7):
				var u := PI*j/6.0
				var point := a-side*k*0.29*cos(u)+up*k*sin(u)*(0.26+0.041*sin(t*5.4+i))+d*(i-1)*k*0.147
				Ink.line(out,last,point,k*0.022,glow,0.86)
				last = point
