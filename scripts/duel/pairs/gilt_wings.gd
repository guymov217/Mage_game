extends RefCounted
## Folded forewings and scalloped tails. Fireflies carry a lit abdomen
## under transparent blue wing covers instead of the occluding paper fan.
const SUN := Color("fffbe0")
const BUTTER := Color("ffe492")
const INK := Color("513252")
const OCHRE := Color("de753a")
const MINT := Color("aeffe0")
const TEAL := Color("4b9898")
const UP := Vector3.UP


static func insect(out: Array,a: Vector3,d: Vector3,t: float,k: float,lucent := false) -> void:
	var side := d.cross(UP).normalized()
	var open := 0.62+0.38*cos(t*27.0)
	var tail := a-d*k*0.078
	out.append(VoxelShape.cube(a,0.075*k,INK,0.0))
	out.append(VoxelShape.cube(a+d*k*0.047,0.045*k,BUTTER,0.43))
	out.append(VoxelShape.cube(tail,0.098*k if lucent else 0.053*k,SUN if lucent else OCHRE,2.64 if lucent else 0.46))
	for signum: float in [-1.0,1.0]:
		var wing := side*signum*open+UP*(1.0-open)
		var fore := a+k*(wing*0.109+d*0.061)
		out.append(VoxelShape.cube(fore,0.106*k,MINT if lucent else SUN,0.41))
		out.append(VoxelShape.cube(fore+k*wing*0.067,0.056*k,TEAL if lucent else OCHRE,0.18))
		out.append(VoxelShape.cube(a+k*(wing*0.084-d*0.043),0.087*k,TEAL if lucent else BUTTER,0.37))
		out.append(VoxelShape.cube(fore+UP*(0.05*k),0.036*k,INK,0.0))
		if k>0.97:
			for j in 3:
				var tip := a+k*(d*(0.081+j*0.031)+UP*j*0.03+side*signum*(0.026+j*0.027))
				out.append(VoxelShape.cube(tip,k*0.031,BUTTER if j==2 else INK,0.47 if j==2 else 0.0))


static func seed(out: Array,a: Vector3,d: Vector3,t: float,k: float) -> void:
	# A gilded chrysalis held between two curved stems.
	for signum: float in [-1.0,1.0]:
		for i in 12:
			var u := float(i)/11.0
			var p := a+k*(UP*(0.048+u*0.63)+d*(signum*(1.0-u)*0.39))
			out.append(VoxelShape.cube(p,k*(0.096-0.052*u),OCHRE if i%3 else BUTTER,0.49))
			if i%4==2:
				out.append(VoxelShape.cube(p+d*signum*0.089*k,k*0.1,TEAL,0.14))
	for j in 6:
		var r := 0.127-0.018*absf(float(j)-2.5)
		out.append(VoxelShape.cube(a+UP*k*(0.29+j*0.068),r*k,SUN if j%2 else BUTTER,0.96+sin(t*4.0)*0.11))
