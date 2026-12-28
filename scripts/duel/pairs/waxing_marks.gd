extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const GOLD := Color("ffb539")
const WHITE := Color("faffff")
const RED := Color("ba153e")
const BLUE := Color("509bff")
const PALE := Color("c4e2fa")


static func release(a: String, b: String) -> Dictionary:
	var lead := GOLD if a == "lightning" else (WHITE if b == "blades" else BLUE)
	return {"chunks":[PALE,lead,WHITE], "sparks":[GOLD,WHITE], "light":lead, "n":14}


static func crescent(out: Array, here: Vector3, side: Vector3, d: Vector3, k: float) -> void:
	for i in range(-7,8):
		var u := float(i) / 7.0
		var spine := here + (side * u * 0.37 + d * (u*u*0.23 - 0.07)) * k
		out.append(VoxelShape.cube(spine,0.061*k,WHITE,1.06))
		out.append(VoxelShape.cube(spine-d*0.056*k,0.052*k,GOLD,0.89))
		if absi(i) < 4:
			out.append(VoxelShape.cube(spine-d*0.102*k,0.041*k,PALE,0.56))


static func spark(out: Array, at: Vector3, k: float, t: float) -> void:
	out.append(VoxelShape.cube(at,0.19*k,WHITE,1.86))
	for i in 6:
		var x := UP.rotated(Vector3.FORWARD,t*5.7 + TAU*i/6.0)
		var spur := at+x*0.16*k
		out.append(VoxelShape.cube(spur,0.085*k,GOLD,1.06))
		Ink.line(out,spur,spur + (x*0.126+Vector3.BACK*0.117)*k,0.041,BLUE,1.37)


static func flight(k: float, t: float, blade: bool) -> Array:
	var out := []
	if blade:
		crescent(out,Vector3.ZERO,Vector3.RIGHT.rotated(Vector3.FORWARD,0.25*sin(t*6.5)),Vector3.FORWARD,k)
	else:
		spark(out,Vector3.ZERO,k,t)
	return out


static func flash(out: Array, a: Vector3, b: Vector3, ink: Color, k: float) -> void:
	var span := a.distance_to(b)
	var side := a.direction_to(b).cross(UP).normalized()
	var prev := a
	var count := clampi(ceili(span * 3.2),3,18)
	for i in range(1,count+1):
		var here := a.lerp(b,float(i)/count)
		if i < count:
			here += (side * sin(i*3.51) + UP*cos(i*2.19))*0.13*k
		Ink.line(out,prev,here,0.048*k,ink,1.64)
		if i % 3 == 0:
			Ink.line(out,prev,here,0.027*k,WHITE,1.93)
		prev = here


# A blade rises at shin level, a root falls sideways, or two charged
# prongs pull apart. The actual contacts and hops still use c.arcs.
static func _saw(out: Array, at: Vector3, x: Vector3, z: Vector3, scale_: float, beat: float, live: bool) -> void:
	var k := 0.93 + scale_ * 0.17 if live else 0.94
	var mid := at + UP * (0.247 + 0.046 * beat if live else 0.205)
	crescent(out,mid,x,UP,k)
	for i in range(-3,4):
		var u := float(i) / 4.0
		var lip := mid + (x * u * 0.37 + UP * (u * u * 0.23 - 0.07)) * k
		var height := 0.072 + 0.089 * scale_ if live else 0.083
		var tip := lip + UP * height + x * 0.073 + z * 0.048
		Ink.line(out,lip,tip,0.068,RED,0.76)
		out.append(VoxelShape.cube(tip,0.078,WHITE if live else GOLD,1.24))


static func _tree(out: Array, at: Vector3, x: Vector3, z: Vector3, beat: float, live: bool, reverse: bool) -> void:
	var tall := 1.15 if reverse else 1.73
	var stem := at + UP * 0.059
	var bend := at + UP * tall * 0.4 - x * 0.085
	var crown := at + UP * tall * 0.76 + x * 0.112
	Ink.line(out,stem,bend,0.104,GOLD)
	Ink.line(out,bend,crown,0.091,WHITE if live else PALE)
	for s: float in [-1.0,1.0]:
		Ink.line(out,stem + x * s * 0.34,bend,0.083,RED)
		var fork := crown + x * s * 0.244 - UP * 0.139
		var antler := at + x * s * (0.36 + beat * 0.034) + UP * tall - z * 0.058
		Ink.line(out,crown,fork,0.106,GOLD)
		Ink.line(out,fork,antler,0.084,WHITE if live else GOLD,0.87)
		out.append(VoxelShape.cube(antler,0.112,RED if reverse else GOLD,1.23))
	if live:
		var tip := crown + UP * 0.287
		Ink.line(out,crown,tip,0.066,PALE,1.17)
		out.append(VoxelShape.cube(tip,0.141,WHITE,1.04 + beat * 0.42))


static func _fork_wall(out: Array, at: Vector3, x: Vector3, z: Vector3, span: float, t: float, live: bool) -> void:
	# Keep the arc inside its native panel. This is not a hop to
	# another actor or a conductor on the other side of cover.
	var reach := minf(0.452,span * 0.328)
	var centre := at + UP * 0.97
	var phase := t * 4.31 + at.dot(x)
	for s: float in [-1.0,1.0]:
		var terminal := centre + x * reach * s
		var foot := at + x * reach * s + UP * 0.071
		for j in 8:
			var u := float(j) / 8.0
			var glow := sin(u * TAU + phase)
			var spark_at := foot.lerp(terminal,u) + z * glow * 0.078
			out.append(VoxelShape.cube(spark_at,0.073 + 0.021 * glow,BLUE,0.83))
		out.append(VoxelShape.cube(terminal,0.167,GOLD if live else PALE,0.72))
		for d: float in [-1.0,1.0]:
			Ink.line(out,terminal + UP * d * 0.136, terminal + UP * d * 0.19 - x * s * 0.139, 0.071,BLUE,0.79)
	for row: float in [-1.0,1.0]:
		for i in 15:
			var u := float(i) / 14.0
			var w := 0.064 + 0.076 * (1.0 if live else 0.44) * sin(8.2 * u + phase)
			var tooth := 0.055 if i % 2 == 0 else -0.055
			var tip := centre + x * reach * (2.0 * u - 1.0) + UP * row * (0.086 + w + tooth) + z * row * 0.064
			out.append(VoxelShape.cube(tip,0.087,WHITE if live and i % 4 == 1 else BLUE,1.18))


static func _wall(c: Node, out: Array, q: Dictionary, t: float) -> bool:
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP).normalized()
	var at: Vector3 = q.at
	var beat := 0.0 if c.quiet else sin(at.dot(x) + t * 4.31)
	var live := q.has("peak")
	var k := float(q.get("measure",1.0))
	match c.spec.subject + "+" + c.spec.payload:
		"size+blades":
			_saw(out,at,x,z,k,beat,live)
		"lightning+size":
			_tree(out,at,x,z,beat,live,c.reverse)
		"size+lightning":
			_fork_wall(out,at,x,z,float(q.r),t,live)
		_:
			return false
	for d: Vector3 in [x,-x,z,-z]:
		var sill := at + d * float(q.r) + UP * 0.059
		out.append(VoxelShape.cube(sill,0.089,WHITE if live else GOLD,0.92))
		out.append(VoxelShape.cube(sill - d * 0.091,0.073,PALE,0.53))
	return true


static func show(c: Node, out: Array) -> void:
	var blade: bool = c.spec.payload == "blades"
	var ink := GOLD if c.spec.subject == "lightning" else BLUE
	var t: float = 0.0 if c.quiet else c.age
	for q: Dictionary in c.marks + c.fields + ([] if c.trap.is_empty() else [c.trap]):
		if c.spec.form == "wall" and _wall(c, out, q, t):
			continue
		var active := q.has("peak")
		var k := float(q.get("measure",0.74))
		var n := 3 if c.spec.form == "wall" else 6
		var top := float(q.r) * 0.77
		for i in n:
			var x := Vector3.RIGHT.rotated(UP,TAU*i/n + (0.41*t if active else 0.0))
			var foot: Vector3 = q.at + x * top + UP*0.075
			var head := foot + UP * k * (0.73 if c.spec.form != "raise" else 1.28)
			if not active:
				Ink.line(out,foot,foot-x*0.31+UP*0.07,0.08,GOLD,0.95)
				continue
			if blade:
				crescent(out,foot+UP*0.19*k,x.cross(UP),UP,0.78*k)
				Ink.line(out,foot,head,0.07,PALE)
			else:
				Ink.line(out,foot,head,0.082,ink)
				out.append(VoxelShape.cube(head,0.12,GOLD,1.15))
				flash(out,head,head - x*top,ink,0.92)
			if out.size() > 735:
				break
	for arc: Dictionary in c.arcs:
		flash(out,arc.a,arc.b,ink if not arc.link else WHITE,arc.k)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var x := Vector3.RIGHT.rotated(UP,t*1.63+TAU*i/3.0)
			var at: Vector3 = c.source.torso.global_position+x*0.51
			if blade:
				crescent(out,at,x.cross(UP),UP,c.mantle_k*0.72)
			else:
				spark(out,at,c.mantle_k*0.62,t)
	if not c.jet.is_empty() and c.spec.subject != "lightning":
		var j: Dictionary = c.jet
		var side: Vector3 = j.dir.cross(UP).normalized()
		for i in range(1,10):
			var at: Vector3 = j.from.lerp(j.to,i/9.0)
			var k: float = c.at_range(at.distance_to(j.from))
			if blade:
				crescent(out,at,side,j.dir,k)
			else:
				flash(out,j.from.lerp(j.to,(i-1)/9.0),at,ink,k)
	for q: Dictionary in c.pops:
		var x: Vector3 = c.flat_aim().cross(UP)
		if blade:
			Ink.line(out,q.at-x*0.19*q.k,q.at+x*0.19*q.k,0.055,RED)
		else:
			spark(out,q.at,q.k,t)
