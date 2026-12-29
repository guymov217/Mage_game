extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const GOLD := Color("ffad32")
const BARK := Color("133f39")
const SAP := Color("a8f453")
const JADE := Color("22aa64")
const GREEN := [BARK, JADE, SAP]
const DRY := [Color("813524"), GOLD]


# A pointed, folded blade with one yellow vein and a shaded underside.
static func leaf(out: Array, a: Vector3, d: Vector3, k: float) -> void:
	var across := d.cross(UP).normalized()
	for i in 6:
		var u := float(i) / 5.0
		var p := a + (d * u + UP * (0.16 * sin(u*PI) + u*0.22)) * k
		out.append(VoxelShape.cube(p, k*0.21, SAP if i < 5 else GOLD, 0.91))
		if i in [1,2,3,4]:
			var width := (0.12 + 0.13*sin(u*PI)) * k
			for sign_ in [-1,1]:
				out.append(VoxelShape.cube(p + across * width * sign_ - UP*0.07*k, width, JADE if sign_ > 0 else BARK, 0.43))


static func seed(k: float, t: float) -> Array:
	var out := []
	for i in range(-2,3):
		var p := Vector3.BACK*i*0.052*k
		var w := k*(0.154 - absf(i)*0.039)
		out.append(VoxelShape.cube(p,w,JADE if i < 1 else BARK,0.65))
		for j in 3:
			var n := UP.rotated(Vector3.BACK, j*TAU/3 + i*0.27 + t*3)
			out.append(VoxelShape.cube(p+n*w*0.59,w*0.42,GOLD,1.25))
			if i == 2:
				leaf(out,p, n*0.61 + Vector3.BACK,0.135*k*k)
	return out


static func coil(out: Array, q, age: float) -> void:
	var a: Vector3 = q.limbs.front().global_position
	var b: Vector3 = q.limbs.back().global_position
	var side := (b-a).slide(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var span := 0.5*a.distance_to(b)
	var r := 0.205 if q.full else 0.134
	var n := 76 if q.full else 23
	var last := Vector3.INF
	var u := clampf((age-q.born)/0.18,0.0,1.0)
	for i in ceili(n*u):
		var t := float(i)/n
		var angle := t*TAU*(2.64 if q.full else 1.21)
		var d := side.rotated(UP,angle)
		var p := a.lerp(b,0.5) + d*r + side*span*cos(angle) + UP*(t*(0.57 if q.full else 0.22)-0.21)
		if last.is_finite():
			Ink.line(out,last,p,0.097 if q.full else 0.065,BARK,0.24)
		out.append(VoxelShape.cube(p+d*0.044,0.073,JADE,0.77))
		out.append(VoxelShape.cube(p+d*0.074+UP*0.022,0.037,GOLD if i%7==0 else SAP,1.0))
		if i%11==7:
			leaf(out,p,d,0.32 if q.full else 0.17)
		last = p


static func hedge(out: Array, c, q: Dictionary, waiting: bool) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var tall: bool = c.spec.form == "raise"
	var reach := 2.45 if tall else (1.43 if c.spec.form == "wall" else 0.78)
	var growth := 0.16 if waiting else smoothstep(0.0,0.32,c.age-q.t)
	for s in [-1,1]:
		var last: Vector3 = q.at
		for i in range(1,16):
			var t := i/15.0
			var swing := sin(t*PI*(3.0 if tall else 1.5))
			var dx := 0.64*t if waiting else 0.37*swing
			var p: Vector3 = q.at + side*s*dx + UP*(reach*t*growth+0.051) + c.flat_aim()*cos(t*PI*3)*s*0.115
			Ink.line(out,last,p,0.095,BARK if s < 0 else JADE,0.48)
			if i%4==2:
				leaf(out,p,side*s,0.24+growth*0.12)
			if i%5==0:
				out.append(VoxelShape.cube(p,0.123,GOLD,1.15))
			last = p


static func show(c, out: Array) -> void:
	for q in c.knots.values():
		if q.valid():
			coil(out,q,c.age)
	for q in c.fields:
		if c.spec.form == "burst":
			for i in 11:
				var d := Vector3.RIGHT.rotated(UP, i*TAU/11)
				var last: Vector3 = q.at
				for j in range(1,12):
					var at: Vector3 = q.at + d.rotated(UP,0.19*sin(j*0.81))*q.r*j/11.0 + UP*(0.08+absf(sin(j*0.74))*0.23)
					Ink.line(out,last,at,0.078,JADE if i%2 else BARK)
					if j%4==3:
						leaf(out,at,d+UP,0.23)
					last = at
		else:
			hedge(out,c,q,false)
	for q in c.marks:
		hedge(out,c,q,true)
	if not c.trap.is_empty():
		hedge(out,c,c.trap,true)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var last := a
		for i in range(1,49):
			var t := i/48.0
			var k: float = c.at_range(a.distance_to(b)*t)
			var n := UP.rotated(c.jet.dir,t*TAU*3.0 + (0.0 if c.quiet else c.age*4.0))
			var p := a.lerp(b,t) + n*sin(PI*t)*0.11*k
			Ink.line(out,last,p,0.084*k,JADE,0.76)
			if i%4==0:
				leaf(out,p,n,0.17*k)
			last = p
	if c.coat > 0.0:
		for i in 12:
			var n := Vector3.RIGHT.rotated(UP,i*2.4)
			var at: Vector3 = c.source.torso.global_position + n*0.28 + UP*(i*0.054-0.31)
			leaf(out,at,n+UP,0.23)
