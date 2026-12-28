extends RefCounted
## Two brass jaws mark the clear pupil. Ice blue points in, orange
## points out, and a passing shot leaves the silhouette of its old size.
const UP := Vector3.UP
const AMBER := Color("ffa13f")
const LILAC := Color("e6d8ff")
const PALE := Color("fff4cc")
const BLUE := Color("47dbf7")
const PLUM := Color("7950ae")
const GLOW := [AMBER, LILAC, PALE, PLUM]


static func release() -> Dictionary:
	return {"chunks":GLOW,"sparks":[AMBER,LILAC],"light":LILAC,"n":14}


static func pay() -> Dictionary:
	return {"kind":"plaster","colors":GLOW,"cold":[PLUM,LILAC],"fill":0.13,"emit":1.08,
		"size":0.061,"climb_s":0.15,"burn_s":0.21,"linger_s":0.49,"top":1.0}


static func _v(out: Array, a: Vector3, s: float, col: Color, shine := 0.85) -> void:
	if out.size() < 1110:
		out.append(VoxelShape.cube(a,s,col,shine,0.88,0.79))


static func _side(n: Vector3) -> Vector3:
	return n.cross(UP).normalized() if absf(n.dot(UP)) < 0.95 else Vector3.RIGHT


static func _iris(out: Array, q: Dictionary, reverse: bool, t: float) -> void:
	var n: Vector3 = q.n
	var centre: Vector3 = q.at
	var x := _side(n)
	var y := n.cross(x)
	var r := float(q.r)
	var moving: bool = q.mode in ["sail","train","slide","wheel"]
	var rim := BLUE if reverse else AMBER
	if q.mode == "fall":
		rim = PLUM
	var radius := r * (0.56 if moving else 1.0)
	var count := 26 if r < 0.8 else 37
	for i in count:
		var a := TAU * i / count
		var radial := x * cos(a) + y * sin(a)
		var tooth := i % 3 == 0
		var crest := 0.5 + 0.5 * sin(3.0 * a + 2.6 * t)
		_v(out, centre + radial * radius, radius * 0.153, PALE if tooth else rim, 0.46 + crest)
		_v(out, centre + radial * radius * 0.85 + n * (0.04 * sin(a * 3.0 + t)), radius * 0.108, LILAC)
		if moving:
			_v(out, centre + (radial * 0.57 + n * (0.69 if tooth else -0.69)) * radius, radius * 0.19, LILAC)
		elif tooth:
			_v(out, centre + radial * radius * 1.12, radius * 0.082, PLUM)
	for sign_: float in [-1.0, 1.0]:
		var arrow := sign_ * (-1.0 if reverse else 1.0)
		for j in range(-3,4):
			var u := float(j) * 0.089
			var base := centre + x * (radius * sign_ * 0.78)
			_v(out, base + (y * u - x * absf(u) * arrow) * radius, radius * 0.098, PALE if j == 0 else rim)
		if moving:
			_v(out, centre + n * radius * sign_ * 0.66, radius * 0.31, PALE)
	if q.mode == "park" and absf(n.dot(UP)) < 0.5:
		for j in 3:
			_v(out, centre + UP * (radius + 0.095 + 0.084 * j), 0.084 - 0.013 * j, LILAC)


# A few isolated floor dots hide the usable centre at range. Open
# two partial brass arcs at the actual height of the future aperture.
static func _opening(out: Array, q: Dictionary, x: Vector3, high: float, rise: float, reverse: bool) -> void:
	var r := float(q.r)
	var centre: Vector3 = q.at + UP * high
	for s: float in [-1.0,1.0]:
		for i in range(-12,13):
			var u := float(i) / 12.0
			var a := u * (0.58 + rise * 0.81)
			var at := centre + (x * sin(a) + UP * s * cos(a)) * r
			_v(out,at,0.093,PALE if i % 4 else PLUM,0.77)
			if absi(i) == 12:
				_v(out,at - UP * s * 0.091,0.126,BLUE if reverse else AMBER,1.12)
		var tip := centre + x * s * r * (0.65 if reverse else 0.86)
		var turn := s if reverse else -s
		for j in range(-3,4):
			var shift := float(j) * 0.073
			_v(out,tip + UP * shift + x * turn * absf(shift),0.087,BLUE if reverse else AMBER)


static func paint(c: Node, out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age)
	for q: Dictionary in c.gates:
		_iris(out,q,c.reverse,t)
	for mark: Dictionary in c.marks:
		var s := float(mark.r)
		var birth := clampf((float(c.age) - float(mark.born)) / float(c.cfg.arm_s), 0.0, 1.0)
		if c.spec.form == "wall" and c.spec.subject == "levitation" and c.spec.payload == "size":
			_opening(out, mark, c.flat_aim().cross(UP), float(c.cfg.high_m), birth, c.reverse)
			continue
		for i in 9:
			var a := -1.37 + i * 0.34
			_v(out,mark.at + c.flat_aim().cross(UP) * sin(a) * s + UP * (0.06 + cos(a) * birth * s), 0.093,LILAC)
	if not c.trap.is_empty():
		for j in 4:
			var d := Vector3.RIGHT.rotated(UP,TAU*j/4.0)
			for i in range(-4,5):
				var at: Vector3 = c.trap.at + d * (0.62 + absf(i)*0.07) + d.cross(UP)*0.07*i
				_v(out,at + UP*0.049,0.091,AMBER if i else LILAC)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n: Vector3 = c.jet.dir
		var x := _side(n)
		var y := n.cross(x)
		for i in mini(142, ceili(a.distance_to(b) / 0.092)):
			var m := 0.092 * i
			var arc := m * 5.1 - t * 5.2
			var r := 0.11 if m > float(c.cfg.tow_m) else 0.047
			_v(out, a + n*m + (x*cos(arc) + y*sin(arc)) * r, 0.094, AMBER if i%4 else PALE)
	for z: Dictionary in c.flashes:
		var n: Vector3 = z.n
		var x := _side(n)
		var y := n.cross(x)
		var u := clampf((float(c.age) - float(z.born))/0.26, 0.0, 1.0)
		for j in 14:
			var a := TAU*j/14.0
			var d := x*cos(a) + y*sin(a)
			var r := lerpf(0.14,0.57,u if z.k >= 1.0 else 1.0-u)
			_v(out,z.at + d*r + n*u*0.4,0.084*(1.0-u),AMBER if z.k >= 1.0 else BLUE)
