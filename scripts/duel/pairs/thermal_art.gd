extends RefCounted
## Split streams corkscrew round a clear interior. Dry scraps flip in the
## draught and the last curl leaves the floor visibly before the chimney dies.
const UP := Vector3.UP
const SEA := Color("209ca1")
const MINT := Color("97ffdb")
const GOLD := Color("ffcf68")
const PAPER := Color("fff3c8")


static func plume(out: Array, foot: Vector3, phase: float, r: float, height: float, rise: float, many: bool) -> void:
	var strands := 3 if many else 5
	var steps := 13 if many else 23
	for i in strands:
		for j in steps:
			var v := fposmod(j / float(steps) + phase * 0.39 + i * 0.31,1.0)
			var y := v * height
			if y < rise:
				continue
			var angle := TAU * (i / float(strands) + v * 0.73) + phase * 1.44
			var d := Vector3.RIGHT.rotated(UP,angle)
			var at := foot + d * r * (0.65 + cos(v * 6.0) * 0.22 + 0.08 * sin(angle + phase)) + UP * (0.045 + y)
			var weight := sin(PI * v)
			var size := 0.048 + 0.071 * (1.0-v)
			out.append(VoxelShape.cube(at,size,GOLD.lerp(MINT,clampf(v*6.0,0.0,1.0)),0.55+weight*0.67))
			if j % 6 == 1:
				var right := d.cross(UP) * 0.059
				var edge := UP.rotated(d,phase * 11.0+j) * 0.054
				for k in 3:
					out.append(VoxelShape.cube(at + right * (k-1) + edge * sin(k*1.4),size*0.74,PAPER if k!=1 else GOLD,0.68))
			if j % 5 == 3:
				out.append(VoxelShape.cube(at - d*0.117 - UP*0.084,0.068,SEA,0.28))
	if rise < 0.08:
		for i in 9:
			var d := Vector3.FORWARD.rotated(UP,i*2.4+phase)
			for j in 4:
				var v := fposmod(j*0.25+phase*1.85+i*0.14,1.0)
				out.append(VoxelShape.cube(foot + d*r*(1.24-v) + UP*(0.042 + v*v*0.15),0.089-0.049*v,SEA.lerp(GOLD,v),0.45+v))


static func paint(c: Node,out: Array) -> void:
	var t: float = c.age
	for core: Dictionary in c.cores:
		plume(out,core.at,t + float(core.phase),float(core.r),float(core.h),float(core.lift),c.cores.size()>2)
	if not c.trap.is_empty():
		for i in 7:
			var d := Vector3.FORWARD.rotated(UP,i*TAU / 7.0)
			for j in 13:
				var v := j / 12.0
				var node: Vector3 = c.trap.at + d.rotated(UP,v*0.89)*float(c.trap.r)*(0.09 + v*0.75)
				var leaf := sin(v*PI)
				var pulse := 0.52 + 0.4*cos(t*5.0+v*8.0)
				out.append(VoxelShape.cube(node+UP*(0.048 + leaf*0.086),0.083+leaf*0.038,SEA.lerp(MINT,pulse),0.6+pulse))
				if j % 3 == 1:
					out.append(VoxelShape.cube(node+UP*(0.12+0.16*pulse),0.066,GOLD,1.11))
