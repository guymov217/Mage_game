extends RefCounted
## Distinct silhouettes built in a moving skeleton frame. A hunched,
## pot-bellied fuse or a tall, broad executioner with closing arms.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const HOT := [Color("fff7af"), Color("ffb32e"), Color("ff601b"), Color("ba2819")]
const EYE := Color("87ffc4")
const DARK := Color("39243b")
const SOOT := Color("65312e")


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[Hands.IVORY, Hands.BONE, HOT[2]], "cold":[SOOT, DARK], "size":0.058, "fill":0.1,
		"climb_s":0.15, "burn_s":0.22, "linger_s":0.41, "emit":0.65, "top":0.79}


static func _bar(out: Array, a: Vector3, b: Vector3, sz: float, col: Color, glow := 0.0) -> void:
	var n := clampi(ceili(a.distance_to(b) / maxf(0.025, sz * 0.86)), 1, 17)
	for i in n + 1:
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), sz * (1.22 if i == 0 or i == n else 1.0), col, glow))


static func _lick(out: Array, at: Vector3, side: Vector3, t: float, k: float) -> void:
	for i in 4:
		var u := i * 0.28
		var sway := sin(t * 7.0 + i * 1.42) * u
		var p := at + (UP * (0.091 * i + 0.026 * sin(5.7 * t + i)) + side * 0.124 * sway) * k
		out.append(VoxelShape.cube(p, k * (0.159 - i * 0.024), HOT[i], 1.41 - 0.21 * i))


static func ball(t: float, _speed: float) -> Array:
	var out := []
	out.append(VoxelShape.cube(Vector3.ZERO, 0.37, HOT[0], 1.8))
	for i in 9:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 9.0 + t * 5.4)
		for j in 5:
			var p := d * (0.221 - j * 0.021) + Vector3.BACK * (j * 0.13 - 0.1)
			out.append(VoxelShape.cube(p, 0.184 - 0.024 * j, EYE if j == 3 and i % 3 == 0 else HOT[mini(3, j)], 1.31))
	return out


static func spear(t: float, _speed: float) -> Array:
	var out := []
	_bar(out, Vector3.FORWARD * 0.47, Vector3.BACK * 0.46, 0.117, Hands.IVORY)
	for s: float in [-1.0, 1.0]:
		var fork := Vector3.RIGHT.rotated(Vector3.BACK, t * 4.0) * s
		_bar(out, Vector3.FORWARD * 0.44, fork * 0.17, 0.079, Hands.BONE)
		_bar(out, fork * 0.17, Vector3.FORWARD * 0.12, 0.073, EYE, 0.79)
		_lick(out, fork * 0.12 + Vector3.BACK * 0.17, fork, t + s, 0.75)
	return out


static func _skull(out: Array, p: Vector3, d: Vector3, side: Vector3, k: float, tense: float) -> void:
	out.append(VoxelShape.cube(p, 0.285 * k, Hands.BONE, 0.04))
	out.append(VoxelShape.cube(p + UP * 0.081 * k, 0.237 * k, Hands.IVORY, 0.11))
	for s: float in [-1.0, 1.0]:
		var socket := p + (d * 0.147 + side * s * 0.07) * k
		out.append(VoxelShape.cube(socket, 0.108 * k, DARK, 0.07))
		out.append(VoxelShape.cube(socket + d * 0.061 * k, (0.055 + 0.024 * tense) * k, EYE, 1.74))
		var jaw := socket - UP * k * (0.133 + tense * 0.066)
		out.append(VoxelShape.cube(jaw - d * 0.03 * k, 0.097 * k, Hands.BONE, 0.01))
		for j in 2:
			out.append(VoxelShape.cube(jaw - side * s * j * 0.047 * k + d * k * 0.043, 0.043 * k, Hands.IVORY, 0.12))


static func _walk(out: Array, w: Node, t: float, calm: bool) -> void:
	var k := float(w.full.y) / 1.62
	var d: Vector3 = w.way
	var side := d.cross(UP)
	var phase := float(w.stride)
	var tense := 1.0 if w.closed else (1.0 - float(w.wind) / float(w.pair.cfg.wind_s) if w.wind > 0.0 else 0.0)
	var brace := 0.07 if w.grasp else 0.15
	var h := (0.67 + 0.038 * absf(cos(phase)) - 0.088 * tense) * k
	var base: Vector3 = w.global_position - UP * (1.0 - float(w.standing)) * float(w.full.y)
	var hip := base + UP * h
	var chest := hip + (UP * 0.343 + d * (brace + 0.12 * tense)) * k
	var shoulder := chest + UP * 0.125 * k
	_bar(out, hip, shoulder, 0.091 * k, Hands.JOINT)
	var wide := 0.262 if w.grasp else 0.199
	for s: float in [-1.0, 1.0]:
		var side_ := side * s
		var swing := sin(phase) * s
		var thigh := hip + side_ * k * 0.102
		var toe := base + (side_ * 0.146 + d * (0.22 * swing + 0.058) + UP * (0.065 + 0.159 * maxf(0.0, cos(phase) * s))) * k
		var knee := toe.lerp(thigh, 0.48) + (d * (0.104 + 0.083 * maxf(0.0, swing)) + side_ * 0.045) * k
		_bar(out, hip, thigh, 0.136 * k, Hands.BONE)
		_bar(out, thigh, knee, 0.104 * k, Hands.IVORY)
		_bar(out, knee, toe, 0.082 * k, Hands.BONE)
		_bar(out, toe, toe + d * 0.125 * k, 0.084 * k, Hands.IVORY)
		for j in 3:
			var spine := shoulder - UP * (0.036 + 0.094 * j) * k
			var rib := spine + (side_ * (wide - 0.025 * j) + d * 0.06) * k
			_bar(out, spine, rib, 0.065 * k, Hands.BONE)
			_bar(out, rib, spine + (side_ * 0.061 + d * 0.196 - UP * 0.063) * k, 0.054 * k, Hands.IVORY)
		var joint := shoulder + side_ * (wide + 0.036) * k
		var elbow := joint + (side_ * (0.115 + 0.15 * tense) + d * (0.119 - 0.154 * swing) - UP * 0.248) * k
		var wrist := elbow + (d * 0.249 - UP * 0.16 - side_ * 0.073) * k
		if w.grasp:
			elbow = elbow.lerp(joint + (d * 0.312 + side_ * 0.174 - UP * 0.108) * k, 0.43 + 0.56 * tense)
			wrist = elbow + (d * 0.275 + UP * 0.046 - side_ * 0.083) * k
			if w.closed and is_instance_valid(w.target) and is_instance_valid(w.target.torso):
				var grip: Vector3 = w.pair.skin_at(w.target, chest)
				wrist = grip + side_ * 0.17 + d * 0.092
				elbow = joint.lerp(wrist, 0.59) + side_ * 0.19
		_bar(out, shoulder, joint, 0.106 * k, Hands.BONE)
		_bar(out, joint, elbow, 0.087 * k, Hands.IVORY)
		_bar(out, elbow, wrist, 0.074 * k, Hands.BONE)
		for j in 3:
			var knuckle := wrist + UP * k * 0.062 * (j - 1)
			_bar(out, knuckle, knuckle + (d * 0.094 - side_ * 0.068) * k, k * 0.05, Hands.IVORY)
		if w.lit:
			_lick(out, wrist if w.grasp else joint, side_, t + s * 0.75, k * (0.95 + 0.35 * tense))
	var head := shoulder + (UP * 0.232 + d * (brace + 0.045 * tense)) * k
	_skull(out, head, d, side, k * (1.0 if w.grasp else 1.19), tense)
	if not w.grasp:
		var ember := chest + (d * 0.193 - UP * 0.061) * k
		out.append(VoxelShape.cube(ember, (0.261 + tense * 0.065) * k, HOT[1] if w.lit else DARK, 1.22 if w.lit else 0.0))
	if w.lit:
		_lick(out, head + UP * 0.135 * k, side, t, k * 0.83)
		_lick(out, chest - d * 0.157 * k, side, t + 0.37, k * 1.32)
		if not calm:
			for j in 6:
				var p := fposmod(t * 1.3 + j * 0.17, 1.0)
				var ash := chest + (UP * (0.15 + p * 0.64) + side * sin(j * 3.7 + t) * 0.32 - d * p * 0.36) * k
				out.append(VoxelShape.cube(ash, (1.0 - p) * 0.064, HOT[j % 4], 1.16))


static func _rib(out: Array, p: Vector3, d: Vector3, h: float, t: float, hot: bool) -> void:
	var side := d.cross(UP)
	var at := p + UP * 0.078
	for s: float in [-1.0, 1.0]:
		for j in 6:
			var k := j / 5.0
			var q := at + (UP * k + side * s * (0.085 + 0.164 * sin(k * PI)) + d * 0.16 * k * k) * h
			out.append(VoxelShape.cube(q, 0.139 * h + 0.04, Hands.IVORY if j >= 4 else Hands.BONE, 0.07))
			if j == 4 and hot:
				_lick(out, q, side * s, t + s, h * 0.8)


static func heap(out: Array, at: Vector3, r: float, age: float, left: float) -> void:
	var drop := pow(1.0 - smoothstep(0.0, 0.31, age), 2.0)
	var fade := smoothstep(0.0, 0.42, left)
	for i in 13:
		var arm := Vector3.RIGHT.rotated(UP, 2.4 * i)
		var k := float((i * 7) % 13) / 13.0
		var p := at + arm * (r * k * 0.89) + UP * (0.092 + 0.18 * (1.0 - k) + drop * (0.67 + k * 0.32))
		var tip := arm.rotated(UP, 1.8 + i * 0.47) * (0.18 + 0.17 * k)
		_bar(out, p - tip, p + tip, 0.097 * fade, Hands.BONE if i % 3 else SOOT)
		if i % 2:
			_lick(out, p + tip, arm, age + i, fade * (1.44 - k * 0.4))
	_skull(out, at + UP * (0.35 + drop), Vector3.FORWARD, Vector3.RIGHT, 1.14 * fade, 0.89)


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (0.39 if calm else 1.0)
	var d: Vector3 = c.flat_aim()
	var necro: bool = c.spec.subject == "necromancy"
	if is_instance_valid(c.walker):
		_walk(out, c.walker, t, calm)
	for q: Dictionary in c.ribs:
		var h := 0.24 + 0.84 * smoothstep(0.0, float(c.cfg.arm_s), float(c.age))
		if necro:
			_rib(out, q.at, d, h, t + float(q.at.x), q.hot)
		else:
			_bar(out, q.at, q.at + d * 0.41 + UP * 0.12, 0.119, SOOT)
			if q.hot:
				for i in 3:
					_lick(out, q.at + d * i * 0.22 + UP * 0.15, d.cross(UP), t + i, h * (2.45 - i * 0.38))
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		for i in 5:
			var p := foot + d.cross(UP) * (i - 2) * 0.17
			var tip := p + d * (0.32 - 0.06 * absf(i - 2)) + UP * 0.167
			_bar(out, p - d * 0.27 + UP * 0.048, tip, 0.071, Hands.BONE if necro else SOOT)
			out.append(VoxelShape.cube(tip, 0.123, EYE if c.fire_out or i % 2 else HOT[2], 1.26))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var side := a.direction_to(b).cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b) / 0.11), 10, 151)
		for i in n:
			var u := float(i) / n
			var spin := t * 9.0 + 47.0 * u
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.139, Hands.IVORY if necro else HOT[1], 0.84))
			out.append(VoxelShape.cube(p + (UP * sin(spin) + side * cos(spin)) * 0.124, 0.087, EYE if necro else HOT[3], 1.17))
	if not c.wave.is_empty():
		var u := clampf((float(c.age) - float(c.wave.born)) / 0.43, 0.0, 1.0)
		var h := 0.96 - 0.76 * u
		var side := d.cross(UP)
		for j in 11:
			var angle := (j - 5.0) * 0.213 if c.wave.fan else TAU * j / 11.0
			var way := d.rotated(UP, angle)
			var p: Vector3 = c.wave.at + way * float(c.wave.r) * sqrt(u) - UP * 0.38
			if necro:
				if c.spec.form == "nova" and j % 2 == 0:
					Hands.hand(out, p + UP * 0.11, UP, -way, h * 0.64, u)
				else:
					_rib(out, p, way, h * 0.72, t + j, c.wave.hot)
			elif c.wave.hot:
				_lick(out, p, side, t + j, h * 1.62)
	if c.coat > 0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var at: Vector3 = c.source.torso.global_position
		for i in 5:
			var way := d.rotated(UP, TAU * i / 5.0 + t * 1.3)
			var p := at + way * 0.421 - UP * 0.214
			if necro:
				_rib(out, p, way, 0.43, t + i, not c.fire_out)
			elif not c.fire_out:
				_lick(out, p, way, t + i, 0.94)
