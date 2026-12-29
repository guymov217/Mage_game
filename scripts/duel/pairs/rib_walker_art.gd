extends RefCounted
## The same bones brace, inhale, swing or tuck according to the actual
## summon. Return each wrist in world space so weapons follow the hands.
enum Role { CATCHER, BELLOWS, REAPER, THORNS, SLING, WRESTLER }
const SOUL := [Color("51ed95"), Color("9ef5d1"), Color("90efeb"), Color("7cdfff"), Color("bd93ff"), Color("966ee0")]
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const UP := Vector3.UP
const MINT := Color("9ef5d1")
const GREEN := Color("297a63")
const EMERALD := Color("51ed95")
const WIND := [Color("eafbff"), Color("accbd5"), MINT]
const BONE := [Hands.IVORY, Hands.BONE, Hands.JOINT]


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors": WIND, "cold": BONE, "size":0.051, "fill":0.12, "emit":0.4,
		"climb_s":0.14, "burn_s":0.21, "linger_s":0.37, "top":0.88}


static func bone(out: Array, a: Vector3, b: Vector3, m: float, c := Hands.IVORY) -> void:
	if m <= 0.003:
		return
	var n := clampi(ceili(a.distance_to(b) / (m * 0.85)), 1, 13)
	for i in n + 1:
		var joint := i == 0 or i == n
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), m * (1.25 if joint else 1.0), Hands.BONE if joint else c, 0.0))


static func gather(out: Array, a: Vector3, b: Vector3, k: float, t: float) -> void:
	for i in 13:
		var u := smoothstep(i * 0.018, i * 0.018 + 0.76, k)
		var radial := Vector3.RIGHT.rotated(UP, TAU * i / 13.0 + t * 6.0)
		var tip := a.lerp(b, u) + radial * (0.14 + sin(PI * u) * 0.36) + UP * (sin(PI * u) * 0.63 + i * 0.052 * u)
		var dir := (radial * sin(t * 11.0 + i) + UP * cos(t * 11.0 + i)) * 0.13
		bone(out, tip - dir, tip + dir, 0.069)
		out.append(VoxelShape.cube(tip - dir * 1.6, 0.054, EMERALD, 0.89))


static func body(out: Array, w: Node, t: float, role: Role, palm := Vector3.INF, plant := Vector3.INF) -> PackedVector3Array:
	var wrists := PackedVector3Array()
	var bellows := role == Role.BELLOWS
	var brace := role == Role.CATCHER
	var heavy := role == Role.WRESTLER
	var soul: Color = SOUL[role]
	var way: Vector3 = w.face
	var side := way.cross(UP)
	var base: Vector3 = w.global_position
	var k := float(w.growth)
	if k < 1.0:
		gather(out, w.from_bone, base, k, t)
	var pump := float(w.breath)
	var hit := float(w.fist)
	var curl := float(w.curl)
	var recoil := 1.0 if w.air else 0.0
	var step := float(w.stride)
	var tuck := recoil if role == Role.SLING else 0.0
	var swing_back := sin(step) * (1.0 - maxf(hit, curl)) * (1.0 - recoil)
	var lean := k * (way * (0.13 * hit - 0.21 * recoil - 0.06 * pump + 0.095 * curl) - side * 0.046 * swing_back)
	var bob := 0.028 * absf(sin(step)) + 0.014 * sin(t * 4.6) - 0.073 * curl - (0.081 if brace or heavy else 0.0)
	var pelvis := base + UP * k * (0.71 + bob)
	var chest := pelvis + UP * k * (0.48 + pump * 0.061) + lean
	var skull := chest + UP * k * (0.325 + bob - 0.08 * recoil) + way * k * (0.072 + 0.06 * curl)
	bone(out, pelvis, skull, 0.083 * k, Hands.JOINT)
	var gape := maxf(maxf(pump, hit), maxf(recoil, curl * 0.63))
	var gaze := (way + UP * (0.15 * pump + 0.21 * recoil - 0.18 * curl) + side * 0.09 * swing_back).normalized()
	Skull.draw(out, skull, gaze, k * (0.81 if bellows else 0.87), 1.12 + 0.48 * gape, gape, soul)
	# Sacrum and sternum connect the two halves even at full stretch.
	bone(out, pelvis - side * k * 0.117, pelvis + side * k * 0.117, k * 0.108, Hands.JOINT)
	var sternum := chest + way * k * (0.147 + pump * 0.135)
	bone(out, sternum - UP * k * 0.23, sternum + UP * k * 0.022, k * 0.064, Hands.BONE)
	for sign_: float in [-1.0, 1.0]:
		var across := side * sign_
		var phase := sin(step) * sign_
		var lift := maxf(0.0, cos(step) * sign_) * minf(1.0, step) * (1.0 - maxf(pump, curl))
		var heel := base + k * (across * (0.263 if brace or heavy else 0.155) + UP * (0.065 + lift * 0.136 + recoil * 0.13 + tuck * 0.19) + way * (phase * 0.21 - 0.09 + recoil * sign_ * 0.19))
		if sign_ > 0.0 and plant.is_finite():
			heel = plant
		var socket := pelvis + across * k * 0.095
		var knee := heel.lerp(socket, 0.47) + (way * (0.106 + 0.065 * lift + recoil * 0.21 + tuck * 0.13) + across * 0.043) * k
		bone(out, heel, heel + way * k * 0.147, 0.097 * k)
		bone(out, heel, knee, 0.073 * k)
		bone(out, knee, socket, 0.093 * k)
		out.append(VoxelShape.cube(knee + way * 0.045 * k, k * 0.082, Hands.IVORY, 0.0))
		var counter := 0.068 * swing_back * sign_
		var shoulder := chest + k * (across * (0.25 + 0.076 * pump) + UP * 0.055 - way * counter)
		bone(out, chest, shoulder, 0.099 * k)
		for rib in 4:
			for i in 8:
				var angle := lerpf(-0.84, 1.38, i / 7.0)
				var width := 0.197 + rib * 0.015 + pump * 0.13 + (0.087 if heavy else 0.0)
				var loc := across * width * cos(angle) + way * (0.14 + pump * 0.135) * sin(angle)
				loc += UP * (rib * (0.094 + 0.017 * pump) - 0.29 - 0.067 * sin(angle))
				out.append(VoxelShape.cube(chest + loc * k, k * 0.074, Hands.IVORY if i > 1 else Hands.BONE, 0.0))
		var swing := hit if sign_ > 0.0 else -0.27 * hit
		var spread := 0.49 + 0.13 * sign_ if bellows else 0.66 - 0.49 * curl
		var reach := 0.23 + 0.7 * swing + 0.21 * recoil if bellows else 0.51 + 0.45 * curl
		# A catcher closes both hands. A striker drives the leading fist out
		# while pulling the other arm back, instead of just lifting the wrist.
		if not bellows:
			reach += 0.57 * swing * (1.0 - curl)
			spread -= 0.19 * swing * (1.0 - curl)
		var rise := 0.31 * recoil - 0.12 + 0.18 * swing
		match role:
			Role.CATCHER:
				spread += 0.139 * (1.0 - curl)
				rise += 0.186 * (1.0 - curl)
			Role.REAPER:
				rise += 0.355 * pump * sign_
				reach -= 0.235 * pump
			Role.THORNS:
				rise -= 0.241 * (1.0 - hit)
				reach -= 0.164 * (1.0 - hit)
			Role.SLING:
				spread = lerpf(spread, 0.21, tuck)
				rise += 0.24 * tuck
			Role.WRESTLER:
				spread *= 0.69
				reach -= 0.128 * (1.0 - hit)
				rise += 0.206
		var wrist := chest + k * (across * spread + way * (reach - 1.7 * counter) + UP * rise)
		if sign_ > 0.0 and palm.is_finite():
			wrist = palm
		wrists.append(wrist)
		var elbow := shoulder.lerp(wrist, 0.49) + k * (across * (0.24 - 0.21 * swing) - UP * (0.18 - 0.1 * curl))
		bone(out, shoulder, elbow, 0.091 * k)
		bone(out, elbow, wrist, 0.075 * k)
		Hands.hand(out, wrist, (UP * (0.57 + recoil) + way - across * curl).normalized(), -across, 0.57 * k, 0.88 if bellows else maxf(curl, swing), sign_)
		if heavy:
			bone(out, shoulder, shoulder + k * (across * 0.153 + UP * 0.083), 0.123 * k)
			for j in 4:
				var cuff := wrist.lerp(elbow, 0.26) + k * 0.082 * across.rotated(way, j * PI * 0.5)
				out.append(VoxelShape.cube(cuff, 0.103 * k, soul, 0.58))
		if brace:
			for i in 9:
				var u := i / 8.0
				var hem := shoulder - k * (way * (0.17 + u * u * 0.32) + UP * u * 0.88)
				hem += across * k * (0.1 + sin(5.0 * u - 4.2 * t) * u * 0.114)
				out.append(VoxelShape.cube(hem, k * (0.19 - 0.107 * u), EMERALD if i % 3 == 0 else GREEN, 0.35))
	for i in 6:
		var p := chest + k * (way * 0.067 - UP * 0.12 + side * 0.078 * cos(i * TAU / 6) + UP * 0.12 * sin(i * TAU / 6))
		out.append(VoxelShape.cube(p, (0.084 + pump * 0.074) * k, soul, 1.14 + pump))
	return wrists


static func puff(out: Array, e: Dictionary, t: float) -> void:
	var u := clampf((t - float(e.born)) / float(e.span), 0.0, 1.0)
	var forward: Vector3 = e.way
	var n := 18 if e.ring else 9
	for i in n:
		var d := forward.rotated(UP, i * TAU / n if e.ring else lerpf(-0.51, 0.51, i / 8.0))
		for j in 5:
			var step := maxf(0.0, u - j * 0.044)
			var curve := 0.27 * sin(PI * step) + 0.22 * sin(i * 2.8 + u * 4.9)
			var p: Vector3 = e.a + d * (float(e.r) * step) + UP * curve
			out.append(VoxelShape.cube(p, (0.119 - j * 0.014) * (1.0 - u * u), WIND[j % 3], 0.53))
