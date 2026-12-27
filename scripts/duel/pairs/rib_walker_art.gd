extends RefCounted
## Ivory bones on lit cartilage. The catcher wears a broken green
## mantle. The unarmoured bellows exposes an expanding set of ribs.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Skull := preload("res://scripts/duel/pairs/ossuary_art.gd")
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


static func body(out: Array, w: Node, t: float, bellows: bool) -> void:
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
	var lean := way * k * (0.13 * hit - 0.21 * recoil - 0.06 * pump + 0.095 * curl)
	var bob := 0.028 * absf(sin(float(w.stride))) + 0.014 * sin(t * 4.6)
	var pelvis := base + UP * k * (0.71 + bob)
	var chest := pelvis + UP * k * (0.48 + pump * 0.061) + lean
	var skull := chest + UP * k * (0.325 + bob - 0.08 * recoil) + way * (0.072 + 0.06 * curl)
	bone(out, pelvis, skull, 0.083 * k, Hands.JOINT)
	Skull._skull(out, skull, way, k * (0.74 if bellows else 0.83), 1.42)
	for sign_: float in [-1.0, 1.0]:
		var across := side * sign_
		var phase := sin(float(w.stride)) * sign_
		var heel := base + k * (across * 0.155 + UP * (0.065 + maxf(0.0, phase) * 0.12 + recoil * 0.13) + way * (phase * 0.21 - 0.09 + recoil * sign_ * 0.19))
		var knee := heel.lerp(pelvis, 0.47) + (way * (0.106 + recoil * 0.21) + across * 0.084) * k
		bone(out, heel, heel + way * k * 0.147, 0.097 * k)
		bone(out, heel, knee, 0.073 * k)
		bone(out, knee, pelvis + across * 0.095 * k, 0.093 * k)
		var shoulder := chest + k * (across * (0.25 + 0.076 * pump) + UP * 0.055)
		bone(out, chest, shoulder, 0.099 * k)
		for rib in 4:
			for i in 8:
				var angle := lerpf(-0.84, 1.38, i / 7.0)
				var width := 0.197 + rib * 0.015 + pump * 0.13
				var loc := across * width * cos(angle) + way * (0.14 + pump * 0.135) * sin(angle)
				loc += UP * (rib * (0.094 + 0.017 * pump) - 0.29 - 0.067 * sin(angle))
				out.append(VoxelShape.cube(chest + loc * k, k * 0.074, Hands.IVORY if i > 1 else Hands.BONE, 0.0))
		var swing := hit if sign_ > 0.0 else 0.07
		var spread := 0.49 + 0.13 * sign_ if bellows else 0.66 - 0.49 * curl
		var reach := 0.23 + 0.7 * swing + 0.21 * recoil if bellows else 0.51 + 0.45 * curl
		var wrist := chest + k * (across * spread + way * reach + UP * (0.31 * recoil - 0.12 + 0.18 * swing))
		var elbow := shoulder.lerp(wrist, 0.49) + k * (across * (0.24 - 0.21 * swing) - UP * (0.18 - 0.1 * curl))
		bone(out, shoulder, elbow, 0.091 * k)
		bone(out, elbow, wrist, 0.075 * k)
		Hands.hand(out, wrist, (UP * (0.57 + recoil) + way - across * curl).normalized(), -across, 0.57 * k, 0.88 if bellows else curl, sign_)
		if not bellows:
			for i in 9:
				var u := i / 8.0
				var hem := shoulder - k * (way * (0.17 + u * u * 0.32) + UP * u * 0.88)
				hem += across * k * (0.1 + sin(5.0 * u - 4.2 * t) * u * 0.114)
				out.append(VoxelShape.cube(hem, k * (0.19 - 0.107 * u), EMERALD if i % 3 == 0 else GREEN, 0.35))
	for i in 6:
		var p := chest + k * (way * 0.067 - UP * 0.12 + side * 0.078 * cos(i * TAU / 6) + UP * 0.12 * sin(i * TAU / 6))
		out.append(VoxelShape.cube(p, (0.084 + pump * 0.074) * k, MINT if bellows else EMERALD, 1.14 + pump))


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
