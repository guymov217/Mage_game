extends RefCounted
## Smouldering charcoal, black on the windward side and rusty in its
## clefts. A bright bead rises through the cleft before turning to ash.
const UP := Vector3.UP
const SMOKE := [Color("1c1822"),Color("2c2228"),Color("382931"),Color("514048")]
const HOT := Color("ffb646")
const FIRE := Color("f54817")
const COAL := Color("862419")
const ASH := Color("a29491")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":[SMOKE[1],SMOKE[2],COAL,FIRE],"cold":[SMOKE[0],SMOKE[1]],"emit":0.12,
		"size":0.061,"fill":0.12,"climb_s":0.15,"burn_s":0.31,"linger_s":0.92,"top":0.88,"run_m":0.42}


static func ball(t: float, speed: float) -> Array:
	var out := []
	for p: Vector3 in VoxelShape.shell_cells(Vector3(0.168,0.17,0.185),0.067):
		var crust := sin((p.y + p.z) * 19.0 + 6.0 * t) > 0.51
		out.append(VoxelShape.cube(p,0.076,COAL if crust else FIRE,0.12 if crust else 1.18))
	for i in 31:
		var u := fposmod(i * 0.618 + t * 1.5,1.0)
		var a := i * 2.4 + t * 3.0
		var radial := Vector3(sin(a),cos(a),0.0)
		var centre := Vector3(0,0.37 * u * u,minf(1.55,t * speed) * u)
		var p := centre + radial * (0.18 + 0.17 * u)
		out.append(VoxelShape.cube(p,0.109 + u * 0.07,SMOKE[i % 4],0.0,0.93 - 0.76 * u))
		out.append(VoxelShape.cube(p + radial * 0.089,0.061 - 0.03 * u,HOT if i % 3 else FIRE,1.2 - u * 0.77))
	return out


static func _dome(c: Node, out: Array, e: Dictionary) -> void:
	var t := float(c.age) - float(e.born)
	var at: Vector3 = e.at
	var k := smoothstep(0.0,0.16,t)
	var r := float(e.r) * (0.57 + 0.43 * k)
	var high := float(c.height(e)) * (0.52 + 0.48 * k)
	var pale := bool(e.drowned)
	var lit := float(c.age) <= float(e.lit)
	var fade := clampf((float(e.end) - c.age) * 3.4,0.0,1.0)
	var large := r > 1.2
	var n := 18 if large else 7
	var start := float(e.sid) * 1.372
	var alpha := (0.095 if lit else (0.21 if pale else 0.71)) * fade
	# Charcoal in the middle, a rolling front above the open fire.
	# The outer columns curl apart at the top, exposing the rising embers.
	var layers := 8 if high > 2.75 else (6 if large else 5)
	var breadth := clampf(r * TAU / n, 0.34, 0.83)
	for i in n:
		var a := start + i * TAU / n
		var d := Vector3(cos(a),0.0,sin(a))
		var side := d.cross(UP)
		var phase := i * 2.43 + start
		var wind := sin(phase + t * 2.13)
		var root := at + d * (r * (0.72 + wind * 0.055))
		var core := at + d * r * 0.32
		if i % 2 == 0:
			for j in 3:
				var y := high * (0.21 + 0.27 * j)
				var mass := clampf(breadth * 1.31,0.41,0.93)
				var soot: Color = ASH if pale else SMOKE[(i + j) % 3]
				out.append(VoxelShape.cube(core + UP * y,mass,soot,0.0,alpha))
		for j in layers:
			var u := fposmod((j + 0.34 * sin(phase)) / layers + t * 0.38,1.0)
			var curl := u * 5.6 + phase
			var wave := sin(curl + t * 0.52)
			var point := root + side * (cos(curl) * breadth * 0.38) + d * (breadth * 0.19 * wave)
			point += UP * (high * (0.13 + u * (0.80 + 0.074 * wind)))
			var plume := smoothstep(0.0,0.17,u) * (1.0 - smoothstep(0.75,1.0,u))
			var size := breadth * (0.92 + 0.22 * wave) * (0.28 + 0.72 * plume)
			var tint: Color = ASH.lerp(Color("ded5cb"),u) if pale else SMOKE[clampi(roundi(u * 2.75 + 0.55 * wave),0,3)]
			var glow := 0.0 if pale else 0.79 * (1.0 - smoothstep(0.0,0.37,u))
			tint = tint.lerp(FIRE,glow)
			if lit:
				tint = tint.lerp(HOT,0.41)
			out.append(VoxelShape.cube(point,size,tint,glow,alpha))
		if pale:
			continue
		var foot := at + d * r * (0.91 + 0.062 * wind)
		out.append(VoxelShape.cube(foot + UP * 0.091,0.181,COAL,0.39,fade))
		for j in 3:
			var flame := foot + UP * (0.16 + j * (0.121 + 0.048 * wind)) + side * j * 0.033 * wind
			out.append(VoxelShape.cube(flame,0.185 - 0.037 * j,HOT if j == 0 else FIRE,1.21 - 0.24 * j,fade))
		var rise := fposmod(t * (0.55 + 0.053 * (i % 5)) + i * 0.61,1.0)
		var spark := foot + UP * (0.23 + high * rise) + side * sin(a * 3.7 + rise * 6.0) * 0.18 + d * (0.103 + rise * 0.12)
		out.append(VoxelShape.cube(spark,0.095 - 0.036 * rise,HOT.lerp(FIRE,rise),1.36,fade))
		if i % 2:
			out.append(VoxelShape.cube(spark - UP * 0.097,0.043,FIRE,0.86,fade))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for e: Dictionary in c.banks:
		_dome(c,out,e)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		for i in 49:
			var u := fposmod(t * 2.4 + i / 49.0,1.0)
			var p := a.lerp(b,u) + UP * (0.078 * sin(u * 37.0 - t * 12.0))
			out.append(VoxelShape.cube(p,0.113,FIRE if i % 3 else HOT,1.1))
			out.append(VoxelShape.cube(p + UP * 0.132,0.17,SMOKE[i % 4],0.0,0.71))
	if not c.trap.is_empty():
		# A charred split log, hot along a single broken seam.
		for i in range(-5,6):
			var p: Vector3 = c.trap.at + c.flat_aim() * i * 0.087 + UP * 0.073
			for side: float in [-1.0,1.0]:
				out.append(VoxelShape.cube(p + c.flat_aim().cross(UP) * side * (0.076 + 0.016 * i),0.14,SMOKE[1],0.0))
			out.append(VoxelShape.cube(p + UP * 0.044,0.079,FIRE,0.54 + 0.22 * sin(t * 3.1 + i)))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 33:
			var u := fposmod(t * 0.68 + 0.618 * i,1.0)
			var a := i * 2.4 + u
			var p: Vector3 = c.source.torso.global_position + Vector3(cos(a) * 0.33,u * 0.82 - 0.63,sin(a) * 0.29)
			out.append(VoxelShape.cube(p,0.105 - u * 0.051,COAL if i % 5 == 0 else SMOKE[i % 3],0.0,0.79))
