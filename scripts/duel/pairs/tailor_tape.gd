extends RefCounted
## Orange shears precede a pink measuring ribbon. Gold marks pull
## together as the ankle or torso narrows. Blue marks open outward.
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const TRIM := [Color("ff8c32"),Color("ffee92"),Color("fd6792"),Color("7f2457")]
const BLUE := Color("50dedd")
const UP := Vector3.UP


static func release() -> Dictionary:
	return {"chunks":TRIM, "sparks":[TRIM[1],TRIM[2]], "light":TRIM[0], "n":13}


static func pay() -> Dictionary:
	return {"kind":"plaster","colors":TRIM,"cold":[TRIM[3],TRIM[2]],"emit":1.22,"fill":0.13,"size":0.056,
		"climb_s":0.12,"burn_s":0.23,"linger_s":0.46,"top":0.8}


static func _pin(out: Array, pos: Vector3, w: float, c: Color) -> void:
	if out.size() < 1040:
		out.append(VoxelShape.cube(pos,w,c,1.13,0.78,0.63))


static func flight(t: float, speed: float, turn: float, half_m: float) -> Array:
	var out := Edge.flying(t,speed,turn,half_m)
	var d := Edge.edge(Vector3.FORWARD,turn)
	var n := Vector3.FORWARD.cross(d)
	for side in [-1.0,1.0]:
		for i in 14:
			var u := float(i) / 14.0
			var ribbon := Vector3.BACK * half_m * (0.46 + u * 3.14)
			ribbon += d * half_m * float(side) * (1.08 - u * 0.71)
			ribbon += n * half_m * 0.27 * sin(6.28 * u - t * 11.0)
			_pin(out,ribbon,half_m * (0.28 - 0.11 * u),TRIM[2] if i % 4 else TRIM[1])
	return out


static func _gauge(out: Array, centre: Vector3, side: Vector3, k: float, pulse: float, width: float) -> void:
	var col: Color = TRIM[2] if k < 1.0 else BLUE
	for s: float in [-1.0,1.0]:
		var offset := width * (1.0 + (k - 1.0) * pulse)
		var jaw := centre + s * side * (offset + 0.107)
		for j in range(-3,4):
			_pin(out,jaw + UP * j * 0.055,0.059,col if j else TRIM[1])
		for m: float in [-1.0,1.0]:
			for j in 3:
				_pin(out,jaw - s * side * (0.05 + 0.05 * j) + UP * m * 0.178,0.054,TRIM[1] if j == 2 else col)


# A needle feeds the unarmed ribbon. The open pair of blades only
# appears once that exact post can cut. Each missing post leaves a gap.
static func _loom(c: Node, out: Array, foot: Vector3, side: Vector3, facing: Vector3, t: float) -> void:
	var rise := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
	var high := float(c.cfg.wall_high_m) * lerpf(0.12, 1.0, rise)
	var phase := 0.31 if c.quiet else t * 0.78 + foot.dot(side) * 0.17
	var shade := BLUE if c.reverse else TRIM[2]
	var wind := 0.041 if c.quiet else 0.072
	for j in 24:
		var u := float(j) / 23.0
		var b := foot + UP * (0.052 + high * u) + side * wind * sin((u + phase) * TAU)
		_pin(out,b,0.093,shade if j % 4 else TRIM[1])
		if j % 4 == 0:
			_pin(out,b + side * 0.079,0.076,TRIM[1])
	if rise < 1.0:
		# The eye and point are part of the same rising needle.
		var eye := foot + side * wind * sin(phase * TAU) + UP * (high - 0.064)
		for k in 12:
			var angle := TAU * k / 12.0
			_pin(out,eye + side * cos(angle) * 0.096 + UP * sin(angle) * 0.119,0.064,TRIM[0])
		for j in 5:
			_pin(out,eye + UP * (0.112 + j * 0.057),0.082 - 0.009 * j,TRIM[1])
		return
	var pulse := 0.52 if c.quiet else sin(phase * TAU)
	var pivot := foot + UP * high * (0.5 + 0.216 * pulse)
	var gape := 0.11 + 0.082 * (0.5 + 0.5 * cos(phase * TAU))
	for s: float in [-1.0,1.0]:
		var hub := pivot - UP * 0.237 - side * s * 0.118
		for j in 11:
			var angle := TAU * j / 11.0
			_pin(out,hub + side * cos(angle) * 0.075 + UP * sin(angle) * 0.091,0.064,TRIM[0])
		for j in range(-3, 9):
			var u := float(j) / 8.0
			var edge := pivot + side * s * u * gape + UP * u * 0.446 + facing * s * 0.046
			_pin(out,edge,0.094 - maxf(0.0,u) * 0.043,TRIM[1] if j >= 0 else TRIM[3])
			if j in [2,3,4,5,6]:
				_pin(out,edge + side * s * 0.062,0.051,shade)
		_pin(out,pivot + facing * s * 0.091,0.093,TRIM[0])


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for post: Vector3 in c.posts:
		_loom(c, out, post, side, flat, t)
	if not c.trap.is_empty():
		_gauge(out,c.trap.at + UP * 0.21,side,0.69,0.58,0.32)
	for q: Dictionary in c.stitches.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var pulse := 1.0 if c.quiet else smoothstep(float(q.born),float(q.born) + 0.32,t)
		if q.feet:
			for row: Array in q.parts:
				if is_instance_valid(row[0]):
					_gauge(out,row[0].global_position,side,q.k,pulse,0.138)
			continue
		var mid: Vector3 = q.f.torso.global_position
		_gauge(out,mid,side,q.k,pulse,0.34)
		var phase := 0.0 if c.quiet else t * 1.63
		for i in 35:
			var u := i / 34.0
			var d := flat.rotated(UP,phase + TAU * 1.53 * u)
			var at := mid + d * (0.14 + 0.19 * float(q.k)) + UP * (u - 0.5) * 0.64
			var col: Color = TRIM[2] if float(q.k) < 1.0 else BLUE
			_pin(out,at,0.065,TRIM[1] if i % 5 == 0 else col)
