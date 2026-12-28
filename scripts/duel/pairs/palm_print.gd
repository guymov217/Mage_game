extends RefCounted
## A watchmaker's hand. Amber nail guards and an open wrist change
## diameter with the actual moving collision radius.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const INK := [Color("5d308b"),Color("9653e5"),Color("dfadff"),Color("ffb947")]
const GOLD := Color("ffcd63")
const UP := Vector3.UP


static func release() -> Dictionary:
	return {"chunks":INK, "sparks":[GOLD,INK[2]], "light":INK[1], "n":12}


static func pay() -> Dictionary:
	return {"kind":"plaster","colors":INK,"cold":[INK[0],GOLD],"emit":1.05,"fill":0.11,"size":0.052,
		"climb_s":0.09,"burn_s":0.19,"linger_s":0.34,"top":0.84}


static func _hand(out: Array, at: Vector3, way: Vector3, w: float, curl: float, left := false) -> void:
	if out.size() > 765:
		return
	var basis := Hand.facing(at, way if not way.is_zero_approx() else UP)
	Hand.far_cubes(out, basis, w, curl, 1.28, left)
	for i in 14:
		var a := i * TAU / 14.0
		var rim := basis * (Vector3(cos(a) * 0.37,sin(a) * 0.23,0.39) * w)
		out.append(VoxelShape.cube(rim, w * (0.178 if i % 7 == 0 else 0.118), GOLD, 1.12))
	for i in 4:
		out.append(VoxelShape.cube(basis * (Vector3((i * 1.32 - 2.0) * (-1 if left else 1),0.86,-2.46) * w / 7.0), w * 0.104, GOLD, 1.36))


static func flight(t: float, r: float, quiet: bool) -> Array:
	var out := []
	_hand(out, Vector3.BACK * r * 0.56, Vector3.FORWARD, r * 1.98, 0.29 if quiet else 0.19 + 0.14 * sin(t * 12.0))
	return out


static func _target(out: Array, spot: Vector3, span: float, phase: float) -> void:
	for i in 4:
		var d := Vector3.RIGHT.rotated(UP, i * PI * 0.5)
		for j in range(-2, 3):
			var here := spot + d * (span * (0.45 + 0.15 * phase) + absi(j) * 0.061) + d.cross(UP) * j * 0.066
			out.append(VoxelShape.cube(here + UP * 0.059, 0.076, GOLD if j == 0 else INK[1], 0.85))


# Fingers offer a lift, but the bright cords exist only while a real
# bundle is in that hand. A missing load never pretends to block shots.
static func _lift_wall(c: Node, out: Array, q: Dictionary, live: bool, beat: float) -> void:
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP).normalized()
	var a: Vector3 = q.at
	if live:
		for bundle: Dictionary in c.bundles:
			if a.distance_to(bundle.spot) > 0.22:
				continue
			if c.age < bundle.tip:
				for s: float in [-1.0, 1.0]:
					for j in 13:
						var u := float(j) / 12.0
						var at: Vector3 = a.lerp(bundle.pos, u)
						at += x * s * (0.27 + 0.124 * sin(PI * u)) + UP * 0.065
						out.append(VoxelShape.cube(at, 0.071, GOLD if j % 4 == 0 else INK[2], 0.93))
			return
	for axis: Vector3 in [x, -x, z, -z]:
		for j in 3:
			var toe := a + axis * (float(q.r) - 0.082 * j) + UP * 0.068
			out.append(VoxelShape.cube(toe, 0.079, INK[1] if j != 0 else GOLD, 0.81))
	var width := (0.22 + float(q.measure) * 0.13) if live else 0.39
	var up := 0.091 + beat * 0.094
	# An amber split cuff and a concave palm. The thumb is offset
	# toward the player. Mirror both sides down the line of the spell.
	var turn := 1.0 if (a - Vector3(c.ev.tip)).dot(x) > 0.0 else -1.0
	var centre := a + UP * (width * 0.87 + up)
	for y in 3:
		for i in 7:
			var palm := centre + x * width * (i - 3) * 0.227
			palm += UP * width * (y - 1) * 0.218 + z * width * 0.031 * absf(i - 3)
			out.append(VoxelShape.cube(palm, width * 0.244, INK[1] if y != 0 else INK[0], 0.58))
	for side: float in [-1.0,1.0]:
		for i in 5:
			var joint := a + x * width * side * (0.27 + i * 0.038)
			joint += UP * (0.051 + i * (up + width * 0.43) * 0.25)
			out.append(VoxelShape.cube(joint, width * 0.29, GOLD if i == 2 else INK[1], 0.92))
	for finger in 5:
		var thumb := finger == 0
		var side := float(finger) - 2.5
		var knuckle := centre + x * turn * width * (-0.66 if thumb else side * 0.35)
		knuckle += UP * width * (0.0 if thumb else 0.31)
		for j in 6:
			var u := float(j + 1) / 6.0
			var reach := (0.58 if thumb else 1.57 - absf(side) * 0.22) * u
			var spread := -0.46 if thumb else side * 0.18
			var curl := (0.25 + beat * 0.41) * u * u
			var nail := knuckle + x * width * turn * spread * u
			nail += UP * width * (reach - 0.24 * curl) - z * width * (curl + (0.3 if thumb else 0.0))
			var colour := GOLD if j == 5 else (INK[2] if j == 3 else INK[1])
			out.append(VoxelShape.cube(nail, width * (0.271 - 0.058 * u), colour, 1.18 if j == 5 else 0.72))
	var seal := centre + UP * width * 0.18
	for side: float in [-1.0, 1.0]:
		out.append(VoxelShape.cube(seal + z * side * width * 0.15, width * 0.28, GOLD, 1.04))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var beat := 0.5 if c.quiet else sin(t * 5.4) * 0.5 + 0.5
	for q: Dictionary in c.bundles:
		_target(out, q.spot, float(c.cfg.impact_m), beat)
		var oak: bool = q.obj.kind in ["wood","straw","paper"]
		var timber := Color("a76338") if oak else Color("847c8c")
		var s := clampf(0.091 + float(q.obj.kg) * 0.016,0.096,0.21)
		var basis := Basis(Vector3.FORWARD, 0.32 if c.quiet else 0.68 * (t - float(q.born)))
		for i in range(-2,3):
			for j in range(-1,2):
				for z in 2:
					if not oak and abs(i) + abs(j) + z > 3:
						continue
					var pos: Vector3 = q.pos + basis * Vector3(i,j,z - 0.5) * s
					var tint := timber.lightened(0.27) if j == 1 else timber.darkened(0.1 * (z + 1))
					out.append(VoxelShape.cube(pos,s,tint,0.08))
		if t < float(q.tip):
			_hand(out, q.pos + UP * (s + 0.18), Vector3.DOWN, s * 3.6, 0.88)
	for q: Dictionary in c.marks:
		if c.spec.form == "wall":
			_lift_wall(c, out, q, false, beat)
		else:
			_target(out,q.at,minf(1.14,q.r),beat)
	for q: Dictionary in c.fields:
		if c.spec.form == "wall":
			_lift_wall(c, out, q, true, beat)
			continue
		var u := smoothstep(float(q.t),float(q.t) + 0.26,t)
		var a: Vector3 = q.at + UP * (0.12 + u * 0.37)
		_hand(out,a,UP,(0.31 + 0.14 * float(q.measure)) * u + 0.035,0.45 + 0.33 * beat)
	if not c.trap.is_empty():
		_target(out,c.trap.at,c.trap.r,beat)
		_hand(out,c.trap.at + UP * 0.16,UP,0.26,0.52)
	if not c.jet.is_empty():
		var k: float = c.at_range(c.jet.from.distance_to(c.jet.to))
		for i in 44:
			var p: Vector3 = c.jet.from.lerp(c.jet.to, i / 44.0)
			out.append(VoxelShape.cube(p,0.048 + 0.002 * i,GOLD if i % 5 == 0 else INK[1],1.13))
		_hand(out,c.jet.to - c.jet.dir * k * 0.17,c.jet.dir,0.45 * k,0.32 + 0.3 * beat)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var face: Vector3 = c.flat_aim()
		_hand(out,c.source.torso.global_position + face * 0.38 + face.cross(UP) * 0.38,UP,0.42,0.22 + 0.36 * beat,true)
	for q: Dictionary in c.pops:
		var u := clampf((t - float(q.born)) / 0.48,0.0,1.0)
		if u < 0.9:
			_hand(out,q.at - q.way * (0.10 + 0.16 * u),q.way,(0.23 + float(q.k) * 0.21) * (1.0 - u),smoothstep(0.01,0.46,u))
