extends "res://scripts/duel/school_resonance_art.gd"
## One depth-tested mesh, in the coordinates of the wand tip or the
## marked paving. A wind sock tips downwind. A mint iris drops onto its
## own shadow. The warning and direction persist in reduced motion.
const PLUM := Color("652ba3")
const IRIS := Color("c8a3ff")
const SHADOW := Color("12273b")
var quiet := false


static func ray(i: int, axis: Vector3, down: bool, flare: float) -> Vector3:
	var angle := TAU * i / N
	if down:
		return X.rotated(U, angle)
	var side := axis.cross(U).normalized()
	var up := side.cross(axis)
	return axis + (side * cos(angle) + up * sin(angle)) * flare


func paint(down: bool, age: float, axis: Vector3, limits: PackedFloat32Array, flare: float,
		reach: float, speed: float, warning: float, height: float, fade: float) -> void:
	if not _begin("fall" if down else "sail", floori(age * 36.0)):
		return
	if down:
		_disc(age, axis, limits, warning, height, fade)
	else:
		_sail(age, axis, limits, flare, reach, speed, fade)
	pen.surface_end()


func _sail(t: float, axis: Vector3, limits: PackedFloat32Array, flare: float, reach: float,
		speed: float, fade: float) -> void:
	var front := minf(speed * t, reach)
	var k := clampf(1.0 - (t - reach / speed) / (fade + 0.28), 0.05, 1.0)
	for i in N:
		var j := (i + 1) % N
		var a := ray(i, axis, false, flare)
		var b := ray(j, axis, false, flare)
		var r := minf(limits[i], front)
		var s := minf(limits[j], front)
		var p := a * r
		var q := b * s
		var tail := minf(r, (0.9 + 0.08 * (i % 5)) * k)
		if r <= 0.04:
			continue
		if absf(r - s) < 0.6:
			_strip(p, q, a * (r - tail), b * (s - minf(s,tail)), Color(PLUM, 0.34 * k))
			_spar(p, q, 0.024 * k, IRIS if i % 4 == 0 else FOAM)
		if i % 2 == 0:
			var head := p * 0.92
			var end := head - a * minf(tail, r * 0.75)
			_spar(end, head, k * 0.025, PLUM)
			var n := (a - axis).normalized() * k
			_spar(head, head - axis * 0.25 * k + n * 0.12, k * 0.028, IRIS)
			_spar(head, head - axis * 0.25 * k - n * 0.12, k * 0.028, FOAM)
		if not quiet and i % 4 == 1:
			var x := r * (0.45 + 0.52 * fposmod(t * 2.0 + i * 0.57, 1.0))
			_spar(a * x, a * maxf(x - 1.2 * k, 0.0), 0.014 * k, FOAM)


func _disc(t: float, axis: Vector3, limits: PackedFloat32Array, warning: float, height: float, fade: float) -> void:
	var floor_at := U * 0.045
	var ready := clampf(t / warning, 0.0, 1.0)
	var after := clampf((t - warning) / fade, 0.0, 1.0)
	var k := maxf(0.02, 1.0 - after)
	var twist := 0.2 if quiet else 0.45 * (1.0 - ready)
	for i in N:
		var j := (i + 1) % N
		var a := ray(i, axis, true, 0.0)
		var b := ray(j, axis, true, 0.0)
		var p := a * limits[i]
		var q := b * limits[j]
		_tri(floor_at, floor_at + p, floor_at + q, Color(SHADOW, 0.48 * k))
		var edge := FOAM if float(i) / N < ready else BLUE
		_spar(floor_at + p, floor_at + q, 0.028 * k, edge)
		var r := (0.94 - ready * 0.81) if after <= 0.0 else 0.13 + after * 0.87
		_spar(floor_at + p * r, floor_at + q * r, 0.022 * k, MINT)
		if i % 4 != 0 or limits[i] < 0.35:
			continue
		var mark := floor_at + p * 0.72
		var h := (0.23 + 0.64 * (1.0 - ready)) if after <= 0.0 else 0.08
		var tip := mark + U * h
		var wing := a.cross(U) * 0.11
		for side: float in [-1.0, 1.0]:
			_spar(tip, tip + U * 0.17 + wing * side, 0.024 * k, FOAM)
		if after <= 0.0:
			var curl := floor_at + p.rotated(U, twist) * 0.49
			_spar(curl, mark, 0.018, BLUE)
			_spar(tip + U * 0.33, tip, 0.019, MINT)
		else:
			var top := tip + U * (height - 0.20) * k
			_strip(tip - wing, tip + wing, top - wing * 0.24, top + wing * 0.24, Color(MINT, 0.44 * k))
			_spar(tip, top, 0.023 * k, MINT)
			if not quiet:
				_grain(floor_at + p * r + U * (0.19 * sin(PI * after)), 0.07 * k, FOAM)
