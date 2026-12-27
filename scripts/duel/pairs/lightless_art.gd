extends RefCounted
## No emission, even at the tip. Light picks out the ashy outline.
## The wisp is a folded black feather. A running flame bends twice,
## leaves a grey trail and flickers without any change of exposure.
const UP := Vector3.UP
const INK := [Color("181324"),Color("282037"),Color("453452"),Color("6b5775")]
const EDGE := Color("b5a4ba")
const COAL := Color("975047")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":INK,"cold":[INK[1],INK[2]],"emit":0.0,
		"size":0.069,"fill":0.096,"climb_s":0.14,"burn_s":0.27,"linger_s":0.73,"top":0.71,"run_m":0.37}


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var bright := bool(look.bright)
	for i in 23:
		var u := i / 22.0
		var a := t * 5.8 - u * 2.45
		var d := Vector3(cos(a),sin(a),0)
		var base := Vector3(0,u * u * 0.31,-0.17 + u * minf(1.34,0.24 + t * speed))
		var bend := base + d * (sin(9.3 * u - t * 8.0) * u * 0.21)
		var tip := 0.128 - u * 0.081
		out.append(VoxelShape.cube(bend,tip,EDGE if bright else INK[0],0.0))
		for sign_: float in [-1.0,1.0]:
			if i % 3 == 1 and u > 0.15:
				continue
			var sweep := 0.063 + 0.22 * sin(pow(u,0.63) * PI)
			for j in 3:
				var v := (j + 1.0) / 3.0
				var p := bend + d * (sweep * sign_ * v) + Vector3.BACK * v * 0.21
				out.append(VoxelShape.cube(p,tip * 0.86,EDGE if bright else INK[j + 1],0.0))
				if (look.haze or bright) and j == 2:
					p += d * sign_ * (0.111 + 0.049 * sin(t * 14.0 - i))
					out.append(VoxelShape.cube(p,0.071,EDGE,0.0,0.41))
	out.append(VoxelShape.cube(Vector3.FORWARD * 0.24,0.081,COAL,0.0))
	return out


static func _tongue(out: Array, at: Vector3, h: float, w: float, t: float, sid: int, lit: bool, fade := 1.0) -> void:
	var d := Vector3(cos(2.4 * sid),0,sin(2.4 * sid))
	var a := t * 6.5 + sid * 1.83
	var n := clampi(ceili(h * 1.45 / w),5,16)
	for i in n:
		var u := i / float(n)
		var curl := sin(7.1 * u - a) * 0.49 + sin(a * 0.49) * 0.33
		var p := at + UP * (h * u * (0.87 + 0.095 * sin(a))) + d * (curl * w * (0.54 + u))
		var size := w * (1.0 - 0.64 * u)
		var tint: Color = INK[clampi(int(u * 4.0),0,3)]
		out.append(VoxelShape.cube(p,size,tint,0.0,fade))
		var rim := p + d * w * (0.43 + 0.27 * sin(9.0 * u + a))
		out.append(VoxelShape.cube(rim,size * 0.51,EDGE if lit else INK[3],0.0,fade * (0.96 if lit else 0.67)))
		if i % 3 == 0:
			var shimmer := rim + d * (w * 0.41 + 0.025 * sin(u * 7.0 - a))
			out.append(VoxelShape.cube(shimmer,size * 0.32,EDGE,0.0,fade * 0.47))
	for j in 3:
		var u := fposmod(t * 1.09 + 0.283 * j + sid * 0.4,1.0)
		var drift := d * (u * w * 1.33 + w * sin(a + u * 6.0) * 0.31)
		var p := at + UP * h * (0.61 + u * 0.69) + drift
		out.append(VoxelShape.cube(p,w * (0.45 + u * 0.64),EDGE if lit else INK[3],0.0,fade * 0.36 * (1.0 - u)))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for e: Dictionary in c.marks:
		var n := 0
		for q: Dictionary in e.spots:
			if not is_instance_valid(q.node) or not q.node.is_inside_tree():
				continue
			var p: Vector3 = q.node.to_global(q.offset)
			for i in 3:
				var off := Vector3(cos(i * 2.39),0,sin(i * 2.39))
				_tongue(out,p + off * 0.077,0.37 + i * 0.073,0.121,t,i + n,t < e.lit)
			n += 1
			if n >= 3:
				break
	for e: Dictionary in c.posts:
		var fade := clampf((float(e.end) - t) * 4.0,0.0,1.0)
		var n := 9 if e.spire else 3
		for i in n:
			var a := t * 1.03 + TAU * i / n
			var radial := Vector3(cos(a),0,sin(a))
			var base: Vector3 = e.at + radial * float(e.r) * (0.72 if e.spire else 0.43)
			var h := float(e.h) * (0.91 + 0.16 * sin(t * 2.47 + i))
			_tongue(out,base,h,0.54 if e.spire else 0.39,t,i + int(e.sid),t < e.lit,fade)
	if not c.plume.is_empty():
		var nova := bool(c.plume.nova)
		var end := float(c.plume.end)
		var r := float(c.plume.r)
		var u := t / end
		var n := 23 if nova else 16
		for i in n:
			var a := TAU * i / n + u
			var base: Vector3 = c.plume.at + Vector3(sin(a),0,cos(a)) * r
			if not nova:
				base.y -= sin(9.1 * i) * r * 0.38
			else:
				base.y -= 0.47
			_tongue(out,base,0.78 + 0.45 * sin(u * PI),0.25,t,i,false,1.0 - u * u)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) * 8.5),10,124)
		for i in n:
			var u := i / float(n)
			var p := a.lerp(b,u) + UP * 0.058 * sin(23.0 * u - 12.0 * t)
			out.append(VoxelShape.cube(p,0.143,INK[i % 3],0.0))
			out.append(VoxelShape.cube(p + UP * 0.095,0.069,INK[3],0.0))
			if i % 5 == 0:
				_tongue(out,p,0.29,0.086,t,i,false)
	if not c.trap.is_empty():
		# A small nest of downy black barbs that pulls apart at a step.
		for i in range(-4,5):
			var d: Vector3 = c.flat_aim().rotated(UP,i * 0.37)
			var p: Vector3 = c.trap.at + d * 0.27 + UP * 0.06
			out.append(VoxelShape.cube(p,0.136,INK[2],0.0))
			out.append(VoxelShape.cube(p + d * 0.11 + UP * (0.049 + 0.012 * sin(t * 3.2 + i)),0.098,INK[3],0.0))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 8:
			var a := i * TAU / 8.0
			var p: Vector3 = c.source.torso.global_position + Vector3(0.29 * cos(a),-0.39,0.29 * sin(a))
			_tongue(out,p,0.58,0.139,t,i,false)
